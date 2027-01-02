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
  VmTypes, VmNum, VmText, VmSeq, VmExc, VmFunc, VmEval, VmModColl, VmModSys,
  VmModIo, VmModMath, VmModSre;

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
  VmModColl.InitModColl;
  VmModColl.Register;
  VmModSys.InitModSys;
  VmModSys.Register;
  VmModIo.InitModIo;
  VmModIo.Register;
  VmModMath.InitModMath;
  VmModMath.Register;
  VmModSre.InitModSre;
  VmModSre.Register;
  { Register removed the minimal sys of InitEval from sys.modules;
    import it now, so that RunMain finds the full one of VmModSys with
    the real sys.modules, sys.path and sys.argv }
  VmEval.ImportName('sys');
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
  { pymain_run_file sets __file__ to the absolute path of the script }
  if (ModuleName = '__main__') and (FileName <> '<string>') then
    D.PutS('__file__', Ob(VmCore.NewStr(FileName)));
  Code := VmEval.CompileSource(Source, FileName, 'exec');
  VmEval.EvalCode(Ob(Code), D, D, nil);
end;

{ flush_std_files of pylifecycle.c, for one standard stream: the
  flush method of the stream, when sys has it and it is not closed; an
  error in it is unraisable, as there }
procedure FlushStdStream(const Name: string);
var
  Sys, St, Cl, R: TRef;
begin
  Sys := VmCore.DictOf(VmEval.Modules).GetS('sys');
  if Sys = nil then
    Exit;
  St := VmCore.InstDict(Ob(Sys)).GetS(Name);
  if (St = nil) or (Ob(St) = VmCore.NoneO) then
    Exit;
  Cl := VmCore.TryAttrS(Ob(St), 'closed');
  if (Cl <> nil) and VmCore.Truth(Ob(Cl)) then
    Exit;
  try
    R := VmCore.CallMethod(Ob(St), 'flush', []);
    if R <> nil then
      R := nil;
  except
    on E: EVmError do
      if Assigned(VmCore.Unraisable) then
        VmCore.Unraisable(Ob(E.Val), 'in flush of sys.' + Name, Ob(St));
  end;
end;

{ PyErr_PrintEx writes to sys.stderr, and to the Pascal standard
  error when there is none }
procedure WriteErr(const S: string);
var
  Sys, F, R: TRef;
begin
  Sys := VmCore.DictOf(VmEval.Modules).GetS('sys');
  F := nil;
  if Sys <> nil then
    F := VmCore.InstDict(Ob(Sys)).GetS('stderr');
  if (F <> nil) and (Ob(F) <> VmCore.NoneO) then
    try
      R := VmCore.CallMethod(Ob(F), 'write', [Ob(VmCore.NewStr(S))]);
      Exit;
    except
      on EVmError do
        R := nil;
    end;
  Write(StdErr, S);
end;

{ PyErr_WriteUnraisable for an error that rises while the modules are
  destroyed at shutdown: it cannot be raised any more }
procedure UnraisableErr(E: EVmError);
begin
  if Assigned(VmCore.Unraisable) then
    VmCore.Unraisable(Ob(E.Val), '', nil)
  else
    Write(StdErr, VmExc.ExceptionText(Ob(E.Val)));
end;

{ finalize_modules of pylifecycle.c, as far as a program sees it: what
  the modules held is released, so that the finalizers of the files
  they held run and flush them. sys and builtins are kept, so that
  the last flush and an error message still work; CPython destroys
  them too, after the last flush }
procedure ClearModules;
var
  Mods: TVmDict;
  Values: TRefs;
  I, P: Integer;
  K, V, SysO, BIO: TVmObj;
begin
  Mods := VmCore.DictOf(VmEval.Modules);
  SysO := Mods.GetS('sys');
  BIO := Mods.GetS('builtins');
  Values := nil;
  P := 0;
  while Mods.Next(P, K, V) do
  begin
    SetLength(Values, Length(Values) + 1);
    Values[High(Values)] := V;
  end;
  for I := 0 to High(Values) do
  begin
    V := Ob(Values[I]);
    if (V = nil) or (V = SysO) or (V = BIO) then
      Continue;
    if not V.Typ.IsSub(VmTypes.tyModule) then
      Continue;
    try
      VmCore.InstDict(V).Clear;
    except
      on E: EVmError do
        UnraisableErr(E);
    end;
  end;
end;

{ Py_FinalizeEx of pylifecycle.c, in its order, as far as this machine
  has the parts: wait_for_thread_shutdown calls threading._shutdown
  when threading is imported, _PyAtExit_Call runs the exit functions
  of atexit, flush_std_files flushes the standard streams, and
  finalize_modules clears the modules }
