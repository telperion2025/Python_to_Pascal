program test_Subprocess;

{ Console test runner for Subprocess. The steps and their answers are in
  subprocess_goldens.inc, which src/subprocess_goldens.py writes from real
  CPython 3.12; the verbs are described there. The child program is this
  program, run with --child: what src/subprocess_child.py does in Python.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF} {$IFDEF WINDOWS}Windows,{$ENDIF}
  SysUtils, PyTypes, PyErrors, PyIO, StringX, Os, Shutil, Tempfile,
  {$IFDEF UNIX}PwdX, GrpX,{$ENDIF} TestKit, ServerKit, Subprocess;

{$I subprocess_goldens.inc}

{ ---- the child ---- }

{$IFDEF UNIX}
function c_getsid(Pid: cint): cint; cdecl; external 'c' name 'getsid';
function c_getpgid(Pid: cint): cint; cdecl; external 'c' name 'getpgid';
{$ENDIF}
{$IFDEF WINDOWS}
function CommandLineToArgvW(lpCmdLine: PWideChar;
  out pNumArgs: Integer): PPWideChar; stdcall; external 'shell32.dll';
{$ENDIF}

function ChildUnescape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '\') and (I < Length(S)) then
    begin
      Inc(I);
      case S[I] of
        'r': Result := Result + #13;
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'x':
          begin
            Result := Result + Chr(StrToInt('$' + System.Copy(S, I + 1, 2)));
            Inc(I, 2);
          end;
      else
        Result := Result + S[I];
      end;
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

procedure ChildWrite(H: THandle; const S: string);
var
  Done, N: Integer;
begin
  Done := 0;
  while Done < Length(S) do
  begin
    N := FileWrite(H, S[Done + 1], Length(S) - Done);
    if N <= 0 then
      Halt(120);
    Inc(Done, N);
  end;
end;

function ChildReadAll: string;
var
  Buf: array[0..65535] of Char;
  N: Integer;
  Part: string;
begin
  Result := '';
  repeat
    N := FileRead(StdInputHandle, Buf, SizeOf(Buf));
    if N > 0 then
    begin
      SetString(Part, PChar(@Buf[0]), N);
      Result := Result + Part;
    end;
  until N <= 0;
end;

function ChildArgs: TStringArray;
{$IFDEF WINDOWS}
var
  Argv: PPWideChar;
  N, I: Integer;
  U: UTF8String;
begin
  Argv := CommandLineToArgvW(GetCommandLineW, N);
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    { the bytes of the UTF-8, not converted to the ANSI code page }
    U := UTF8Encode(UnicodeString(Argv[I]));
    SetString(Result[I], PChar(U), Length(U));
  end;
  LocalFree(HLOCAL(Argv));
end;
{$ELSE}
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ParamCount + 1);
  for I := 0 to ParamCount do
    Result[I] := ParamStr(I);
end;
{$ENDIF}

procedure ChildMain;
var
  A: TStringArray;
  I, J, M: Integer;
  Op, S, C: string;
  {$IFDEF UNIX}
  St: Stat;
  {$ENDIF}
