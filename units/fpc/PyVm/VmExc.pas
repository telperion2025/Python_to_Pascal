unit VmExc;

{ VmExc - the exceptions of the virtual machine, and tracebacks.

  A translation of Objects/exceptions.c, Python/traceback.c,
  Python/suggestions.c and of what Python/pythonrun.c prints for an
  exception, of CPython v3.12.13. The classes are the variables exXxx of
  VmCore; this unit makes them.

  TVmExc.Extra has the fields that only some classes have, in this order:
  - AttributeError: name, obj
  - NameError: name
  - ImportError: msg, name, path, name_from
  - StopIteration: value
  - SystemExit: code
  - OSError: errno, strerror, filename, filename2, characters_written,
    winerror
  - SyntaxError: msg, filename, lineno, offset, text, end_lineno,
    end_offset, print_file_and_line
  - UnicodeError classes: encoding, object, start, end, reason
  - BaseExceptionGroup: message, exceptions

  Adaptations:
  - The fields of the C structs live in TVmExc and in Extra; the members
    of the C (T_BOOL, T_INT, T_OBJECT, T_PYSSIZET) are getsets here, with
    the same error texts, for example "can't delete numeric/char
    attribute" and "attribute value type must be bool".
  - __notes__ lives in the instance dict, as in CPython, where
    BaseException_add_note sets it with PyObject_SetAttr and no
    descriptor exists. TVmExc.Notes is never set, like the notes field
    of PyBaseExceptionObject, which nothing in 3.12 sets either;
    is_same_exception_metadata compares it, so that comparison is
    always true here too, bug for bug.
  - ExceptionGroup is a static type with the two bases CPython gives it;
    NewStatic takes one base, so Bases and MroRef are set by hand and
    TypeModified is called after.
  - No preallocated MemoryError instance: raising one allocates, where
    CPython keeps one ready so that it can raise without memory.
  - The repeat detection of tb_printinternal compares the file and the
    name by value, not by pointer identity as CPython does.
  - Source lines are read as UTF-8 from the path itself: no coding
    cookie, no search in sys.path, no linecache. Files named <...> are
    not read, as in CPython.
  - The anchors of the carets are computed by parsing the source segment
    with the Ast unit (a JSON tree) and optimizing it with AstOpt,
    where CPython parses with its C parser and runs _PyAST_Optimize;
    the positions are UTF-8 byte offsets, as PyCode_Addr2Location gives
    them. FramePlace must give byte offsets too.
  - What the printing needs of the rest of the machine comes through
    hooks, nil until the units that own the data are written:
    FramePlace (VmFunc: file, name, line and byte columns of the
    instruction), FrameCheck (VmFunc: PyFrame_Check for tb_new),
    FrameSugData (VmFunc: the names of the innermost frame, for a
    NameError suggestion), ModuleLoaded (VmEval: the module in
    sys.modules, for an ImportError suggestion), SysAttr (VmMods:
    sys.tracebacklimit), ComplexCheck (VmNum: PyComplex_Check, part of
    PyNumber_Check). Without FramePlace no source line and no carets
    are printed; without SysAttr the limit is 1000.
  - ExceptionText returns a Pascal string instead of writing to a file;
    the write errors and the dump of _PyErr_Display when the printing
    itself fails cannot occur. A SyntaxError whose text is not a str
    skips the text, where CPython gives up the whole printing.
  - A UnicodeError whose object is not a str or bytes raises SystemError
    from its __str__, where CPython crashes; the guard is in
    BadObjectError.
  - FromPascal maps the Pascal exceptions to the Python classes as
    PyEngine does, with these additions: EAssertionFailed goes to
    AssertionError, EInvalidCast to TypeError, EAbstractError to
    NotImplementedError, and an EOSError with an error code goes
    through OSErr. Of an EPyOSError only the errno, the strerror and
    characters_written are carried: its filename fields hold Python
    reprs, not the name objects.
  - The MS_WINDOWS branches of exceptions.c (winerror) are compiled
    only on Windows. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  TVmTraceback = class(TVmObj)
  public
    NextTb, Frame: TRef;
    LastI, Line: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { what get_suggestions_for_name_error needs of the innermost frame;
    all references are borrowed, the frame keeps them alive }
  TNameSugData = record
    { the local names of the code }
    Varnames: TRefs;
    { the locals mapping, or nil }
    Locals: TVmObj;
    { f_globals and f_builtins, dicts }
    Globals, Builtins: TVmObj;
  end;

  { an alias of builtins: the name and the class it stands for }
  TExcAlias = record
    Name: string;
    Typ: TVmType;
  end;
  TExcAliases = array of TExcAlias;

var
  tyTraceback: TVmType;
  { what print_exception needs to know of a code object: the file, the name
    and the place (-1: not known) of the instruction at LastI; set by
    VmFunc }
  FramePlace: procedure(Frame: TVmObj; LastI: Integer; out FileName,
    Name: string; out Line, EndLine, Col, EndCol: Integer) = nil;
  { PyFrame_Check, set by VmFunc; without it tb_new accepts any frame }
  FrameCheck: function(O: TVmObj): Boolean = nil;
  { the data of the innermost frame for a NameError suggestion, set by
    VmFunc; False when the frame gives none }
  FrameSugData: function(Frame: TVmObj; out D: TNameSugData): Boolean = nil;
  { PyImport_GetModule: the module in sys.modules, or nil; set by VmEval }
  ModuleLoaded: function(const Name: string): TRef = nil;
  { an attribute of the sys module, or nil; set by VmMods. Used for
    sys.tracebacklimit }
  SysAttr: function(const Name: string): TRef = nil;
  { PyComplex_Check, set by VmNum; nil while there is no complex type.
    PyNumber_Check is true for a complex too }
  ComplexCheck: function(O: TVmObj): Boolean = nil;
  { the exception classes that have no variable in VmCore }
  exFloatingPointError, exBlockingIOError, exChildProcessError,
    exConnectionError, exBrokenPipeError, exConnectionAbortedError,
    exConnectionRefusedError, exConnectionResetError, exFileExistsError,
    exFileNotFoundError, exInterruptedError, exIsADirectoryError,
    exNotADirectoryError, exPermissionError, exProcessLookupError,
    exTimeoutError: TVmType;

{ all the exception classes, in the order in which CPython puts them into
  builtins; ExceptionGroup is the last class }
function ExcTypes: TRefs;
{ the aliases in builtins: EnvironmentError and IOError (and WindowsError
  on Windows), each standing for OSError }
function ExcAliases: TExcAliases;
{ PyTraceBack_Here: puts the place in front of the traceback of E }
procedure AddTrace(E: TVmExc; Frame: TVmObj; LastI, Line: Integer);
{ OSError(Errno, strerror, Filename): of the subclass that belongs to it;
  Filename may be nil }
function OSErr(Errno: Integer; Filename: TVmObj): EVmError;
{ an exception of a unit of this library (EPyError and its descendants, and
  those of SysUtils) as one of Python; an EVmError stays what it is }
function FromPascal(E: Exception): EVmError;
{ the text that Python prints for an exception that nobody catches }
function ExceptionText(E: TVmObj): string;
{ _PyExc_PrepReraiseStar: the group that an except* construct raises at
  its end; Excs is a list of exceptions or None }
function PrepReraiseStar(Orig, Excs: TVmObj): TRef;
procedure InitExc;

implementation

uses
  Classes, PyErrors, PyStr, Json, Ast, AstOpt, UnicodeDataX, VmTypes;

{ ---- small helpers ---- }

{ the name of a type in an error message: None for None }
function TypeNameOf(O: TVmObj): string;
begin
  if O = NoneO then
    Result := 'None'
  else
    Result := O.Typ.Name;
end;

{ a tuple of the positional arguments }
function PosTuple(const A: TArgs): TRef;
var
  R: TRefs;
  I: Integer;
begin
  SetLength(R, A.N);
  for I := 0 to A.N - 1 do
    R[I] := A.Arg(I);
  Result := NewTuple(R);
end;

procedure SetPosArgs(E: TVmExc; const A: TArgs);
begin
  E.Args := PosTuple(A);
end;

{ an instance of BaseException }
function IsExcInst(O: TVmObj): Boolean;
begin
  Result := (O <> nil) and IsInst(O, exBaseException);
end;

{ an instance of BaseExceptionGroup }
function IsGroup(O: TVmObj): Boolean;
begin
  Result := (O <> nil) and IsInst(O, exBaseExceptionGroup);
end;

{ PySequence_Check: not a dict, and sq_item }
function IsSequence(O: TVmObj): Boolean;
begin
  Result := not IsDict(O) and (O.Typ.S[sqItem] <> nil);
end;

{ the 'n' of PyArg_ParseTuple and PyLong_AsSsize_t }
function ArgSsizeT(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(Ob(R)) do
    if not IsBig then
      Exit(V);
  raise OverflowErr('Python int too large to convert to C ssize_t');
end;

{ PyNumber_AsSsize_t(O, PyExc_ValueError) }
function AsSsizeTV(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(Ob(R)) do
    if not IsBig then
      Exit(V);
  raise ErrOf(exValueError, 'cannot fit ''' + O.Typ.Name +
    ''' into an index-sized integer');
end;

{ the message of PyArg_ParseTuple when the count is wrong; FName is ''
  when the format has no name }
function CountMsg(const FName: string; Min, Max, N: Integer): string;
var
  Which: string;
  Num: Integer;
begin
  if Min = Max then
  begin
    Which := 'exactly ';
    Num := Min;
  end
  else if N < Min then
  begin
    Which := 'at least ';
    Num := Min;
  end
  else
  begin
    Which := 'at most ';
    Num := Max;
  end;
  if FName = '' then
    Result := 'function takes '
  else
    Result := FName + '() takes ';
  Result := Result + Which + IntToStr(Num) + ' argument' +
    VmCore.Plural(Num) + ' (' + IntToStr(N) + ' given)';
end;

{ the fields of Extra that a class has, from its MRO }
function ExtraCountOf(T: TVmType): Integer;
var
  M: TVmTuple;
  I: Integer;
  O: TVmObj;
begin
  M := T.Mro;
  if M = nil then
    Exit(0);
  for I := 0 to M.Count - 1 do
  begin
    O := M.Item(I);
    if O = exStopIteration then
      Exit(1);
    if O = exSystemExit then
      Exit(1);
    if O = exBaseExceptionGroup then
      Exit(2);
    if O = exImportError then
      Exit(4);
    if O = exOSError then
      Exit(6);
    if O = exNameError then
      Exit(1);
    if O = exAttributeError then
      Exit(2);
    if O = exSyntaxError then
      Exit(8);
    if (O = exUnicodeEncodeError) or (O = exUnicodeDecodeError) or
      (O = exUnicodeTranslateError) then
      Exit(5);
  end;
  Result := 0;
end;

{ ---- the members of Extra, as getters and setters ---- }

function ExtraOrNone(S: TVmObj; I: Integer): TRef;
begin
  with TVmExc(S) do
    if (I <= High(Extra)) and (Extra[I] <> nil) then
      Result := Extra[I]
    else
      Result := NoneO;
end;

{ a T_OBJECT member: delete clears the field }
procedure SetExtra(S: TVmObj; I: Integer; V: TVmObj);
begin
  with TVmExc(S) do
    if I <= High(Extra) then
      if V = nil then
        Extra[I] := nil
      else
        Extra[I] := V;
end;

function GetExtra0(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 0);
end;

function GetExtra1(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 1);
end;

function GetExtra2(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 2);
end;

function GetExtra3(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 3);
end;

function GetExtra4(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 4);
end;

function GetExtra5(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 5);
end;

function GetExtra6(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 6);
end;

function GetExtra7(S: TVmObj): TRef;
begin
  Result := ExtraOrNone(S, 7);
end;

procedure SetExtra0(S, V: TVmObj);
begin
  SetExtra(S, 0, V);
end;

procedure SetExtra1(S, V: TVmObj);
begin
  SetExtra(S, 1, V);
end;

procedure SetExtra2(S, V: TVmObj);
begin
  SetExtra(S, 2, V);
end;

procedure SetExtra3(S, V: TVmObj);
begin
  SetExtra(S, 3, V);
end;

procedure SetExtra4(S, V: TVmObj);
begin
  SetExtra(S, 4, V);
end;

procedure SetExtra5(S, V: TVmObj);
begin
  SetExtra(S, 5, V);
end;

procedure SetExtra6(S, V: TVmObj);
begin
  SetExtra(S, 6, V);
end;

procedure SetExtra7(S, V: TVmObj);
begin
  SetExtra(S, 7, V);
end;

{ a T_PYSSIZET member: 0 when unset, no delete }
function GetExtraInt(S: TVmObj; I: Integer): TRef;
begin
  with TVmExc(S) do
    if (I <= High(Extra)) and (Extra[I] <> nil) then
      Result := Extra[I]
    else
      Result := NewInt(0);
end;

procedure SetExtraInt(S: TVmObj; I: Integer; V: TVmObj);
var
  R: TRef;
begin
  if V = nil then
    raise TypeErr('can''t delete numeric/char attribute');
  R := NewInt(ArgSsizeT(V));
  SetExtra(S, I, Ob(R));
end;

function GetStart(S: TVmObj): TRef;
begin
  Result := GetExtraInt(S, 2);
end;

function GetEnd(S: TVmObj): TRef;
begin
  Result := GetExtraInt(S, 3);
end;

procedure SetStart(S, V: TVmObj);
begin
  SetExtraInt(S, 2, V);
end;

procedure SetEnd(S, V: TVmObj);
begin
  SetExtraInt(S, 3, V);
end;

{ ---- TVmTraceback ---- }

procedure TVmTraceback.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, NextTb);
  VmCore.PyVisit(V, Frame);
end;

procedure TVmTraceback.ClearRefs;
begin
  inherited ClearRefs;
  NextTb := nil;
  Frame := nil;
end;

{ ---- BaseException ---- }

{ BaseException_new }
function ExcNew(T: TVmType; const A: TArgs): TRef;
var
  E: TVmExc;
  N: Integer;
begin
  Result := VmCore.Alloc(T);
  E := TVmExc(VmCore.Ob(Result));
  N := ExtraCountOf(T);
  if N > 0 then
    SetLength(E.Extra, N);
  SetPosArgs(E, A);
end;

{ BaseException_init }
procedure ExcInit(S: TVmObj; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(S.Typ.Name + '() takes no keyword arguments');
  SetPosArgs(TVmExc(S), A);
end;

{ BaseException_repr }
function ExcRepr(S: TVmObj): TRef;
var
  E: TVmExc;
  ArgObj: TVmObj;
  Args: TVmTuple;
begin
  E := TVmExc(S);
  ArgObj := VmCore.Ob(E.Args);
  if ArgObj = nil then
    ArgObj := VmCore.Ob(EmptyTuple);
  Args := TupleOf(ArgObj);
  if Args.Count = 1 then
    Result := VmCore.NewStr(S.Typ.Name + '(' +
      VmCore.ReprS(Args.Item(0)) + ')')
  else
    Result := VmCore.NewStr(S.Typ.Name + VmCore.ReprS(ArgObj));
end;

{ BaseException_str }
function ExcStr(S: TVmObj): TRef;
var
  E: TVmExc;
  ArgObj: TVmObj;
  Args: TVmTuple;
begin
  E := TVmExc(S);
  ArgObj := VmCore.Ob(E.Args);
  if ArgObj = nil then
    ArgObj := VmCore.Ob(EmptyTuple);
  Args := TupleOf(ArgObj);
  case Args.Count of
    0:
      Result := VmCore.NewStr('');
    1:
      Result := VmCore.Str(Args.Item(0));
  else
    Result := VmCore.Str(ArgObj);
  end;
end;

{ BaseException_reduce }
function ExcReduce(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  R: TRefs;
  Args: TRef;
begin
  E := TVmExc(S);
  Args := E.Args;
  if Args = nil then
    Args := EmptyTuple;
  if E.FDict <> nil then
  begin
    SetLength(R, 3);
    R[0] := S.Typ;
    R[1] := Args;
    R[2] := E.FDict;
  end
  else
  begin
    SetLength(R, 2);
    R[0] := S.Typ;
    R[1] := Args;
  end;
  Result := VmCore.NewTuple(R);
end;

{ BaseException_setstate }
function ExcSetState(S: TVmObj; const A: TArgs): TRef;
var
  State: TVmObj;
  D: TVmDict;
  P: Integer;
  K, V: TVmObj;
begin
  State := A.Arg(0);
  if State <> NoneO then
  begin
    if not VmCore.IsDict(State) then
      raise VmCore.TypeErr('state is not a dictionary');
    D := TVmDict(State);
    P := 0;
    while D.Next(P, K, V) do
      VmCore.SetAttr(S, K, V);
  end;
  Result := NoneO;
end;

{ the setter of __traceback__, also PyException_SetTraceback }
procedure ExcSetTb(S, V: TVmObj);
begin
  if V = nil then
    raise VmCore.TypeErr('__traceback__ may not be deleted')
  else if VmCore.IsInst(V, tyTraceback) then
    TVmExc(S).Trace := V
  else if V = NoneO then
    TVmExc(S).Trace := nil
  else
    raise VmCore.TypeErr('__traceback__ must be a traceback or None');
end;

{ BaseException_with_traceback }
function ExcWithTb(S: TVmObj; const A: TArgs): TRef;
begin
  ExcSetTb(S, A.Arg(0));
  Result := S;
end;

{ BaseException_add_note }
function ExcAddNote(S: TVmObj; const A: TArgs): TRef;
var
  Note: TVmObj;
  Notes: TRef;
begin
  Note := A.Arg(0);
  if not VmCore.IsStr(Note) then
    raise VmCore.TypeErr('note must be a str, not ''' + Note.Typ.Name +
      '''');
  { _PyObject_LookupAttr: nil when there is no __notes__; CPython keeps
    the notes in the instance dict, there is no descriptor for them }
  Notes := VmCore.TryAttrS(S, '__notes__');
  if Notes = nil then
  begin
    Notes := VmCore.NewList;
    VmCore.SetAttrS(S, '__notes__', VmCore.Ob(Notes));
  end
  else if not VmCore.IsList(VmCore.Ob(Notes)) then
    raise VmCore.TypeErr('Cannot add note: __notes__ is not a list');
  TVmList(VmCore.Ob(Notes)).Append(Note);
  Result := VmCore.NoneO;
end;

{ VmCore.AddNote: a note given as a Pascal string }
procedure AddNoteStr(E: TVmObj; const S: string);
var
  A: TRefs;
  R: TRef;
begin
  R := VmCore.NewStr(S);
  SetLength(A, 1);
  A[0] := R;
  ExcAddNote(E, VmCore.MakeArgs(A, 1, nil));
end;

{ ---- the getsets and the member of BaseException ---- }

function ExcGetDict(S: TVmObj): TRef;
begin
  if S.FDict = nil then
    S.FDict := VmCore.NewDict;
  Result := S.FDict;
end;

procedure ExcSetDict(S, V: TVmObj);
begin
  if V = nil then
    raise VmCore.TypeErr('cannot delete __dict__')
  else if not VmCore.IsDict(V) then
    raise VmCore.TypeErr('__dict__ must be set to a dictionary, not a ''' +
      V.Typ.Name + '''')
  else
    S.FDict := V;
end;

function ExcGetArgs(S: TVmObj): TRef;
begin
  with TVmExc(S) do
    if Args <> nil then
      Result := Args
    else
      Result := NoneO;
end;

procedure ExcSetArgs(S, V: TVmObj);
begin
  if V = nil then
    raise VmCore.TypeErr('args may not be deleted');
  TVmExc(S).Args := VmCore.ToTuple(V);
end;

function ExcGetTb(S: TVmObj): TRef;
begin
  with TVmExc(S) do
    if Trace <> nil then
      Result := Trace
    else
      Result := NoneO;
end;

function ExcGetCtx(S: TVmObj): TRef;
begin
  with TVmExc(S) do
    if Context <> nil then
      Result := Context
    else
      Result := NoneO;
end;

procedure ExcSetCtx(S, V: TVmObj);
begin
  if V = nil then
    raise VmCore.TypeErr('__context__ may not be deleted')
  else if V = NoneO then
    TVmExc(S).Context := nil
  else if not IsExcInst(V) then
    raise VmCore.TypeErr('exception context must be None or derive from ' +
      'BaseException')
  else
    TVmExc(S).Context := V;
end;

function ExcGetCause(S: TVmObj): TRef;
begin
  with TVmExc(S) do
    if Cause <> nil then
      Result := Cause
    else
      Result := NoneO;
end;

procedure ExcSetCause(S, V: TVmObj);
var
  E: TVmExc;
begin
  E := TVmExc(S);
  if V = nil then
    raise VmCore.TypeErr('__cause__ may not be deleted')
  else if V = NoneO then
    E.Cause := nil
  else if not IsExcInst(V) then
    raise VmCore.TypeErr('exception cause must be None or derive from ' +
      'BaseException')
  else
    E.Cause := V;
  { PyException_SetCause sets it, even for None }
  E.SuppressContext := True;
end;

{ __suppress_context__ is a T_BOOL member in CPython; these two give it
  the same errors }
function ExcGetSuppress(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmExc(S).SuppressContext);
end;

procedure ExcSetSuppress(S, V: TVmObj);
begin
  if V = nil then
    raise VmCore.TypeErr('can''t delete numeric/char attribute')
  else if V.Typ <> tyBool then
    raise VmCore.TypeErr('attribute value type must be bool')
  else
    TVmExc(S).SuppressContext := V = TrueO;
end;

{ ---- StopIteration ---- }

procedure StopInit(S: TVmObj; const A: TArgs);
begin
  ExcInit(S, A);
  with TVmExc(S) do
    if A.N > 0 then
      Extra[0] := A.Arg(0)
    else
      Extra[0] := NoneO;
end;

{ ---- SystemExit ---- }

procedure ExitInit(S: TVmObj; const A: TArgs);
begin
  ExcInit(S, A);
  with TVmExc(S) do
    case A.N of
      0:
        { the code stays as it is };
      1:
        Extra[0] := A.Arg(0);
    else
      Extra[0] := Args;
    end;
end;

{ ---- KeyError ---- }

function KeyStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Args: TVmTuple;
begin
  E := TVmExc(S);
  if E.Args = nil then
    Exit(ExcStr(S));
  Args := TupleOf(E.Args);
  if Args.Count = 1 then
    Result := VmCore.Repr(Args.Item(0))
  else
    Result := ExcStr(S);
end;

{ ---- ImportError ---- }

procedure ImpInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
  I: Integer;
  K: string;
  Name, Path, NameFrom: TVmObj;
begin
  E := TVmExc(S);
  { BaseException_init is called with NULL keywords here }
  SetPosArgs(E, A);
  Name := nil;
  Path := nil;
  NameFrom := nil;
  for I := 0 to A.NKw - 1 do
  begin
    K := SOf(A.Kw.Item(I));
    if K = 'name' then
      Name := A.Arg(A.N + I)
    else if K = 'path' then
      Path := A.Arg(A.N + I)
    else if K = 'name_from' then
      NameFrom := A.Arg(A.N + I)
    else
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
        'for ImportError()');
  end;
  E.Extra[1] := Name;
  E.Extra[2] := Path;
  E.Extra[3] := NameFrom;
  if A.N = 1 then
    E.Extra[0] := A.Arg(0)
  else
    E.Extra[0] := nil;
end;

function ImpStr(S: TVmObj): TRef;
var
  M: TRef;
begin
  M := TVmExc(S).Extra[0];
  if (M <> nil) and (VmCore.Ob(M).Typ = tyStr) then
    Result := M
  else
    Result := ExcStr(S);
end;

function ImpGetState(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  D: TVmDict;
  R: TRef;
begin
  E := TVmExc(S);
  if (E.Extra[1] <> nil) or (E.Extra[2] <> nil) or (E.Extra[3] <> nil) then
  begin
    if E.FDict <> nil then
      R := DictOf(E.FDict).CopyDict
    else
      R := VmCore.NewDict;
    D := DictOf(R);
    if E.Extra[1] <> nil then
      D.PutS('name', VmCore.Ob(E.Extra[1]));
    if E.Extra[2] <> nil then
      D.PutS('path', VmCore.Ob(E.Extra[2]));
    if E.Extra[3] <> nil then
      D.PutS('name_from', VmCore.Ob(E.Extra[3]));
    Result := R;
  end
  else if E.FDict <> nil then
    Result := E.FDict
  else
    Result := NoneO;
end;

function ImpReduce(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  State, Args: TRef;
  R: TRefs;
begin
  E := TVmExc(S);
  State := ImpGetState(S, A);
  Args := E.Args;
  if Args = nil then
    Args := EmptyTuple;
  if VmCore.Ob(State) = NoneO then
  begin
    SetLength(R, 2);
    R[0] := S.Typ;
    R[1] := Args;
  end
  else
  begin
    SetLength(R, 3);
    R[0] := S.Typ;
    R[1] := Args;
    R[2] := State;
  end;
  Result := VmCore.NewTuple(R);
end;

{ ---- NameError ---- }

procedure NameInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
  I: Integer;
  K: string;
  Name: TVmObj;
begin
  E := TVmExc(S);
  SetPosArgs(E, A);
  Name := nil;
  for I := 0 to A.NKw - 1 do
  begin
    K := SOf(A.Kw.Item(I));
    if K = 'name' then
      Name := A.Arg(A.N + I)
    else
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
        'for NameError()');
  end;
  E.Extra[0] := Name;
end;

{ ---- AttributeError ---- }

procedure AttrInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
  I: Integer;
  K: string;
  Name, Obj: TVmObj;
begin
  E := TVmExc(S);
  SetPosArgs(E, A);
  Name := nil;
  Obj := nil;
  for I := 0 to A.NKw - 1 do
  begin
    K := SOf(A.Kw.Item(I));
    if K = 'name' then
      Name := A.Arg(A.N + I)
    else if K = 'obj' then
      Obj := A.Arg(A.N + I)
    else
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
        'for AttributeError()');
  end;
  E.Extra[0] := Name;
  E.Extra[1] := Obj;
end;

function AttrGetState(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  D: TVmDict;
  R: TRef;
begin
  E := TVmExc(S);
  if (E.Extra[0] <> nil) or (E.Args <> nil) then
  begin
    if E.FDict <> nil then
      R := DictOf(E.FDict).CopyDict
    else
      R := VmCore.NewDict;
    D := DictOf(R);
    if E.Extra[0] <> nil then
      D.PutS('name', VmCore.Ob(E.Extra[0]));
    { obj is not pickled, see GH-103352 }
    if E.Args <> nil then
      D.PutS('args', VmCore.Ob(E.Args));
    Result := R;
  end
  else if E.FDict <> nil then
    Result := E.FDict
  else
    Result := NoneO;
end;

function AttrReduce(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  State, Args: TRef;
  R: TRefs;
begin
  E := TVmExc(S);
  State := AttrGetState(S, A);
  Args := E.Args;
  if Args = nil then
    Args := EmptyTuple;
  SetLength(R, 3);
  R[0] := S.Typ;
  R[1] := Args;
  R[2] := State;
  Result := VmCore.NewTuple(R);
end;

{ ---- SyntaxError ---- }

{$IFDEF WINDOWS}
const
  SEP = '\';
{$ELSE}
const
  SEP = '/';
{$ENDIF}

{ my_basename }
function BaseName(const S: string): string;
var
  P: Integer;
begin
  P := LastDelimiter(SEP, S);
  if P > 0 then
    Result := Copy(S, P + 1, MaxInt)
  else
    Result := S;
end;

procedure SynInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
  Items: TRefs;
begin
  ExcInit(S, A);
  E := TVmExc(S);
  if A.N >= 1 then
    E.Extra[0] := A.Arg(0);
  if A.N = 2 then
  begin
    Items := VmCore.ToRefs(A.Arg(1));
    if (Length(Items) < 4) or (Length(Items) > 6) then
      raise VmCore.TypeErr(CountMsg('', 4, 6, Length(Items)));
    E.Extra[1] := Items[0];
    E.Extra[2] := Items[1];
    E.Extra[3] := Items[2];
    E.Extra[4] := Items[3];
    if Length(Items) >= 5 then
      E.Extra[5] := Items[4]
    else
      E.Extra[5] := nil;
    if Length(Items) >= 6 then
      E.Extra[6] := Items[5]
    else
      E.Extra[6] := nil;
    if (E.Extra[5] <> nil) and (E.Extra[6] = nil) then
      raise VmCore.TypeErr('end_offset must be provided when end_lineno is ' +
        'provided');
  end;
end;

{ the value of an int field of Extra, 0 when unset }
function ExtraInt(E: TVmExc; I: Integer): Int64;
begin
  if (I <= High(E.Extra)) and (E.Extra[I] <> nil) then
    Result := VmCore.IntVal(VmCore.Ob(E.Extra[I]))
  else
    Result := 0;
end;

function SynStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Msg, FName, LNo, M: TVmObj;
  HasFile, HasLine: Boolean;
  Base: string;
  Line: Int64;
begin
  E := TVmExc(S);
  Msg := VmCore.Ob(E.Extra[0]);
  if Msg = nil then
    M := NoneO
  else
    M := Msg;
  FName := VmCore.Ob(E.Extra[1]);
  HasFile := (FName <> nil) and VmCore.IsStr(FName);
  if HasFile then
    Base := BaseName(SOf(FName))
  else
    Base := '';
  LNo := VmCore.Ob(E.Extra[2]);
  HasLine := (LNo <> nil) and (LNo.Typ = tyInt);
  Line := 0;
  if HasLine then
    with TVmInt(LNo) do
      if IsBig then
        Line := -1
      else
        Line := V;
  if not HasFile and not HasLine then
    Exit(VmCore.Str(M));
  if HasFile and HasLine then
    Result := VmCore.NewStr(VmCore.StrS(M) + ' (' + Base + ', line ' +
      IntToStr(Line) + ')')
  else if HasFile then
    Result := VmCore.NewStr(VmCore.StrS(M) + ' (' + Base + ')')
  else
    Result := VmCore.NewStr(VmCore.StrS(M) + ' (line ' + IntToStr(Line) +
      ')');
end;

{ ---- the UnicodeError classes ---- }

{ the str of a field that may be unset, as %U prints it }
function FieldStr(E: TVmExc; I: Integer): string;
var
  O: TVmObj;
begin
  O := VmCore.Ob(E.Extra[I]);
  if O = nil then
    O := NoneO;
  Result := VmCore.StrS(O);
end;

procedure UEncodeInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
begin
  ExcInit(S, A);
  E := TVmExc(S);
  E.Extra[0] := nil;
  E.Extra[1] := nil;
  E.Extra[4] := nil;
  if A.N <> 5 then
    raise VmCore.TypeErr(CountMsg('', 5, 5, A.N));
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('argument 1 must be str, not ' +
      TypeNameOf(A.Arg(0)));
  if not VmCore.IsStr(A.Arg(1)) then
    raise VmCore.TypeErr('argument 2 must be str, not ' +
      TypeNameOf(A.Arg(1)));
  E.Extra[0] := A.Arg(0);
  E.Extra[1] := A.Arg(1);
  E.Extra[2] := VmCore.NewInt(ArgSsizeT(A.Arg(2)));
  E.Extra[3] := VmCore.NewInt(ArgSsizeT(A.Arg(3)));
  if not VmCore.IsStr(A.Arg(4)) then
    raise VmCore.TypeErr('argument 5 must be str, not ' +
      TypeNameOf(A.Arg(4)));
  E.Extra[4] := A.Arg(4);
end;

{ the code point at the character index I }
function CpAt(O: TVmObj; I: Int64): LongWord;
begin
  Result := LongWord(TVmStr(O).Cps[I]);
end;

{ the '\x..' text of a bad character }
function BadCharHex(Bad: LongWord): string;
begin
  if Bad <= $FF then
    Result := '\x' + LowerCase(IntToHex(Bad, 2))
  else if Bad <= $FFFF then
    Result := '\u' + LowerCase(IntToHex(Bad, 4))
  else
    Result := '\U' + LowerCase(IntToHex(Bad, 8));
end;

{ CPython reads the length of a object that is not a str here; it fails
  with a SystemError. The same stands for bytes. }
procedure BadObjectError;
begin
  raise VmCore.SystemErr('<class ''str''> returned a result with an ' +
    'exception set');
end;

function UEncodeStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Obj: TVmObj;
  Len, Start, Finish: Int64;
begin
  E := TVmExc(S);
  Obj := VmCore.Ob(E.Extra[1]);
  if Obj = nil then
    Exit(VmCore.NewStr(''));
  if not VmCore.IsStr(Obj) then
    BadObjectError;
  Len := TVmStr(Obj).Len;
  Start := ExtraInt(E, 2);
  Finish := ExtraInt(E, 3);
  if (Start >= 0) and (Start < Len) and (Finish >= 0) and (Finish <= Len) and
    (Finish = Start + 1) then
    Result := VmCore.NewStr('''' + FieldStr(E, 0) +
      ''' codec can''t encode character ''' + BadCharHex(CpAt(Obj, Start)) +
      ''' in position ' + IntToStr(Start) + ': ' + FieldStr(E, 4))
  else
    Result := VmCore.NewStr('''' + FieldStr(E, 0) +
      ''' codec can''t encode characters in position ' + IntToStr(Start) +
      '-' + IntToStr(Finish - 1) + ': ' + FieldStr(E, 4));
end;

procedure UDecodeInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
  Obj: TVmObj;
  Buf: TBufInfo;
  B: RawByteString;
  R: TRef;
begin
  ExcInit(S, A);
  E := TVmExc(S);
  E.Extra[0] := nil;
  E.Extra[1] := nil;
  E.Extra[4] := nil;
  if A.N <> 5 then
    raise VmCore.TypeErr(CountMsg('', 5, 5, A.N));
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('argument 1 must be str, not ' +
      TypeNameOf(A.Arg(0)));
  Obj := A.Arg(1);
  E.Extra[0] := A.Arg(0);
  E.Extra[2] := VmCore.NewInt(ArgSsizeT(A.Arg(2)));
  E.Extra[3] := VmCore.NewInt(ArgSsizeT(A.Arg(3)));
  if not VmCore.IsStr(A.Arg(4)) then
    raise VmCore.TypeErr('argument 5 must be str, not ' +
      TypeNameOf(A.Arg(4)));
  E.Extra[4] := A.Arg(4);
  if VmCore.IsBytes(Obj) then
    E.Extra[1] := Obj
  else
  begin
    if not VmCore.GetBuffer(Obj, Buf) then
      raise VmCore.TypeErr('a bytes-like object is required, not ''' +
        Obj.Typ.Name + '''');
    SetLength(B, Buf.Len);
    if Buf.Len > 0 then
      Move(Buf.P^, B[1], Buf.Len);
    R := VmCore.NewBytes(B);
    E.Extra[1] := R;
  end;
end;

function UDecodeStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Obj: TVmObj;
  Len, Start, Finish: Int64;
  Bad: Byte;
begin
  E := TVmExc(S);
  Obj := VmCore.Ob(E.Extra[1]);
  if Obj = nil then
    Exit(VmCore.NewStr(''));
  if not VmCore.IsBytes(Obj) then
    BadObjectError;
  Len := Length(TVmBytes(Obj).S);
  Start := ExtraInt(E, 2);
  Finish := ExtraInt(E, 3);
  if (Start >= 0) and (Start < Len) and (Finish >= 0) and (Finish <= Len) and
    (Finish = Start + 1) then
  begin
    Bad := Byte(TVmBytes(Obj).S[Start + 1]);
    Result := VmCore.NewStr('''' + FieldStr(E, 0) +
      ''' codec can''t decode byte 0x' + LowerCase(IntToHex(Bad, 2)) +
      ' in position ' + IntToStr(Start) + ': ' + FieldStr(E, 4));
  end
  else
    Result := VmCore.NewStr('''' + FieldStr(E, 0) +
      ''' codec can''t decode bytes in position ' + IntToStr(Start) + '-' +
      IntToStr(Finish - 1) + ': ' + FieldStr(E, 4));
end;

procedure UTransInit(S: TVmObj; const A: TArgs);
var
  E: TVmExc;
begin
  ExcInit(S, A);
  E := TVmExc(S);
  E.Extra[1] := nil;
  E.Extra[4] := nil;
  if A.N <> 4 then
    raise VmCore.TypeErr(CountMsg('', 4, 4, A.N));
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('argument 1 must be str, not ' +
      TypeNameOf(A.Arg(0)));
  E.Extra[1] := A.Arg(0);
  E.Extra[2] := VmCore.NewInt(ArgSsizeT(A.Arg(1)));
  E.Extra[3] := VmCore.NewInt(ArgSsizeT(A.Arg(2)));
  if not VmCore.IsStr(A.Arg(3)) then
    raise VmCore.TypeErr('argument 4 must be str, not ' +
      TypeNameOf(A.Arg(3)));
  E.Extra[4] := A.Arg(3);
end;

function UTransStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Obj: TVmObj;
  Len, Start, Finish: Int64;
begin
  E := TVmExc(S);
  Obj := VmCore.Ob(E.Extra[1]);
  if Obj = nil then
    Exit(VmCore.NewStr(''));
  if not VmCore.IsStr(Obj) then
    BadObjectError;
  Len := TVmStr(Obj).Len;
  Start := ExtraInt(E, 2);
  Finish := ExtraInt(E, 3);
  if (Start >= 0) and (Start < Len) and (Finish >= 0) and (Finish <= Len) and
    (Finish = Start + 1) then
    Result := VmCore.NewStr('can''t translate character ''' +
      BadCharHex(CpAt(Obj, Start)) + ''' in position ' + IntToStr(Start) +
      ': ' + FieldStr(E, 4))
  else
    Result := VmCore.NewStr('can''t translate characters in position ' +
      IntToStr(Start) + '-' + IntToStr(Finish - 1) + ': ' + FieldStr(E, 4));
end;

{ ---- OSError ---- }

function OSErrorNew(T: TVmType; const A: TArgs): TRef; forward;
procedure OSErrorInit(S: TVmObj; const A: TArgs); forward;

{ PyNumber_Check }
function IsNumberObj(O: TVmObj): Boolean;
begin
  Result := (O.Typ.S[nbIndex] <> nil) or (O.Typ.S[nbInt] <> nil) or
    (O.Typ.S[nbFloat] <> nil) or
    (Assigned(ComplexCheck) and ComplexCheck(O));
end;

{ oserror_use_init: the subclass has its own __init__ and our __new__ }
function OSErrorUseInit(T: TVmType): Boolean;
begin
  Result := (T.S[sInit] <> nil) and
    (T.S[sInit] <> CodePointer(@OSErrorInit)) and
    (T.S[sNew] = CodePointer(@OSErrorNew));
end;

{ the errnomap: the subclass that OSError(errno, ...) constructs }
function ErrnoClass(Errno: Integer): TVmType;
begin
  if (Errno = PyErrors.PY_EAGAIN) or (Errno = PyErrors.PY_EALREADY) or
    (Errno = PyErrors.PY_EINPROGRESS) or (Errno = PyErrors.PY_EWOULDBLOCK) then
    Result := exBlockingIOError
  else if (Errno = PyErrors.PY_EPIPE) or (Errno = PyErrors.PY_ESHUTDOWN) then
    Result := exBrokenPipeError
  else if Errno = PyErrors.PY_ECHILD then
    Result := exChildProcessError
  else if Errno = PyErrors.PY_ECONNABORTED then
    Result := exConnectionAbortedError
  else if Errno = PyErrors.PY_ECONNREFUSED then
    Result := exConnectionRefusedError
  else if Errno = PyErrors.PY_ECONNRESET then
    Result := exConnectionResetError
  else if Errno = PyErrors.PY_EEXIST then
    Result := exFileExistsError
  else if Errno = PyErrors.PY_ENOENT then
    Result := exFileNotFoundError
  else if Errno = PyErrors.PY_EISDIR then
    Result := exIsADirectoryError
  else if Errno = PyErrors.PY_ENOTDIR then
    Result := exNotADirectoryError
  else if Errno = PyErrors.PY_EINTR then
    Result := exInterruptedError
  else if (Errno = PyErrors.PY_EACCES) or (Errno = PyErrors.PY_EPERM) then
    Result := exPermissionError
  else if Errno = PyErrors.PY_ESRCH then
    Result := exProcessLookupError
  else if Errno = PyErrors.PY_ETIMEDOUT then
    Result := exTimeoutError
  else
    Result := exOSError;
end;

{ oserror_init: the fields, and args without the filenames }
procedure OSErrorInitFields(E: TVmExc; const A: TArgs; Errno, StrErr,
  FName, FName2: TVmObj);
var
  N: Integer;
  Args: TRefs;
  Written: Int64;
  R: TRef;
begin
  N := A.N;
  SetPosArgs(E, A);
  if (FName <> nil) and (FName <> NoneO) then
  begin
    if (E.Typ = exBlockingIOError) and IsNumberObj(FName) then
    begin
      { the third argument is the number of characters written }
      Written := AsSsizeTV(FName);
      if Written = -1 then
        E.Extra[4] := nil
      else
      begin
        R := VmCore.NewInt(Written);
        E.Extra[4] := R;
      end;
    end
    else
    begin
      E.Extra[2] := FName;
      if (FName2 <> nil) and (FName2 <> NoneO) then
        E.Extra[3] := FName2;
      if (N >= 2) and (N <= 5) then
      begin
        { filename, filename2 and winerror leave args }
        SetLength(Args, 2);
        Args[0] := A.Arg(0);
        Args[1] := A.Arg(1);
        E.Args := VmCore.NewTuple(Args);
      end;
    end;
  end;
  E.Extra[0] := Errno;
  E.Extra[1] := StrErr;
end;

{ OSError_new }
function OSErrorNew(T: TVmType; const A: TArgs): TRef;
var
  E: TVmExc;
  Errno, StrErr, FName, FName2: TVmObj;
  N: Integer;
  UseInit: Boolean;
begin
  UseInit := OSErrorUseInit(T);
  Errno := nil;
  StrErr := nil;
  FName := nil;
  FName2 := nil;
  N := A.N;
  if not UseInit then
  begin
    if A.NKw > 0 then
      raise VmCore.TypeErr(T.Name + '() takes no keyword arguments');
    if (N >= 2) and (N <= 5) then
    begin
      Errno := A.Arg(0);
      StrErr := A.Arg(1);
      if N >= 3 then
        FName := A.Arg(2);
      if N >= 5 then
        FName2 := A.Arg(4);
    end;
    { the errnomap switches the class, only for OSError itself }
    if (T = exOSError) and (Errno <> nil) and (Errno is TVmInt) and
      not TVmInt(Errno).IsBig then
      T := ErrnoClass(TVmInt(Errno).V);
  end;
  Result := VmCore.Alloc(T);
  E := TVmExc(VmCore.Ob(Result));
  SetLength(E.Extra, 6);
  if UseInit then
    E.Args := EmptyTuple
  else
    OSErrorInitFields(E, A, Errno, StrErr, FName, FName2);
end;

{ OSError_init }
procedure OSErrorInit(S: TVmObj; const A: TArgs);
var
  Errno, StrErr, FName, FName2: TVmObj;
  N: Integer;
begin
  if not OSErrorUseInit(S.Typ) then
    Exit;
  if A.NKw > 0 then
    raise VmCore.TypeErr(S.Typ.Name + '() takes no keyword arguments');
  Errno := nil;
  StrErr := nil;
  FName := nil;
  FName2 := nil;
  N := A.N;
  if (N >= 2) and (N <= 5) then
  begin
    Errno := A.Arg(0);
    StrErr := A.Arg(1);
    if N >= 3 then
      FName := A.Arg(2);
    if N >= 5 then
      FName2 := A.Arg(4);
  end;
  OSErrorInitFields(TVmExc(S), A, Errno, StrErr, FName, FName2);
end;

{ OSError_str, without the Windows branch }
function OSErrorStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Errno, StrErr, FName, FName2: TVmObj;
begin
  E := TVmExc(S);
  Errno := VmCore.Ob(E.Extra[0]);
  StrErr := VmCore.Ob(E.Extra[1]);
  FName := VmCore.Ob(E.Extra[2]);
  FName2 := VmCore.Ob(E.Extra[3]);
  if FName <> nil then
  begin
    if Errno = nil then
      Errno := NoneO;
    if StrErr = nil then
      StrErr := NoneO;
    if FName2 <> nil then
      Result := VmCore.NewStr('[Errno ' + VmCore.StrS(Errno) + '] ' +
        VmCore.StrS(StrErr) + ': ' + VmCore.ReprS(FName) + ' -> ' +
        VmCore.ReprS(FName2))
    else
      Result := VmCore.NewStr('[Errno ' + VmCore.StrS(Errno) + '] ' +
        VmCore.StrS(StrErr) + ': ' + VmCore.ReprS(FName));
    Exit;
  end;
  if (Errno <> nil) and (StrErr <> nil) then
    Exit(VmCore.NewStr('[Errno ' + VmCore.StrS(Errno) + '] ' +
      VmCore.StrS(StrErr)));
  Result := ExcStr(S);
end;

{ OSError_reduce }
function OSErrorReduce(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  Args, Tuple: TRef;
  R: TRefs;
  N: Integer;
begin
  E := TVmExc(S);
  Args := E.Args;
  if Args = nil then
    Args := EmptyTuple;
  if (TupleOf(Args).Count = 2) and (E.Extra[2] <> nil) then
  begin
    if E.Extra[3] <> nil then
      N := 5
    else
      N := 3;
    SetLength(R, N);
    R[0] := TupleOf(Args).Item(0);
    R[1] := TupleOf(Args).Item(1);
    R[2] := E.Extra[2];
    if N = 5 then
    begin
      { winerror takes the place of the fourth item }
      R[3] := NoneO;
      R[4] := E.Extra[3];
    end;
    Tuple := VmCore.NewTuple(R);
  end
  else
    Tuple := Args;
  if E.FDict <> nil then
  begin
    SetLength(R, 3);
    R[0] := S.Typ;
    R[1] := Tuple;
    R[2] := E.FDict;
  end
  else
  begin
    SetLength(R, 2);
    R[0] := S.Typ;
    R[1] := Tuple;
  end;
  Result := VmCore.NewTuple(R);
end;

{ the getset characters_written }
function WrittenGet(S: TVmObj): TRef;
begin
  with TVmExc(S) do
    if Extra[4] = nil then
      raise VmCore.ErrOf(exAttributeError, 'characters_written')
    else
      Result := Extra[4];
end;

procedure WrittenSet(S, V: TVmObj);
var
  E: TVmExc;
  N: Int64;
  R: TRef;
begin
  E := TVmExc(S);
  if V = nil then
  begin
    if E.Extra[4] = nil then
      raise VmCore.ErrOf(exAttributeError, 'characters_written');
    E.Extra[4] := nil;
    Exit;
  end;
  N := AsSsizeTV(V);
  if N = -1 then
    E.Extra[4] := nil
  else
  begin
    R := VmCore.NewInt(N);
    E.Extra[4] := R;
  end;
end;

{ ---- BaseExceptionGroup ---- }

{ BaseExceptionGroup_new }
function BEGNew(T: TVmType; const A: TArgs): TRef;
var
  Cls: TVmType;
  Excs, Tuple: TRef;
  Items: TRefs;
  I, Num: Integer;
  Nested: Boolean;
  E: TVmExc;
begin
  if A.N <> 2 then
    raise VmCore.TypeErr(CountMsg('BaseExceptionGroup.__new__', 2, 2, A.N));
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('BaseExceptionGroup.__new__() argument 1 must be ' +
      'str, not ' + TypeNameOf(A.Arg(0)));
  Excs := A.Arg(1);
  if not IsSequence(VmCore.Ob(Excs)) then
    raise VmCore.TypeErr('second argument (exceptions) must be a sequence');
  Tuple := VmCore.ToTuple(VmCore.Ob(Excs));
  Items := VmCore.ToRefs(VmCore.Ob(Tuple));
  Num := Length(Items);
  if Num = 0 then
    raise VmCore.ErrOf(exValueError, 'second argument (exceptions) must be ' +
      'a non-empty sequence');
  Nested := False;
  for I := 0 to Num - 1 do
  begin
    if not IsExcInst(VmCore.Ob(Items[I])) then
      raise VmCore.ErrOf(exValueError, 'Item ' + IntToStr(I) +
        ' of second argument (exceptions) is not an exception');
    if not VmCore.IsInstance(VmCore.Ob(Items[I]), exException) then
      Nested := True;
  end;
  Cls := T;
  if T = exExceptionGroup then
  begin
    if Nested then
      raise VmCore.TypeErr('Cannot nest BaseExceptions in an ' +
        'ExceptionGroup');
  end
  else if T = exBaseExceptionGroup then
  begin
    if not Nested then
      { all nested exceptions are Exception subclasses: wrap them }
      Cls := exExceptionGroup;
  end
  else if Nested and VmCore.IsSubclass(Cls, exException) then
    raise VmCore.TypeErr('Cannot nest BaseExceptions in ''' + Cls.Name +
      '''');
  Result := ExcNew(Cls, A);
  E := TVmExc(VmCore.Ob(Result));
  E.Extra[0] := A.Arg(0);
  E.Extra[1] := Tuple;
end;

{ BaseExceptionGroup_init }
procedure BEGInit(S: TVmObj; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(S.Typ.Name + '() takes no keyword arguments');
  SetPosArgs(TVmExc(S), A);
end;

{ BaseExceptionGroup_str }
function BEGStr(S: TVmObj): TRef;
var
  E: TVmExc;
  Num: Integer;
  Pl: string;
begin
  E := TVmExc(S);
  if E.Extra[1] = nil then
    Num := 0
  else
    Num := TupleOf(E.Extra[1]).Count;
  if Num > 1 then
    Pl := 's'
  else
    Pl := '';
  Result := VmCore.NewStr(VmCore.StrS(VmCore.Ob(E.Extra[0])) + ' (' +
    IntToStr(Num) + ' sub-exception' + Pl + ')');
end;

{ BaseExceptionGroup_derive }
function BEGDerive(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmExc;
  R: TRefs;
begin
  VmCore.CheckNoKw('derive', A);
  if A.N <> 1 then
    raise VmCore.TypeErr(CountMsg('', 1, 1, A.N));
  E := TVmExc(S);
  SetLength(R, 2);
  R[0] := E.Extra[0];
  R[1] := A.Arg(0);
  Result := VmCore.CallRefs(exBaseExceptionGroup, R);
end;

{ the matcher of split and subgroup }
type
  { the ids of leaf exceptions, as pointers }
  TIdArray = array of Pointer;

  TMatchKind = (mkType, mkPredicate, mkIds);

  TMatcher = record
    Kind: TMatchKind;
    { for mkType and mkPredicate }
    Value: TVmObj;
    { for mkIds: the ids of the leaves to match }
    Ids: TIdArray;
  end;

function IsFunctionObj(O: TVmObj): Boolean;
begin
  { PyFunction_Check }
  Result := (VmCore.FunctionType <> nil) and
    O.Typ.IsSub(VmCore.FunctionType);
end;

{ get_matcher_type }
function MatcherOf(V: TVmObj): TMatcher;
var
  T: TVmTuple;
  I: Integer;
begin
  Result.Value := V;
  Result.Ids := nil;
  if IsFunctionObj(V) then
  begin
    Result.Kind := mkPredicate;
    Exit;
  end;
  if VmCore.IsExcType(V) then
  begin
    Result.Kind := mkType;
    Exit;
  end;
  if V.Typ = tyTuple then
  begin
    T := TVmTuple(V);
    for I := 0 to T.Count - 1 do
      if not VmCore.IsExcType(T.Item(I)) then
        raise VmCore.TypeErr('expected a function, exception type or tuple ' +
          'of exception types');
    Result.Kind := mkType;
    Exit;
  end;
  raise VmCore.TypeErr('expected a function, exception type or tuple of ' +
    'exception types');
end;

{ PyErr_GivenExceptionMatches }
function GivenMatches(Err, Exc: TVmObj): Boolean;
var
  T: TVmTuple;
  I: Integer;
begin
  if Exc.Typ = tyTuple then
  begin
    T := TVmTuple(Exc);
    for I := 0 to T.Count - 1 do
      if GivenMatches(Err, T.Item(I)) then
        Exit(True);
    Exit(False);
  end;
  if IsExcInst(Err) then
    Err := Err.Typ;
  if VmCore.IsExcType(Err) and VmCore.IsExcType(Exc) then
    Exit(VmCore.RecIsSubclass(Err, Exc));
  Result := Err = Exc;
end;

{ an id is in the list }
function IdIn(const Ids: TIdArray; P: Pointer): Boolean;
var
  J: Integer;
begin
  for J := 0 to High(Ids) do
    if Ids[J] = P then
      Exit(True);
  Result := False;
end;

{ exceptiongroup_split_check_match: True, False, or an error raised }
function CheckMatch(Exc: TVmObj; const M: TMatcher): Boolean;
var
  R: TRef;
begin
  case M.Kind of
    mkType:
      Result := GivenMatches(Exc, M.Value);
    mkPredicate:
      begin
        R := VmCore.Call1(M.Value, Exc);
        Result := VmCore.Truth(VmCore.Ob(R));
      end;
  else
    { mkIds: a group never matches, a leaf is in the set }
    Result := not IsGroup(Exc) and IdIn(M.Ids, Pointer(Exc));
  end;
end;

{ exceptiongroup_subset: a group of Excs with the metadata of Orig }
function GroupSubset(Orig: TVmExc; Excs: TVmObj): TRef;
var
  Eg: TRef;
  O: TVmObj;
  Notes: TRef;
  L: TRef;
begin
  Result := nil;
  if VmCore.LenOf(Excs) = 0 then
    Exit;
  Eg := VmCore.CallMethod(Orig, 'derive', [Excs]);
  O := VmCore.Ob(Eg);
  if not IsGroup(O) then
    raise VmCore.TypeErr('derive must return an instance of ' +
      'BaseExceptionGroup');
  with TVmExc(O) do
  begin
    Trace := Orig.Trace;
    Context := Orig.Context;
    Cause := Orig.Cause;
    { PyException_SetCause sets suppress_context }
    SuppressContext := True;
  end;
  Notes := VmCore.TryAttrS(Orig, '__notes__');
  if (Notes <> nil) and IsSequence(VmCore.Ob(Notes)) then
  begin
    { a copy, so that the parts have independent notes lists }
    L := VmCore.ListOf(VmCore.ToRefs(VmCore.Ob(Notes)));
    VmCore.SetAttrS(O, '__notes__', VmCore.Ob(L));
  end;
  Result := Eg;
end;

{ exceptiongroup_split_recursive }
procedure SplitRecursive(Exc: TVmObj; const M: TMatcher;
  ConstructRest: Boolean; out Match, Rest: TRef);
var
  E: TVmExc;
  Excs: TVmTuple;
  I: Integer;
  M1, R1: TRef;
  MatchList, RestList: TRef;
begin
  Match := nil;
  Rest := nil;
  if CheckMatch(Exc, M) then
  begin
    Match := Exc;
    Exit;
  end;
  if not IsGroup(Exc) then
  begin
    if ConstructRest then
      Rest := Exc;
    Exit;
  end;
  E := TVmExc(Exc);
  Excs := TupleOf(E.Extra[1]);
  MatchList := VmCore.NewList;
  RestList := nil;
  if ConstructRest then
    RestList := VmCore.NewList;
  for I := 0 to Excs.Count - 1 do
  begin
    VmCore.EnterCall(' in exceptiongroup_split_recursive');
    try
      SplitRecursive(Excs.Item(I), M, ConstructRest, M1, R1);
    finally
      VmCore.LeaveCall;
    end;
    if M1 <> nil then
      TVmList(VmCore.Ob(MatchList)).Append(VmCore.Ob(M1));
    if R1 <> nil then
      TVmList(VmCore.Ob(RestList)).Append(VmCore.Ob(R1));
  end;
  Match := GroupSubset(E, VmCore.Ob(MatchList));
  if ConstructRest then
    Rest := GroupSubset(E, VmCore.Ob(RestList));
end;

{ the unpacking of the one argument of split and subgroup }
function MatcherArg(const Name: string; const A: TArgs): TVmObj;
begin
  VmCore.CheckNoKw(Name, A);
  if A.N <> 1 then
    raise VmCore.TypeErr(Name + ' expected 1 argument, got ' +
      IntToStr(A.N));
  Result := A.Arg(0);
end;

{ BaseExceptionGroup_split }
function BEGSplit(S: TVmObj; const A: TArgs): TRef;
var
  M: TMatcher;
  Match, Rest: TRef;
  R: TRefs;
begin
  M := MatcherOf(MatcherArg('split', A));
  SplitRecursive(S, M, True, Match, Rest);
  SetLength(R, 2);
  if Match <> nil then
    R[0] := Match
  else
    R[0] := NoneO;
  if Rest <> nil then
    R[1] := Rest
  else
    R[1] := NoneO;
  Result := VmCore.NewTuple(R);
end;

{ BaseExceptionGroup_subgroup }
function BEGSubgroup(S: TVmObj; const A: TArgs): TRef;
var
  M: TMatcher;
  Match, Rest: TRef;
begin
  M := MatcherOf(MatcherArg('subgroup', A));
  SplitRecursive(S, M, False, Match, Rest);
  if Match <> nil then
    Result := Match
  else
    Result := NoneO;
end;

{ __class_getitem__: Py_GenericAlias }
function BEGClassGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.GenericAliasNew(S, A.Arg(0));
end;

{ collect_exception_group_leaf_ids: the ids of the leaves in a TRefs }
procedure CollectLeafIds(Exc: TVmObj; var Ids: TIdArray);
var
  E: TVmExc;
  Excs: TVmTuple;
  I: Integer;
begin
  if Exc = NoneO then
    Exit;
  if not IsGroup(Exc) then
  begin
    if not IdIn(Ids, Pointer(Exc)) then
    begin
      SetLength(Ids, Length(Ids) + 1);
      Ids[High(Ids)] := Pointer(Exc);
    end;
    Exit;
  end;
  E := TVmExc(Exc);
  Excs := TupleOf(E.Extra[1]);
  for I := 0 to Excs.Count - 1 do
  begin
    VmCore.EnterCall(' in collect_exception_group_leaf_ids');
    try
      CollectLeafIds(Excs.Item(I), Ids);
    finally
      VmCore.LeaveCall;
    end;
  end;
end;

{ is_same_exception_metadata; CPython compares the notes fields, which
  nothing ever sets, so that part is always true here too }
function SameMetadata(A, B: TVmExc): Boolean;
begin
  Result := (A.Notes = B.Notes) and (A.Trace = B.Trace) and
    (A.Cause = B.Cause) and (A.Context = B.Context);
end;

{ exception_group_projection: the leaves of Eg that are in Keep }
function GroupProjection(Eg: TVmObj; Keep: TVmList): TRef;
var
  Ids: TIdArray;
  I: Integer;
  M: TMatcher;
  Match, Rest: TRef;
begin
  Ids := nil;
  for I := 0 to Keep.Count - 1 do
    CollectLeafIds(Keep.Item(I), Ids);
  M.Kind := mkIds;
  M.Value := nil;
  M.Ids := Ids;
  SplitRecursive(Eg, M, False, Match, Rest);
  if Match <> nil then
    Result := Match
  else
    Result := NoneO;
end;

{ _PyExc_PrepReraiseStar }
function PrepReraiseStar(Orig, Excs: TVmObj): TRef;
var
  O: TVmExc;
  L: TVmList;
  I, Num: Integer;
  E: TVmObj;
  Raised, Reraised: TRef;
  ReEg: TRef;
  R: TRefs;
begin
  O := TVmExc(Orig);
  L := TVmList(Excs);
  Num := L.Count;
  if Num = 0 then
    Exit(NoneO);
  if not IsGroup(Orig) then
  begin
    { a naked exception was caught and wrapped }
    Exit(L.Item(0));
  end;
  Raised := VmCore.NewList;
  Reraised := VmCore.NewList;
  for I := 0 to Num - 1 do
  begin
    E := L.Item(I);
    if E = NoneO then
      Continue;
    if SameMetadata(TVmExc(E), O) then
      TVmList(VmCore.Ob(Reraised)).Append(E)
    else
      TVmList(VmCore.Ob(Raised)).Append(E);
  end;
  ReEg := GroupProjection(Orig, TVmList(VmCore.Ob(Reraised)));
  if TVmList(VmCore.Ob(Raised)).Count = 0 then
    Exit(ReEg);
  if VmCore.Ob(ReEg) <> NoneO then
    TVmList(VmCore.Ob(Raised)).Append(VmCore.Ob(ReEg));
  if TVmList(VmCore.Ob(Raised)).Count > 1 then
  begin
    SetLength(R, 2);
    R[0] := VmCore.NewStr('');
    R[1] := Raised;
    Result := VmCore.CallRefs(exBaseExceptionGroup, R);
  end
  else
    Result := TVmList(VmCore.Ob(Raised)).Item(0);
end;

{ ---- the traceback type ---- }

{ tb_create_raw }
function NewTb(Next: TRef; Frame: TVmObj; LastI, Line: Integer): TRef;
var
  T: TVmTraceback;
begin
  Result := TVmTraceback.Create(tyTraceback);
  T := TVmTraceback(VmCore.Ob(Result));
  T.NextTb := Next;
  T.Frame := Frame;
  T.LastI := LastI;
  T.Line := Line;
  VmCore.Ob(Result).Track;
end;

{ the int of the clinic, _PyLong_AsInt }
function TbInt(O: TVmObj): Integer;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(VmCore.Ob(R)) do
  begin
    if not IsBig then
      if (V >= Low(Integer)) and (V <= High(Integer)) then
        Exit(V);
  end;
  raise VmCore.OverflowErr('Python int too large to convert to C int');
end;

{ TracebackType.__new__ }
function TbNew(T: TVmType; const A: TArgs): TRef;
var
  V: TObjs;
  Next, Frame: TVmObj;
  LastI, Line: Integer;
  I, J: Integer;
  K: string;
  Found: Boolean;
  Names: array[0..3] of string;
  Used: array[0..3] of Boolean;
begin
  Names[0] := 'tb_next';
  Names[1] := 'tb_frame';
  Names[2] := 'tb_lasti';
  Names[3] := 'tb_lineno';
  if A.Total > 4 then
  begin
    if A.N = 0 then
      raise VmCore.TypeErr('TracebackType() takes at most 4 keyword ' +
        'arguments (' + IntToStr(A.Total) + ' given)')
    else
      raise VmCore.TypeErr('TracebackType() takes at most 4 arguments (' +
        IntToStr(A.Total) + ' given)');
  end;
  SetLength(V, 4);
  for I := 0 to 3 do
  begin
    V[I] := nil;
    Used[I] := False;
  end;
  { the slots in order: positional, then the keyword of the same name }
  for I := 0 to 3 do
  begin
    if I < A.N then
      V[I] := A.Arg(I)
    else
    begin
      Found := False;
      for J := 0 to A.NKw - 1 do
        if not Used[J] and (SOf(A.Kw.Item(J)) = Names[I]) then
        begin
          V[I] := A.Arg(A.N + J);
          Used[J] := True;
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr('TracebackType() missing required argument ''' +
          Names[I] + ''' (pos ' + IntToStr(I + 1) + ')');
    end;
  end;
  { the keywords that were not consumed }
  for J := 0 to A.NKw - 1 do
    if not Used[J] then
    begin
      K := SOf(A.Kw.Item(J));
      for I := 0 to A.N - 1 do
        if Names[I] = K then
          raise VmCore.TypeErr('argument for TracebackType() given by name ' +
            '(''' + K + ''') and position (' + IntToStr(I + 1) + ')');
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword argument ' +
        'for TracebackType()');
    end;
  Next := V[0];
  if Next = NoneO then
    Next := nil
  else if not VmCore.IsInst(Next, tyTraceback) then
    raise VmCore.TypeErr('expected traceback object or None, got ''' +
      Next.Typ.Name + '''');
  Frame := V[1];
  if Assigned(FrameCheck) and not FrameCheck(Frame) then
    raise VmCore.TypeErr('TracebackType() argument ''tb_frame'' must be ' +
      'frame, not ' + TypeNameOf(Frame));
  LastI := TbInt(V[2]);
  Line := TbInt(V[3]);
  Result := NewTb(Next, Frame, LastI, Line);
end;

{ tb_next }
function TbGetNext(S: TVmObj): TRef;
begin
  with TVmTraceback(S) do
    if NextTb <> nil then
      Result := NextTb
    else
      Result := NoneO;
end;

procedure TbSetNext(S, V: TVmObj);
var
  T, Cursor: TVmTraceback;
begin
  T := TVmTraceback(S);
  if V = nil then
    raise VmCore.TypeErr('can''t delete tb_next attribute');
  if V = NoneO then
  begin
    T.NextTb := nil;
    Exit;
  end;
  if not VmCore.IsInst(V, tyTraceback) then
    raise VmCore.TypeErr('expected traceback object, got ''' + V.Typ.Name +
      '''');
  { check for loops }
  Cursor := TVmTraceback(V);
  while Cursor <> nil do
  begin
    if Cursor = T then
      raise VmCore.ErrOf(exValueError, 'traceback loop detected');
    Cursor := TVmTraceback(VmCore.Ob(Cursor.NextTb));
  end;
  T.NextTb := V;
end;

{ tb_lineno }
function TbGetLine(S: TVmObj): TRef;
var
  T: TVmTraceback;
  FileName, Name: string;
  Line, EndLine, Col, EndCol: Integer;
begin
  T := TVmTraceback(S);
  if T.Line >= 0 then
    Exit(VmCore.NewInt(T.Line));
  if Assigned(FramePlace) and (VmCore.Ob(T.Frame) <> nil) then
  begin
    FramePlace(VmCore.Ob(T.Frame), T.LastI, FileName, Name, Line, EndLine,
      Col, EndCol);
    if Line >= 0 then
      Exit(VmCore.NewInt(Line));
  end;
  Result := NoneO;
end;

{ tb_frame and tb_lasti, read-only members }
function TbGetFrame(S: TVmObj): TRef;
begin
  with TVmTraceback(S) do
    if Frame <> nil then
      Result := Frame
    else
      Result := NoneO;
end;

function TbGetLastI(S: TVmObj): TRef;
begin
  Result := VmCore.NewInt(TVmTraceback(S).LastI);
end;

{ tb_dir }
function TbDir(S: TVmObj; const A: TArgs): TRef;
var
  R: TRefs;
begin
  SetLength(R, 4);
  R[0] := VmCore.NewStr('tb_frame');
  R[1] := VmCore.NewStr('tb_next');
  R[2] := VmCore.NewStr('tb_lasti');
  R[3] := VmCore.NewStr('tb_lineno');
  Result := VmCore.ListOf(R);
end;

{ PyTraceBack_Here }
procedure AddTrace(E: TVmExc; Frame: TVmObj; LastI, Line: Integer);
var
  R: TRef;
begin
  R := NewTb(E.Trace, Frame, LastI, Line);
  E.Trace := R;
end;

{ ---- what Python prints for an exception ---- }

type
  TPrintCtx = record
    Out: string;
    { the objects already printed, as pointers, against cycles }
    Seen: array of Pointer;
    { exception_group_depth }
    Depth: Integer;
    NeedClose: Boolean;
    { PyErr_MAX_GROUP_WIDTH and PyErr_MAX_GROUP_DEPTH }
    MaxWidth: Integer;
    MaxDepth: Integer;
  end;

const
  CauseMessage = 'The above exception was the direct cause of the following ' +
    'exception:'#10;
  ContextMessage = 'During handling of the above exception, another ' +
    'exception occurred:'#10;
  TbHeader = 'Traceback (most recent call last):'#10;
  GroupTbHeader = 'Exception Group Traceback (most recent call last):'#10;
  TB_RECURSIVE_CUTOFF = 3;

procedure Add(var Ctx: TPrintCtx; const S: string);
begin
  Ctx.Out := Ctx.Out + S;
end;

procedure WriteIndent(var Ctx: TPrintCtx; N: Integer);
var
  I: Integer;
begin
  for I := 1 to N do
    Add(Ctx, ' ');
end;

{ EXC_MARGIN }
function MarginOf(const Ctx: TPrintCtx): string;
begin
  if Ctx.Depth > 0 then
    Result := '| '
  else
    Result := '';
end;

{ EXC_INDENT }
function IndentOf(const Ctx: TPrintCtx): Integer;
begin
  Result := 2 * Ctx.Depth;
end;

procedure WriteIndentedMargin(var Ctx: TPrintCtx; Indent: Integer;
  const Margin: string);
begin
  WriteIndent(Ctx, Indent);
  Add(Ctx, Margin);
end;

{ write_indented_margin of pythonrun.c }
procedure WriteCtxMargin(var Ctx: TPrintCtx);
begin
  WriteIndentedMargin(Ctx, IndentOf(Ctx), MarginOf(Ctx));
end;

function SeenHas(const Ctx: TPrintCtx; P: Pointer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Ctx.Seen) do
    if Ctx.Seen[I] = P then
      Exit(True);
  Result := False;
end;

procedure SeenAdd(var Ctx: TPrintCtx; P: Pointer);
begin
  SetLength(Ctx.Seen, Length(Ctx.Seen) + 1);
  Ctx.Seen[High(Ctx.Seen)] := P;
end;

{ ---- UTF-8 helpers ---- }

{ the number of bytes of the code point at byte I }
function CpLen(const S: string; I: Integer): Integer;
begin
  if Ord(S[I]) < $80 then
    Result := 1
  else if (Ord(S[I]) and $E0) = $C0 then
    Result := 2
  else if (Ord(S[I]) and $F0) = $E0 then
    Result := 3
  else if (Ord(S[I]) and $F8) = $F0 then
    Result := 4
  else
    Result := 1;
end;

{ _PyPegen_byte_offset_to_character_offset_raw }
{ the number of code points }
function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function ByteToChar(const S: string; N: Integer): Integer;
var
  I, C: Integer;
begin
  if N < 0 then
    Exit(-1);
  { _PyPegen_byte_offset_to_character_offset_raw clamps to len + 1 and
    decodes that many bytes; the byte past the end is the NUL, which
    decodes as one more character }
  if N > Length(S) + 1 then
    N := Length(S) + 1;
  if N = Length(S) + 1 then
    Exit(CharCount(S) + 1);
  C := 0;
  I := 1;
  while I <= N do
  begin
    Inc(C);
    Inc(I, CpLen(S, I));
  end;
  Result := C;
end;


{ the byte index (1-based) of the character CharIdx, past the end when
  there are not that many }
function CharBytePos(const S: string; CharIdx: Integer): Integer;
var
  I, C: Integer;
begin
  C := 0;
  I := 1;
  while (I <= Length(S)) and (C < CharIdx) do
  begin
    Inc(I, CpLen(S, I));
    Inc(C);
  end;
  Result := I;
end;

{ the characters [Start, Finish) }
function CharCopy(const S: string; Start, Finish: Integer): string;
var
  B, E: Integer;
begin
  if Start < 0 then
    Start := 0;
  B := CharBytePos(S, Start);
  E := CharBytePos(S, Finish);
  if E < B then
    E := B;
  Result := Copy(S, B, E - B);
end;

{ _PyPegen_calculate_display_width }
function DisplayWidth(const S: string; CharOffset: Integer): Integer;
var
  Seg, Cp, EAW: string;
  I, W: Integer;
  Ascii: Boolean;
begin
  if CharOffset < 0 then
    Exit(-1);
  Seg := CharCopy(S, 0, CharOffset);
  Ascii := True;
  for I := 1 to Length(Seg) do
    if Ord(Seg[I]) >= $80 then
    begin
      Ascii := False;
      Break;
    end;
  if Ascii then
    Exit(CharOffset);
  W := 0;
  I := 1;
  while I <= Length(Seg) do
  begin
    Cp := Copy(Seg, I, CpLen(Seg, I));
    try
      EAW := UnicodeDataX.EastAsianWidth(Cp);
    except
      on E: Exception do
        Exit(-1);
    end;
    if (EAW = 'W') or (EAW = 'F') then
      Inc(W, 2)
    else
      Inc(W, 1);
    Inc(I, Length(Cp));
  end;
  Result := W;
end;

{ ---- the source line ---- }

{ the LineNo-th line of the file, without the newline }
function ReadSourceLine(const FileName: string; LineNo: Integer;
  out Line: string): Boolean;
var
  F: TFileStream;
  B: RawByteString;
  I, Start, N: Integer;
begin
  Result := False;
  Line := '';
  try
    F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  except
    on E: Exception do
      Exit;
  end;
  try
    SetLength(B, F.Size);
    if F.Size > 0 then
      F.ReadBuffer(B[1], F.Size);
  except
    on E: Exception do
    begin
      F.Free;
      Exit;
    end;
  end;
  F.Free;
  { universal newlines }
  B := StringReplace(B, #13#10, #10, [rfReplaceAll]);
  B := StringReplace(B, #13, #10, [rfReplaceAll]);
  Start := 1;
  N := 1;
  I := 1;
  while I <= Length(B) do
  begin
    if B[I] = #10 then
    begin
      if N = LineNo then
      begin
        Line := Copy(B, Start, I - Start);
        Result := True;
        Exit;
      end;
      Inc(N);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if (N = LineNo) and (Start <= Length(B)) then
  begin
    Line := Copy(B, Start, MaxInt);
    Result := True;
  end;
end;

{ display_source_line_with_margin: writes the line and gives it back }
procedure DisplaySourceLine(var Ctx: TPrintCtx; const FileName: string;
  LineNo, Indent, MarginIndent: Integer; const Margin: string;
  out Truncation: Integer; out Line: string; out HasLine: Boolean);
var
  I, N: Integer;
  Shown: string;
begin
  HasLine := False;
  Line := '';
  Truncation := Indent;
  if FileName = '' then
    Exit;
  N := Length(FileName);
  if (FileName[1] = '<') and (FileName[N] = '>') then
    Exit;
  if not ReadSourceLine(FileName, LineNo, Line) then
  begin
    Line := '';
    Exit;
  end;
  HasLine := True;
  { remove the indentation of the line for the display only; CPython
    gives the original line back, the offsets of the carets are in it }
  Shown := Line;
  I := 1;
  while (I <= Length(Shown)) and (Shown[I] in [' ', #9, #12]) do
    Inc(I);
  if I > 1 then
    Shown := Copy(Shown, I, MaxInt);
  Truncation := (I - 1) - Indent;
  WriteIndentedMargin(Ctx, MarginIndent, Margin);
  WriteIndent(Ctx, Indent);
  Add(Ctx, Shown);
  Add(Ctx, #10);
end;

{ ---- the anchors of the carets ---- }

const
  Whitespace = [' ', #9, #12];

{ extract_anchors_from_expr on the JSON tree; True: BinOp or Subscript }
function AnchorsFromExpr(const Seg: string; Expr: TJsonValue;
  var Left, Right: Integer; var Primary, Secondary: string): Boolean;
var
  Kind: string;
  L, R, V, Sl: TJsonValue;
  I, LeftEnd, RightCol, StrLen: Integer;
  C: Char;
begin
  Result := False;
  Kind := JsonGet(Expr, '_node').StringValue;
  if Kind = 'BinOp' then
  begin
    L := JsonGet(Expr, 'left');
    R := JsonGet(Expr, 'right');
    LeftEnd := JsonGet(L, '_endcol').IntValue;
    RightCol := JsonGet(R, '_col').IntValue;
    I := LeftEnd;
    while I < RightCol do
    begin
      C := Seg[I + 1];
      if C in Whitespace then
      begin
        Inc(I);
        Continue;
      end;
      Left := I;
      Right := I + 1;
      { a two-character operator }
      if (I + 1 < RightCol) and not (Seg[I + 2] in Whitespace) then
        Inc(Right);
      if (I + 1 < RightCol) and (C = ')') then
      begin
        Inc(I);
        Continue;
      end;
      Primary := '~';
      Secondary := '^';
      Exit(True);
    end;
    { no operator found: the anchors stay as the caller set them }
    Exit(True);
  end;
  if Kind = 'Subscript' then
  begin
    V := JsonGet(Expr, 'value');
    Sl := JsonGet(Expr, 'slice');
    Left := JsonGet(V, '_endcol').IntValue;
    Right := JsonGet(Sl, '_endcol').IntValue + 1;
    StrLen := Length(Seg);
    while (Left < StrLen) and ((Seg[Left + 1] in Whitespace) or
      (Seg[Left + 1] <> '[')) do
      Inc(Left);
    while (Right < StrLen) and ((Seg[Right + 1] in Whitespace) or
      (Seg[Right + 1] <> ']')) do
      Inc(Right);
    if Right < StrLen then
      Inc(Right);
    Primary := '~';
    Secondary := '^';
    Exit(True);
  end;
  Result := False;
end;

{ extract_anchors_from_line: 1 anchors, 0 none, -1 error }
function ExtractAnchors(const FileName, Line: string;
  StartOffset, EndOffset: Integer; var LeftEnd, RightStart: Integer;
  var Primary, Secondary: string): Integer;
var
  Seg: string;
  Tree, Body, Stmt: TJsonValue;
  L, R: Integer;
  P, S: string;
begin
  Seg := CharCopy(Line, StartOffset, EndOffset);
  try
    Tree := Ast.AstParse(Seg, 'exec', 0, FileName);
    Tree := AstOpt.AstOptimize(Tree);
  except
    on E: Exception do
      Exit(-1);
  end;
  Result := 0;
  if JsonGet(Tree, '_node').StringValue <> 'Module' then
    Exit;
  Body := JsonGet(Tree, 'body');
  if (Body.Kind <> jkArray) or (Length(Body.Items) <> 1) then
    Exit;
  Stmt := Body.Items[0];
  if JsonGet(Stmt, '_node').StringValue <> 'Expr' then
    Exit;
  L := LeftEnd;
  R := RightStart;
  P := Primary;
  S := Secondary;
  if AnchorsFromExpr(Seg, JsonGet(Stmt, 'value'), L, R, P, S) then
  begin
    { byte offsets become character offsets, plus the start of the line }
    LeftEnd := ByteToChar(Seg, L) + StartOffset;
    RightStart := ByteToChar(Seg, R) + StartOffset;
    Primary := P;
    Secondary := S;
    Result := 1;
  end;
end;

{ print_error_location_carets }
procedure PrintCarets(var Ctx: TPrintCtx; Offset, StartOffset, EndOffset,
  RightStart, LeftEnd: Integer; const Primary, Secondary: string);
var
  Special: Boolean;
begin
  Special := (LeftEnd <> -1) or (RightStart <> -1);
  while True do
  begin
    Inc(Offset);
    if Offset > EndOffset then
      Break;
    if Offset <= StartOffset then
      Add(Ctx, ' ')
    else if Special and (LeftEnd < Offset) and (Offset <= RightStart) then
      Add(Ctx, Secondary)
    else
      Add(Ctx, Primary);
  end;
  Add(Ctx, #10);
end;

{ tb_displayline }
procedure TbDisplayLine(var Ctx: TPrintCtx; Tb: TVmTraceback;
  const FileName: string; LineNo: Integer; const Name: string;
  Indent: Integer; const Margin: string);
var
  Truncation, StartOffset, EndOffset: Integer;
  LeftEnd, RightStart: Integer;
  Primary, Secondary: string;
  Line, FileName2, Name2: string;
  HasLine: Boolean;
  LineNo2, EndLine, Col, EndCol: Integer;
  StrippedLen: Integer;
  HasSecondary: Boolean;
  DpStart, DpEnd, DpLeft, DpRight: Integer;
  I: Integer;
  Res: Integer;
begin
  WriteIndentedMargin(Ctx, Indent, Margin);
  Add(Ctx, '  File "' + FileName + '", line ' + IntToStr(LineNo) +
    ', in ' + Name + #10);
  DisplaySourceLine(Ctx, FileName, LineNo, 4, Indent, Margin, Truncation,
    Line, HasLine);
  if not HasLine then
    Exit;
  if not Assigned(FramePlace) then
    Exit;
  { PyCode_Addr2Location of the instruction }
  FramePlace(VmCore.Ob(Tb.Frame), Tb.LastI, FileName2, Name2, LineNo2,
    EndLine, Col, EndCol);
  if (LineNo2 < 0) or (EndLine < 0) or (Col < 0) or (EndCol < 0) then
    Exit;
  StartOffset := ByteToChar(Line, Col);
  if StartOffset < 0 then
    Exit;
  EndOffset := ByteToChar(Line, EndCol);
  if EndOffset < 0 then
    Exit;
  LeftEnd := -1;
  RightStart := -1;
  Primary := '^';
  Secondary := '^';
  if LineNo2 = EndLine then
  begin
    Res := ExtractAnchors(FileName, Line, StartOffset, EndOffset, LeftEnd,
      RightStart, Primary, Secondary);
    if Res < 0 then
      Exit;
  end
  else
  begin
    { a multi-line expression: highlight to the last non-whitespace.
      CPython scans BYTES with a CHAR count; kept bug for bug. }
    I := CharCount(Line);
    while I > 0 do
    begin
      if not (Line[I] in Whitespace) then
        Break;
      Dec(I);
    end;
    EndOffset := I;
  end;
  { elide the indicators when the primary spans the whole line }
  StrippedLen := CharCount(Line) - Truncation - 4;
  HasSecondary := (LeftEnd <> -1) or (RightStart <> -1);
  if (EndOffset - StartOffset = StrippedLen) and not HasSecondary then
    Exit;
  WriteIndentedMargin(Ctx, Indent, Margin);
  DpStart := DisplayWidth(Line, StartOffset);
  if DpStart < 0 then
    Exit;
  DpEnd := DisplayWidth(Line, EndOffset);
  if DpEnd < 0 then
    Exit;
  DpLeft := -1;
  DpRight := -1;
  if HasSecondary then
  begin
    DpLeft := DisplayWidth(Line, LeftEnd);
    if DpLeft < 0 then
      Exit;
    DpRight := DisplayWidth(Line, RightStart);
    if DpRight < 0 then
      Exit;
  end;
  PrintCarets(Ctx, Truncation, DpStart, DpEnd, DpRight, DpLeft, Primary,
    Secondary);
end;

{ tb_print_line_repeated }
procedure PrintLineRepeated(var Ctx: TPrintCtx; Cnt: Integer);
begin
  Cnt := Cnt - TB_RECURSIVE_CUTOFF;
  if Cnt > 1 then
    Add(Ctx, '  [Previous line repeated ' + IntToStr(Cnt) +
      ' more times]'#10)
  else
    Add(Ctx, '  [Previous line repeated ' + IntToStr(Cnt) +
      ' more time]'#10);
end;

{ tb_printinternal }
procedure TbPrintInternal(var Ctx: TPrintCtx; Tb: TVmTraceback; Limit,
  Indent: Integer; const Margin: string);
var
  Depth, Cnt, LastLine, LineNo: Integer;
  T, T1: TVmTraceback;
  LastFile, LastName, FileName, Name: string;
  EndLine, Col, EndCol, L: Integer;
  HasLast: Boolean;
begin
  Depth := 0;
  T1 := Tb;
  while T1 <> nil do
  begin
    Inc(Depth);
    T1 := TVmTraceback(VmCore.Ob(T1.NextTb));
  end;
  T := Tb;
  while (T <> nil) and (Depth > Limit) do
  begin
    Dec(Depth);
    T := TVmTraceback(VmCore.Ob(T.NextTb));
  end;
  LastFile := '';
  LastName := '';
  LastLine := -1;
  Cnt := 0;
  HasLast := False;
  while T <> nil do
  begin
    FileName := '';
    Name := '';
    L := -1;
    EndLine := -1;
    Col := -1;
    EndCol := -1;
    if Assigned(FramePlace) and (VmCore.Ob(T.Frame) <> nil) then
      FramePlace(VmCore.Ob(T.Frame), T.LastI, FileName, Name, L, EndLine,
        Col, EndCol);
    LineNo := T.Line;
    if LineNo = -1 then
      LineNo := L;
    if (not HasLast) or (FileName <> LastFile) or (LastLine = -1) or
      (LineNo <> LastLine) or (Name <> LastName) then
    begin
      if Cnt > TB_RECURSIVE_CUTOFF then
        PrintLineRepeated(Ctx, Cnt);
      LastFile := FileName;
      LastLine := LineNo;
      LastName := Name;
      Cnt := 0;
      HasLast := True;
    end;
    Inc(Cnt);
    if Cnt <= TB_RECURSIVE_CUTOFF then
      TbDisplayLine(Ctx, T, FileName, LineNo, Name, Indent, Margin);
    T := TVmTraceback(VmCore.Ob(T.NextTb));
  end;
  if Cnt > TB_RECURSIVE_CUTOFF then
    PrintLineRepeated(Ctx, Cnt);
end;

{ _PyTraceBack_Print_Indented }
procedure TracebackPrintIndented(var Ctx: TPrintCtx; Tb: TVmTraceback;
  Indent: Integer; const Margin, HeaderMargin, Header: string);
var
  Limit: Integer;
  LV: TRef;
  V: TVmInt;
begin
  Limit := 1000;
  { sys.tracebacklimit }
  if Assigned(SysAttr) then
  begin
    LV := SysAttr('tracebacklimit');
    if (LV <> nil) and (VmCore.Ob(LV) is TVmInt) then
    begin
      V := TVmInt(VmCore.Ob(LV));
      if V.IsBig then
      begin
        if V.Big.Negative then
          Exit
        else
          Limit := MaxInt;
      end
      else
      begin
        Limit := V.V;
        if Limit <= 0 then
          Exit;
      end;
    end;
  end;
  WriteIndentedMargin(Ctx, Indent, HeaderMargin);
  Add(Ctx, Header);
  TbPrintInternal(Ctx, Tb, Limit, Indent, Margin);
end;

{ ---- the suggestions of suggestions.c ---- }

const
  MAX_CANDIDATE_ITEMS = 750;
  MAX_STRING_SIZE = 40;
  MOVE_COST = 2;
  CASE_COST = 1;

{ substitution_cost }
function SubstitutionCost(A, B: Char): Integer;
var
  A2, B2: Char;
begin
  if (Ord(A) and 31) <> (Ord(B) and 31) then
    Exit(MOVE_COST);
  if A = B then
    Exit(0);
  A2 := A;
  B2 := B;
  if A2 in ['A'..'Z'] then
    A2 := Chr(Ord(A2) + 32);
  if B2 in ['A'..'Z'] then
    B2 := Chr(Ord(B2) + 32);
  if A2 = B2 then
    Exit(CASE_COST);
  Result := MOVE_COST;
end;

{ levenshtein_distance on the UTF-8 bytes }
function IMin(A, B: Int64): Int64;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

function Levenshtein(const A, B: string; MaxCost: Integer;
  var Buffer: array of Int64): Integer;
var
  SA, SB: string;
  APos, BPos, ASize, BSize: Integer;
  T: string;
  Tmp: Integer;
  I, BIndex, Index: Integer;
  Code: Char;
  Distance, Result0, Minimum, Substitute, InsertDelete: Int64;
begin
  SA := A;
  SB := B;
  APos := 1;
  BPos := 1;
  ASize := Length(SA);
  BSize := Length(SB);
  { trim the common affixes }
  while (ASize > 0) and (BSize > 0) and (SA[APos] = SB[BPos]) do
  begin
    Inc(APos);
    Inc(BPos);
    Dec(ASize);
    Dec(BSize);
  end;
  while (ASize > 0) and (BSize > 0) and
    (SA[APos + ASize - 1] = SB[BPos + BSize - 1]) do
  begin
    Dec(ASize);
    Dec(BSize);
  end;
  if (ASize = 0) or (BSize = 0) then
    Exit((ASize + BSize) * MOVE_COST);
  if (ASize > MAX_STRING_SIZE) or (BSize > MAX_STRING_SIZE) then
    Exit(MaxCost + 1);
  { the shorter string is A }
  if BSize < ASize then
  begin
    T := SA;
    SA := SB;
    SB := T;
    Tmp := APos;
    APos := BPos;
    BPos := Tmp;
    Tmp := ASize;
    ASize := BSize;
    BSize := Tmp;
  end;
  if (BSize - ASize) * MOVE_COST > MaxCost then
    Exit(MaxCost + 1);
  { the first row of the buffer }
  Tmp := MOVE_COST;
  for I := 0 to ASize - 1 do
  begin
    Buffer[I] := Tmp;
    Inc(Tmp, MOVE_COST);
  end;
  Result0 := 0;
  for BIndex := 0 to BSize - 1 do
  begin
    Code := SB[BPos + BIndex];
    Distance := BIndex * MOVE_COST;
    Result0 := Distance;
    Minimum := High(Int64);
    for Index := 0 to ASize - 1 do
    begin
      Substitute := Distance + SubstitutionCost(Code, SA[APos + Index]);
      Distance := Buffer[Index];
      InsertDelete := IMin(Result0, Distance) + MOVE_COST;
      Result0 := IMin(InsertDelete, Substitute);
      Buffer[Index] := Result0;
      if Result0 < Minimum then
        Minimum := Result0;
    end;
    if Minimum > MaxCost then
      Exit(MaxCost + 1);
  end;
  Result := Integer(Result0);
end;

{ calculate_suggestions: the best item of the list Dir for Name, or nil }
function CalculateSuggestions(Dir: TVmList; Name: TVmObj): TRef;
var
  I, NameSize, ItemSize, MaxDistance, CurrentDistance: Integer;
  SuggestionDistance: Integer;
  Suggestion: TRef;
  NameStr, ItemStr: string;
  Item: TVmObj;
  Buffer: array[0..MAX_STRING_SIZE - 1] of Int64;
begin
  Result := nil;
  if Dir.Count >= MAX_CANDIDATE_ITEMS then
    Exit;
  SuggestionDistance := High(Integer);
  Suggestion := nil;
  NameStr := SOf(Name);
  NameSize := Length(NameStr);
  for I := 0 to Dir.Count - 1 do
  begin
    Item := Dir.Item(I);
    if VmCore.EqBool(Name, Item) then
      Continue;
    if not VmCore.IsStr(Item) then
      raise VmCore.SystemErr('bad argument type for built-in operation');
    ItemStr := SOf(Item);
    ItemSize := Length(ItemStr);
    { no more than 1/3 of the characters should need changed }
    MaxDistance := (NameSize + ItemSize + 3) * MOVE_COST div 6;
    { do not take matches already beaten }
    if SuggestionDistance - 1 < MaxDistance then
      MaxDistance := SuggestionDistance - 1;
    CurrentDistance := Levenshtein(NameStr, ItemStr, MaxDistance, Buffer);
    if CurrentDistance > MaxDistance then
      Continue;
    if (Suggestion = nil) or (CurrentDistance < SuggestionDistance) then
    begin
      Suggestion := Item;
      SuggestionDistance := CurrentDistance;
    end;
  end;
  Result := Suggestion;
end;

const
  { the stdlib module names of Python/stdlib_module_names.h }
  StdlibNames: array[0..300] of string = (
    '__future__',
    '_abc',
    '_aix_support',
    '_ast',
    '_asyncio',
    '_bisect',
    '_blake2',
    '_bz2',
    '_codecs',
    '_codecs_cn',
    '_codecs_hk',
    '_codecs_iso2022',
    '_codecs_jp',
    '_codecs_kr',
    '_codecs_tw',
    '_collections',
    '_collections_abc',
    '_compat_pickle',
    '_compression',
    '_contextvars',
    '_crypt',
    '_csv',
    '_ctypes',
    '_curses',
    '_curses_panel',
    '_datetime',
    '_dbm',
    '_decimal',
    '_elementtree',
    '_frozen_importlib',
    '_frozen_importlib_external',
    '_functools',
    '_gdbm',
    '_hashlib',
    '_heapq',
    '_imp',
    '_io',
    '_json',
    '_locale',
    '_lsprof',
    '_lzma',
    '_markupbase',
    '_md5',
    '_msi',
    '_multibytecodec',
    '_multiprocessing',
    '_opcode',
    '_operator',
    '_osx_support',
    '_overlapped',
    '_pickle',
    '_posixshmem',
    '_posixsubprocess',
    '_py_abc',
    '_pydatetime',
    '_pydecimal',
    '_pyio',
    '_pylong',
    '_queue',
    '_random',
    '_scproxy',
    '_sha1',
    '_sha2',
    '_sha3',
    '_signal',
    '_sitebuiltins',
    '_socket',
    '_sqlite3',
    '_sre',
    '_ssl',
    '_stat',
    '_statistics',
    '_string',
    '_strptime',
    '_struct',
    '_symtable',
    '_thread',
    '_threading_local',
    '_tkinter',
    '_tokenize',
    '_tracemalloc',
    '_typing',
    '_uuid',
    '_warnings',
    '_weakref',
    '_weakrefset',
    '_winapi',
    '_wmi',
    '_zoneinfo',
    'abc',
    'aifc',
    'antigravity',
    'argparse',
    'array',
    'ast',
    'asyncio',
    'atexit',
    'audioop',
    'base64',
    'bdb',
    'binascii',
    'bisect',
    'builtins',
    'bz2',
    'cProfile',
    'calendar',
    'cgi',
    'cgitb',
    'chunk',
    'cmath',
    'cmd',
    'code',
    'codecs',
    'codeop',
    'collections',
    'colorsys',
    'compileall',
    'concurrent',
    'configparser',
    'contextlib',
    'contextvars',
    'copy',
    'copyreg',
    'crypt',
    'csv',
    'ctypes',
    'curses',
    'dataclasses',
    'datetime',
    'dbm',
    'decimal',
    'difflib',
    'dis',
    'doctest',
    'email',
    'encodings',
    'ensurepip',
    'enum',
    'errno',
    'faulthandler',
    'fcntl',
    'filecmp',
    'fileinput',
    'fnmatch',
    'fractions',
    'ftplib',
    'functools',
    'gc',
    'genericpath',
    'getopt',
    'getpass',
    'gettext',
    'glob',
    'graphlib',
    'grp',
    'gzip',
    'hashlib',
    'heapq',
    'hmac',
    'html',
    'http',
    'idlelib',
    'imaplib',
    'imghdr',
    'importlib',
    'inspect',
    'io',
    'ipaddress',
    'itertools',
    'json',
    'keyword',
    'lib2to3',
    'linecache',
    'locale',
    'logging',
    'lzma',
    'mailbox',
    'mailcap',
    'marshal',
    'math',
    'mimetypes',
    'mmap',
    'modulefinder',
    'msilib',
    'msvcrt',
    'multiprocessing',
    'netrc',
    'nis',
    'nntplib',
    'nt',
    'ntpath',
    'nturl2path',
    'numbers',
    'opcode',
    'operator',
    'optparse',
    'os',
    'ossaudiodev',
    'pathlib',
    'pdb',
    'pickle',
    'pickletools',
    'pipes',
    'pkgutil',
    'platform',
    'plistlib',
    'poplib',
    'posix',
    'posixpath',
    'pprint',
    'profile',
    'pstats',
    'pty',
    'pwd',
    'py_compile',
    'pyclbr',
    'pydoc',
    'pydoc_data',
    'pyexpat',
    'queue',
    'quopri',
    'random',
    're',
    'readline',
    'reprlib',
    'resource',
    'rlcompleter',
    'runpy',
    'sched',
    'secrets',
    'select',
    'selectors',
    'shelve',
    'shlex',
    'shutil',
    'signal',
    'site',
    'smtplib',
    'sndhdr',
    'socket',
    'socketserver',
    'spwd',
    'sqlite3',
    'sre_compile',
    'sre_constants',
    'sre_parse',
    'ssl',
    'stat',
    'statistics',
    'string',
    'stringprep',
    'struct',
    'subprocess',
    'sunau',
    'symtable',
    'sys',
    'sysconfig',
    'syslog',
    'tabnanny',
    'tarfile',
    'telnetlib',
    'tempfile',
    'termios',
    'textwrap',
    'this',
    'threading',
    'time',
    'timeit',
    'tkinter',
    'token',
    'tokenize',
    'tomllib',
    'trace',
    'traceback',
    'tracemalloc',
    'tty',
    'turtle',
    'turtledemo',
    'types',
    'typing',
    'unicodedata',
    'unittest',
    'urllib',
    'uu',
    'uuid',
    'venv',
    'warnings',
    'wave',
    'weakref',
    'webbrowser',
    'winreg',
    'winsound',
    'wsgiref',
    'xdrlib',
    'xml',
    'xmlrpc',
    'zipapp',
    'zipfile',
    'zipimport',
    'zlib',
    'zoneinfo'
  );

{ is_name_stdlib_module }
function IsStdlibModule(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(StdlibNames) do
    if StdlibNames[I] = Name then
      Exit(True);
  Result := False;
end;

{ offer_suggestions_for_attribute_error }
function SugAttributeError(E: TVmExc): TRef;
var
  Name, Obj: TVmObj;
  Dir, Sugg: TRef;
begin
  Result := nil;
  Name := VmCore.Ob(E.Extra[0]);
  Obj := VmCore.Ob(E.Extra[1]);
  if (Name = nil) or (Obj = nil) or (Name.Typ <> tyStr) then
    Exit;
  Dir := VmTypes.Dir(Obj);
  Sugg := CalculateSuggestions(ListOfRef(Dir), Name);
  if Sugg = nil then
    Exit;
  Result := VmCore.NewStr('. Did you mean: ' + VmCore.ReprS(VmCore.Ob(Sugg)) +
    '?');
end;

{ get_suggestions_for_name_error }
function NameSuggestions(Name: TVmObj; Frame: TVmObj): TRef;
var
  D: TNameSugData;
  Dir, Sugg: TRef;
  L: TVmList;
  I: Integer;
  SelfObj, Value: TVmObj;
  Keys: TRefs;
  P: Integer;
  K, V: TVmObj;
begin
  Result := nil;
  if not Assigned(FrameSugData) then
    Exit;
  if not FrameSugData(Frame, D) then
    Exit;
  Dir := VmCore.ListOf(D.Varnames);
  L := ListOfRef(Dir);
  { is there a self with an attribute of this name? }
  for I := 0 to L.Count - 1 do
    if VmCore.IsStr(L.Item(I)) and (SOf(L.Item(I)) = 'self') then
    begin
      if D.Locals = nil then
        Exit;
      SelfObj := nil;
      if VmCore.IsDict(D.Locals) then
        SelfObj := TVmDict(D.Locals).GetS('self');
      if SelfObj = nil then
        Exit;
      Value := VmCore.Ob(VmCore.TryAttr(SelfObj, VmCore.InternObj(
        TVmStr(Name))));
      if Value <> nil then
        Exit(VmCore.NewStr('self.' + SOf(Name)));
      Break;
    end;
  Sugg := CalculateSuggestions(L, Name);
  if Sugg <> nil then
    Exit(Sugg);
  { the globals }
  if VmCore.IsDict(D.Globals) then
  begin
    SetLength(Keys, 0);
    P := 0;
    while TVmDict(D.Globals).Next(P, K, V) do
    begin
      SetLength(Keys, Length(Keys) + 1);
      Keys[High(Keys)] := K;
    end;
    Sugg := CalculateSuggestions(ListOfRef(VmCore.ListOf(Keys)), Name);
    if Sugg <> nil then
      Exit(Sugg);
  end;
  { the builtins }
  if VmCore.IsDict(D.Builtins) then
  begin
    SetLength(Keys, 0);
    P := 0;
    while TVmDict(D.Builtins).Next(P, K, V) do
    begin
      SetLength(Keys, Length(Keys) + 1);
      Keys[High(Keys)] := K;
    end;
    Sugg := CalculateSuggestions(ListOfRef(VmCore.ListOf(Keys)), Name);
    if Sugg <> nil then
      Exit(Sugg);
  end;
  Result := nil;
end;

{ offer_suggestions_for_name_error }
function SugNameError(E: TVmExc): TRef;
var
  Name, Tb: TVmObj;
  T: TVmTraceback;
  Frame: TVmObj;
  Sugg: TRef;
begin
  Result := nil;
  Name := VmCore.Ob(E.Extra[0]);
  Tb := VmCore.Ob(E.Trace);
  if (Name = nil) or (Name.Typ <> tyStr) or (Tb = nil) or
    (Tb.Typ <> tyTraceback) then
    Exit;
  { to the last traceback, the innermost frame }
  T := TVmTraceback(Tb);
  while True do
  begin
    if (T.NextTb = nil) or
      (VmCore.Ob(T.NextTb).Typ <> tyTraceback) then
      Break;
    T := TVmTraceback(VmCore.Ob(T.NextTb));
  end;
  Frame := VmCore.Ob(T.Frame);
  Sugg := NameSuggestions(Name, Frame);
  if not IsStdlibModule(SOf(Name)) then
  begin
    if Sugg = nil then
      Exit;
    Result := VmCore.NewStr('. Did you mean: ' +
      VmCore.ReprS(VmCore.Ob(Sugg)) + '?');
  end
  else if Sugg = nil then
    Result := VmCore.NewStr('. Did you forget to import ' +
      VmCore.ReprS(Name) + '?')
  else
    Result := VmCore.NewStr('. Did you mean: ' +
      VmCore.ReprS(VmCore.Ob(Sugg)) + '? Or did you forget to import ' +
      VmCore.ReprS(Name) + '?');
end;

{ offer_suggestions_for_import_error }
function SugImportError(E: TVmExc): TRef;
var
  ModName, Name: TVmObj;
  ModObj, Dir, Sugg: TRef;
begin
  Result := nil;
  ModName := VmCore.Ob(E.Extra[1]);
  Name := VmCore.Ob(E.Extra[3]);
  if (Name = nil) or (ModName = nil) or (Name = NoneO) or
    (Name.Typ <> tyStr) or (ModName.Typ <> tyStr) then
    Exit;
  if not Assigned(ModuleLoaded) then
    Exit;
  ModObj := ModuleLoaded(SOf(ModName));
  if ModObj = nil then
    Exit;
  Dir := VmTypes.Dir(VmCore.Ob(ModObj));
  Sugg := CalculateSuggestions(ListOfRef(Dir), Name);
  if Sugg = nil then
    Exit;
  Result := VmCore.NewStr('. Did you mean: ' + VmCore.ReprS(VmCore.Ob(Sugg)) +
    '?');
end;

{ _Py_Offer_Suggestions }
function OfferSuggestions(E: TVmObj): TRef;
begin
  Result := nil;
  if E.Typ = exAttributeError then
    Result := SugAttributeError(TVmExc(E))
  else if E.Typ = exNameError then
    Result := SugNameError(TVmExc(E))
  else if E.Typ = exImportError then
    Result := SugImportError(TVmExc(E));
end;

{ ---- the printing of pythonrun.c ---- }

{ print_exception_invalid_type }
procedure PrintInvalidType(var Ctx: TPrintCtx; Value: TVmObj);
begin
  WriteIndent(Ctx, IndentOf(Ctx));
  Add(Ctx, 'TypeError: print_exception(): Exception expected for value, ' +
    Value.Typ.Name + ' found'#10);
end;

{ print_exception_traceback }
procedure PrintTraceback(var Ctx: TPrintCtx; Value: TVmObj);
var
  Tb: TRef;
  Header, HeaderMargin: string;
begin
  Tb := TVmExc(Value).Trace;
  if (Tb = nil) or (VmCore.Ob(Tb) = NoneO) then
    Exit;
  Header := TbHeader;
  HeaderMargin := MarginOf(Ctx);
  if IsGroup(Value) then
  begin
    Header := GroupTbHeader;
    if Ctx.Depth = 1 then
      HeaderMargin := '+ ';
  end;
  TracebackPrintIndented(Ctx, TVmTraceback(VmCore.Ob(Tb)), IndentOf(Ctx),
    MarginOf(Ctx), HeaderMargin, Header);
end;

{ an attribute of the exception, or False when the lookup fails }
function ExcAttr(E: TVmObj; const Name: string; out R: TRef): Boolean;
begin
  try
    R := VmCore.GetAttrS(E, Name);
    Result := True;
  except
    on E2: EVmError do
      Result := False;
  end;
end;

{ parse_syntax_error }
function ParseSyntaxError(E: TVmObj; out Msg, FName, Text: TRef;
  out LineNo, Offset, EndLine, EndOffset: Int64): Boolean;
var
  V: TRef;
begin
  Result := False;
  Msg := nil;
  FName := nil;
  Text := nil;
  if not ExcAttr(E, 'msg', Msg) then
    Exit;
  if not ExcAttr(E, 'filename', FName) then
    Exit;
  if VmCore.Ob(FName) = NoneO then
    FName := VmCore.NewStr('<string>');
  if not ExcAttr(E, 'lineno', V) then
    Exit;
  try
    LineNo := ArgSsizeT(VmCore.Ob(V));
  except
    on E2: EVmError do
      Exit;
  end;
  if not ExcAttr(E, 'offset', V) then
    Exit;
  if VmCore.Ob(V) = NoneO then
    Offset := -1
  else
    try
      Offset := ArgSsizeT(VmCore.Ob(V));
    except
      on E2: EVmError do
        Exit;
    end;
  if not ExcAttr(E, 'end_lineno', V) then
    EndLine := LineNo
  else if VmCore.Ob(V) = NoneO then
    EndLine := LineNo
  else
    try
      EndLine := ArgSsizeT(VmCore.Ob(V));
    except
      on E2: EVmError do
        Exit;
    end;
  if not ExcAttr(E, 'end_offset', V) then
    EndOffset := -1
  else if VmCore.Ob(V) = NoneO then
    EndOffset := -1
  else
    try
      EndOffset := ArgSsizeT(VmCore.Ob(V));
    except
      on E2: EVmError do
        Exit;
    end;
  if not ExcAttr(E, 'text', V) then
    Exit;
  if VmCore.Ob(V) = NoneO then
    Text := nil
  else
    Text := V;
  Result := True;
end;

{ print_error_text }
procedure PrintErrorText(var Ctx: TPrintCtx; Offset, EndOffset: Int64;
  const Text: string);
var
  CaretRep, Len, I, Inl, P: Int64;
  T: string;
begin
  if (EndOffset > 0) and (EndOffset > Offset) then
    CaretRep := EndOffset - Offset
  else
    CaretRep := 1;
  T := Text;
  { from 1-based to 0-based }
  Dec(Offset);
  { strip the leading whitespace }
  I := 1;
  while (I <= Length(T)) and (T[I] in Whitespace) do
  begin
    Inc(I);
    Dec(Offset);
  end;
  T := Copy(T, I, MaxInt);
  { the length without the trailing newline }
  Len := Length(T);
  if (Len > 0) and (T[Len] = #10) then
    Dec(Len);
  if Offset > Len then
    Offset := Len;
  { skip the newlines before the offset }
  while True do
  begin
    P := Pos(#10, T);
    if P = 0 then
      Break;
    Inl := P - 1;
    if Inl >= Offset then
      Break;
    Inc(Inl);
    T := Copy(T, Inl + 1, MaxInt);
    Dec(Len, Inl);
    Dec(Offset, Inl);
  end;
  Add(Ctx, '    ');
  Add(Ctx, T);
  if (Len + 1 > Length(T)) or (T[Len + 1] <> #10) then
    Add(Ctx, #10);
  { no caret when it points to the left of the text }
  if Offset < 0 then
    Exit;
  Add(Ctx, '    ');
  for I := 1 to Offset do
    Add(Ctx, ' ');
  for I := 1 to CaretRep do
    Add(Ctx, '^');
  Add(Ctx, #10);
end;

{ print_exception_file_and_line; Value may become the message }
procedure PrintFileAndLine(var Ctx: TPrintCtx; var Value: TVmObj);
var
  Attr, Msg, FName, Text: TRef;
  LineNo, Offset, EndLine, EndOffset: Int64;
  LineSize: Int64;
begin
  if not ExcAttr(Value, 'print_file_and_line', Attr) then
    Exit;
  if not ParseSyntaxError(Value, Msg, FName, Text, LineNo, Offset, EndLine,
    EndOffset) then
    Exit;
  Value := VmCore.Ob(Msg);
  WriteCtxMargin(Ctx);
  Add(Ctx, '  File "' + VmCore.StrS(VmCore.Ob(FName)) + '", line ' +
    IntToStr(LineNo) + #10);
  if Text <> nil then
  begin
    if not VmCore.IsStr(VmCore.Ob(Text)) then
      Exit;
    LineSize := Length(SOf(VmCore.Ob(Text)));
    if EndLine > LineNo then
      EndOffset := LineSize;
    if EndOffset > LineSize + 1 then
      EndOffset := LineSize + 1;
    PrintErrorText(Ctx, Offset, EndOffset, SOf(VmCore.Ob(Text)));
  end;
end;

{ print_exception_message }
procedure PrintMessage(var Ctx: TPrintCtx; T: TVmType; Value: TVmObj);
var
  ModName, S: TRef;
  M: string;
begin
  WriteCtxMargin(Ctx);
  ModName := VmCore.TryAttrS(T, '__module__');
  if (ModName = nil) or not VmCore.IsStr(VmCore.Ob(ModName)) then
    Add(Ctx, '<unknown>.')
  else
  begin
    M := SOf(VmCore.Ob(ModName));
    if (M <> 'builtins') and (M <> '__main__') then
      Add(Ctx, M + '.');
  end;
  Add(Ctx, VmCore.TypeQualName(T));
  if Value = NoneO then
    Exit;
  try
    S := VmCore.Str(Value);
  except
    on E: EVmError do
    begin
      Add(Ctx, ': <exception str() failed>');
      Exit;
    end;
  end;
  if Length(SOf(VmCore.Ob(S))) <> 0 then
    Add(Ctx, ': ');
  Add(Ctx, SOf(VmCore.Ob(S)));
end;

{ print_exception_suggestions }
procedure PrintSuggestions(var Ctx: TPrintCtx; Value: TVmObj);
var
  Sugg: TRef;
begin
  try
    Sugg := OfferSuggestions(Value);
  except
    on E: EVmError do
      Exit;
  end;
  if Sugg <> nil then
    Add(Ctx, SOf(VmCore.Ob(Sugg)));
end;

{ print_exception_notes }
procedure PrintNotes(var Ctx: TPrintCtx; Notes: TRef);
var
  N: TVmObj;
  Num, Ni, I: Integer;
  Note, NoteStr: TVmObj;
  Lines: TStringArray;
  S: TRef;
begin
  if Notes = nil then
    Exit;
  N := VmCore.Ob(Notes);
  if not IsSequence(N) or VmCore.IsStr(N) or VmCore.IsBytes(N) then
  begin
    WriteCtxMargin(Ctx);
    try
      Add(Ctx, VmCore.ReprS(N));
    except
      on E: EVmError do
        Add(Ctx, '<__notes__ repr() failed>');
    end;
    Add(Ctx, #10);
    Exit;
  end;
  Num := VmCore.LenOf(N);
  for Ni := 0 to Num - 1 do
  begin
    Note := VmCore.Ob(VmCore.SeqItem(N, Ni));
    try
      S := VmCore.Str(Note);
      NoteStr := VmCore.Ob(S);
    except
      on E: EVmError do
      begin
        Add(Ctx, '<note str() failed>');
        Add(Ctx, #10);
        Continue;
      end;
    end;
    Lines := PyStr.SplitLines(SOf(NoteStr), True);
    for I := 0 to High(Lines) do
    begin
      WriteCtxMargin(Ctx);
      Add(Ctx, Lines[I]);
    end;
    Add(Ctx, #10);
  end;
end;

{ get_exception_notes }
function GetNotes(var Ctx: TPrintCtx; Value: TVmObj): TRef;
var
  R: TRefs;
begin
  try
    { _PyObject_LookupAttr: nil when there are no notes, and no error }
    Result := VmCore.TryAttrS(Value, '__notes__');
  except
    on E: EVmError do
    begin
      SetLength(R, 1);
      R[0] := VmCore.NewStr('Ignored error getting __notes__: ' +
        VmCore.ReprS(VmCore.Ob(E.Val)));
      Result := VmCore.ListOf(R);
    end;
  end;
end;

{ print_exception }
procedure PrintException(var Ctx: TPrintCtx; Value: TVmObj);
var
  T: TVmType;
  Notes: TRef;
begin
  if not IsExcInst(Value) then
  begin
    PrintInvalidType(Ctx, Value);
    Exit;
  end;
  PrintTraceback(Ctx, Value);
  T := Value.Typ;
  Notes := GetNotes(Ctx, Value);
  PrintFileAndLine(Ctx, Value);
  PrintMessage(Ctx, T, Value);
  PrintSuggestions(Ctx, Value);
  Add(Ctx, #10);
  PrintNotes(Ctx, Notes);
end;

{ print_exception_recursive }
procedure PrintRecursive(var Ctx: TPrintCtx; Value: TVmObj); forward;

{ print_chained }
procedure PrintChained(var Ctx: TPrintCtx; Value: TVmObj;
  const Msg: string);
var
  NeedClose: Boolean;
begin
  VmCore.EnterCall(' in print_chained');
  NeedClose := Ctx.NeedClose;
  try
    PrintRecursive(Ctx, Value);
  finally
    Ctx.NeedClose := NeedClose;
    VmCore.LeaveCall;
  end;
  WriteCtxMargin(Ctx);
  Add(Ctx, #10);
  WriteCtxMargin(Ctx);
  Add(Ctx, Msg);
  WriteCtxMargin(Ctx);
  Add(Ctx, #10);
end;

{ print_exception_cause_and_context }
procedure PrintCauseAndContext(var Ctx: TPrintCtx; Value: TVmObj);
var
  E: TVmExc;
  Cause, Context: TVmObj;
begin
  SeenAdd(Ctx, Pointer(Value));
  if not IsExcInst(Value) then
    Exit;
  E := TVmExc(Value);
  Cause := VmCore.Ob(E.Cause);
  if Cause <> nil then
  begin
    if not SeenHas(Ctx, Pointer(Cause)) then
      PrintChained(Ctx, Cause, CauseMessage);
    Exit;
  end;
  if E.SuppressContext then
    Exit;
  Context := VmCore.Ob(E.Context);
  if Context <> nil then
    if not SeenHas(Ctx, Pointer(Context)) then
      PrintChained(Ctx, Context, ContextMessage);
end;

{ print_exception_group }
procedure PrintGroup(var Ctx: TPrintCtx; Value: TVmObj);
var
  E: TVmExc;
  Excs: TVmTuple;
  Num, N, I, Remaining: Integer;
  LastExc, Truncated: Boolean;
  Line: string;
begin
  if Ctx.Depth > Ctx.MaxDepth then
  begin
    WriteCtxMargin(Ctx);
    Add(Ctx, '... (max_group_depth is ' + IntToStr(Ctx.MaxDepth) + ')'#10);
    Exit;
  end;
  if Ctx.Depth = 0 then
    Inc(Ctx.Depth);
  PrintException(Ctx, Value);
  E := TVmExc(Value);
  Excs := TupleOf(E.Extra[1]);
  Num := Excs.Count;
  if Num <= Ctx.MaxWidth then
    N := Num
  else
    N := Ctx.MaxWidth + 1;
  Ctx.NeedClose := False;
  for I := 0 to N - 1 do
  begin
    LastExc := I = N - 1;
    if LastExc then
      Ctx.NeedClose := True;
    WriteIndent(Ctx, IndentOf(Ctx));
    Truncated := I >= Ctx.MaxWidth;
    if not Truncated then
    begin
      if I = 0 then
        Line := '+-'
      else
        Line := '  ';
      Line := Line + '+---------------- ' + IntToStr(I + 1) +
        ' ----------------'#10;
    end
    else
    begin
      if I = 0 then
        Line := '+-'
      else
        Line := '  ';
      Line := Line + '+---------------- ... ----------------'#10;
    end;
    Add(Ctx, Line);
    Inc(Ctx.Depth);
    if not Truncated then
    begin
      VmCore.EnterCall(' in print_exception_group');
      try
        PrintRecursive(Ctx, Excs.Item(I));
      finally
        VmCore.LeaveCall;
      end;
    end
    else
    begin
      Remaining := Num - Ctx.MaxWidth;
      WriteCtxMargin(Ctx);
      if Remaining > 1 then
        Add(Ctx, 'and ' + IntToStr(Remaining) + ' more exceptions'#10)
      else
        Add(Ctx, 'and ' + IntToStr(Remaining) + ' more exception'#10);
    end;
    if LastExc and Ctx.NeedClose then
    begin
      WriteIndent(Ctx, IndentOf(Ctx));
      Add(Ctx, '+------------------------------------'#10);
      Ctx.NeedClose := False;
    end;
    Dec(Ctx.Depth);
  end;
  if Ctx.Depth = 1 then
    Dec(Ctx.Depth);
end;

{ print_exception_recursive }
procedure PrintRecursive(var Ctx: TPrintCtx; Value: TVmObj);
begin
  VmCore.EnterCall(' in print_exception_recursive');
  try
    PrintCauseAndContext(Ctx, Value);
    if not IsGroup(Value) then
      PrintException(Ctx, Value)
    else
      PrintGroup(Ctx, Value);
  finally
    VmCore.LeaveCall;
  end;
end;

{ the text that Python prints for an exception that nobody catches }
function ExceptionText(E: TVmObj): string;
var
  Ctx: TPrintCtx;
begin
  Ctx.Out := '';
  Ctx.Seen := nil;
  Ctx.Depth := 0;
  Ctx.NeedClose := False;
  Ctx.MaxWidth := 15;
  Ctx.MaxDepth := 10;
  PrintRecursive(Ctx, E);
  Result := Ctx.Out;
end;

{ ---- the table of the classes, for builtins ---- }

type
  TExcEntry = record
    Name: string;
    Typ: TVmType;
  end;

var
  Entries: array of TExcEntry;
  Aliases: TExcAliases;

procedure AddEntry(const Name: string; T: TVmType);
begin
  SetLength(Entries, Length(Entries) + 1);
  Entries[High(Entries)].Name := Name;
  Entries[High(Entries)].Typ := T;
end;

{ all the classes, in the order of builtins }
function ExcTypes: TRefs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Entries));
  for I := 0 to High(Entries) do
    Result[I] := Entries[I].Typ;
end;

function ExcAliases: TExcAliases;
begin
  Result := Aliases;
end;

{ the class of a name, or nil }
function TypeByName(const Name: string): TVmType;
var
  I: Integer;
begin
  for I := 0 to High(Entries) do
    if Entries[I].Name = Name then
      Exit(Entries[I].Typ);
  Result := nil;
end;

{ a class without own slots or members }
function SimpleExc(const Name: string; Base: TVmType;
  const Doc: string): TVmType;
begin
  Result := VmCore.NewStatic(Name, Base, TVmExc, [tfBase, tfDict]);
  Result.BasicSize := 72;
  Result.Doc := Doc;
  VmCore.ReadyType(Result);
  AddEntry(Name, Result);
end;

{ the doc of a member or getset }
procedure MemberDoc(T: TVmType; const Name, Doc: string);
var
  D: TVmObj;
begin
  D := T.Dict.GetS(Name);
  if D is TVmGetSet then
    TVmGetSet(D).Doc := Doc;
end;

procedure AddAlias(const Name: string; T: TVmType);
begin
  SetLength(Aliases, Length(Aliases) + 1);
  Aliases[High(Aliases)].Name := Name;
  Aliases[High(Aliases)].Typ := T;
end;

{ OSError(Errno, strerror, Filename) as an error to raise }
function OSErr(Errno: Integer; Filename: TVmObj): EVmError;
var
  A: TRefs;
  R: TRef;
begin
  if Filename = nil then
  begin
    SetLength(A, 2);
    A[0] := VmCore.NewInt(Errno);
    A[1] := VmCore.NewStr(PyErrors.PyStrError(Errno));
  end
  else
  begin
    SetLength(A, 3);
    A[0] := VmCore.NewInt(Errno);
    A[1] := VmCore.NewStr(PyErrors.PyStrError(Errno));
    A[2] := Filename;
  end;
  R := VmCore.CallRefs(exOSError, A);
  Result := VmCore.ErrExc(VmCore.Ob(R));
end;

{ a Pascal exception as a Python one }
function FromPascal(E: Exception): EVmError;
var
  T: TVmType;
  Name: string;
  Args, Kw, R: TRef;
  RA: TRefs;
begin
  if E is EVmError then
    Exit(EVmError(E));
  if E is EPyOSError then
  begin
    with EPyOSError(E) do
      if HasErrno then
      begin
        { as PyEngine does: OSError(errno, strerror); the errnomap in
          OSError_new switches the class. The filename fields hold
          Python reprs, not the name objects, so they are not carried }
        SetLength(RA, 2);
        RA[0] := VmCore.NewInt(Errno);
        RA[1] := VmCore.NewStr(StrError);
        R := VmCore.CallRefs(exOSError, RA);
        Result := VmCore.ErrExc(VmCore.Ob(R));
        if CharactersWritten >= 0 then
          TVmExc(VmCore.Ob(Result.Val)).Extra[4] :=
            VmCore.NewInt(CharactersWritten);
        Exit;
      end;
    Exit(VmCore.ErrOf(exOSError, E.Message));
  end;
  if E is EPyImportError then
  begin
    SetLength(RA, 1);
    RA[0] := VmCore.NewStr(E.Message);
    Args := VmCore.NewTuple(RA);
    Kw := VmCore.NewDict;
    if EPyImportError(E).ImportName <> '' then
      DictOf(Kw).PutS('name', VmCore.Ob(VmCore.NewStr(
        EPyImportError(E).ImportName)));
    if EPyImportError(E).ImportPath <> '' then
      DictOf(Kw).PutS('path', VmCore.Ob(VmCore.NewStr(
        EPyImportError(E).ImportPath)));
    { EPyModuleNotFoundError keeps its own class }
    T := TypeByName(EPyError(E).PyName);
    if T = nil then
      T := exImportError;
    R := VmCore.CallEx(T, VmCore.Ob(Args), VmCore.Ob(Kw));
    Exit(VmCore.ErrExc(VmCore.Ob(R)));
  end;
  if E is EPyError then
  begin
    Name := EPyError(E).PyName;
    T := TypeByName(Name);
    if T <> nil then
      Exit(VmCore.ErrOf(T, E.Message));
    { a class that this machine does not have: along the Pascal class }
    if E is EPyValueError then
      T := exValueError
    else if E is EPyLookupError then
      T := exLookupError
    else if E is EPyArithmeticError then
      T := exArithmeticError
    else
      Exit(VmCore.ErrOf(exRuntimeError, Name + ': ' + E.Message));
    Exit(VmCore.ErrOf(T, E.Message));
  end;
  { the errors of SysUtils, as PyEngine maps them }
  if (E is EDivByZero) or (E is EZeroDivide) then
    T := exZeroDivisionError
  else if (E is EIntOverflow) or (E is EOverflow) or (E is ERangeError) then
    T := exOverflowError
  else if (E is EConvertError) or (E is EInvalidOp) then
    T := exValueError
  else if E is EOutOfMemory then
    T := exMemoryError
  else if E is EOSError then
  begin
    if EOSError(E).ErrorCode <> 0 then
      Exit(OSErr(EOSError(E).ErrorCode, nil));
    T := exOSError;
  end
  else if (E is EInOutError) or (E is EStreamError) then
    T := exOSError
  else if E is EAssertionFailed then
    T := exAssertionError
  else if E is EInvalidCast then
    T := exTypeError
  else if E is EAbstractError then
    T := exNotImplementedError
  else
    Exit(VmCore.ErrOf(exRuntimeError, E.ClassName + ': ' + E.Message));
  Result := VmCore.ErrOf(T, E.Message);
end;

procedure InitExc;
var
  T: TVmType;
  N: TVmNative;
begin
  Entries := nil;
  Aliases := nil;
  VmCore.AddNote := @AddNoteStr;

  { ---- the traceback type ---- }
  tyTraceback := VmCore.NewStatic('traceback', nil, TVmTraceback, []);
  tyTraceback.BasicSize := 40;
  tyTraceback.S[sNew] := @TbNew;
  VmCore.AddMethod(tyTraceback, '__dir__', @TbDir, mkNoArgs);
  VmCore.AddGet(tyTraceback, 'tb_frame', @TbGetFrame, nil, True);
  VmCore.AddGet(tyTraceback, 'tb_lasti', @TbGetLastI, nil, True);
  VmCore.AddGet(tyTraceback, 'tb_next', @TbGetNext, @TbSetNext);
  VmCore.AddGet(tyTraceback, 'tb_lineno', @TbGetLine, nil);
  tyTraceback.Doc := 'TracebackType(tb_next, tb_frame, tb_lasti, ' +
    'tb_lineno)'#10'--'#10#10'Create a new traceback object.';
  VmCore.ReadyType(tyTraceback);

  { ---- BaseException ---- }
  exBaseException := VmCore.NewStatic('BaseException', nil, TVmExc,
    [tfBase, tfDict]);
  exBaseException.BasicSize := 72;
  T := exBaseException;
  T.S[sRepr] := @ExcRepr;
  T.S[sStr] := @ExcStr;
  T.S[sNew] := @ExcNew;
  T.S[sInit] := @ExcInit;
  VmCore.AddMethod(T, '__reduce__', @ExcReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @ExcSetState, mkOne);
  N := VmCore.AddMethod(T, 'with_traceback', @ExcWithTb, mkOne);
  N.Doc := 'Exception.with_traceback(tb) --'#10'    set self.__traceback__ ' +
    'to tb and return self.';
  N := VmCore.AddMethod(T, 'add_note', @ExcAddNote, mkOne);
  N.Doc := 'Exception.add_note(note) --'#10'    add a note to the exception';
  VmCore.AddGet(T, '__dict__', @ExcGetDict, @ExcSetDict);
  VmCore.AddGet(T, 'args', @ExcGetArgs, @ExcSetArgs);
  VmCore.AddGet(T, '__traceback__', @ExcGetTb, @ExcSetTb);
  VmCore.AddGet(T, '__context__', @ExcGetCtx, @ExcSetCtx);
  MemberDoc(T, '__context__', 'exception context');
  VmCore.AddGet(T, '__cause__', @ExcGetCause, @ExcSetCause);
  MemberDoc(T, '__cause__', 'exception cause');
  VmCore.AddGet(T, '__suppress_context__', @ExcGetSuppress, @ExcSetSuppress,
    True);
  T.Doc := 'Common base class for all exceptions';
  VmCore.ReadyType(T);
  AddEntry('BaseException', T);

  { ---- the level 2 classes ---- }
  exBaseExceptionGroup := VmCore.NewStatic('BaseExceptionGroup',
    exBaseException, TVmExc, [tfBase, tfDict]);
  exBaseExceptionGroup.BasicSize := 72;
  T := exBaseExceptionGroup;
  T.S[sNew] := @BEGNew;
  T.S[sInit] := @BEGInit;
  T.S[sStr] := @BEGStr;
  VmCore.AddClassMethod(T, '__class_getitem__', @BEGClassGetItem, mkOne);
  VmCore.AddMethod(T, 'derive', @BEGDerive, mkAny);
  VmCore.AddMethod(T, 'split', @BEGSplit, mkAny);
  VmCore.AddMethod(T, 'subgroup', @BEGSubgroup, mkAny);
  VmCore.AddGet(T, 'message', @GetExtra0, nil, True);
  MemberDoc(T, 'message', 'exception message');
  VmCore.AddGet(T, 'exceptions', @GetExtra1, nil, True);
  MemberDoc(T, 'exceptions', 'nested exceptions');
  T.Doc := 'A combination of multiple unrelated exceptions.';
  VmCore.ReadyType(T);
  AddEntry('BaseExceptionGroup', T);

  exException := SimpleExc('Exception', exBaseException,
    'Common base class for all non-exit exceptions.');
  exGeneratorExit := SimpleExc('GeneratorExit', exBaseException,
    'Request that a generator exit.');
  exKeyboardInterrupt := SimpleExc('KeyboardInterrupt', exBaseException,
    'Program interrupted by user.');

  exSystemExit := VmCore.NewStatic('SystemExit', exBaseException, TVmExc,
    [tfBase, tfDict]);
  exSystemExit.BasicSize := 72;
  T := exSystemExit;
  T.S[sInit] := @ExitInit;
  VmCore.AddGet(T, 'code', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'code', 'exception code');
  T.Doc := 'Request to exit from the interpreter.';
  VmCore.ReadyType(T);
  AddEntry('SystemExit', T);

  { ---- the level 3 classes ---- }
  exArithmeticError := SimpleExc('ArithmeticError', exException,
    'Base class for arithmetic errors.');
  exAssertionError := SimpleExc('AssertionError', exException,
    'Assertion failed.');

  exAttributeError := VmCore.NewStatic('AttributeError', exException, TVmExc,
    [tfBase, tfDict]);
  exAttributeError.BasicSize := 72;
  T := exAttributeError;
  T.S[sInit] := @AttrInit;
  VmCore.AddMethod(T, '__getstate__', @AttrGetState, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @AttrReduce, mkNoArgs);
  VmCore.AddGet(T, 'name', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'name', 'attribute name');
  VmCore.AddGet(T, 'obj', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'obj', 'object');
  T.Doc := 'Attribute not found.';
  VmCore.ReadyType(T);
  AddEntry('AttributeError', T);

  exBufferError := SimpleExc('BufferError', exException, 'Buffer error.');
  exEOFError := SimpleExc('EOFError', exException, 'Read beyond end of file.');

  exImportError := VmCore.NewStatic('ImportError', exException, TVmExc,
    [tfBase, tfDict]);
  exImportError.BasicSize := 72;
  T := exImportError;
  T.S[sInit] := @ImpInit;
  T.S[sStr] := @ImpStr;
  VmCore.AddMethod(T, '__reduce__', @ImpReduce, mkNoArgs);
  VmCore.AddGet(T, 'msg', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'msg', 'exception message');
  VmCore.AddGet(T, 'name', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'name', 'module name');
  VmCore.AddGet(T, 'path', @GetExtra2, @SetExtra2, True);
  MemberDoc(T, 'path', 'module path');
  VmCore.AddGet(T, 'name_from', @GetExtra3, @SetExtra3, True);
  MemberDoc(T, 'name_from', 'name imported from module');
  T.Doc := 'Import can''t find module, or can''t find name in module.';
  VmCore.ReadyType(T);
  AddEntry('ImportError', T);

  exLookupError := SimpleExc('LookupError', exException,
    'Base class for lookup errors.');
  { the freelist of MemoryError is not kept }
  exMemoryError := SimpleExc('MemoryError', exException, 'Out of memory.');

  exNameError := VmCore.NewStatic('NameError', exException, TVmExc,
    [tfBase, tfDict]);
  exNameError.BasicSize := 72;
  T := exNameError;
  T.S[sInit] := @NameInit;
  VmCore.AddGet(T, 'name', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'name', 'name');
  T.Doc := 'Name not found globally.';
  VmCore.ReadyType(T);
  AddEntry('NameError', T);

  exOSError := VmCore.NewStatic('OSError', exException, TVmExc,
    [tfBase, tfDict]);
  exOSError.BasicSize := 72;
  T := exOSError;
  T.S[sNew] := @OSErrorNew;
  T.S[sInit] := @OSErrorInit;
  T.S[sStr] := @OSErrorStr;
  VmCore.AddMethod(T, '__reduce__', @OSErrorReduce, mkNoArgs);
  VmCore.AddGet(T, 'errno', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'errno', 'POSIX exception code');
  VmCore.AddGet(T, 'strerror', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'strerror', 'exception strerror');
  VmCore.AddGet(T, 'filename', @GetExtra2, @SetExtra2, True);
  MemberDoc(T, 'filename', 'exception filename');
  VmCore.AddGet(T, 'filename2', @GetExtra3, @SetExtra3, True);
  MemberDoc(T, 'filename2', 'second exception filename');
  VmCore.AddGet(T, 'characters_written', @WrittenGet, @WrittenSet);
  {$IFDEF WINDOWS}
  VmCore.AddGet(T, 'winerror', @GetExtra5, @SetExtra5, True);
  MemberDoc(T, 'winerror', 'Win32 exception code');
  {$ENDIF}
  T.Doc := 'Base class for I/O related errors.';
  VmCore.ReadyType(T);
  AddEntry('OSError', T);

  exReferenceError := SimpleExc('ReferenceError', exException,
    'Weak ref proxy used after referent went away.');
  exRuntimeError := SimpleExc('RuntimeError', exException,
    'Unspecified run-time error.');
  exStopAsyncIteration := SimpleExc('StopAsyncIteration', exException,
    'Signal the end from iterator.__anext__().');

  exStopIteration := VmCore.NewStatic('StopIteration', exException, TVmExc,
    [tfBase, tfDict]);
  exStopIteration.BasicSize := 72;
  T := exStopIteration;
  T.S[sInit] := @StopInit;
  VmCore.AddGet(T, 'value', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'value', 'generator return value');
  T.Doc := 'Signal the end from iterator.__next__().';
  VmCore.ReadyType(T);
  AddEntry('StopIteration', T);

  exSyntaxError := VmCore.NewStatic('SyntaxError', exException, TVmExc,
    [tfBase, tfDict]);
  exSyntaxError.BasicSize := 72;
  T := exSyntaxError;
  T.S[sInit] := @SynInit;
  T.S[sStr] := @SynStr;
  VmCore.AddGet(T, 'msg', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'msg', 'exception msg');
  VmCore.AddGet(T, 'filename', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'filename', 'exception filename');
  VmCore.AddGet(T, 'lineno', @GetExtra2, @SetExtra2, True);
  MemberDoc(T, 'lineno', 'exception lineno');
  VmCore.AddGet(T, 'offset', @GetExtra3, @SetExtra3, True);
  MemberDoc(T, 'offset', 'exception offset');
  VmCore.AddGet(T, 'text', @GetExtra4, @SetExtra4, True);
  MemberDoc(T, 'text', 'exception text');
  VmCore.AddGet(T, 'end_lineno', @GetExtra5, @SetExtra5, True);
  MemberDoc(T, 'end_lineno', 'exception end lineno');
  VmCore.AddGet(T, 'end_offset', @GetExtra6, @SetExtra6, True);
  MemberDoc(T, 'end_offset', 'exception end offset');
  VmCore.AddGet(T, 'print_file_and_line', @GetExtra7, @SetExtra7, True);
  MemberDoc(T, 'print_file_and_line', 'exception print_file_and_line');
  T.Doc := 'Invalid syntax.';
  VmCore.ReadyType(T);
  AddEntry('SyntaxError', T);

  exSystemError := SimpleExc('SystemError', exException,
    'Internal error in the Python interpreter.'#10#10'Please report this to ' +
    'the Python maintainer, along with the traceback,'#10'the Python ' +
    'version, and the hardware/OS platform and version.');
  exTypeError := SimpleExc('TypeError', exException,
    'Inappropriate argument type.');
  exValueError := SimpleExc('ValueError', exException,
    'Inappropriate argument value (of correct type).');
  exWarning := SimpleExc('Warning', exException,
    'Base class for warning categories.');

  { ---- the level 4 classes ---- }
  exFloatingPointError := SimpleExc('FloatingPointError', exArithmeticError,
    'Floating-point operation failed.');
  exOverflowError := SimpleExc('OverflowError', exArithmeticError,
    'Result too large to be represented.');
  exZeroDivisionError := SimpleExc('ZeroDivisionError', exArithmeticError,
    'Second argument to a division or modulo operation was zero.');

  exBytesWarning := SimpleExc('BytesWarning', exWarning,
    'Base class for warnings about bytes and buffer related problems, ' +
    'mostly'#10'related to conversion from str or comparing to str.');
  exDeprecationWarning := SimpleExc('DeprecationWarning', exWarning,
    'Base class for warnings about deprecated features.');
  exEncodingWarning := SimpleExc('EncodingWarning', exWarning,
    'Base class for warnings about encodings.');
  exFutureWarning := SimpleExc('FutureWarning', exWarning,
    'Base class for warnings about constructs that will change ' +
    'semantically'#10'in the future.');
  exImportWarning := SimpleExc('ImportWarning', exWarning,
    'Base class for warnings about probable mistakes in module imports');
  exPendingDeprecationWarning := SimpleExc('PendingDeprecationWarning',
    exWarning, 'Base class for warnings about features which will be ' +
    'deprecated'#10'in the future.');
  exResourceWarning := SimpleExc('ResourceWarning', exWarning,
    'Base class for warnings about resource usage.');
  exRuntimeWarning := SimpleExc('RuntimeWarning', exWarning,
    'Base class for warnings about dubious runtime behavior.');
  exSyntaxWarning := SimpleExc('SyntaxWarning', exWarning,
    'Base class for warnings about dubious syntax.');
  exUnicodeWarning := SimpleExc('UnicodeWarning', exWarning,
    'Base class for warnings about Unicode related problems, mostly'#10 +
    'related to conversion problems.');
  exUserWarning := SimpleExc('UserWarning', exWarning,
    'Base class for warnings generated by user code.');

  exBlockingIOError := SimpleExc('BlockingIOError', exOSError,
    'I/O operation would block.');
  exChildProcessError := SimpleExc('ChildProcessError', exOSError,
    'Child process error.');
  exConnectionError := SimpleExc('ConnectionError', exOSError,
    'Connection error.');
  exFileExistsError := SimpleExc('FileExistsError', exOSError,
    'File already exists.');
  exFileNotFoundError := SimpleExc('FileNotFoundError', exOSError,
    'File not found.');
  exInterruptedError := SimpleExc('InterruptedError', exOSError,
    'Interrupted by signal.');
  exIsADirectoryError := SimpleExc('IsADirectoryError', exOSError,
    'Operation doesn''t work on directories.');
  exNotADirectoryError := SimpleExc('NotADirectoryError', exOSError,
    'Operation only works on directories.');
  exPermissionError := SimpleExc('PermissionError', exOSError,
    'Not enough permissions.');
  exProcessLookupError := SimpleExc('ProcessLookupError', exOSError,
    'Process not found.');
  exTimeoutError := SimpleExc('TimeoutError', exOSError, 'Timeout expired.');

  exIndentationError := SimpleExc('IndentationError', exSyntaxError,
    'Improper indentation.');
  exIndexError := SimpleExc('IndexError', exLookupError,
    'Sequence index out of range.');

  exKeyError := VmCore.NewStatic('KeyError', exLookupError, TVmExc,
    [tfBase, tfDict]);
  exKeyError.BasicSize := 72;
  T := exKeyError;
  T.S[sStr] := @KeyStr;
  T.Doc := 'Mapping key not found.';
  VmCore.ReadyType(T);
  AddEntry('KeyError', T);

  exModuleNotFoundError := SimpleExc('ModuleNotFoundError', exImportError,
    'Module not found.');
  exNotImplementedError := SimpleExc('NotImplementedError', exRuntimeError,
    'Method or function hasn''t been implemented yet.');
  exRecursionError := SimpleExc('RecursionError', exRuntimeError,
    'Recursion limit exceeded.');
  exUnboundLocalError := SimpleExc('UnboundLocalError', exNameError,
    'Local name referenced but not bound to a value.');
  exUnicodeError := SimpleExc('UnicodeError', exValueError,
    'Unicode related error.');

  exBrokenPipeError := SimpleExc('BrokenPipeError', exConnectionError,
    'Broken pipe.');
  exConnectionAbortedError := SimpleExc('ConnectionAbortedError',
    exConnectionError, 'Connection aborted.');
  exConnectionRefusedError := SimpleExc('ConnectionRefusedError',
    exConnectionError, 'Connection refused.');
  exConnectionResetError := SimpleExc('ConnectionResetError',
    exConnectionError, 'Connection reset.');

  exTabError := SimpleExc('TabError', exIndentationError,
    'Improper mixture of spaces and tabs.');

  { ---- the UnicodeError subclasses ---- }
  exUnicodeDecodeError := VmCore.NewStatic('UnicodeDecodeError',
    exUnicodeError, TVmExc, [tfBase, tfDict]);
  exUnicodeDecodeError.BasicSize := 72;
  T := exUnicodeDecodeError;
  T.S[sInit] := @UDecodeInit;
  T.S[sStr] := @UDecodeStr;
  VmCore.AddGet(T, 'encoding', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'encoding', 'exception encoding');
  VmCore.AddGet(T, 'object', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'object', 'exception object');
  VmCore.AddGet(T, 'start', @GetStart, @SetStart, True);
  MemberDoc(T, 'start', 'exception start');
  VmCore.AddGet(T, 'end', @GetEnd, @SetEnd, True);
  MemberDoc(T, 'end', 'exception end');
  VmCore.AddGet(T, 'reason', @GetExtra4, @SetExtra4, True);
  MemberDoc(T, 'reason', 'exception reason');
  T.Doc := 'Unicode decoding error.';
  VmCore.ReadyType(T);
  AddEntry('UnicodeDecodeError', T);

  exUnicodeEncodeError := VmCore.NewStatic('UnicodeEncodeError',
    exUnicodeError, TVmExc, [tfBase, tfDict]);
  exUnicodeEncodeError.BasicSize := 72;
  T := exUnicodeEncodeError;
  T.S[sInit] := @UEncodeInit;
  T.S[sStr] := @UEncodeStr;
  VmCore.AddGet(T, 'encoding', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'encoding', 'exception encoding');
  VmCore.AddGet(T, 'object', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'object', 'exception object');
  VmCore.AddGet(T, 'start', @GetStart, @SetStart, True);
  MemberDoc(T, 'start', 'exception start');
  VmCore.AddGet(T, 'end', @GetEnd, @SetEnd, True);
  MemberDoc(T, 'end', 'exception end');
  VmCore.AddGet(T, 'reason', @GetExtra4, @SetExtra4, True);
  MemberDoc(T, 'reason', 'exception reason');
  T.Doc := 'Unicode encoding error.';
  VmCore.ReadyType(T);
  AddEntry('UnicodeEncodeError', T);

  exUnicodeTranslateError := VmCore.NewStatic('UnicodeTranslateError',
    exUnicodeError, TVmExc, [tfBase, tfDict]);
  exUnicodeTranslateError.BasicSize := 72;
  T := exUnicodeTranslateError;
  T.S[sInit] := @UTransInit;
  T.S[sStr] := @UTransStr;
  VmCore.AddGet(T, 'encoding', @GetExtra0, @SetExtra0, True);
  MemberDoc(T, 'encoding', 'exception encoding');
  VmCore.AddGet(T, 'object', @GetExtra1, @SetExtra1, True);
  MemberDoc(T, 'object', 'exception object');
  VmCore.AddGet(T, 'start', @GetStart, @SetStart, True);
  MemberDoc(T, 'start', 'exception start');
  VmCore.AddGet(T, 'end', @GetEnd, @SetEnd, True);
  MemberDoc(T, 'end', 'exception end');
  VmCore.AddGet(T, 'reason', @GetExtra4, @SetExtra4, True);
  MemberDoc(T, 'reason', 'exception reason');
  T.Doc := 'Unicode translation error.';
  VmCore.ReadyType(T);
  AddEntry('UnicodeTranslateError', T);

  { ---- ExceptionGroup: BaseExceptionGroup and Exception ---- }
  exExceptionGroup := VmCore.NewStatic('ExceptionGroup', exBaseExceptionGroup,
    TVmExc, [tfBase, tfDict]);
  exExceptionGroup.BasicSize := 72;
  T := exExceptionGroup;
  T.Doc := '';
  VmCore.ReadyType(T);
  { the second base and the MRO over both }
  T.Bases := VmCore.Tuple2(exBaseExceptionGroup, exException);
  T.MroRef := VmCore.C3Mro(T);
  SetLength(exException.Subs, Length(exException.Subs) + 1);
  exException.Subs[High(exException.Subs)] := T;
  VmCore.TypeModified(T);
  AddEntry('ExceptionGroup', T);

  { ---- the aliases of builtins ---- }
  AddAlias('EnvironmentError', exOSError);
  AddAlias('IOError', exOSError);
  {$IFDEF WINDOWS}
  AddAlias('WindowsError', exOSError);
  {$ENDIF}
end;

end.
