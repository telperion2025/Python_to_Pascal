unit PyVm;

{ PyVm - runs Python 3.12 in a program of Pascal.

    PyVm.Start;
    M := PyVm.RunSource('print("hello")', '<string>', '__main__');

  The compiler is the unit PyCompiler; the machine is in the units VmCore,
  VmTypes, VmNum, VmText, VmSeq, VmExc, VmFunc, VmEval and VmMods. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, VmCore;

{ makes the types and the modules, once }
procedure Start;
{ runs a source text as a module of this name, which goes into sys.modules,
  and returns the module; an exception of Python is an EVmError }
function RunSource(const Source, FileName, ModuleName: string): TRef;
{ the same as the program "python FileName" does it: an exception that
  nobody catches is printed. The result is the exit code. }
function RunMain(const Source, FileName: string): Integer;

implementation

uses
  VmTypes, VmNum, VmText, VmSeq, VmExc, VmFunc, VmEval;

var
  Started: Boolean = False;

procedure Start;
begin
  if Started then
    Exit;
  Started := True;
  VmCore.InitCore;
  VmTypes.InitTypes;
  VmNum.InitNum;
  VmText.InitText;
  VmSeq.InitSeq;
  VmExc.InitExc;
  VmFunc.InitFunc;
  VmEval.InitEval;
end;

function RunSource(const Source, FileName, ModuleName: string): TRef;
var
  Code, B: TRef;
  D: TVmDict;
begin
  Start;
  Result := VmTypes.NewModule(ModuleName);
  VmCore.DictOf(VmEval.Modules).PutS(ModuleName, Ob(Result));
  D := VmCore.InstDict(Ob(Result));
  B := VmEval.ImportName('builtins');
  D.PutS('__builtins__', Ob(B));
  Code := VmEval.CompileSource(Source, FileName, 'exec');
  VmEval.EvalCode(Ob(Code), D, D, nil);
end;

function RunMain(const Source, FileName: string): Integer;
begin
  Result := 0;
  try
    RunSource(Source, FileName, '__main__');
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exSystemExit) then
        Exit(1);
      Write(StdErr, VmExc.ExceptionText(Ob(E.Val)));
      Result := 1;
    end;
  end;
end;

end.