begin
  A := ChildArgs;
  I := 2;
  while I < Length(A) do
  begin
    Op := A[I];
    Inc(I);
    if Op = 'out' then
    begin
      ChildWrite(StdOutputHandle, ChildUnescape(A[I]));
      Inc(I);
    end
    else if Op = 'err' then
    begin
      ChildWrite(StdErrorHandle, ChildUnescape(A[I]));
      Inc(I);
    end
    else if Op = 'rep' then
    begin
      S := '';
      for J := 1 to StrToInt(A[I]) do
        S := S + ChildUnescape(A[I + 1]);
      ChildWrite(StdOutputHandle, S);
      Inc(I, 2);
    end
    else if Op = 'cat' then
      ChildWrite(StdOutputHandle, ChildReadAll)
    else if Op = 'len' then
      ChildWrite(StdOutputHandle, IntToStr(Length(ChildReadAll)))
    else if Op = 'line' then
    begin
      S := '';
      C := ' ';
      while (System.Copy(S, Length(S), 1) <> #10) and
        (FileRead(StdInputHandle, C[1], 1) = 1) do
        S := S + C;
      ChildWrite(StdOutputHandle, S);
    end
    else if Op = 'exit' then
      Halt(StrToInt(A[I]))
    else if Op = 'sleep' then
    begin
      Sleep(StrToInt(A[I]));
      Inc(I);
    end
    else if Op = 'env' then
    begin
      S := '<unset>';
      for J := 1 to GetEnvironmentVariableCount do
        if Pos(A[I] + '=', GetEnvironmentString(J)) = 1 then
          S := System.Copy(GetEnvironmentString(J), Length(A[I]) + 2,
            MaxInt);
      ChildWrite(StdOutputHandle, S);
      Inc(I);
    end
    else if Op = 'cwd' then
      ChildWrite(StdOutputHandle,
        ExtractFileName(ExcludeTrailingPathDelimiter(GetCurrentDir)))
    else if Op = 'args' then
    begin
      S := '';
      for J := I to High(A) do
        S := S + '<' + A[J] + '>';
      ChildWrite(StdOutputHandle, S);
      I := Length(A);
    end
    {$IFDEF UNIX}
    else if Op = 'fd' then
    begin
      if FpFStat(StrToInt(A[I]), St) = 0 then
        ChildWrite(StdOutputHandle, 'open')
      else
        ChildWrite(StdOutputHandle, 'closed');
      Inc(I);
    end
    else if Op = 'umask' then
    begin
      M := FpUmask(0);
      FpUmask(M);
      S := '';
      repeat
        S := Chr(Ord('0') + M mod 8) + S;
        M := M div 8;
      until M = 0;
      ChildWrite(StdOutputHandle, '0o' + S);
    end
    else if Op = 'sid' then
      ChildWrite(StdOutputHandle, KitBool(c_getsid(0) = FpGetpid))
    else if Op = 'pgid' then
      ChildWrite(StdOutputHandle, KitBool(c_getpgid(0) = FpGetpid))
    {$ENDIF}
    else
    begin
      ChildWrite(StdErrorHandle, 'bad op ' + Op);
      Halt(1);
    end;
  end;
  Halt(0);
end;

{ ---- the steps ---- }

function BytesToStr(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    System.Move(B[0], Result[1], Length(B));
end;

function StrToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    System.Move(S[1], Result[0], Length(S));
end;

function PyFormatSettings: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
end;

var
  Exe, Tmp: string;
  P: TPopen;
  OpenedFd: Integer = -1;

procedure Preexec;
begin
  raise Exception.Create('division by zero');
end;

procedure PreexecOk;
begin
end;

function Expand(const S: string): string;
begin
  Result := StringReplace(S, '@tmp', Tmp, [rfReplaceAll]);
  Result := StringReplace(Result, '@fd', IntToStr(OpenedFd), [rfReplaceAll]);
  Result := StringReplace(Result, '@sysroot',
    GetEnvironmentVariable('SystemRoot'), [rfReplaceAll]);
  Result := StringReplace(Result, '@path', StringReplace(
    GetEnvironmentVariable('PATH'), ',', ';', [rfReplaceAll]),
    [rfReplaceAll]);
end;

function Norm(const S: string): string;
begin
  Result := StringReplace(S, PythonReprStr(Exe) + ', ' +
    PythonReprStr('--child'), '''<child>''', [rfReplaceAll]);
  Result := StringReplace(Result, Exe + ' --child', '<child>',
    [rfReplaceAll]);
  Result := StringReplace(Result, PythonReprStr('--child'), '''<script>''',
    [rfReplaceAll]);
  Result := StringReplace(Result, PythonReprStr(Exe), '''<exe>''',
    [rfReplaceAll]);
  Result := StringReplace(Result, Tmp, '<tmp>', [rfReplaceAll]);
end;

function ArgsFrom(const A: TStringArray; First: Integer): TSubprocessArgs;
var
  L: TStringArray;
  I: Integer;
begin
  if (Length(A) = First + 1) and (System.Copy(A[First], 1, 1) = '$') then
    Exit(ArgsOf(StringReplace(Expand(System.Copy(A[First], 2, MaxInt)), '@child',
      Exe + ' --child', [rfReplaceAll])));
  L := nil;
  for I := First to High(A) do
    if A[I] = '@child' then
      L := System.Concat(L, [Exe, '--child'])
    else if A[I] = '@exe' then
      L := System.Concat(L, [Exe])
    else if A[I] = '@script' then
      L := System.Concat(L, ['--child'])
    else
      L := System.Concat(L, [Expand(A[I])]);
  Result := ArgsOf(L);
end;

function SplitList(const S: string): TStringArray;
var
  Rest: string;
  K: Integer;
begin
  Result := nil;
  Rest := S;
  while Rest <> '' do
  begin
    K := Pos(',', Rest + ',');
    if K > 1 then
      Result := System.Concat(Result, [System.Copy(Rest, 1, K - 1)]);
    Rest := System.Copy(Rest, K + 1, MaxInt);
  end;
end;

function OctToInt(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    Result := Result * 8 + Ord(S[I]) - Ord('0');
end;

function ParseOpts(const Text: string): TRunOptions;
var
  Rest, Item, K, V: string;
  Items, L: TStringArray;
  I, J, E: Integer;

  function Std(const V: string): TStdArg;
  begin
    if V = 'pipe' then
      Result := StdPipe
    else if V = 'devnull' then
      Result := StdDevnull
    else if V = 'stdout' then
      Result := StdStdout
    else
      Result := StdNone;
  end;

begin
  Result := RunOptions;
  Items := nil;
  Rest := Text;
  while Rest <> '' do
  begin
    if System.Copy(Rest, 1, 6) = 'input=' then
    begin
      Items := System.Concat(Items, [Rest]);
      Break;
    end;
    J := Pos(';', Rest + ';');
    Items := System.Concat(Items, [System.Copy(Rest, 1, J - 1)]);
    Rest := System.Copy(Rest, J + 1, MaxInt);
  end;
  with Result, Result.Popen do
    for Item in Items do
    begin
      E := Pos('=', Item + '=');
      K := System.Copy(Item, 1, E - 1);
      V := Expand(System.Copy(Item, E + 1, MaxInt));
      if K = 'stdin' then
        Stdin := Std(V)
      else if K = 'stdout' then
        Stdout := Std(V)
      else if K = 'stderr' then
        Stderr := Std(V)
      else if K = 'capture' then
        CaptureOutput := True
      else if K = 'text' then
        Text := tsTrue
      else if K = 'un' then
        UniversalNewlines := tsTrue
      else if K = 'text0' then
        Text := tsFalse
      else if K = 'un0' then
        UniversalNewlines := tsFalse
      else if K = 'encoding' then
      begin
        Encoding := V;
        HasEncoding := True;
      end
      else if K = 'errors' then
      begin
        Errors := V;
        HasErrors := True;
      end
      else if K = 'check' then
        Check := True
      else if K = 'shell' then
        Shell := True
      else if K = 'closefds0' then
        CloseFds := False
      else if K = 'newsession' then
        StartNewSession := True
      else if K = 'restore0' then
        RestoreSignals := False
      else if K = 'timeout' then
      begin
        Timeout := StrToFloat(V, PyFormatSettings);
        HasTimeout := True;
      end
      else if K = 'cwd' then
      begin
        Cwd := V;
        HasCwd := True;
      end
      else if K = 'executable' then
      begin
        if V = '@exe' then
          V := Exe;
        Executable := V;
        HasExecutable := True;
      end
      else if K = 'bufsize' then
        BufSize := StrToInt(V)
      else if K = 'env' then
      begin
        L := SplitList(V);
        HasEnv := True;
        EnvNames := nil;
        EnvValues := nil;
        for I := 0 to High(L) do
        begin
          J := Pos('=', L[I]);
          EnvNames := System.Concat(EnvNames, [System.Copy(L[I], 1, J - 1)]);
          EnvValues := System.Concat(EnvValues, [System.Copy(L[I], J + 1, MaxInt)]);
        end;
      end
      else if K = 'passfds' then
      begin
        L := SplitList(V);
        SetLength(PassFds, Length(L));
        for I := 0 to High(L) do
          PassFds[I] := StrToInt(L[I]);
      end
      else if K = 'extragroups' then
      begin
        L := SplitList(V);
        HasExtraGroups := True;
        for I := 0 to High(L) do
          if TryStrToInt(L[I], J) then
            ExtraGroups := System.Concat(ExtraGroups, [Int64(J)])
          else
            ExtraGroupNames := System.Concat(ExtraGroupNames, [L[I]]);
      end
      else if K = 'pgroup' then
        ProcessGroup := StrToInt(V)
      else if K = 'group' then
      begin
        if TryStrToInt(V, J) then
          Group := J
        else
          GroupName := V;
      end
      else if K = 'user' then
      begin
        if TryStrToInt(V, J) then
          User := J
        else
          UserName := V;
      end
      else if K = 'creationflags' then
        CreationFlags := StrToInt(V)
      else if K = 'umask' then
        Umask := OctToInt(V)
      else if K = 'preexec' then
      begin
        if V = 'ok' then
          PreexecFn := @PreexecOk
        else
          PreexecFn := @Preexec;
      end
      else if K = 'input' then
      begin
        if V = '@big' then
        begin
          V := '';
          for I := 1 to 50000 do
            V := V + 'abcdefghij';
        end;
        Input := V;
        HasInput := True;
      end
      else if K <> '' then
        raise Exception.Create('bad option ' + K);
    end;
end;

function Data(const S: string; IsText: Boolean): string;
begin
  if IsText then
    Result := PythonReprStr(S)
  else
    Result := PythonReprBytes(S);
end;

function DataOrNone(Has: Boolean; const S: string; IsText: Boolean): string;
begin
  if Has then
    Result := Data(S, IsText)
  else
    Result := 'None';
end;

function TypeName(F: TIOBase): string;
begin
  if F = nil then
    Result := 'None'
  else
    Result := System.Copy(F.ClassName, 2, MaxInt);
end;

function Opt(const A: TStringArray; I: Integer): string;
begin
  Result := KitArg(A, I);
end;

function RunTo(const A: TStringArray; Out_: TStdArg): TCompletedProcess;
var
  O: TRunOptions;
begin
  O := ParseOpts(Opt(A, 0));
  O.Popen.Stdout := Out_;
  Result := Run(ArgsFrom(A, 1), O);
end;

function ReadFileBytes(const Path: string): string;
var
  F: TBinaryIOBase;
begin
  F := OpenBinary(Path, 'rb');
  try
    Result := BytesToStr(F.Read);
  finally
    F.Free;
  end;
end;

procedure WriteFileBytes(const Path, S: string);
var
  F: TBinaryIOBase;
begin
  F := OpenBinary(Path, 'wb');
  try
    F.Write(StrToBytes(S));
  finally
    F.Free;
  end;
end;

function DropPopen: TPopen;
begin
  Result := P;
  P := nil;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  R: TCompletedProcess;
  O: TRunOptions;
  C: TCommunicateResult;
  F: TBinaryIOBase;
  Fd: Integer;
  Q: TPopen;
begin
  Result := '';
  if Verb = '' then
    Exit;
  if Verb = 'run' then
  begin
    R := Run(ArgsFrom(A, 1), ParseOpts(Opt(A, 0)));
    try
      Result := R.Repr;
    finally
      R.Free;
    end;
  end
  else if Verb = 'runlen' then
  begin
    R := Run(ArgsFrom(A, 1), ParseOpts(Opt(A, 0)));
    try
      Result := Format('%d %d %s', [R.ReturnCode, Length(R.Stdout),
        PythonReprBytes(System.Copy(R.Stdout, Length(R.Stdout) - 11, 12))]);
    finally
      R.Free;
    end;
  end
  else if Verb = 'call' then
    Result := IntToStr(Call(ArgsFrom(A, 1), ParseOpts(Opt(A, 0))))
  else if Verb = 'check_call' then
    Result := IntToStr(CheckCall(ArgsFrom(A, 1), ParseOpts(Opt(A, 0))))
  else if Verb = 'check_output' then
  begin
    O := ParseOpts(Opt(A, 0));
    Result := CheckOutput(ArgsFrom(A, 1), O);
    if not ((O.Popen.Text = tsTrue) or (O.Popen.UniversalNewlines = tsTrue)
      or O.Popen.HasEncoding or O.Popen.HasErrors) then
      Result := PythonReprBytes(Result);
  end
  else if Verb = 'tofile' then
  begin
    F := OpenBinary(Tmp + PathDelim + 'out.bin', 'wb');
    try
      RunTo(A, StdFile(F)).Free;
    finally
      F.Free;
    end;
    Result := PythonReprBytes(ReadFileBytes(Tmp + PathDelim + 'out.bin'));
  end
  else if Verb = 'fdout' then
  begin
    Fd := OsOpen(Tmp + PathDelim + 'out.bin', O_WRONLY or O_CREAT or
      O_TRUNC, $1A4);
    try
      RunTo(A, StdFd(Fd)).Free;
    finally
      OsClose(Fd);
    end;
    Result := PythonReprBytes(ReadFileBytes(Tmp + PathDelim + 'out.bin'));
  end
  else if Verb = 'infile' then
  begin
    WriteFileBytes(Tmp + PathDelim + 'in.bin', Opt(A, 0));
    F := OpenBinary(Tmp + PathDelim + 'in.bin', 'rb');
    try
      O := RunOptions;
      O.Popen.Stdin := StdFile(F);
      O.Popen.Stdout := StdPipe;
      R := Run(ArgsFrom(A, 1), O);
      try
        Result := PythonReprBytes(R.Stdout);
      finally
        R.Free;
      end;
    finally
      F.Free;
    end;
  end
  else if Verb = 'openfd' then
  begin
    { a number that is free in both programs; dup2() makes it inheritable }
    Fd := OsOpen(OsDevNull, O_RDONLY);
    OpenedFd := OsDup2(Fd, 50);
    OsClose(Fd);
  end
  else if Verb = 'closefd' then
  begin
    OsClose(OpenedFd);
    OpenedFd := -1;
  end
  else if Verb = 'mkfile' then
    WriteFileBytes(Tmp + PathDelim + Opt(A, 0), Opt(A, 1))
  else if Verb = 'mkdir' then
    OsMkdir(Tmp + PathDelim + Opt(A, 0))
  else if Verb = 'popen' then
  begin
    FreeAndNil(P);
    P := TPopen.Create(ArgsFrom(A, 1), ParseOpts(Opt(A, 0)).Popen);
  end
  else if P = nil then
    raise EPyAttributeError.CreateFmt(
      '''NoneType'' object has no attribute ''%s''', [Verb])
  else if Verb = 'repr' then
    Result := P.Repr
  else if Verb = 'args' then
    Result := ArgsStr(P.Args)
  else if Verb = 'pid' then
    Result := KitBool(P.Pid > 0)
  else if Verb = 'communicate' then
  begin
    O := ParseOpts(Opt(A, 0));
    C := P.Communicate(O.Input, O.HasInput, O.Timeout, O.HasTimeout);
    Result := '(' + DataOrNone(C.HasStdout, C.Stdout, P.TextMode) + ', ' +
      DataOrNone(C.HasStderr, C.Stderr, P.TextMode) + ')';
  end
  else if (Verb = 'poll') or (Verb = 'returncode') then
  begin
    if Verb = 'poll' then
      P.Poll;
    if P.HasReturnCode then
      Result := IntToStr(P.ReturnCode)
    else
      Result := 'None';
  end
  else if Verb = 'wait' then
  begin
    if Length(A) > 0 then
      Result := IntToStr(P.Wait(StrToFloat(A[0], PyFormatSettings)))
    else
      Result := IntToStr(P.Wait);
  end
  else if Verb = 'streams' then
    Result := TypeName(P.Stdin) + ' ' + TypeName(P.Stdout) + ' ' +
      TypeName(P.Stderr)
  else if Verb = 'write' then
  begin
    if P.Stdin is TTextIOBase then
      TTextIOBase(P.Stdin).Write(Opt(A, 0))
    else
      TBinaryIOBase(P.Stdin).Write(StrToBytes(Opt(A, 0)));
    P.Stdin.Flush;
  end
  else if Verb = 'closein' then
    P.Stdin.Close
  else if (Verb = 'read') or (Verb = 'readerr') or (Verb = 'readline') then
  begin
    if Verb = 'readerr' then
      F := TBinaryIOBase(P.Stderr)
    else
      F := TBinaryIOBase(P.Stdout);
    if TIOBase(F) is TTextIOBase then
    begin
      if Verb = 'readline' then
        Result := TTextIOBase(TIOBase(F)).ReadLine
      else
        Result := TTextIOBase(TIOBase(F)).Read;
    end
    else if Verb = 'readline' then
      Result := PythonReprBytes(BytesToStr(F.ReadLine))
    else
      Result := PythonReprBytes(BytesToStr(F.Read));
  end
  else if Verb = 'kill' then
    P.Kill
  else if Verb = 'terminate' then
    P.Terminate
  else if Verb = 'signal' then
    P.SendSignal(StrToInt(Opt(A, 0)))
  else if (Verb = 'exit') or (Verb = 'close') then
  begin
    Q := DropPopen;
    try
      Q.ExitContext;
      if Verb = 'exit' then
        Result := IntToStr(Q.ReturnCode);
    finally
      Q.Free;
    end;
  end
  else
    raise Exception.Create('bad verb ' + Verb);
end;

function Handler(const Verb: string; const A: TStringArray): string;
var
  E: Exception;
  S: TStatusOutput;
begin
  if Verb = 'list2cmdline' then
    Result := List2Cmdline(A)
  else if Verb = 'getstatusoutput' then
  begin
    S := GetStatusOutput(StringReplace(A[0], '@child', Exe + ' --child',
      [rfReplaceAll]));
    Result := Format('(%d, %s)', [S.ExitCode, PythonReprStr(S.Output)]);
  end
  else if Verb = 'getoutput' then
    Result := GetOutput(StringReplace(A[0], '@child', Exe + ' --child',
      [rfReplaceAll]))
  else if Verb = 'cperror' then
  begin
    E := ECalledProcessError.CreateOutput(StrToInt(A[0]),
      ArgsOf(['prog', 'x']), Length(A) > 1, KitArg(A, 1), False, '', True);
    try
      with ECalledProcessError(E) do
        Result := Format('%s | %d %s %s', [Message, ReturnCode,
          DataOrNone(HasOutput, Output, True),
          DataOrNone(HasOutput, Output, True)]);
    finally
      E.Free;
    end;
  end
  else if Verb = 'texpired' then
  begin
    E := ETimeoutExpired.Create(ArgsOf('prog x'),
      StrToFloat(A[0], PyFormatSettings));
    try
      with ETimeoutExpired(E) do
        Result := Format('%s | %s %s', [Message,
          DataOrNone(HasOutput, Output, IsText),
          DataOrNone(HasStderr, Stderr, IsText)]);
    finally
      E.Free;
    end;
  end
  else
    Result := Handle(Verb, A);
  Result := Norm(Result);
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is ECalledProcessError then
    with ECalledProcessError(E) do
      Result := 'CalledProcessError: ' + Message + ' output=' +
        DataOrNone(HasOutput, Output, IsText) + ' stderr=' +
        DataOrNone(HasStderr, Stderr, IsText)
  else if E is ETimeoutExpired then
    with ETimeoutExpired(E) do
      Result := 'TimeoutExpired: ' + Message + ' output=' +
        DataOrNone(HasOutput, Output, IsText) + ' stderr=' +
        DataOrNone(HasStderr, Stderr, IsText)
  else if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message;
  Result := Norm(Result);
end;

{$IFDEF UNIX}
{ the user and the group of this program by their names: what a child runs
  as needs no rights then; the extra groups need those of root }
procedure TestNames;
var
  O: TRunOptions;
  R: TCompletedProcess;
begin
  O := Subprocess.RunOptions;
  O.CaptureOutput := True;
  O.Popen.UserName := PwdX.GetPwUid(FpGetUid).PwName;
  O.Popen.GroupName := GrpX.GetGrGid(FpGetGid).GrName;
  R := Subprocess.Run(Subprocess.ArgsOf(['sh', '-c', 'id -u; id -g']), O);
  CheckStr(IntToStr(FpGetUid) + #10 + IntToStr(FpGetGid) + #10, R.Stdout,
    'user and group by name');
  if FpGetUid <> 0 then
    Exit;
  O := Subprocess.RunOptions;
  O.CaptureOutput := True;
  O.Popen.HasExtraGroups := True;
  O.Popen.ExtraGroups := [4000000];
  O.Popen.ExtraGroupNames := [GrpX.GetGrAll[1].GrName];
  R := Subprocess.Run(Subprocess.ArgsOf(['id', '-G']), O);
  CheckStr('0 ' + IntToStr(GrpX.GetGrAll[1].GrGid) +
    ' 4000000'#10, R.Stdout,
    'extra groups by name');
end;
{$ENDIF}

begin
  if ParamStr(1) = '--child' then
    ChildMain;
  Exe := ExpandFileName(ParamStr(0));
  Tmp := Mkdtemp;
  try
    KitRun(STEPS, @Handler, @ErrorText);
    {$IFDEF UNIX}
    TestNames;
    {$ENDIF}
  finally
    FreeAndNil(P);
    RmTree(Tmp, True);
  end;
  Halt(TestFinish);
end.
