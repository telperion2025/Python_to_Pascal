{ windows_utils.py and windows_events.py: the child processes of the
  proactor loop of Windows. TWinPopen is windows_utils.Popen, and
  _WindowsSubprocessTransport is windows_events._WindowsSubprocessTransport
  with base_subprocess.BaseSubprocessTransport from net_process.inc.

  Deviations from the Python source:
  - The child is started by TPopen of unit Subprocess, which does what
    subprocess.Popen does on Windows: list2cmdline, cmd.exe for the
    shell, the handle list, the environment and the working directory.
    TWinPopen only makes the overlapped pipes and hands the ends over,
    as windows_utils.Popen does with msvcrt.open_osfhandle.
  - The ends of the pipes are handles here, where Python wraps them in
    descriptors of the C runtime and PipeHandle objects. A descriptor of
    the C runtime is made only to hand an end to TPopen, and is closed
    after the start, whether it worked or not, as the finally of
    windows_utils.Popen does.
  - A plain number in stdin, stdout or stderr is a handle here, as
    everywhere in this unit on Windows, where Python has a descriptor of
    the C runtime. It is duplicated, so that the caller keeps his handle.
  - The return code is an Integer here, where Python has a DWORD: a code
    above MaxInt, like 3221225786, becomes negative.
  - The done callback of the wait calls _process_exited directly, as
    Python does, and not through the loop once more.
  - StartNewSession is ignored, as in Python on Windows, and bufsize is 0. }

{$IFDEF WINDOWS}

const
  { DUPLICATE_SAME_ACCESS }
  DUPLICATE_SAME_ACCESS_ = 2;

{ the Windows and C runtime functions that the other units do not give
  out; c_CloseHandle and c_WaitForSingleObject come from net_proactor.inc }
function c_GetCurrentProcess: THandle; stdcall;
  external 'kernel32.dll' name 'GetCurrentProcess';
function c_DuplicateHandle(SourceProcess, Source, TargetProcess: THandle;
  Target: Pointer; DesiredAccess: LongWord; Inherit: LongBool;
  Options: LongWord): LongBool; stdcall;
  external 'kernel32.dll' name 'DuplicateHandle';
function crt_open_osfhandle(Handle: PtrInt; Flags: LongInt): Integer;
  cdecl; external 'msvcrt.dll' name '_open_osfhandle';
