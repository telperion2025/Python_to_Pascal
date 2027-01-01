unit VmEval;

{ VmEval - the interpreter loop, the builtins and import.

  A translation of Python/ceval.c, bytecodes.c (without the specialized
  instructions), intrinsics.c, bltinmodule.c and import.c of CPython
  v3.12.13. }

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

function EvalCode(Code, Globals, Locals, Closure: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function CompileSource(const Source, FileName, Mode: string;
  Flags: Integer; Optimize: Integer): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure RegisterModule(const Name: string; Maker: TModuleMaker);
begin
  raise VmCore.SystemErr('not written');
end;

function ImportName(const Name: string): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function HandledException: TVmObj;
begin
  raise VmCore.SystemErr('not written');
end;

procedure Warn(Category: TVmType; const Msg: string; Level: Integer);
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitEval;
begin
  raise VmCore.SystemErr('not written');
end;

end.
