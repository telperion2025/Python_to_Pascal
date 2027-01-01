unit VmFunc;

{ VmFunc - code objects, functions, frames and generators of the virtual
  machine.

  A translation of Objects/codeobject.c, funcobject.c, frameobject.c and
  genobject.c (generator, coroutine, async generator) of CPython v3.12.13. }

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
    Consts: TRefs;
    { interned }
    Names, LocalNames: array of TVmStr;
    Name, QualName, FileName: TRef;
    NLocals, NCells, NFree, NLocalsPlus: Integer;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    { the line of a code unit, or -1 }
    function LineAt(Instr: Integer): Integer;
    { the entry of the exception table for a code unit }
    function FindHandler(Instr: Integer; out Target, Level: Integer;
      out LastI: Boolean): Boolean;
  end;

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

var
  tyCode, tyFunction, tyFrame, tyGenerator, tyCoroutine, tyAsyncGen,
    tyCoroWrapper: TVmType;
  { _PyEval_EvalFrame, set by VmEval: runs the frame until it returns or
    yields; the state of the frame says which. With Throw the exception is
    raised at the place where the frame is suspended. }
  EvalFrame: function(F: TVmFrame; Throw: EVmError): TRef = nil;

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
procedure InitFunc;

implementation

destructor TVmCode.Destroy;
begin
  inherited Destroy;
end;

procedure TVmCode.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

function TVmCode.LineAt(Instr: Integer): Integer;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmCode.FindHandler(Instr: Integer; out Target, Level: Integer; out LastI: Boolean): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmFunction.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmFunction.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmFrame.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmFrame.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmFrame.GetLocals: TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmFrame.LocalsToFast;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmGen.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmGen.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

function NewCode(C: TPyCode; Owns: Boolean): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewFunction(Code: TVmObj; Globals: TVmDict; QualName: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function MakeFrame(F: TVmFunction; const A: TArgs): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function CallFunction(F: TVmObj; const A: TArgs): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewGen(Frame: TVmFrame): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function GenSend(G: TVmGen; V: TVmObj; out R: TRef): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

function GenThrow(G: TVmGen; E: TVmObj; out R: TRef): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

procedure GenClose(G: TVmGen);
begin
  raise VmCore.SystemErr('not written');
end;

function AwaitIter(O: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitFunc;
begin
  raise VmCore.SystemErr('not written');
end;

end.