procedure FinalizeMain;
var
  M, R: TRef;
begin
  { wait_for_thread_shutdown }
  M := VmCore.DictOf(VmEval.Modules).GetS('threading');
  if M <> nil then
    try
      R := VmCore.CallMethod(Ob(M), '_shutdown', []);
      if R <> nil then
        R := nil;
    except
      on E: EVmError do
        if Assigned(VmCore.Unraisable) then
          VmCore.Unraisable(Ob(E.Val), 'in threading._shutdown', Ob(M));
    end;
  { _PyAtExit_Call: atexit._run_exitfuncs }
  VmModSys.RunExitFuncs;
  { flush_std_files; print writes to the Pascal StdOut, so its buffer
    is flushed too }
  FlushStdStream('stdout');
  FlushStdStream('stderr');
  Flush(StdOut);
  { finalize_modules: the garbage is collected and what the modules held
    is released, so that the finalizers of open files run and flush
    them; then the streams are flushed again }
  VmCore.GcCollect(2);
  ClearModules;
  FlushStdStream('stdout');
  FlushStdStream('stderr');
  Flush(StdOut);
  VmCore.DictOf(VmEval.Modules).Clear;
end;

function RunMain(const Source, FileName: string): Integer;
var
  Sys, Path, Argv: TRef;
  D: TVmDict;
  L: TVmList;
  I, P: Integer;
  X: TVmExc;
  Code: TVmObj;
  PP, Entry: string;

begin
  Start;
  { what pymain_run_file does: sys.path[0] is the directory of the
    script, then the entries of PYTHONPATH, and sys.argv is the script
    with its arguments }
  Sys := VmCore.DictOf(VmEval.Modules).GetS('sys');
  if Sys <> nil then
  begin
    D := VmCore.InstDict(Ob(Sys));
    Path := D.GetS('path');
    if Path <> nil then
    begin
      L := VmCore.ListOfRef(Path);
      L.Clear;
      L.Append(Ob(VmCore.NewStr(ExtractFileDir(ExpandFileName(FileName)))));
      { the entries of PYTHONPATH, separated by ':' }
      PP := GetEnvironmentVariable('PYTHONPATH');
      while PP <> '' do
      begin
        P := Pos(':', PP);
        if P = 0 then
        begin
          Entry := PP;
          PP := '';
        end
        else
        begin
          Entry := Copy(PP, 1, P - 1);
          PP := Copy(PP, P + 1, MaxInt);
        end;
        if Entry <> '' then
          L.Append(Ob(VmCore.NewStr(Entry)));
      end;
    end;
    Argv := D.GetS('argv');
    if Argv <> nil then
    begin
      L := VmCore.ListOfRef(Argv);
      L.Clear;
      L.Append(Ob(VmCore.NewStr(FileName)));
      for I := 2 to ParamCount do
        L.Append(Ob(VmCore.NewStr(ParamStr(I))));
    end;
  end;
  Result := 0;
  try
    { pymain_run_file makes the filename absolute for co_filename and
      __file__, as _Py_abspath does; sys.argv[0] keeps the given name }
    RunSource(Source, ExpandFileName(FileName), '__main__');
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exSystemExit) then
      begin
        { sys.exit(code): the code, or 0, or the message with code 1 }
        X := TVmExc(Ob(E.Val));
        if Length(X.Extra) >= 1 then
          Code := Ob(X.Extra[0])
        else
          Code := nil;
        if (Code = nil) or (Code = VmCore.NoneO) then
          Result := 0
        else if VmCore.IsInt(Code) then
        begin
          if TVmInt(Code).IsBig then
            Result := 1
          else
          begin
            Result := TVmInt(Code).V;
            if Result < 0 then
              Result := 0;
            if Result > 255 then
              Result := 255;
          end;
        end
        else
        begin
          { _Py_HandleSystemExit flushes stdout before the message }
          FlushStdStream('stdout');
          WriteErr(VmCore.StrS(Code) + LineEnding);
          Result := 1;
        end;
      end
      else
      begin
        { PyErr_PrintEx flushes stdout before it displays the error }
        FlushStdStream('stdout');
        WriteErr(VmExc.ExceptionText(Ob(E.Val)));
        Result := 1;
      end;
    end;
  end;
  { what Py_FinalizeEx does at the end of the program, also after
    sys.exit and after an exception that nobody catches }
  FinalizeMain;
end;

end.