function crt_close(Fd: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_close';

{ msvcrt.open_osfhandle: a descriptor of the C runtime for a handle }
function OpenOsfHandle(H: THandle): Integer;
begin
  Result := crt_open_osfhandle(PtrInt(H), 0);
  if Result = -1 then
    raise PyOSError(9);
end;

type
  { windows_utils.Popen: a TPopen with overlapped pipes }
  TWinPopen = class
  public
    Proc: Subprocess.TPopen;
    { the ends of this process, -1 for None; they are handles }
    Pipes: array[0..2] of Integer;
    constructor Create(const Args: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions);
    destructor Destroy; override;
  end;

  { _WindowsSubprocessTransport }
  _WindowsSubprocessTransport = class(BaseSubprocessTransport)
  private
    FProc: Subprocess.TPopen;
    FWaitFut: IAsyncFuture;
    { the done callback of the wait }
    procedure ProcExited(const Fut: IAsyncFuture);
  protected
    procedure StartProc(const Args: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions); override;
    procedure WatchChild; override;
    procedure KillProc; override;
    procedure DoSignal(Signum: Integer); override;
    procedure ReapNow; override;
    procedure LogKill; override;
  public
    destructor Destroy; override;
    procedure Terminate; override;
    procedure Kill; override;
  end;

constructor TWinPopen.Create(const Args: TStringArray; Shell: Boolean;
  const Opt: TAsyncProcOptions);
var
  O: Subprocess.TPopenOptions;
  A: Subprocess.TSubprocessArgs;
  Std: array[0..2] of Subprocess.TStdArg;
  { the descriptors of the C runtime for the ends of the child }
  ChildFd: array[0..2] of Integer;
  Modes: array[0..2] of Integer;
  R, W, I, P: Integer;
  H, Dup: THandle;
  S: string;
begin
  Proc := nil;
  for I := 0 to 2 do
  begin
    Pipes[I] := -1;
    ChildFd[I] := -1;
  end;
  if Args = nil then
    { the text of the error that args[0] gives in Python }
    raise EPyIndexError.Create('list index out of range');
  Modes[0] := Opt.Stdin;
  Modes[1] := Opt.Stdout;
  Modes[2] := Opt.Stderr;
  try
    try
      for I := 0 to 2 do
        case Modes[I] of
          ASYNC_INHERIT:
            Std[I] := Subprocess.StdNone;
          ASYNC_PIPE:
            if I = 0 then
            begin
              { the child reads, this process writes }
              AsyncWinPipe(R, W, False, True, True);
              Pipes[0] := W;
              ChildFd[0] := OpenOsfHandle(THandle(R));
              Std[0] := Subprocess.StdFd(ChildFd[0]);
            end
            else
            begin
              { the child writes, this process reads }
              AsyncWinPipe(R, W, True, False, False);
              Pipes[I] := R;
              ChildFd[I] := OpenOsfHandle(THandle(W));
              Std[I] := Subprocess.StdFd(ChildFd[I]);
            end;
          ASYNC_DEVNULL:
            Std[I] := Subprocess.StdDevnull;
          ASYNC_STDOUT:
            begin
              if I <> 2 then
                raise EPyValueError.Create(
                  'STDOUT can only be used for stderr');
              { the same end as stdout }
              Std[2] := Std[1];
            end;
        else
          { a handle of the caller, which keeps it }
          if Modes[I] < 0 then
            raise EPyValueError.Create('invalid file descriptor');
          H := THandle(Modes[I]);
          if not c_DuplicateHandle(c_GetCurrentProcess, H,
            c_GetCurrentProcess, @Dup, 0, False, DUPLICATE_SAME_ACCESS_)
            then
            raise PyErrors.PyLastOSError;
          ChildFd[I] := OpenOsfHandle(Dup);
          Std[I] := Subprocess.StdFd(ChildFd[I]);
        end;
      O := Subprocess.PopenOptions;
      O.BufSize := 0;
      O.Stdin := Std[0];
      O.Stdout := Std[1];
      O.Stderr := Std[2];
      O.Shell := Shell;
      if Opt.Cwd <> '' then
      begin
        O.Cwd := Opt.Cwd;
        O.HasCwd := True;
      end;
      if Opt.UseEnv then
      begin
        { NAME=value becomes a name and a value }
        SetLength(O.EnvNames, Length(Opt.Env));
        SetLength(O.EnvValues, Length(Opt.Env));
        for I := 0 to High(Opt.Env) do
        begin
          S := Opt.Env[I];
          P := Pos('=', S);
          if P = 0 then
            raise EPyValueError.Create('illegal environment variable name');
          O.EnvNames[I] := Copy(S, 1, P - 1);
          O.EnvValues[I] := Copy(S, P + 1, MaxInt);
        end;
        O.HasEnv := True;
      end;
      if Shell then
        { the command as one text, as subprocess.shell does }
        A := Subprocess.ArgsOf(Args[0])
      else
        A := Subprocess.ArgsOf(Args);
      Proc := Subprocess.TPopen.Create(A, O);
    except
      { the ends of this process are closed when the start fails, as the
        except of windows_utils.Popen does }
      for I := 0 to 2 do
        if Pipes[I] >= 0 then
        begin
          c_CloseHandle(THandle(Pipes[I]));
          Pipes[I] := -1;
        end;
      raise;
    end;
  finally
    { the ends of the child are closed after the start, whether it worked
      or not, as the finally of windows_utils.Popen does; closing the
      descriptor closes the handle with it }
    for I := 0 to 2 do
      if ChildFd[I] >= 0 then
      begin
        crt_close(ChildFd[I]);
        ChildFd[I] := -1;
      end;
  end;
end;

destructor TWinPopen.Destroy;
var
  I: Integer;
begin
  { what the transport did not take out }
  Proc.Free;
  for I := 0 to 2 do
    if Pipes[I] >= 0 then
      c_CloseHandle(THandle(Pipes[I]));
  inherited Destroy;
end;

{ _start }
procedure _WindowsSubprocessTransport.StartProc(const Args: TStringArray;
  Shell: Boolean; const Opt: TAsyncProcOptions);
var
  P: TWinPopen;
  I: Integer;
begin
  P := TWinPopen.Create(Args, Shell, Opt);
  try
    FProc := P.Proc;
    P.Proc := nil;         { the transport frees it }
    FPid := FProc.Pid;
    for I := 0 to 2 do
    begin
      FFds[I] := P.Pipes[I];
      P.Pipes[I] := -1;
      FHasPipe[I] := FFds[I] >= 0;
    end;
  finally
    P.Free;
  end;
end;

procedure _WindowsSubprocessTransport.WatchChild;
var
  F: IAsyncFuture;
begin
  { the handle of the process is signaled when the child has ended }
  F := ProactorOf(TAsyncProactorLoop(FLoop)).WaitForHandle(FProc.Handle,
    ASYNC_NONE);
  FWaitFut := F;
  { the callable keeps the transport alive while the wait runs }
  F.AddCallable(TAsyncMethodCallable.Create(@ProcExited,
    '_WindowsSubprocessTransport._start.<locals>.callback',
    Self as IAsyncTransport));
end;

{ the done callback of the wait; it calls _process_exited directly, as
  Python does }
procedure _WindowsSubprocessTransport.ProcExited(const Fut: IAsyncFuture);
begin
  if FReaped or (FLoop = nil) then
    Exit;
  FReaped := True;
  FWaitFut := nil;
  { the handle is signaled, so the child has ended }
  if FProc.Poll then
    FReturnCode := Integer(FProc.ReturnCode);
  Exited(Fut);
end;

procedure _WindowsSubprocessTransport.KillProc;
begin
  if FProc <> nil then
    FProc.Kill;
end;

procedure _WindowsSubprocessTransport.DoSignal(Signum: Integer);
begin
  FProc.SendSignal(Signum);
end;

{ Abandon: the loop is gone }
procedure _WindowsSubprocessTransport.ReapNow;
begin
  if not FReaped and (FPid > 0) and (FProc <> nil) then
  begin
    KillProc;
    { the handle is signaled when the child has ended, and the wait of
      the proactor is over then }
    c_WaitForSingleObject(FProc.Handle, INFINITE_);
    FReaped := True;
  end;
  if FWaitFut <> nil then
  begin
    { take the wait out of the proactor before the handle of the process
      is closed, as the Close of the proactor would do }
    FWaitFut.Cancel;
    FWaitFut := nil;
  end;
end;

{ tells in debug mode that a child is killed that still runs }
procedure _WindowsSubprocessTransport.LogKill;
begin
  if FReaped or FHasCode or (FPid <= 0) or (FLoop = nil) or
    not FLoop.Debug then
    Exit;
  { look whether it has ended }
  if (FProc <> nil) and not FProc.Poll then
    LogWarning('Close running child process: kill ' + Repr);
end;

destructor _WindowsSubprocessTransport.Destroy;
var
  I: Integer;
begin
  if not FClosed and (FPid > 0) then
    WarnUnclosed('unclosed transport ' + Repr);
  { __del__: an unclosed child is killed }
  if not FClosed and not FReaped and (FPid > 0) then
    KillProc;
  FWaitFut := nil;
  for I := 0 to 2 do
    if FFds[I] >= 0 then
    begin
      c_CloseHandle(THandle(FFds[I]));
      FFds[I] := -1;
    end;
  { TPopen.Destroy closes the handle of the process }
  FProc.Free;
  FProc := nil;
  inherited Destroy;
end;

procedure _WindowsSubprocessTransport.Terminate;
begin
  CheckProc;
  if FReaped then
    Exit;
  FProc.Terminate;
end;

procedure _WindowsSubprocessTransport.Kill;
begin
  CheckProc;
  if FReaped then
    Exit;
  FProc.Kill;
end;

{ ---- the methods of TAsyncProactorLoop ---- }

{ the transport of a child process }
function TAsyncProactorLoop.MakeProcessTransport(
  const Protocol: IAsyncProtocol; const List: TStringArray; Shell: Boolean;
  const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture;
  const Name: string): IAsyncProcessTransport;
begin
  Result := _WindowsSubprocessTransport.CreateProcess(Self, Protocol, List,
    Shell, Opt, Waiter, Name);
end;

procedure TAsyncProactorLoop.SubprocessExec(const Factory: IAsyncFactory;
  const Args: array of string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
var
  List: TStringArray;
  I: Integer;
begin
  Transport := nil;
  Protocol := Factory.Make;
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Transport := StartLogged(Protocol, List, False, Opt, 'execute program ',
    List[0]);
end;

procedure TAsyncProactorLoop.SubprocessShell(const Factory: IAsyncFactory;
  const Cmd: string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
var
  List: TStringArray;
begin
  { as shell=True does: the command as one text }
  List := nil;
  SetLength(List, 1);
  List[0] := Cmd;
  Transport := nil;
  Protocol := Factory.Make;
  Transport := StartLogged(Protocol, List, True, Opt, 'run shell command ',
    Cmd);
end;

{$ENDIF}
