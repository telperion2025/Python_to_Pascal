program test_Sys;

{ test_Sys - tests for the Sys port of Python's sys module.

  How a program ends is tested by running this one again, with the name of
  one of the small programs of src/sys_tables.py, which recorded from
  CPython what they print and their exit status. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
{$IFDEF UNIX}
  cthreads,
{$ENDIF}
  Classes, SysUtils, PyTypes, PyErrors, PyIO, StringX, Subprocess, Traceback,
  Sys;

{$I sys_goldens.inc}

var
  PassCount: Integer = 0;
  FailCount: Integer = 0;

procedure Check(Ok: Boolean; const Name: string);
begin
  if Ok then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', Name);
  end;
end;

procedure CheckStr(const Expected, Got, Name: string);
begin
  Check(Expected = Got, Name + ': expected ' + PythonReprStr(Expected) +
    ', got ' + PythonReprStr(Got));
end;

function ErrorText(E: Exception): string;
begin
  Result := E.ClassName;
  if E is EPyError then
    Result := EPyError(E).PyName;
  Result := Result + ': ' + E.Message;
end;

{ ---- the small programs ---- }

procedure PrintingHook(const Exc: TExcInfo);
const
  Bools: array[Boolean] of string = ('False', 'True');
begin
  SysStdout.Write(Exc.TypeName + ': ' + Exception(Exc.Value).Message + ' ' +
    Bools[Exc.Traceback <> nil]);
end;

procedure ExitingHook(const Exc: TExcInfo);
begin
  if Exc.Value <> nil then
    SysExit(7);
end;

procedure FailingHook(const Exc: TExcInfo);
begin
  if Exc.Value <> nil then
    raise EPyTypeError.Create('in hook');
end;

procedure DefaultCallingHook(const Exc: TExcInfo);
begin
  SysStderr.Write('before'#10);
  SysExceptHook0(Exc);
end;

procedure RuntimeErrorAudit(const Event: string;
  const Args: array of const);
begin
  if (Event = 'sys.excepthook') and (Length(Args) = 3) then
    raise EPyRuntimeError.Create('no');
end;

procedure ValueErrorAudit(const Event: string; const Args: array of const);
begin
  if (Event = 'sys.excepthook') and (Length(Args) = 3) then
    raise EPyValueError.Create('no');
end;

procedure BadValue;
begin
  raise EPyValueError.Create('bad value');
end;

procedure RunProgram(const Name: string);
var
  Line: string;
begin
  case Name of
    'end': SysStdout.Write('out');
    'exit-none':
      begin
        SysStdout.Write('out');
        SysExit;
      end;
    'exit-0': SysExit(0);
    'exit-3':
      begin
        SysStderr.Write('err');
        SysExit(3);
      end;
    'exit-text':
      begin
        SysStdout.Write('out');
        SysExit('caf'#195#169' text');
      end;
    'exit-empty': SysExit('');
    'exit-finally':
      try
        SysExit(4);
      finally
        SysStdout.Write('finally');
      end;
    'exit-caught':
      try
        SysExit(4);
      except
        on E: ESystemExit do
          SysStdout.Write(IntToStr(E.Code));
      end;
    'error':
      begin
        SysStdout.Write('out');
        BadValue;
      end;
    'hook':
      begin
        SysExceptHook := @PrintingHook;
        BadValue;
      end;
    'hook-exits':
      begin
        SysExceptHook := @ExitingHook;
        BadValue;
      end;
    'hook-fails':
      begin
        SysExceptHook := @FailingHook;
        BadValue;
      end;
    'hook-calls-default':
      begin
        SysExceptHook := @DefaultCallingHook;
        BadValue;
      end;
    'audit-hook-runtime':
      begin
        SysAddAuditHook(@RuntimeErrorAudit);
        BadValue;
      end;
    'audit-hook-other':
      begin
        SysAddAuditHook(@ValueErrorAudit);
        BadValue;
      end;
    'stderr-none':
      begin
        SysStderr := nil;
        BadValue;
      end;
    'stdin':
      while SysStdin.NextLine(Line) do
        SysStdout.Write(PythonReprStr(Line) + #10);
    'escapes':
      SysStderr.Write(#$ED#$B2#$80' '#$E2#$82#$AC#10);
    { not recorded from CPython }
    'zero-division':
      SysStdout.Write(IntToStr(1 div (ParamCount - 2)));
    'missing-hook':
      begin
        SysExceptHook := nil;
        BadValue;
      end;
    'argv':
      begin
        SysStdout.Write(string.Join('|', SysArgv, 2,
          Length(SysArgv) - 2));
        Check(Length(SysOrigArgv) = Length(SysArgv), 'orig_argv');
      end;
  else
    SysExit('no such program');
  end;
end;

{ without the lines of a traceback that name a place in the source }
function WithoutPlaces(const S: string): string;
var
  Lines: TStringList;
  I: Integer;
begin
  Result := '';
  Lines := TStringList.Create;
  try
    Lines.TextLineBreakStyle := tlbsLF;
    Lines.Text := S;
    for I := 0 to Lines.Count - 1 do
      if Copy(Lines[I], 1, 2) <> '  ' then
      begin
        Result := Result + Lines[I];
        if (I < Lines.Count - 1) or ((S <> '') and (S[Length(S)] = #10)) then
          Result := Result + #10;
      end;
  finally
    Lines.Free;
  end;
end;

function LineFeeds(const S: string): string;
begin
{$IFDEF WINDOWS}
  Result := StringReplace(S, #13#10, #10, [rfReplaceAll]);
{$ELSE}
  Result := S;
{$ENDIF}
end;

function RunChild(const Args: array of string): TCompletedProcess;
var
  Opt: TRunOptions;
  All: array of string;
  I: Integer;
begin
  All := nil;
  SetLength(All, Length(Args) + 2);
  All[0] := SysExecutable;
  All[1] := '--program';
  for I := 0 to High(Args) do
    All[I + 2] := Args[I];
  Opt := RunOptions;
  Opt.CaptureOutput := True;
  Opt.HasInput := True;
  Opt.Input := GoldenStdin;
  Result := Run(ArgsOf(All), Opt);
end;

function RunCaptured: TRunOptions;
begin
  Result := RunOptions;
  Result.CaptureOutput := True;
end;

procedure TestPrograms;
var
  P: TCompletedProcess;
  I: Integer;
begin
  for I := 0 to High(ProgramNames) do
  begin
    P := RunChild([ProgramNames[I]]);
    Check(P.ReturnCode = ProgramStatus[I], ProgramNames[I] + ' status ' +
      IntToStr(P.ReturnCode));
    CheckStr(ProgramOut[I], LineFeeds(P.Stdout), ProgramNames[I] +
      ' stdout');
    CheckStr(ProgramErr[I], WithoutPlaces(LineFeeds(P.Stderr)),
      ProgramNames[I] + ' stderr');
    P.Free;
  end;

  P := RunChild(['zero-division']);
  Check(P.ReturnCode = 1, 'a run-time error ends with 1');
  Check(Pos('Traceback (most recent call last):', P.Stderr) = 1,
    'traceback of a run-time error');
  Check(Pos('EDivByZero: ', P.Stderr) > 0, 'name of a run-time error');
  P.Free;

  P := RunChild(['missing-hook']);
  CheckStr('sys.excepthook is missing'#10'Traceback (most recent call ' +
    'last):'#10'ValueError: bad value'#10,
    WithoutPlaces(LineFeeds(P.Stderr)), 'no excepthook');
  P.Free;

  P := RunChild(['argv', 'a b', '', 'caf'#195#169, '"q"\']);
  CheckStr('argv|a b||caf'#195#169'|"q"\', P.Stdout, 'argv');
  P.Free;

{$IFDEF LINUX}
  { a failed flush at the end }
  P := Run(ArgsOf(['/bin/sh', '-c', '"$0" --program end > /dev/full',
    SysExecutable]), RunCaptured);
  Check(P.ReturnCode = 120, 'status of a failed flush ' +
    IntToStr(P.ReturnCode));
  CheckStr('Exception ignored in: <_io.TextIOWrapper name=''<stdout>'' ' +
    'mode=''w'' encoding=''utf-8''>'#10'OSError: [Errno 28] No space left ' +
    'on device'#10, StringReplace(WithoutPlaces(P.Stderr),
    'Traceback (most recent call last):'#10, '', []),
    'message of a failed flush');
  P.Free;
  { no stdout at all }
  P := Run(ArgsOf(['/bin/sh', '-c', '"$0" --program exit-3 >&-',
    SysExecutable]), RunCaptured);
  Check(P.ReturnCode = 3, 'a program without stdout');
  P.Free;
{$ENDIF}
end;

{ ---- information ---- }

procedure TestInfo;
var
  V: TVersionInfo;
  Names: TStringArray;
  I: Integer;
  Sorted: Boolean;
begin
  CheckStr(Golden_float_info, SysFloatInfo.Repr, 'float_info');
  CheckStr(Golden_int_info, SysIntInfo.Repr, 'int_info');
  CheckStr(Golden_hash_info, SysHashInfo.Repr, 'hash_info');
  CheckStr(Golden_version_info, SysVersionInfo.Repr, 'version_info');
  CheckStr(Golden_flags, SysFlags.Repr, 'flags');
  V := SysVersionInfo;
  Check(V.AtLeast(3, 8) and V.AtLeast(3, 12) and not V.AtLeast(3, 13) and
    not V.AtLeast(4, 0) and V.AtLeast(2, 99), 'version_info >= (3, 12)');
  Check(V.Compare(SysVersionInfo) = 0, 'version_info equal');
  V.Micro := 14;
  Check(V.Compare(SysVersionInfo) > 0, 'version_info order');
  V := SysVersionInfo;
  V.ReleaseLevel := 'beta';
  Check(V.Compare(SysVersionInfo) < 0, 'beta before final');
  Check(Pos('3.12.13 ', SysVersion) = 1, 'version');
  Check(SysHexVersion = 51121648, 'hexversion');
  Check(Pos('namespace(name=''freepascal'', cache_tag=None, version=sys.' +
    'version_info(major=3, ', SysImplementation.Repr) = 1,
    'implementation');
  Check(Pos('sys.thread_info(name=''', SysThreadInfo.Repr) = 1,
    'thread_info');
{$IFDEF LINUX}
  Check(Pos('NPTL ', SysThreadInfo.Version) = 1, 'thread_info version');
{$ENDIF}
  Check(SysMaxSize = High(SizeInt), 'maxsize');
  Check((SysPlatform = 'linux') or (SysPlatform = 'win32') or
    (SysPlatform = 'darwin'), 'platform');
  CheckStr('little', SysByteOrder, 'byteorder');
  CheckStr('utf-8', SysGetDefaultEncoding, 'getdefaultencoding');
  CheckStr('utf-8', SysGetFileSystemEncoding, 'getfilesystemencoding');
  Check(Pos('surrogate', SysGetFileSystemEncodeErrors) = 1,
    'getfilesystemencodeerrors');
  Check(Pos('Copyright (c) 2001-2023 Python Software Foundation.',
    SysCopyright) = 1, 'copyright');
  Check(FileExists(SysExecutable), 'executable ' + SysExecutable);
  Check(Length(SysArgv) = ParamCount + 1, 'argv length');

  Names := SysStdlibModuleNames;
  Check(Length(Names) = 301, 'stdlib_module_names');
  Sorted := True;
  for I := 1 to High(Names) do
    if CompareStr(Names[I - 1], Names[I]) >= 0 then
      Sorted := False;
  Check(Sorted, 'the names are sorted');
  for I := 0 to High(Names) do
    if not SysIsStdlibModule(Names[I]) then
      Check(False, 'not found: ' + Names[I]);
  Check(SysIsStdlibModule('json') and not SysIsStdlibModule('numpy') and
    not SysIsStdlibModule(''), 'a stdlib module');
{$IFDEF WINDOWS}
  Check((SysGetWindowsVersion.PlatformVersion[0] >= 6) and
    (SysGetWindowsVersion.Platform = 2), 'getwindowsversion');
  Check(Pos('sys.getwindowsversion(major=', SysGetWindowsVersion.Repr) = 1,
    'getwindowsversion repr');
{$ENDIF}
end;

{ ---- streams ---- }

procedure TestStreams;
var
  S: TStringIO;
begin
  CheckStr('<_io.TextIOWrapper name=''<stdin>'' mode=''r'' ' +
    'encoding=''utf-8''>', SysStdin0.Repr, 'stdin repr');
  CheckStr('<_io.TextIOWrapper name=''<stdout>'' mode=''w'' ' +
    'encoding=''utf-8''>', SysStdout0.Repr, 'stdout repr');
  CheckStr('<_io.TextIOWrapper name=''<stderr>'' mode=''w'' ' +
    'encoding=''utf-8''>', SysStderr0.Repr, 'stderr repr');
  CheckStr('backslashreplace', SysStderr0.Errors, 'stderr errors');
  Check(SysStderr0.LineBuffering, 'stderr is line-buffered');
  Check(SysStdout0.Fileno = StdOutputHandle, 'stdout fileno');
  { redirected }
  S := TStringIO.Create;
  try
    SysStdout := S;
    SysStdout.Write('text');
    CheckStr('text', S.GetValue, 'another stdout');
  finally
    SysStdout := SysStdout0;
    S.Free;
  end;
  Check(not SysIsFinalizing, 'is_finalizing');
end;

{ ---- exceptions ---- }

var
  SeenArgs: TUnraisableHookArgs;

procedure KeepingHook(const Args: TUnraisableHookArgs);
begin
  SeenArgs := Args;
  SeenArgs.Exc.Value := nil;
end;

procedure FailingUnraisable(const Args: TUnraisableHookArgs);
begin
  if Args.Exc.Value <> nil then
    raise EPyTypeError.Create('in hook');
end;

{ what SysWriteUnraisable prints for a ValueError }
function Unraisable(const ObjectRepr, ErrMsg: string): string;
var
  S: TStringIO;
begin
  S := TStringIO.Create;
  SysStderr := S;
  try
    try
      BadValue;
    except
      SysWriteUnraisable(ObjectRepr, ErrMsg);
    end;
    Result := WithoutPlaces(S.GetValue);
  finally
    SysStderr := SysStderr0;
    S.Free;
  end;
end;

procedure TestExceptions;
var
  Info: TExcInfo;
  Msg: string;
const
  Printed = 'Traceback (most recent call last):'#10 +
    'ValueError: bad value'#10;
begin
  Check(SysException = nil, 'no exception');
  Info := SysExcInfo;
  Check((Info.Value = nil) and (Info.TypeName = '') and
    (Info.Traceback = nil), 'exc_info() without an exception');
  try
    BadValue;
  except
    on E: Exception do
    begin
      Check(SysException = E, 'exception()');
      Info := SysExcInfo;
      Check(Info.Value = E, 'exc_info() value');
      CheckStr('ValueError', Info.TypeName, 'exc_info() type');
      Check(Length(Info.Traceback) > 0, 'exc_info() traceback');
    end;
  end;
  Check(SysException = nil, 'no exception any more');

  Msg := '';
  try
    SysExit('text');
  except
    on E: ESystemExit do
    begin
      Msg := ErrorText(E);
      Check(E.HasCode and E.IsText and (E.Text = 'text'), 'exit code');
    end;
  end;
  CheckStr('SystemExit: text', Msg, 'SystemExit');

  CheckStr('Exception ignored in: <obj>'#10 + Printed,
    Unraisable('<obj>', ''), 'unraisable with an object');
  CheckStr('In callback: <obj>'#10 + Printed,
    Unraisable('<obj>', 'In callback'), 'unraisable with both');
  CheckStr('In callback:'#10 + Printed, Unraisable('', 'In callback'),
    'unraisable with a message');
  CheckStr(Printed, Unraisable('', ''), 'unraisable with nothing');
  SysUnraisableHook := @KeepingHook;
  CheckStr('', Unraisable('<obj>', 'msg'), 'another unraisablehook');
  Check((SeenArgs.Exc.TypeName = 'ValueError') and
    (SeenArgs.ErrMsg = 'msg') and (SeenArgs.ObjectRepr = '<obj>'),
    'its arguments');
  SysUnraisableHook := @FailingUnraisable;
  CheckStr('Exception ignored in sys.unraisablehook:'#10'Traceback (most ' +
    'recent call last):'#10'TypeError: in hook'#10, Unraisable('<obj>', ''),
    'an unraisablehook that fails');
  SysUnraisableHook := @SysUnraisableHook0;
end;

{ ---- audit ---- }

type
  TAuditor = class
    Log: string;
    Veto: string;
    procedure Hook(const Event: string; const Args: array of const);
  end;

procedure TAuditor.Hook(const Event: string; const Args: array of const);
var
  I: Integer;
begin
  Log := Log + Event;
  for I := 0 to High(Args) do
    if Args[I].VType = vtInteger then
      Log := Log + ' ' + IntToStr(Args[I].VInteger)
    else if Args[I].VType = vtAnsiString then
      Log := Log + ' ' + string(Args[I].VAnsiString);
  Log := Log + ';';
  if Event = Veto then
    raise EPyValueError.Create('veto');
end;

procedure TestAudit;
var
  A, B: TAuditor;
  Msg, Name: string;
begin
  A := TAuditor.Create;
  B := TAuditor.Create;
  SysAudit('before', []);
  SysAddAuditHook(@A.Hook);
  Name := 'x' + IntToStr(1);
  SysAudit('app.open', [Name, 5]);
  CheckStr('app.open x1 5;', A.Log, 'audit');
  SysAddAuditHook(@B.Hook);
  SysAudit('app.close', []);
  CheckStr('app.open x1 5;sys.addaudithook;app.close;', A.Log,
    'the first hook');
  CheckStr('app.close;', B.Log, 'the second hook');
  A.Veto := 'app.close';
  Msg := '';
  try
    SysAudit('app.close', []);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('ValueError: veto', Msg, 'a hook stops the operation');
  CheckStr('app.close;', B.Log, 'and the hooks after it');
  { a hook that does not want others }
  A.Veto := 'sys.addaudithook';
  B.Log := '';
  SysAddAuditHook(@B.Hook);
  SysAudit('last', []);
  CheckStr('last;', B.Log, 'a hook that was not added');
  { hooks stay until the end, and so do these objects }
  A.Veto := '';
end;

{ ---- recursion ---- }

function Depth(N: Integer): Integer;
begin
  SysEnterRecursiveCall(' in a test');
  try
    if N = 0 then
      Result := 0
    else
      Result := Depth(N - 1) + 1;
  finally
    SysLeaveRecursiveCall;
  end;
end;

procedure TestRecursion;
var
  Msg: string;

  procedure Try1(Limit, N: Integer);
  begin
    Msg := '';
    try
      if Limit <> 0 then
        SysSetRecursionLimit(Limit);
      if N >= 0 then
        Msg := IntToStr(Depth(N));
    except
      on E: Exception do
        Msg := ErrorText(E);
    end;
  end;

begin
  Check(SysGetRecursionLimit = 1000, 'getrecursionlimit');
  Try1(0, 999);
  CheckStr('999', Msg, 'at the limit');
  Try1(0, 1000);
  CheckStr('RecursionError: maximum recursion depth exceeded in a test', Msg,
    'over the limit');
  Try1(0, 999);
  CheckStr('999', Msg, 'the count went back');
  Try1(50, 50);
  Check(Pos('RecursionError', Msg) = 1, 'a lower limit');
  Try1(-1, -1);
  CheckStr('ValueError: recursion limit must be greater or equal than 1',
    Msg, 'a negative limit');
  SysEnterRecursiveCall;
  SysEnterRecursiveCall;
  Try1(2, -1);
  CheckStr('RecursionError: cannot set the recursion limit to 2 at the ' +
    'recursion depth 2: the limit is too low', Msg, 'a limit too low');
  SysLeaveRecursiveCall;
  SysLeaveRecursiveCall;
  SysSetRecursionLimit(1000);
end;

{ ---- memory ---- }

procedure TestMemory;
var
  A, B, C: string;
  I: Integer;
  O: TObject;
  Intf: IInterface;
  Same: Boolean;
begin
  A := 'name' + IntToStr(42);
  B := 'name' + IntToStr(42);
  Check(Pointer(A) <> Pointer(B), 'two strings');
  A := SysIntern(A);
  B := SysIntern(B);
  Check((A = 'name42') and (Pointer(A) = Pointer(B)), 'intern');
  Check(SysIntern('') = '', 'intern of nothing');
  Same := True;
  for I := 1 to 3000 do
  begin
    C := SysIntern('s' + IntToStr(I));
    if C <> 's' + IntToStr(I) then
      Same := False;
  end;
  for I := 1 to 3000 do
  begin
    A := 's' + IntToStr(I);
    B := SysIntern(A);
    C := SysIntern('s' + IntToStr(I));
    if (B <> A) or (Pointer(B) <> Pointer(C)) then
      Same := False;
  end;
  Check(Same, 'many interned strings');

  A := StringOfChar('x', 100);
  Check(SysGetSizeOf(A) = 100 + 1 + 4 * SizeOf(Pointer), 'getsizeof str');
  O := TObject.Create;
  Check(SysGetSizeOf(O) = O.InstanceSize, 'getsizeof object');
  O.Free;
  Check(SysGetRefCount(A) = 2, 'getrefcount str');
  B := A;
  Check(SysGetRefCount(A) = 3, 'getrefcount of two');
  Check(SysGetRefCount('constant') > 1000000, 'getrefcount constant');
  Intf := TInterfacedObject.Create;
  Check(SysGetRefCount(Intf) = 2, 'getrefcount interface');
end;

begin
  if (ParamCount >= 2) and (ParamStr(1) = '--program') then
  begin
    RunProgram(ParamStr(2));
    Exit;
  end;
  TestInfo;
  TestStreams;
  TestExceptions;
  TestRecursion;
  TestMemory;
  TestPrograms;
  TestAudit;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
