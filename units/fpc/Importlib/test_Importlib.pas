program test_Importlib;

{ Test of Importlib. The steps in importlib_goldens.inc come from
  src/importlib_goldens.py, with the answers of CPython 3.12. ImportKit
  performs them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyErrors, Threading, TestKit, ServerKit, Importlib, ImportKit;

{$I importlib_goldens.inc}

{ ---- imports in several threads ---- }

type
  TImporter = class
    Name, Error: string;
    Module: IModule;
    procedure Work;
  end;

var
  Executions: Integer = 0;
  Start: TThrBarrier;

procedure SlowExecute(const Code: ICode; const Module: IModule);
begin
  InterlockedIncrement(Executions);
  Sleep(30);
  Execute(Code, Module);
end;

procedure TImporter.Work;
begin
  Start.Wait;
  try
    Module := ImportModule(Name);
    { it must be complete }
    if Module.GetAttr('Done').Int <> 1 then
      Error := 'not done';
  except
    on E: Exception do
      Error := ErrorText(E);
  end;
end;

procedure ImportInThreads(const Names: array of string);
var
  Workers: array of TImporter;
  Threads: array of TThrThread;
  I: Integer;
begin
  Workers := nil;
  Threads := nil;
  SetLength(Workers, Length(Names));
  SetLength(Threads, Length(Names));
  Start := TThrBarrier.Create(Length(Names));
  Executions := 0;
  for I := 0 to High(Names) do
  begin
    Workers[I] := TImporter.Create;
    Workers[I].Name := Names[I];
    Threads[I] := TThrThread.CreateTarget(@Workers[I].Work);
    Threads[I].Start;
  end;
  for I := 0 to High(Names) do
  begin
    Threads[I].Join;
    Threads[I].Free;
    CheckStr('', Workers[I].Error, Names[I] + ' in thread');
    Check(Workers[I].Module = SysModules.Get(Names[I]),
      Names[I] + ' of a thread');
    Workers[I].Free;
  end;
  Start.Free;
end;

procedure TestThreads;
var
  Names: array of string;
  I: Integer;
begin
  CloseAll;
  SysPath := [Temp];
  ImportExec := @SlowExecute;
  WriteTempFile('one.py', 'import p.two'#10'Done = 1');
  WriteTempFile('p/__init__.py', '');
  WriteTempFile('p/two.py', 'Done = 1');
  Names := nil;
  SetLength(Names, 12);
  for I := 0 to High(Names) do
    Names[I] := 'one';
  ImportInThreads(Names);
  CheckInt(3, Executions, 'each module is executed once');
  { test_circular_imports and test_side_effect_import of
    test_threaded_import: two threads that would wait for each other }
  WriteTempFile('ca.py', 'import cb'#10'Done = 1');
  WriteTempFile('cb.py', 'import ca'#10'Done = 1');
  for I := 1 to 5 do
  begin
    InvalidateCaches;
    SysModules.Remove('ca');
    SysModules.Remove('cb');
    ImportInThreads(['ca', 'cb', 'ca', 'cb']);
    CheckInt(2, Executions, 'a circle is executed once');
  end;
  ImportExec := @Execute;
end;

procedure TestNoInterpreter;
var
  Got: string;
  Source: string;
  L: ILoader;
begin
  CloseAll;
  ImportExec := nil;
  ImportCompile := nil;
  SysPath := [Temp];
  SysDontWriteBytecode := False;
  WriteTempFile('m.py', 'X = 1');
  Got := '';
  try
    ImportModule('m');
  except
    on E: EPyNotImplementedError do
      Got := Neutral(E.Message);
  end;
  CheckStr('ImportExec is not set: there is no Python interpreter to run ' +
    '''<T>/m.py''', Got, 'without an interpreter');
  Check(not SysModules.Contains('m'), 'the module has not been imported');
  CheckStr('m.py', Tree(''), 'no bytecode without a compiler');
  L := FindSpec('m').Loader;
  Check(L.GetSource('m', Source), 'the source');
  CheckStr('X = 1', Source, 'the source itself');
end;

begin
  PassCount := 0;
  FailCount := 0;
  StartImportKit;
  RunSteps(STEPS);
  TestThreads;
  TestNoInterpreter;
  EndImportKit;
  Halt(TestFinish);
end.
