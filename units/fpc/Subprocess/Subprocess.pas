unit Subprocess;

{ Subprocess - Free Pascal port of Python's subprocess module.

  Translated from CPython 3.12 Lib/subprocess.py, with the child side of
  Modules/_posixsubprocess.c (fork_exec and child_exec) and what
  Modules/_winapi.c does for CreateProcess (the environment block, the
  attribute list of inherited handles). POSIX and Windows, as in Python.

  Adaptations:
  - Python's keyword arguments are the records TPopenOptions and
    TRunOptions; PopenOptions and RunOptions give the defaults. None is a
    Has... flag beside a value, or -1 where Python's default is -1.
  - args is a TSubprocessArgs: a str or a list of str. bytes and path-like
    args are not offered.
  - stdin, stdout and stderr are TStdArg: StdNone, StdPipe, StdStdout,
    StdDevnull, StdFd (an fd of Os, the C runtime's on Windows, as in
    Python) and StdFile (a stream of PyIO, by its Fileno).
  - Bytes and str are both strings: in text mode, what goes in is UTF-8
    text and what comes out is decoded to UTF-8 text; else they are the
    bytes. TCompletedProcess, ECalledProcessError and ETimeoutExpired know
    which, for their repr.
  - user and group are the id, or the name in UserName and GroupName ('' for
    none); extra_groups are the ids of ExtraGroups and after them the names
    of ExtraGroupNames, with HasExtraGroups. preexec_fn is a procedure,
    called in the child after fork().
  - POSIX: fork(), never vfork() or posix_spawn(); the child then does what
    child_exec does with system calls of libc only. Where close_range()
    fails, the descriptors are closed one by one up to the limit; the
    listing of /proc/self/fd is not read.
  - The objects that __del__ puts on _active to reap later are their pids
    here: a TPopen freed while its child runs leaves the pid, which the
    next TPopen reaps when the child has ended.
  - A program with this unit ignores SIGPIPE, as a Python process does
    (the initialization sets SIG_IGN where the action is SIG_DFL);
    restore_signals gives the child SIG_DFL again.
  - _text_encoding() is PyIO's DefaultEncoding (locale.getencoding()); the
    EncodingWarning is not there, nor is KeyboardInterrupt handling.
  - The audit event subprocess.Popen has the environment as the repr() of
    its dict.
  - check_output(input=None) cannot be told from no input: the empty
    input it gives in that case is not given.
  - Timeouts are Doubles, shown as Python shows a float: 5 seconds is
    '5.0', where Python shows an int as '5'.
  - Windows: STARTUPINFO is the record TStartupInfo, its handle_list an
    array. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} {$IFDEF WINDOWS} Windows, {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO;

const
  PIPE = -1;
  STDOUT = -2;
  DEVNULL = -3;

  {$IFDEF WINDOWS}
  CREATE_NEW_CONSOLE = $00000010;
  CREATE_NEW_PROCESS_GROUP = $00000200;
  STD_INPUT_HANDLE = LongWord(-10);
  STD_OUTPUT_HANDLE = LongWord(-11);
  STD_ERROR_HANDLE = LongWord(-12);
  SW_HIDE = 0;
  STARTF_USESTDHANDLES = $00000100;
  STARTF_USESHOWWINDOW = $00000001;
  ABOVE_NORMAL_PRIORITY_CLASS = $00008000;
  BELOW_NORMAL_PRIORITY_CLASS = $00004000;
  HIGH_PRIORITY_CLASS = $00000080;
  IDLE_PRIORITY_CLASS = $00000040;
  NORMAL_PRIORITY_CLASS = $00000020;
  REALTIME_PRIORITY_CLASS = $00000100;
  CREATE_NO_WINDOW = $08000000;
  DETACHED_PROCESS = $00000008;
  CREATE_DEFAULT_ERROR_MODE = $04000000;
  CREATE_BREAKAWAY_FROM_JOB = $01000000;
  {$ENDIF}

type
  { a str or a list of str }
  TSubprocessArgs = record
    IsText: Boolean;
    Text: string;
    List: TStringArray;
  end;

  { SubprocessError }
  ESubprocessError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { CalledProcessError: Output is its stdout too }
  ECalledProcessError = class(ESubprocessError)
  public
    ReturnCode: Int64;
    Cmd: TSubprocessArgs;
    Output, Stderr: string;
    HasOutput, HasStderr: Boolean;
    { whether Output and Stderr are str, for their repr }
    IsText: Boolean;
    constructor Create(AReturnCode: Int64; const ACmd: TSubprocessArgs);
    constructor CreateOutput(AReturnCode: Int64; const ACmd: TSubprocessArgs;
      AHasOutput: Boolean; const AOutput: string; AHasStderr: Boolean;
      const AStderr: string; AIsText: Boolean);
    function PyName: string; override;
  end;

  { TimeoutExpired }
  ETimeoutExpired = class(ESubprocessError)
  public
    Cmd: TSubprocessArgs;
    Timeout: Double;
    Output, Stderr: string;
    HasOutput, HasStderr: Boolean;
    IsText: Boolean;
    constructor Create(const ACmd: TSubprocessArgs; ATimeout: Double);
    constructor CreateOutput(const ACmd: TSubprocessArgs; ATimeout: Double;
      AHasOutput: Boolean; const AOutput: string; AHasStderr: Boolean;
      const AStderr: string);
    function PyName: string; override;
  end;

  TStdKind = (skNone, skPipe, skStdout, skDevnull, skFd, skFile);

  { the stdin, stdout and stderr arguments }
  TStdArg = record
    Kind: TStdKind;
    Fd: PtrInt;
    FileObj: TIOBase;
  end;

  { yes, no, or None (unset) }
  TTriState = (tsNone, tsFalse, tsTrue);

  TPreexecFn = procedure;

  {$IFDEF WINDOWS}
  { STARTUPINFO }
  TStartupInfo = record
    dwFlags: LongWord;
    hStdInput, hStdOutput, hStdError: THandle;
    HasStdInput, HasStdOutput, HasStdError: Boolean;
    wShowWindow: Word;
    { lpAttributeList['handle_list'] }
    HandleList: array of THandle;
  end;
  {$ENDIF}

  { the keyword arguments of Popen }
  TPopenOptions = record
    BufSize: Integer;
    Executable: string;
    HasExecutable: Boolean;
    Stdin, Stdout, Stderr: TStdArg;
    PreexecFn: TPreexecFn;
    CloseFds: Boolean;
    Shell: Boolean;
    Cwd: string;
    HasCwd: Boolean;
    { env: names and values; HasEnv False for None }
    EnvNames, EnvValues: TStringArray;
    HasEnv: Boolean;
    UniversalNewlines: TTriState;
    {$IFDEF WINDOWS}
    StartupInfo: TStartupInfo;
    HasStartupInfo: Boolean;
    {$ENDIF}
    CreationFlags: LongWord;
    RestoreSignals: Boolean;
    StartNewSession: Boolean;
    PassFds: array of Integer;
    { -1 for None }
    User, Group: Int64;
    { the name in place of the id }
    UserName, GroupName: string;
    ExtraGroups: array of Int64;
    ExtraGroupNames: array of string;
    HasExtraGroups: Boolean;
    Encoding, Errors: string;
    HasEncoding, HasErrors: Boolean;
    Text: TTriState;
    Umask: Integer;
    PipeSize: Integer;
    { -1 for None }
    ProcessGroup: Integer;
  end;

  { the keyword arguments of run(), call() and check_output() }
  TRunOptions = record
    Popen: TPopenOptions;
    Input: string;
    HasInput: Boolean;
    CaptureOutput: Boolean;
    Timeout: Double;
    HasTimeout: Boolean;
    Check: Boolean;
  end;

  { what communicate() returns: None where Has... is False }
  TCommunicateResult = record
    Stdout, Stderr: string;
    HasStdout, HasStderr: Boolean;
  end;

  { CompletedProcess }
  TCompletedProcess = class
  public
    Args: TSubprocessArgs;
    ReturnCode: Int64;
    Stdout, Stderr: string;
    HasStdout, HasStderr: Boolean;
    IsText: Boolean;
    constructor Create(const AArgs: TSubprocessArgs; AReturnCode: Int64);
    function Repr: string;
    { raise CalledProcessError if the exit code is non-zero }
    procedure CheckReturnCode;
  end;

  { Popen: execute a child program in a new process }
  TPopen = class
  private
    FArgs: TSubprocessArgs;
    FStdin, FStdout, FStderr: TIOBase;
    FPid: Integer;
    FReturnCode: Int64;
    FHasReturnCode: Boolean;
    FEncoding, FErrors: string;
    FPipeSize: Integer;
    FTextMode: Boolean;
    FChildCreated: Boolean;
    FClosedChildPipeFds: Boolean;
    FCommunicationStarted: Boolean;
    FWaitpidLock: TRTLCriticalSection;
    FInput: RawByteString;
    FHasInput: Boolean;
    FInputOffset: Integer;
    FDevnull: Integer;
    FHasDevnull: Boolean;
    FOutBuff, FErrBuff: RawByteString;
    { whether a chunk was read, the empty one at end-of-file too }
    FOutChunks, FErrChunks: Boolean;
    FOutStarted, FErrStarted: Boolean;
    {$IFDEF WINDOWS}
    FHandle: THandle;
    FStdoutThread, FStderrThread: TObject;
    {$ENDIF}
    function GetDevnull: Integer;
    procedure StdinWrite(const Input: RawByteString; HasInput: Boolean);
    function RemainingTime(EndTime: Double; HasEnd: Boolean): Double;
    procedure CheckTimeout(EndTime: Double; HasEnd: Boolean;
      OrigTimeout: Double; SkipCheckAndRaise: Boolean = False);
    function TranslateNewlines(const Data: RawByteString;
      const Encoding, Errors: string): string;
    procedure ClosePipeFds(P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead,
      ErrWrite: PtrInt);
    procedure GetHandles(const AStdin, AStdout, AStderr: TStdArg;
      out P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt);
    procedure ExecuteChild(const Opt: TPopenOptions; P2CRead, P2CWrite,
      C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt; Gid: Int64;
      const Gids: array of Int64; HasGids: Boolean; Uid: Int64);
    function InternalPoll(HasDeadState: Boolean = False;
      DeadState: Int64 = 0): Boolean;
    function DoWait(HasTimeout: Boolean; Timeout: Double): Int64;
    function DoCommunicate(const Input: string; HasInput: Boolean;
      EndTime: Double; HasEnd: Boolean; OrigTimeout: Double):
      TCommunicateResult;
    {$IFDEF UNIX}
    procedure HandleExitStatus(Sts: Integer);
    procedure TryWait(WaitFlags: Integer; out Pid, Sts: Integer);
    procedure SaveInput(const Input: string; HasInput: Boolean);
    {$ENDIF}
    procedure CloseStream(var F: TIOBase);
    procedure WriteStream(F: TIOBase; const Data: string);
    function ReadStream(F: TIOBase): string;
  public
    constructor Create(const AArgs: TSubprocessArgs;
      const Opt: TPopenOptions); overload;
    constructor Create(const AArgs: array of string); overload;
    constructor Create(const AArgs: array of string;
      const Opt: TPopenOptions); overload;
    { __del__: frees the streams, and leaves a running child to be reaped }
    destructor Destroy; override;
    function Repr: string;
    { __exit__ of a with block: closes the pipes and waits }
    procedure ExitContext;
    { Interact with process: send data to stdin and close it, read data
      from stdout and stderr until end-of-file, wait for the process to
      terminate. }
    function Communicate: TCommunicateResult; overload;
    function Communicate(const Input: string): TCommunicateResult; overload;
    function Communicate(const Input: string; HasInput: Boolean;
      Timeout: Double; HasTimeout: Boolean): TCommunicateResult; overload;
    { Check if child process has terminated; ReturnCode when True }
    function Poll: Boolean;
    { Wait for child process to terminate; returns ReturnCode }
    function Wait: Int64; overload;
    function Wait(Timeout: Double): Int64; overload;
    { Send a signal to the process. }
    procedure SendSignal(Sig: Integer);
    { Terminate the process with SIGTERM (TerminateProcess on Windows) }
    procedure Terminate;
    { Kill the process with SIGKILL (TerminateProcess on Windows) }
    procedure Kill;
    property Args: TSubprocessArgs read FArgs;
    { nil for None; a TBinaryIOBase, or a TTextIOWrapper in text mode }
    property Stdin: TIOBase read FStdin;
    property Stdout: TIOBase read FStdout;
    property Stderr: TIOBase read FStderr;
    property Pid: Integer read FPid;
    {$IFDEF WINDOWS}
    { the handle of the process, for a wait }
    property Handle: THandle read FHandle;
    {$ENDIF}
    property ReturnCode: Int64 read FReturnCode;
    { False for a returncode of None }
    property HasReturnCode: Boolean read FHasReturnCode;
    property Encoding: string read FEncoding;
    property Errors: string read FErrors;
    property PipeSize: Integer read FPipeSize;
    property TextMode: Boolean read FTextMode write FTextMode;
    property UniversalNewlines: Boolean read FTextMode write FTextMode;
  end;

  TStatusOutput = record
    ExitCode: Int64;
    Output: string;
  end;

function ArgsOf(const S: string): TSubprocessArgs; overload;
function ArgsOf(const L: array of string): TSubprocessArgs; overload;
{ repr(args) and str(args) }
function ArgsRepr(const A: TSubprocessArgs): string;
function ArgsStr(const A: TSubprocessArgs): string;

function StdNone: TStdArg;
function StdPipe: TStdArg;
function StdStdout: TStdArg;
function StdDevnull: TStdArg;
function StdFd(Fd: PtrInt): TStdArg;
function StdFile(F: TIOBase): TStdArg;

function PopenOptions: TPopenOptions;
function RunOptions: TRunOptions;

{ Run command with arguments. Wait for command to complete or timeout,
  then return the returncode attribute. }
function Call(const AArgs: TSubprocessArgs; const Opt: TRunOptions): Int64;
{ the same, raising CalledProcessError for a non-zero code }
function CheckCall(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): Int64;
{ Run command with arguments and return its output. }
function CheckOutput(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): string;
{ Run command with arguments and return a CompletedProcess instance,
  which the caller frees. }
function Run(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): TCompletedProcess;
{ Translate a sequence of arguments into a command line string, using the
  same rules as the MS C runtime. }
function List2Cmdline(const Seq: array of string): string;
{ Return (exitcode, output) of executing cmd in a shell. }
function GetStatusOutput(const Cmd: string; const Encoding: string = '';
  const Errors: string = ''): TStatusOutput;
function GetOutput(const Cmd: string; const Encoding: string = '';
  const Errors: string = ''): string;

implementation

uses
  {$IFDEF UNIX} Unix, PwdX, GrpX, {$ENDIF} Math, StringX, Codecs, Os,
  OsPath, Signal, Threading
  {$IFDEF UNIX}, Selectors{$ENDIF};

{ ---- helpers ---- }

{ the bytes of a string, for the binary streams }
function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ the way back, from bytes to a string }
function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ for timeouts, as the time of day can be changed }
{ time.monotonic() }
function MonoTime: Double;
begin
  Result := GetTickCount64 / 1000.0;
end;

{ repr() of a float: the shortest digits that read back the same }
function FloatRepr(V: Double): string;
var
  P, E, K, Exp: Integer;
  S, Digits, Mant: string;
  Back: Double;
  FS: TFormatSettings;
  Neg: Boolean;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  { the special values, which have no digits }
  if IsNan(V) then
    Exit('nan');
  if IsInfinite(V) then
    if V > 0 then
      Exit('inf')
    else
      Exit('-inf');
  if V = 0 then
    { only the division tells -0.0 from 0.0 }
    if 1 / V < 0 then
      Exit('-0.0')
    else
      Exit('0.0');
  Neg := V < 0;
  V := Abs(V);
  S := '';
  { try more digits until the value reads back the same; 17 always do }
  for P := 1 to 17 do
  begin
    S := FloatToStrF(V, ffExponent, P, 0, FS);
    Back := StrToFloat(S, FS);
    if Back = V then
      Break;
  end;
  { S is d.dddE+x, or d.ddd where x is 0 }
  E := Pos('E', S);
  if E = 0 then
  begin
    Mant := S;
    Exp := 0;
  end
  else
  begin
    Mant := Copy(S, 1, E - 1);
    Exp := StrToInt(Copy(S, E + 1, MaxInt));
  end;
  { the digits alone; trailing zeros are not significant }
  Digits := StringReplace(Mant, '.', '', []);
  while (Length(Digits) > 1) and (Digits[Length(Digits)] = '0') do
    SetLength(Digits, Length(Digits) - 1);
  { repr() changes to exponent notation at these limits }
  if (Exp < -4) or (Exp >= 16) then
  begin
    Result := Digits[1];
    if Length(Digits) > 1 then
      Result := Result + '.' + Copy(Digits, 2, MaxInt);
    if Exp < 0 then
      Result := Result + 'e-'
    else
      Result := Result + 'e+';
    { the exponent has two digits at least }
    K := Abs(Exp);
    if K < 10 then
      Result := Result + '0';
    Result := Result + IntToStr(K);
  end
  { smaller than 1: zeros after the point }
  else if Exp < 0 then
    Result := '0.' + StringOfChar('0', -Exp - 1) + Digits
  else
  begin
    { a whole number is filled up with zeros }
    while Length(Digits) < Exp + 1 do
      Digits := Digits + '0';
    Result := Copy(Digits, 1, Exp + 1) + '.';
    if Length(Digits) > Exp + 1 then
      Result := Result + Copy(Digits, Exp + 2, MaxInt)
    else
      Result := Result + '0';
  end;
  if Neg then
    Result := '-' + Result;
end;

{ str or bytes, by the mode of the process }
function ReprData(const S: string; IsText: Boolean): string;
begin
  if IsText then
    Result := PythonReprStr(S)
  else
    Result := PythonReprBytes(S);
end;

{ a command as one text, or as a list of arguments }
function ArgsOf(const S: string): TSubprocessArgs;
begin
  Result.IsText := True;
  Result.Text := S;
  Result.List := nil;
end;

function ArgsOf(const L: array of string): TSubprocessArgs;
var
  I: Integer;
begin
  Result.IsText := False;
  Result.Text := '';
  Result.List := nil;
  SetLength(Result.List, Length(L));
  for I := 0 to High(L) do
    Result.List[I] := L[I];
end;

{ repr() of the command: a quoted text or a list }
function ArgsRepr(const A: TSubprocessArgs): string;
var
  I: Integer;
begin
  if A.IsText then
    Exit(PythonReprStr(A.Text));
  Result := '[';
  for I := 0 to High(A.List) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A.List[I]);
  end;
  Result := Result + ']';
end;

{ the event subprocess.Popen. The arguments and the environment are repr()
  of the list and the dict. }
procedure AuditPopen(const Executable: string; HasExecutable: Boolean;
  const Args: string; const Opt: TPopenOptions);
var
  I: Integer;
  Env: string;
begin
  if not PyAudit.Auditing then
    Exit;
  Env := '';
  for I := 0 to High(Opt.EnvNames) do
  begin
    if I > 0 then
      Env := Env + ', ';
    Env := Env + StringX.PythonReprStr(Opt.EnvNames[I]) + ': ' +
      StringX.PythonReprStr(Opt.EnvValues[I]);
  end;
  Env := '{' + Env + '}';
  PyAudit.AuditEvent('subprocess.Popen', PyAudit.TAuditArgs.Create(
    PyAudit.AuditText(Executable, HasExecutable), PyAudit.AuditText(Args),
    PyAudit.AuditText(Opt.Cwd, Opt.HasCwd),
    PyAudit.AuditText(Env, Opt.HasEnv)));
end;

{ str() of it, as the messages show it }
function ArgsStr(const A: TSubprocessArgs): string;
begin
  if A.IsText then
    Result := A.Text
  else
    Result := ArgsRepr(A);
end;

{ the values for stdin, stdout and stderr: nothing, PIPE, STDOUT, ... }
function StdNone: TStdArg;
begin
  Result.Kind := skNone;
  Result.Fd := -1;
  Result.FileObj := nil;
end;

function StdPipe: TStdArg;
begin
  Result := StdNone;
  Result.Kind := skPipe;
end;

function StdStdout: TStdArg;
begin
  Result := StdNone;
  Result.Kind := skStdout;
  Result.Fd := STDOUT;
end;

function StdDevnull: TStdArg;
begin
  Result := StdNone;
  Result.Kind := skDevnull;
end;

function StdFd(Fd: PtrInt): TStdArg;
begin
  Result := StdNone;
  Result.Kind := skFd;
  Result.Fd := Fd;
end;

function StdFile(F: TIOBase): TStdArg;
begin
  Result := StdNone;
  Result.Kind := skFile;
  Result.FileObj := F;
end;

{ the default arguments of Popen; -1 stands for None }
function PopenOptions: TPopenOptions;
begin
  Result := Default(TPopenOptions);
  Result.BufSize := -1;
  Result.Stdin := StdNone;
  Result.Stdout := StdNone;
  Result.Stderr := StdNone;
  Result.CloseFds := True;
  Result.RestoreSignals := True;
  Result.User := -1;
  Result.Group := -1;
  Result.Umask := -1;
  Result.PipeSize := -1;
  Result.ProcessGroup := -1;
end;

function RunOptions: TRunOptions;
begin
  Result := Default(TRunOptions);
  Result.Popen := PopenOptions;
end;

{ ---- exceptions ---- }

function ESubprocessError.PyName: string;
begin
  Result := 'SubprocessError';
end;

{ the message for a failed command }
function CalledMessage(ReturnCode: Int64; const Cmd: TSubprocessArgs):
  string;
begin
  { a negative code is the signal that ended the child }
  if (ReturnCode <> 0) and (ReturnCode < 0) then
  begin
    if (-ReturnCode <= High(Integer)) and
      (SignalName(Integer(-ReturnCode)) <> '') then
      Result := Format('Command ''%s'' died with %s.',
        [ArgsStr(Cmd), SignalRepr(Integer(-ReturnCode))])
    else
      Result := Format('Command ''%s'' died with unknown signal %d.',
        [ArgsStr(Cmd), -ReturnCode]);
  end
  else
    Result := Format('Command ''%s'' returned non-zero exit status %d.',
      [ArgsStr(Cmd), ReturnCode]);
end;

constructor ECalledProcessError.Create(AReturnCode: Int64;
  const ACmd: TSubprocessArgs);
begin
  CreateOutput(AReturnCode, ACmd, False, '', False, '', False);
end;

constructor ECalledProcessError.CreateOutput(AReturnCode: Int64;
  const ACmd: TSubprocessArgs; AHasOutput: Boolean; const AOutput: string;
  AHasStderr: Boolean; const AStderr: string; AIsText: Boolean);
begin
  inherited Create(CalledMessage(AReturnCode, ACmd));
  ReturnCode := AReturnCode;
  Cmd := ACmd;
  HasOutput := AHasOutput;
  Output := AOutput;
  HasStderr := AHasStderr;
  Stderr := AStderr;
  IsText := AIsText;
end;

function ECalledProcessError.PyName: string;
begin
  Result := 'CalledProcessError';
end;

constructor ETimeoutExpired.Create(const ACmd: TSubprocessArgs;
  ATimeout: Double);
begin
  CreateOutput(ACmd, ATimeout, False, '', False, '');
end;

{ the output so far goes with the exception }
constructor ETimeoutExpired.CreateOutput(const ACmd: TSubprocessArgs;
  ATimeout: Double; AHasOutput: Boolean; const AOutput: string;
  AHasStderr: Boolean; const AStderr: string);
begin
  inherited Create(Format('Command ''%s'' timed out after %s seconds',
    [ArgsStr(ACmd), FloatRepr(ATimeout)]));
  Cmd := ACmd;
  Timeout := ATimeout;
  HasOutput := AHasOutput;
  Output := AOutput;
  HasStderr := AHasStderr;
  Stderr := AStderr;
end;

function ETimeoutExpired.PyName: string;
begin
  Result := 'TimeoutExpired';
end;

{ ---- CompletedProcess ---- }

constructor TCompletedProcess.Create(const AArgs: TSubprocessArgs;
  AReturnCode: Int64);
begin
  inherited Create;
  Args := AArgs;
  ReturnCode := AReturnCode;
end;

{ only the output that was captured is shown }
function TCompletedProcess.Repr: string;
begin
  Result := 'CompletedProcess(args=' + ArgsRepr(Args) + ', returncode=' +
    IntToStr(ReturnCode);
  if HasStdout then
    Result := Result + ', stdout=' + ReprData(Stdout, IsText);
  if HasStderr then
    Result := Result + ', stderr=' + ReprData(Stderr, IsText);
  Result := Result + ')';
end;

procedure TCompletedProcess.CheckReturnCode;
begin
  if ReturnCode <> 0 then
    raise ECalledProcessError.CreateOutput(ReturnCode, Args, HasStdout,
      Stdout, HasStderr, Stderr, IsText);
end;

{ ---- the platform ---- }

{$IFDEF UNIX}
const
  { so many bytes a pipe takes at once without blocking, once it is ready }
  { select.PIPE_BUF }
  PIPE_BUF = 4096;
  SIGKILL_ = 9;
  SIGTERM_ = 15;
  {$IFDEF LINUX}
  F_SETPIPE_SZ = 1031;
  SYS_close_range = 436;
  {$ENDIF}

type
  TCIntArray = array of cint;

{ libc, for the child, where only system calls may be made }
function c_fork: pid_t; cdecl; external 'c' name 'fork';
function c_close(Fd: cint): cint; cdecl; external 'c' name 'close';
function c_dup(Fd: cint): cint; cdecl; external 'c' name 'dup';
function c_dup2(Fd, Fd2: cint): cint; cdecl; external 'c' name 'dup2';
function c_fcntl(Fd, Cmd: cint; Arg: clong): cint; cdecl;
  external 'c' name 'fcntl';
function c_chdir(Path: PChar): cint; cdecl; external 'c' name 'chdir';
function c_umask(Mask: cint): cint; cdecl; external 'c' name 'umask';
function c_setsid: pid_t; cdecl; external 'c' name 'setsid';
function c_setpgid(APid, Pgid: pid_t): cint; cdecl;
  external 'c' name 'setpgid';
function c_setgroups(Size: csize_t; List: Pointer): cint; cdecl;
  external 'c' name 'setgroups';
function c_setregid(R, E: cuint): cint; cdecl; external 'c' name 'setregid';
function c_setreuid(R, E: cuint): cint; cdecl; external 'c' name 'setreuid';
function c_execve(Path: PChar; Argv, Envp: PPChar): cint; cdecl;
  external 'c' name 'execve';
function c_write(Fd: cint; Buf: Pointer; Count: csize_t): ssize_t; cdecl;
  external 'c' name 'write';
procedure c_exit(Status: cint); cdecl; external 'c' name '_exit';
function c_signal(Sig: cint; Handler: PtrInt): PtrInt; cdecl;
  external 'c' name 'signal';
function c_sysconf(Name: cint): clong; cdecl; external 'c' name 'sysconf';
{$IFDEF LINUX}
function c_syscall(Number: clong; A, B, C: clong): clong; cdecl;
  external 'c' name 'syscall';
function c_errno: pcint; cdecl; external 'c' name '__errno_location';
{$ELSE}
function c_errno: pcint; cdecl; external 'c' name '__error';
{$ENDIF}

const
  C_F_GETFD = 1;
  C_F_SETFD = 2;
  C_FD_CLOEXEC = 1;
  C_SIG_DFL = 0;
  C_SIG_IGN = 1;
  C_SIGPIPE = 13;
  C_SIGXFSZ = 25;
  C_EINTR = 4;
  C_ENOENT = 2;
  C_ENOTDIR = 20;
  {$IFDEF LINUX}
  C_SC_OPEN_MAX = 4;
  {$ELSE}
  C_SC_OPEN_MAX = 5;
  {$ENDIF}

{ everything that the child uses, made before fork() }
type
  TChildArgs = record
    ExecArray: array of PChar;
    Argv: array of PChar;
    Envp: array of PChar;
    HasEnvp: Boolean;
    Cwd: PChar;
    P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite: cint;
    ErrpipeRead, ErrpipeWrite: cint;
    CloseFds, RestoreSignals, CallSetsid: Boolean;
    PgidToSet: pid_t;
    Gid: Int64;
    ExtraGroupSize: Integer;
    ExtraGroups: array of cuint;
    Uid: Int64;
    ChildUmask: Integer;
    FdsToKeep: TCIntArray;
    PreexecFn: TPreexecFn;
  end;

{ for the child only: no exception, just try again after a signal }
procedure WriteNoRaise(Fd: cint; Buf: PChar; Count: Integer);
var
  N: ssize_t;
begin
  repeat
    N := c_write(Fd, Buf, Count);
  until (N >= 0) or (c_errno^ <> C_EINTR);
end;

{ clears or sets the flag that closes the descriptor at exec }
function SetInheritable(Fd: cint; Inheritable: Boolean): Boolean;
var
  Flags: cint;
begin
  Flags := c_fcntl(Fd, C_F_GETFD, 0);
  if Flags < 0 then
    Exit(False);
  if Inheritable then
    Flags := Flags and not C_FD_CLOEXEC
  else
    Flags := Flags or C_FD_CLOEXEC;
  Result := c_fcntl(Fd, C_F_SETFD, Flags) >= 0;
end;

{ the list is sorted, so a binary search will do }
function IsFdInSortedFdSequence(Fd: cint; const Seq: TCIntArray): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := Length(Seq) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Seq[Mid] = Fd then
      Exit(True);
    if Seq[Mid] < Fd then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := False;
end;

{ closes all from StartFd to EndFd but those to keep }
{ _close_range_except with close_range(), or with close() one by one }
function CloseRangeExcept(StartFd, EndFd: cint; const FdsToKeep: TCIntArray;
  UseCloseRange: Boolean): Boolean;

  { closes one gap between two descriptors to keep }
  function Closer(First, Last: cint): Boolean;
  var
    I: cint;
  begin
    if First > Last then
      Exit(True);
    {$IFDEF LINUX}
    { one system call for the whole gap; old kernels do not have it }
    if UseCloseRange then
      Exit(c_syscall(SYS_close_range, First, Last, 0) = 0);
    {$ENDIF}
    for I := First to Last do
      c_close(I);
    Result := True;
  end;

var
  I: Integer;
  KeepFd: cint;
begin
  { FdsToKeep is sorted: close up to each one, then go on after it }
  for I := 0 to High(FdsToKeep) do
  begin
    KeepFd := FdsToKeep[I];
    if KeepFd < StartFd then
      Continue;
    if not Closer(StartFd, KeepFd - 1) then
      Exit(False);
    StartFd := KeepFd + 1;
  end;
  if StartFd <= EndFd then
    if not Closer(StartFd, EndFd) then
      Exit(False);
  Result := True;
end;

{ _close_open_fds }
procedure CloseOpenFds(StartFd: cint; const FdsToKeep: TCIntArray);
var
  MaxFd: clong;
begin
  {$IFDEF LINUX}
  { try the fast call first, up to the highest number there is }
  if CloseRangeExcept(StartFd, High(cint), FdsToKeep, True) then
    Exit;
  {$ENDIF}
  { else close every possible number one by one }
  MaxFd := c_sysconf(C_SC_OPEN_MAX);
  if (MaxFd < 0) or (MaxFd > High(cint)) then
    MaxFd := 256;
  CloseRangeExcept(StartFd, MaxFd - 1, FdsToKeep, False);
end;

{ runs in the child between fork and exec; other threads are gone there }
{ child_exec of _posixsubprocess.c; never returns }
procedure ChildExec(var A: TChildArgs);
const
  Hex: PChar = '0123456789abcdef';
var
  I, SavedErrno: cint;
  ErrMsg: PChar;
  HexErrno: array[0..15] of Char;
  Cur: Integer;
  Envp: PPChar;
  PreexecFailed: Boolean;
label
  Error;
begin
  { Indicate to the parent that the error happened before exec(). }
  ErrMsg := 'noexec';

  { make_inheritable }
  for I := 0 to High(A.FdsToKeep) do
    if A.FdsToKeep[I] <> A.ErrpipeWrite then
      if not SetInheritable(A.FdsToKeep[I], True) then
        goto Error;

  { Close parent's pipe ends. }
  if A.P2CWrite <> -1 then
    if c_close(A.P2CWrite) = -1 then goto Error;
  if A.C2PRead <> -1 then
    if c_close(A.C2PRead) = -1 then goto Error;
  if A.ErrRead <> -1 then
    if c_close(A.ErrRead) = -1 then goto Error;
  if c_close(A.ErrpipeRead) = -1 then goto Error;

  { so move the write ends out of the way first }
  { When duping fds, if there arises a situation where one of the fds is
    either 0, 1 or 2, it is possible that it is overwritten (#12607). }
  if A.C2PWrite = 0 then
  begin
    A.C2PWrite := c_dup(A.C2PWrite);
    if A.C2PWrite = -1 then goto Error;
    { issue32270 }
    if not SetInheritable(A.C2PWrite, False) then goto Error;
  end;
  while (A.ErrWrite = 0) or (A.ErrWrite = 1) do
  begin
    A.ErrWrite := c_dup(A.ErrWrite);
    if A.ErrWrite = -1 then goto Error;
    { issue32270 }
    if not SetInheritable(A.ErrWrite, False) then goto Error;
  end;

  { Dup fds for child. dup2() removes the CLOEXEC flag but we must do it
    ourselves if dup2() would be a no-op (issue #10806). }
  if A.P2CRead = 0 then
  begin
    if not SetInheritable(A.P2CRead, True) then goto Error;
  end
  else if A.P2CRead <> -1 then
    if c_dup2(A.P2CRead, 0) = -1 then goto Error;  { stdin }

  if A.C2PWrite = 1 then
  begin
    if not SetInheritable(A.C2PWrite, True) then goto Error;
  end
  else if A.C2PWrite <> -1 then
    if c_dup2(A.C2PWrite, 1) = -1 then goto Error;  { stdout }

  if A.ErrWrite = 2 then
  begin
    if not SetInheritable(A.ErrWrite, True) then goto Error;
  end
  else if A.ErrWrite <> -1 then
    if c_dup2(A.ErrWrite, 2) = -1 then goto Error;  { stderr }

  { We no longer manually close p2cread, c2pwrite, and errwrite here as
    _close_open_fds takes care when it is not already non-inheritable. }

  if A.Cwd <> nil then
    if c_chdir(A.Cwd) = -1 then
    begin
      ErrMsg := 'noexec:chdir';
      goto Error;
    end;

  if A.ChildUmask >= 0 then
    { umask() always succeeds. }
    c_umask(A.ChildUmask);

  if A.RestoreSignals then
  begin
    { _Py_RestoreSignals }
    c_signal(C_SIGPIPE, C_SIG_DFL);
    c_signal(C_SIGXFSZ, C_SIG_DFL);
  end;

  if A.CallSetsid then
    if c_setsid = -1 then goto Error;

  if A.PgidToSet >= 0 then
    if c_setpgid(0, A.PgidToSet) = -1 then goto Error;

  if A.ExtraGroupSize >= 0 then
  begin
    if A.ExtraGroupSize = 0 then
    begin
      if c_setgroups(0, nil) = -1 then goto Error;
    end
    else if c_setgroups(A.ExtraGroupSize, @A.ExtraGroups[0]) = -1 then
      goto Error;
  end;

  if A.Gid <> -1 then
    if c_setregid(cuint(A.Gid), cuint(A.Gid)) = -1 then goto Error;

  if A.Uid <> -1 then
    if c_setreuid(cuint(A.Uid), cuint(A.Uid)) = -1 then goto Error;

  ErrMsg := '';
  if Assigned(A.PreexecFn) then
  begin
    { This is where the user has asked us to deadlock their program. }
    PreexecFailed := False;
    try
      A.PreexecFn();
    except
      PreexecFailed := True;
    end;
    if PreexecFailed then
    begin
      ErrMsg := 'Exception occurred in preexec_fn.';
      { We don't want to report an OSError. }
      c_errno^ := 0;
      goto Error;
    end;
  end;

  { close FDs after executing preexec_fn, which might open FDs }
  { the pipe for errors is kept, as it is in FdsToKeep }
  if A.CloseFds then
    CloseOpenFds(3, A.FdsToKeep);

  { This loop matches the Lib/os.py _execvpe()'s PATH search when given
    the executable_list generated by Lib/subprocess.py. }
  SavedErrno := 0;
  if A.HasEnvp then
    Envp := @A.Envp[0]
  else
    Envp := System.envp;
  { execve only comes back when it failed; then try the next path }
  for I := 0 to High(A.ExecArray) do
  begin
    c_execve(A.ExecArray[I], @A.Argv[0], Envp);
    { a missing file is no surprise, as each directory of PATH is tried }
    if (c_errno^ <> C_ENOENT) and (c_errno^ <> C_ENOTDIR) and
      (SavedErrno = 0) then
      SavedErrno := c_errno^;
  end;
  { Report the first exec error, not the last. }
  if SavedErrno <> 0 then
    c_errno^ := SavedErrno;

Error:
  { all goes to the parent as "name:hex errno:message" }
  SavedErrno := c_errno^;
  { Report the posix error to our parent process. }
  if SavedErrno <> 0 then
  begin
    WriteNoRaise(A.ErrpipeWrite, 'OSError:', 8);
    { write the digits from the end, without any memory allocation }
    Cur := Length(HexErrno);
    while (SavedErrno <> 0) and (Cur > 0) do
    begin
      Dec(Cur);
      HexErrno[Cur] := Hex[SavedErrno mod 16];
      SavedErrno := SavedErrno div 16;
    end;
    WriteNoRaise(A.ErrpipeWrite, @HexErrno[Cur], Length(HexErrno) - Cur);
    WriteNoRaise(A.ErrpipeWrite, ':', 1);
    { We can't call strerror(saved_errno). It is not async signal safe.
      The parent process will look the error message up. }
  end
  else
    WriteNoRaise(A.ErrpipeWrite, 'SubprocessError:0:', 18);
  WriteNoRaise(A.ErrpipeWrite, ErrMsg, StrLen(ErrMsg));
  { _exit, so that no finalization of the parent's code runs }
  c_exit(255);
end;
{$ENDIF}

{ the Windows side: constants and calls the units of FPC lack }
{$IFDEF WINDOWS}
const
  SIGTERM_ = 15;
  CTRL_C_EVENT = 0;
  CTRL_BREAK_EVENT = 1;
  STILL_ACTIVE_ = 259;
  EXTENDED_STARTUPINFO_PRESENT = $00080000;
  CREATE_UNICODE_ENVIRONMENT_ = $00000400;
  PROC_THREAD_ATTRIBUTE_HANDLE_LIST = $00020002;
  LCMAP_UPPERCASE_ = $00000200;
  FILE_TYPE_CHAR_ = 2;
  CSTR_EQUAL_ = 2;

type
  TStartupInfoExW = record
    StartupInfo: TStartupInfoW;
    lpAttributeList: Pointer;
  end;

function InitializeProcThreadAttributeList(lpAttributeList: Pointer;
  dwAttributeCount, dwFlags: DWORD; var lpSize: PtrUInt): BOOL; stdcall;
  external 'kernel32.dll';
function UpdateProcThreadAttribute(lpAttributeList: Pointer;
  dwFlags: DWORD; Attribute: PtrUInt; lpValue: Pointer; cbSize: PtrUInt;
  lpPreviousValue: Pointer; lpReturnSize: Pointer): BOOL; stdcall;
  external 'kernel32.dll';
procedure DeleteProcThreadAttributeList(lpAttributeList: Pointer); stdcall;
  external 'kernel32.dll';
function LCMapStringEx(lpLocaleName: PWideChar; dwMapFlags: DWORD;
  lpSrcStr: PWideChar; cchSrc: Integer; lpDestStr: PWideChar;
  cchDest: Integer; lpVersionInformation, lpReserved: Pointer;
  sortHandle: LPARAM): Integer; stdcall; external 'kernel32.dll';
function CompareStringOrdinal(lpString1: PWideChar; cchCount1: Integer;
  lpString2: PWideChar; cchCount2: Integer; bIgnoreCase: BOOL): Integer;
  stdcall; external 'kernel32.dll';
function crt_get_osfhandle(Fd: Integer): PtrInt; cdecl;
  external 'msvcrt.dll' name '_get_osfhandle';

{ the wide string that the Windows API takes }
function WS(const S: string): UnicodeString;
begin
  Result := UTF8Decode(S);
end;

{ the Windows handle behind a descriptor of the C library }
function GetOsfHandle(Fd: PtrInt): THandle;
var
  H: PtrInt;
begin
  H := crt_get_osfhandle(Fd);
  if H = -1 then
    raise PyOSError(9);
  Result := THandle(H);
end;

{ the last Windows error as an exception }
function WinErr: EPyOSError;
begin
  Result := PyWindowsError(GetLastError);
end;

{ LCMapStringEx(LOCALE_NAME_INVARIANT, LCMAP_UPPERCASE) }
function UpperInvariant(const S: string): UnicodeString;
var
  W: UnicodeString;
  N: Integer;
begin
  W := WS(S);
  Result := '';
  if W = '' then
    Exit;
  { the first call tells the length, the second does the work }
  N := LCMapStringEx('', LCMAP_UPPERCASE_, PWideChar(W), Length(W), nil, 0,
    nil, nil, 0);
  if N = 0 then
    raise WinErr;
  SetLength(Result, N);
  LCMapStringEx('', LCMAP_UPPERCASE_, PWideChar(W), Length(W),
    PWideChar(Result), N, nil, nil, 0);
end;

{ getenvironment of _winapi.c: the keys sorted as LCMapStringEx upper-cases
  them, a key kept once (the last of those equal but for case) }
function GetEnvironment(const Names, Values: TStringArray): UnicodeString;
var
  Keys: array of Integer;
  Up: array of UnicodeString;
  I, J, Tmp: Integer;
  TmpW, K1, K2: UnicodeString;
  Kept: array of Integer;
begin
  SetLength(Keys, Length(Names));
  SetLength(Up, Length(Names));
  { sort the indexes by the upper-case names }
  for I := 0 to High(Names) do
  begin
    Keys[I] := I;
    Up[I] := UpperInvariant(Names[I]);
  end;
  { list.sort(key=...), stable }
  for I := 1 to High(Keys) do
  begin
    J := I;
    while (J > 0) and (Up[J - 1] > Up[J]) do
    begin
      Tmp := Keys[J - 1];
      Keys[J - 1] := Keys[J];
      Keys[J] := Tmp;
      TmpW := Up[J - 1];
      Up[J - 1] := Up[J];
      Up[J] := TmpW;
      Dec(J);
    end;
  end;
  { of names that differ only in case the last one stays }
  Kept := nil;
  for I := 0 to High(Keys) do
  begin
    if I < High(Keys) then
    begin
      K1 := WS(Names[Keys[I]]);
      K2 := WS(Names[Keys[I + 1]]);
      if CompareStringOrdinal(PWideChar(K1), -1, PWideChar(K2), -1, True) =
        CSTR_EQUAL_ then
        Continue;
    end;
    SetLength(Kept, Length(Kept) + 1);
    Kept[High(Kept)] := Keys[I];
  end;
  { the block is NAME=value with a null after each, and one more at the end }
  Result := '';
  for I := 0 to High(Kept) do
  begin
    if (Pos(#0, Names[Kept[I]]) > 0) or (Pos(#0, Values[Kept[I]]) > 0) then
      raise EPyValueError.Create('embedded null character');
    { Search from index 1 because on Windows starting '=' is allowed for
      defining hidden environment variables. }
    if (Names[Kept[I]] = '') or (Pos('=', Copy(Names[Kept[I]], 2, MaxInt)) > 0)
    then
      raise EPyValueError.Create('illegal environment variable name');
    Result := Result + WS(Names[Kept[I]]) + '=' + WS(Values[Kept[I]]) + #0;
  end;
  { an empty environment still needs two nulls }
  if Kept = nil then
    Result := #0;
  Result := Result + #0;
end;

type
  { a thread of _communicate on Windows: fh.read() }
  TReaderThread = class(TThrThread)
  public
    Fh: TIOBase;
    Owner: TPopen;
    Buffer: string;
    Done: Boolean;
    procedure Run; override;
  end;

{ reads to the end of the stream, then closes it }
procedure TReaderThread.Run;
begin
  Buffer := Owner.ReadStream(Fh);
  Done := True;
  Fh.Close;
end;
{$ENDIF}

{ ---- the active list ---- }

{$IFDEF UNIX}
{ the handler of SIGPIPE when the program started }
var
  OldPipeAction: PtrInt;
  { the pids of Popen objects freed before their child ended }
  Active: array of Integer;
  ActiveLock: TRTLCriticalSection;

{ collects children whose Popen object is gone, so no zombies stay }
{ _cleanup }
procedure Cleanup;
var
  I, Pid, Sts: Integer;
  Keep: array of Integer;
begin
  EnterCriticalSection(ActiveLock);
  try
    Keep := nil;
    for I := 0 to High(Active) do
    begin
      { WNOHANG: do not wait, only ask }
      try
        Pid := OsWaitpid(Active[I], WNOHANG, Sts);
      except
        on E: EPyOSError do
          { no longer our child: forget it too }
          Pid := Active[I];
      end;
      if Pid <> Active[I] then
      begin
        { still running: ask again next time }
        SetLength(Keep, Length(Keep) + 1);
        Keep[High(Keep)] := Active[I];
      end;
    end;
    Active := Keep;
  finally
    LeaveCriticalSection(ActiveLock);
  end;
end;
{$ELSE}
procedure Cleanup;
begin
end;
{$ENDIF}

{ ---- Popen ---- }

constructor TPopen.Create(const AArgs: array of string);
begin
  Create(ArgsOf(AArgs), PopenOptions);
end;

constructor TPopen.Create(const AArgs: array of string;
  const Opt: TPopenOptions);
begin
  Create(ArgsOf(AArgs), Opt);
end;

constructor TPopen.Create(const AArgs: TSubprocessArgs;
  const Opt: TPopenOptions);
var
  BufSize: Integer;
  CloseFds, LineBuffering: Boolean;
  Gid, Uid: Int64;
  Gids: array of Int64;
  I: Integer;
  P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt;
  O: TPopenOptions;
  Buf: TBinaryIOBase;
  ToClose: array of PtrInt;
begin
  inherited Create;
  InitCriticalSection(FWaitpidLock);
  FDevnull := -1;
  { a good moment to collect old children }
  Cleanup;
  { a copy, as some of the options change below }
  O := Opt;
  BufSize := O.BufSize;
  CloseFds := O.CloseFds;
  { refuse the options that the platform does not have }
  {$IFDEF WINDOWS}
  if Assigned(O.PreexecFn) then
    raise EPyValueError.Create(
      'preexec_fn is not supported on Windows platforms');
  {$ELSE}
  if (Length(O.PassFds) > 0) and not CloseFds then
    { warnings.warn('pass_fds overriding close_fds.', RuntimeWarning) }
    CloseFds := True;
  if O.CreationFlags <> 0 then
    raise EPyValueError.Create(
      'creationflags is only supported on Windows platforms');
  {$ENDIF}
  O.CloseFds := CloseFds;

  { the state of a process that has not started yet }
  FArgs := AArgs;
  FStdin := nil;
  FStdout := nil;
  FStderr := nil;
  FPid := 0;
  FHasReturnCode := False;
  FEncoding := O.Encoding;
  FErrors := O.Errors;
  FPipeSize := O.PipeSize;

  { text and universal_newlines are two names of one option }
  if (O.Text <> tsNone) and (O.UniversalNewlines <> tsNone) and
    ((O.UniversalNewlines = tsTrue) <> (O.Text = tsTrue)) then
    raise ESubprocessError.Create('Cannot disambiguate when both text ' +
      'and universal_newlines are supplied but different. Pass one or the ' +
      'other.');

  { any of the four options turns text mode on }
  FTextMode := (O.HasEncoding and (O.Encoding <> '')) or
    (O.HasErrors and (O.Errors <> '')) or (O.Text = tsTrue) or
    (O.UniversalNewlines = tsTrue);
  if FTextMode and not O.HasEncoding then
  begin
    FEncoding := DefaultEncoding;
    O.Encoding := FEncoding;
    O.HasEncoding := True;
  end;

  LineBuffering := False;
  { buffer size 1 means line buffering, for text only }
  if FTextMode then
    if BufSize = 1 then
    begin
      LineBuffering := True;
      BufSize := -1;
    end;

  { -1 is "do not change"; a name is looked up in the group database }
  Gid := -1;
  if (O.Group <> -1) or (O.GroupName <> '') then
  begin
    {$IFDEF WINDOWS}
    raise EPyValueError.Create(
      'The ''group'' parameter is not supported on the current platform');
    {$ELSE}
    if O.GroupName <> '' then
      Gid := GrpX.GetGrNam(O.GroupName).GrGid
    else
      Gid := O.Group;
    {$ENDIF}
    if Gid < 0 then
      raise EPyValueError.CreateFmt('Group ID cannot be negative, got %d',
        [Gid]);
  end;

  { the extra groups, given by number, by name or both }
  Gids := nil;
  if O.HasExtraGroups then
  begin
    {$IFDEF WINDOWS}
    raise EPyValueError.Create('The ''extra_groups'' parameter is not ' +
      'supported on the current platform');
    {$ELSE}
    SetLength(Gids, Length(O.ExtraGroups) + Length(O.ExtraGroupNames));
    for I := 0 to High(O.ExtraGroups) do
      Gids[I] := O.ExtraGroups[I];
    for I := 0 to High(O.ExtraGroupNames) do
      Gids[Length(O.ExtraGroups) + I] :=
        GrpX.GetGrNam(O.ExtraGroupNames[I]).GrGid;
    {$ENDIF}
    for I := 0 to High(Gids) do
      if Gids[I] < 0 then
        raise EPyValueError.CreateFmt('Group ID cannot be negative, got %d',
          [Gids[I]]);
  end;

  { the user, in the same way }
  Uid := -1;
  if (O.User <> -1) or (O.UserName <> '') then
  begin
    {$IFDEF WINDOWS}
    raise EPyValueError.Create(
      'The ''user'' parameter is not supported on the current platform');
    {$ELSE}
    if O.UserName <> '' then
      Uid := PwdX.GetPwNam(O.UserName).PwUid
    else
      Uid := O.User;
    {$ENDIF}
    if Uid < 0 then
      raise EPyValueError.CreateFmt('User ID cannot be negative, got %d',
        [Uid]);
  end;

  { make the pipes and find the descriptors for the child }
  GetHandles(O.Stdin, O.Stdout, O.Stderr, P2CRead, P2CWrite, C2PRead,
    C2PWrite, ErrRead, ErrWrite);

  { the parent's ends of the pipes become streams, wrapped for text }
  try
    if P2CWrite <> -1 then
    begin
      FStdin := IoOpenFd(P2CWrite, 'wb', BufSize);
      if FTextMode then
        FStdin := TTextIOWrapper.Create(TBinaryIOBase(FStdin), O.Encoding,
          O.Errors, NewlineNone, LineBuffering, True);
    end;
    if C2PRead <> -1 then
    begin
      FStdout := IoOpenFd(C2PRead, 'rb', BufSize);
      if FTextMode then
        FStdout := TTextIOWrapper.Create(TBinaryIOBase(FStdout), O.Encoding,
          O.Errors);
    end;
    if ErrRead <> -1 then
    begin
      FStderr := IoOpenFd(ErrRead, 'rb', BufSize);
      if FTextMode then
        FStderr := TTextIOWrapper.Create(TBinaryIOBase(FStderr), O.Encoding,
          O.Errors);
    end;

    { start the child }
    ExecuteChild(O, P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite,
      Gid, Gids, O.HasExtraGroups, Uid);
  except
    { Cleanup if the child failed starting. }
    for Buf in [TBinaryIOBase(FStdin), TBinaryIOBase(FStdout),
      TBinaryIOBase(FStderr)] do
      if Buf <> nil then
        try
          TIOBase(Buf).Close;
        except
          on E: EPyOSError do
            { Ignore EBADF or other errors. };
        end;
    { the child's ends are still open unless ExecuteChild closed them }
    if not FClosedChildPipeFds then
    begin
      ToClose := nil;
      { only pipes made here are closed, not the caller's own descriptors }
      if O.Stdin.Kind = skPipe then
        ToClose := Concat(ToClose, [P2CRead]);
      if O.Stdout.Kind = skPipe then
        ToClose := Concat(ToClose, [C2PWrite]);
      if O.Stderr.Kind = skPipe then
        ToClose := Concat(ToClose, [ErrWrite]);
      if FHasDevnull then
        ToClose := Concat(ToClose, [PtrInt(FDevnull)]);
      for I := 0 to High(ToClose) do
        try
          { on Windows the pipe ends are handles, only devnull is a descriptor
            }
          {$IFDEF WINDOWS}
          if (O.Stdin.Kind = skPipe) and (ToClose[I] = P2CRead) or
            (O.Stdout.Kind = skPipe) and (ToClose[I] = C2PWrite) or
            (O.Stderr.Kind = skPipe) and (ToClose[I] = ErrWrite) then
            CloseHandle(THandle(ToClose[I]))
          else
          {$ENDIF}
            OsClose(ToClose[I]);
        except
          on E: EPyOSError do ;
        end;
    end;
    raise;
  end;
end;

{ a child that still runs goes to the active list, to be collected later }
destructor TPopen.Destroy;
begin
  if FChildCreated and not FHasReturnCode then
  begin
    { _warn('subprocess %s is still running', ResourceWarning) }
    InternalPoll(True, High(Int64));
    {$IFDEF UNIX}
    if not FHasReturnCode then
    begin
      EnterCriticalSection(ActiveLock);
      SetLength(Active, Length(Active) + 1);
      Active[High(Active)] := FPid;
      LeaveCriticalSection(ActiveLock);
    end;
    {$ENDIF}
  end;
  {$IFDEF WINDOWS}
  FStdoutThread.Free;
  FStderrThread.Free;
  if FChildCreated then
    CloseHandle(FHandle);
  {$ENDIF}
  FStdin.Free;
  FStdout.Free;
  FStderr.Free;
  DoneCriticalSection(FWaitpidLock);
  inherited Destroy;
end;

{ a long text is cut to 80 characters }
function TPopen.Repr: string;
var
  RC: string;
begin
  if FHasReturnCode then
    RC := IntToStr(FReturnCode)
  else
    RC := 'None';
  Result := '<Popen: returncode: ' + RC + ' args: ' + ArgsRepr(FArgs) + '>';
  if Length(Result) > 80 then
    Result := Copy(Result, 1, 76) + '...>';
end;

{ nothing happens for a stream that is not a pipe }
procedure TPopen.CloseStream(var F: TIOBase);
begin
  if F <> nil then
    F.Close;
end;

{ text or bytes, by the kind of stream }
procedure TPopen.WriteStream(F: TIOBase; const Data: string);
begin
  if F is TTextIOBase then
    TTextIOBase(F).Write(Data)
  else
    TBinaryIOBase(F).Write(BytesOf(Data));
end;

function TPopen.ReadStream(F: TIOBase): string;
begin
  if F is TTextIOBase then
    Result := TTextIOBase(F).Read
  else
    Result := StrOf(TBinaryIOBase(F).Read);
end;

{ the end of a with block }
procedure TPopen.ExitContext;
begin
  CloseStream(FStdout);
  CloseStream(FStderr);
  try
    CloseStream(FStdin);
  finally
    { Wait for the process to terminate, to avoid zombies. }
    Wait;
  end;
end;

{ the null device is opened once and used for all three }
function TPopen.GetDevnull: Integer;
begin
  if not FHasDevnull then
  begin
    FDevnull := OsOpen(OsDevNull, O_RDWR);
    FHasDevnull := True;
  end;
  Result := FDevnull;
end;

{ writes all the input and closes the pipe, so the child sees the end }
procedure TPopen.StdinWrite(const Input: RawByteString; HasInput: Boolean);
begin
  if HasInput and (Input <> '') then
    try
      WriteStream(FStdin, Input);
    except
      on E: EPyBrokenPipeError do
        { communicate() must ignore broken pipe errors. };
      on E: EPyOSError do
        if E.Errno = PY_EINVAL then
          { bpo-19612, bpo-30418: On Windows, stdin.write() fails with
            EINVAL if the child process exited or if the child process is
            still running but closed the pipe. }
        else
          raise;
    end;
  try
    FStdin.Close;
  except
    on E: EPyBrokenPipeError do
      { communicate() must ignore broken pipe errors. };
    on E: EPyOSError do
      if E.Errno = PY_EINVAL then
      else
        raise;
  end;
end;

{ the short forms: without a timeout, with or without input }
function TPopen.Communicate: TCommunicateResult;
begin
  Result := Communicate('', False, 0, False);
end;

function TPopen.Communicate(const Input: string): TCommunicateResult;
begin
  Result := Communicate(Input, True, 0, False);
end;

{ sends the input and reads both outputs until they end }
function TPopen.Communicate(const Input: string; HasInput: Boolean;
  Timeout: Double; HasTimeout: Boolean): TCommunicateResult;
var
  NoneCount: Integer;
  EndTime: Double;
begin
  if FCommunicationStarted and HasInput and (Input <> '') then
    raise EPyValueError.Create(
      'Cannot send input after starting communication');

  Result := Default(TCommunicateResult);
  { how many of the three are not pipes }
  NoneCount := Ord(FStdin = nil) + Ord(FStdout = nil) + Ord(FStderr = nil);
  { Optimization: If we are not worried about timeouts, we haven't started
    communicating, and we have one or zero pipes, using select() or
    threads is unnecessary. }
  if not HasTimeout and not FCommunicationStarted and (NoneCount >= 2) then
  begin
    if FStdin <> nil then
      StdinWrite(Input, HasInput)
    else if FStdout <> nil then
    begin
      Result.Stdout := ReadStream(FStdout);
      Result.HasStdout := True;
      FStdout.Close;
    end
    else if FStderr <> nil then
    begin
      Result.Stderr := ReadStream(FStderr);
      Result.HasStderr := True;
      FStderr.Close;
    end;
    Wait;
  end
  else
  begin
    EndTime := 0;
    { from here on the timeout is a point in time }
    if HasTimeout then
      EndTime := MonoTime + Timeout;
    try
      Result := DoCommunicate(Input, HasInput, EndTime, HasTimeout, Timeout);
    finally
      { so that another call goes on where this one stopped }
      FCommunicationStarted := True;
    end;
    { the pipes are closed, but the child may still run }
    if HasTimeout then
      DoWait(True, RemainingTime(EndTime, True))
    else
      DoWait(False, 0);
  end;
end;

{ True when the child has ended }
function TPopen.Poll: Boolean;
begin
  Result := InternalPoll;
end;

function TPopen.RemainingTime(EndTime: Double; HasEnd: Boolean): Double;
begin
  { Convenience for _communicate when computing timeouts. }
  if not HasEnd then
    Result := 0
  else
    Result := EndTime - MonoTime;
end;

{ the exception carries the output read so far }
procedure TPopen.CheckTimeout(EndTime: Double; HasEnd: Boolean;
  OrigTimeout: Double; SkipCheckAndRaise: Boolean);
begin
  { Convenience for checking if a timeout has expired. }
  if not HasEnd then
    Exit;
  if SkipCheckAndRaise or (MonoTime > EndTime) then
    raise ETimeoutExpired.CreateOutput(FArgs, OrigTimeout,
      FOutChunks, FOutBuff, FErrChunks, FErrBuff);
end;

{ without a timeout this waits as long as it takes }
function TPopen.Wait: Int64;
begin
  Result := DoWait(False, 0);
end;

function TPopen.Wait(Timeout: Double): Int64;
begin
  Result := DoWait(True, Timeout);
end;

{ closes the ends that belong to the child, once it has them }
procedure TPopen.ClosePipeFds(P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead,
  ErrWrite: PtrInt);
var
  DevnullFd: PtrInt;
  { the first error; the others are closed all the same }
  Failure: Exception;

  procedure CloseFd(Fd: PtrInt; Handle: Boolean);
  begin
    try
      {$IFDEF WINDOWS}
      if Handle then
        CloseHandle(THandle(Fd))
      else
      {$ENDIF}
        OsClose(Fd);
    except
      on E: Exception do
        if Failure = nil then
          Failure := Exception(AcquireExceptionObject);
    end;
  end;

begin
  { self._devnull is not always defined. }
  { -2 is no descriptor, so nothing equals it }
  DevnullFd := -2;
  if FHasDevnull then
    DevnullFd := FDevnull;
  Failure := nil;
  { contextlib.ExitStack runs its callbacks last in, first out }
  if FHasDevnull then
    CloseFd(DevnullFd, False);
  {$IFDEF WINDOWS}
  if ErrWrite <> -1 then
    CloseFd(ErrWrite, True);
  if C2PWrite <> -1 then
    CloseFd(C2PWrite, True);
  if P2CRead <> -1 then
    CloseFd(P2CRead, True);
  {$ELSE}
  { only pipes have both ends set; the caller's descriptors stay open }
  if (ErrWrite <> -1) and (ErrRead <> -1) and (ErrWrite <> DevnullFd) then
    CloseFd(ErrWrite, False);
  if (C2PWrite <> -1) and (C2PRead <> -1) and (C2PWrite <> DevnullFd) then
    CloseFd(C2PWrite, False);
  if (P2CRead <> -1) and (P2CWrite <> -1) and (P2CRead <> DevnullFd) then
    CloseFd(P2CRead, False);
  {$ENDIF}
  FHasDevnull := False;
  { Prevent a double close of these handles/fds from __init__ on error. }
  FClosedChildPipeFds := True;
  if Failure <> nil then
    raise Failure;
end;

{ decodes the bytes and turns all line ends into LF }
function TPopen.TranslateNewlines(const Data: RawByteString;
  const Encoding, Errors: string): string;
begin
  Result := CodecDecodeBytes(BytesOf(Data), Encoding, Errors);
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

{$IFDEF WINDOWS}

{ ---- Windows methods ---- }

{ finds or makes the six handles; the child's three are inheritable }
procedure TPopen.GetHandles(const AStdin, AStdout, AStderr: TStdArg;
  out P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt);
var
  ErrCloseFds: array of THandle;
  R, W: THandle;
  I: Integer;

  { the handles to close if something fails }
  procedure Track(H: THandle);
  begin
    SetLength(ErrCloseFds, Length(ErrCloseFds) + 1);
    ErrCloseFds[High(ErrCloseFds)] := H;
  end;

  { this one is closed already }
  procedure Untrack(H: THandle);
  var
    K: Integer;
  begin
    for K := 0 to High(ErrCloseFds) do
      if ErrCloseFds[K] = H then
        ErrCloseFds[K] := 0;
  end;

  { a pipe end that is a Handle object of ours: GC closes it once it is
    made inheritable }
  function MakeInheritable(H: THandle; Owned: Boolean): PtrInt;
  var
    Dup: THandle;
  begin
    { Return a duplicate of handle, which is inheritable }
    if not DuplicateHandle(GetCurrentProcess, H, GetCurrentProcess, @Dup,
      0, True, DUPLICATE_SAME_ACCESS) then
      raise WinErr;
    Track(Dup);
    if Owned then
    begin
      Untrack(H);
      CloseHandle(H);
    end;
    Result := PtrInt(Dup);
  end;

  { the handle for a value that is neither nothing nor a pipe }
  function FileHandle(const A: TStdArg): THandle;
  begin
    if A.Kind = skDevnull then
      Result := GetOsfHandle(GetDevnull)
    else if A.Kind in [skFd, skStdout] then
      { STDOUT is an int: get_osfhandle(-2) fails }
      Result := GetOsfHandle(A.Fd)
    else
      { a stream of PyIO: its fd is the handle }
      Result := THandle(A.FileObj.Fileno);
  end;

var
  Owned: Boolean;
  H: THandle;
begin
  P2CRead := -1;
  P2CWrite := -1;
  C2PRead := -1;
  C2PWrite := -1;
  ErrRead := -1;
  ErrWrite := -1;
  { nothing is redirected, so the child just uses ours }
  if (AStdin.Kind = skNone) and (AStdout.Kind = skNone) and
    (AStderr.Kind = skNone) then
    Exit;
  ErrCloseFds := nil;
  try
    Owned := False;
    { no standard input, as in a program without a console: give it an empty
      pipe }
    if AStdin.Kind = skNone then
    begin
      H := GetStdHandle(STD_INPUT_HANDLE);
      if (H = 0) or (H = INVALID_HANDLE_VALUE) then
      begin
        if not CreatePipe(R, W, nil, 0) then
          raise WinErr;
        H := R;
        Track(R);
        Owned := True;
        CloseHandle(W);
      end;
    end
    { the child reads, we write }
    else if AStdin.Kind = skPipe then
    begin
      if not CreatePipe(R, W, nil, 0) then
        raise WinErr;
      H := R;
      P2CWrite := PtrInt(W);
      Track(R);
      Track(W);
      Owned := True;
    end
    else
      H := FileHandle(AStdin);
    P2CRead := MakeInheritable(H, Owned);

    { the same for the output, where the child writes and we read }
    Owned := False;
    if AStdout.Kind = skNone then
    begin
      H := GetStdHandle(STD_OUTPUT_HANDLE);
      if (H = 0) or (H = INVALID_HANDLE_VALUE) then
      begin
        if not CreatePipe(R, W, nil, 0) then
          raise WinErr;
        H := W;
        Track(W);
        Owned := True;
        CloseHandle(R);
      end;
    end
    else if AStdout.Kind = skPipe then
    begin
      if not CreatePipe(R, W, nil, 0) then
        raise WinErr;
      C2PRead := PtrInt(R);
      H := W;
      Track(R);
      Track(W);
      Owned := True;
    end
    else
      H := FileHandle(AStdout);
    C2PWrite := MakeInheritable(H, Owned);

    { and for the errors, which may also go to the output }
    Owned := False;
    if AStderr.Kind = skNone then
    begin
      H := GetStdHandle(STD_ERROR_HANDLE);
      if (H = 0) or (H = INVALID_HANDLE_VALUE) then
      begin
        if not CreatePipe(R, W, nil, 0) then
          raise WinErr;
        H := W;
        Track(W);
        Owned := True;
        CloseHandle(R);
      end;
    end
    else if AStderr.Kind = skPipe then
    begin
      if not CreatePipe(R, W, nil, 0) then
        raise WinErr;
      ErrRead := PtrInt(R);
      H := W;
      Track(R);
      Track(W);
      Owned := True;
    end
    else if AStderr.Kind = skStdout then
      H := THandle(C2PWrite)
    else
      H := FileHandle(AStderr);
    ErrWrite := MakeInheritable(H, Owned);
  { close all that was opened so far }
  except
    if FHasDevnull then
    begin
      try
        OsClose(FDevnull);
      except
        on E: EPyOSError do ;
      end;
      FHasDevnull := False;
    end;
    for I := 0 to High(ErrCloseFds) do
      if ErrCloseFds[I] <> 0 then
        CloseHandle(ErrCloseFds[I]);
    raise;
  end;
end;

procedure TPopen.ExecuteChild(const Opt: TPopenOptions; P2CRead, P2CWrite,
  C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt; Gid: Int64;
  const Gids: array of Int64; HasGids: Boolean; Uid: Int64);
var
  CmdLine, Executable, Comspec, SystemRoot: string;
  HasExecutable, CloseFds, UseStdHandles, HaveHandleList: Boolean;
  SI: TStartupInfo;
  SIEx: TStartupInfoExW;
  PI: TProcessInformation;
  HandleList, Filtered: array of THandle;
  I, J: Integer;
  Dup: Boolean;
  AttrList: Pointer;
  AttrSize: PtrUInt;
  Env: UnicodeString;
  WCmd, WExe, WCwd: UnicodeString;
  PExe, PCwd, PEnv: PWideChar;
  OK: Boolean;
  Err: DWORD;
  P: TPathLib;
begin
  { Execute program (MS Windows version) }
  if Length(Opt.PassFds) > 0 then
    raise EPyAssertionError.Create('pass_fds not supported on Windows.');
  { Windows takes one command line, not a list }
  if FArgs.IsText then
    CmdLine := FArgs.Text
  else
    CmdLine := List2Cmdline(FArgs.List);
  Executable := Opt.Executable;
  HasExecutable := Opt.HasExecutable;
  CloseFds := Opt.CloseFds;

  { Process startup details }
  if Opt.HasStartupInfo then
    SI := Opt.StartupInfo
  else
    SI := Default(TStartupInfo);
  { the caller's list is not changed }
  SI.HandleList := Copy(SI.HandleList);

  { either all three were set by GetHandles or none }
  UseStdHandles := (P2CRead <> -1) and (C2PWrite <> -1) and (ErrWrite <> -1);
  if UseStdHandles then
  begin
    SI.dwFlags := SI.dwFlags or STARTF_USESTDHANDLES;
    SI.hStdInput := THandle(P2CRead);
    SI.HasStdInput := True;
    SI.hStdOutput := THandle(C2PWrite);
    SI.HasStdOutput := True;
    SI.hStdError := THandle(ErrWrite);
    SI.HasStdError := True;
  end;

  HaveHandleList := Length(SI.HandleList) > 0;
  { If we were given an handle_list or need to create one }
  { a handle list says exactly which handles the child inherits }
  if HaveHandleList or (UseStdHandles and CloseFds) then
  begin
    HandleList := Copy(SI.HandleList);
    if UseStdHandles then
      HandleList := Concat(HandleList, [THandle(P2CRead), THandle(C2PWrite),
        THandle(ErrWrite)]);
    { _filter_handle_list: An handle with it's lowest two bits set might
      be a special console handle that if passed in lpAttributeList will
      cause it to fail. }
    Filtered := nil;
    { leave out console handles and doubles }
    for I := 0 to High(HandleList) do
      if ((HandleList[I] and 3) <> 3) or
        (GetFileType(HandleList[I]) <> FILE_TYPE_CHAR_) then
      begin
        Dup := False;
        for J := 0 to High(Filtered) do
          if Filtered[J] = HandleList[I] then
            Dup := True;
        if not Dup then
          Filtered := Concat(Filtered, [HandleList[I]]);
      end;
    SI.HandleList := Filtered;
    if Length(Filtered) > 0 then
      { When using the handle_list we always request to inherit handles
        but the only handles that will be inherited are the ones in the
        handle_list }
      CloseFds := False;
  end;

  { the shell runs in a hidden window }
  if Opt.Shell then
  begin
    SI.dwFlags := SI.dwFlags or STARTF_USESHOWWINDOW;
    SI.wShowWindow := SW_HIDE;
    if not HasExecutable or (Executable = '') then
    begin
      { gh-101283: without a fully-qualified path, before Windows checks
        the system directories, it first looks in the application
        directory, and also the current directory if
        NeedCurrentDirectoryForExePathW(ExeName) is true, so try to avoid
        executing unqualified "cmd.exe". }
      Comspec := OsEnviron.Get('ComSpec', '');
      P := NtPathLib;
      try
        if Comspec = '' then
        begin
          SystemRoot := OsEnviron.Get('SystemRoot', '');
          Comspec := P.Join([SystemRoot, 'System32', 'cmd.exe']);
          if not P.IsAbs(Comspec) then
            raise EPyFileNotFoundError.Create('shell not found: neither ' +
              '%ComSpec% nor %SystemRoot% is set');
        end;
        if P.IsAbs(Comspec) then
        begin
          Executable := Comspec;
          HasExecutable := True;
        end;
      finally
        P.Free;
      end;
    end
    else
      Comspec := Executable;
    { cmd.exe strips the outer quotes }
    CmdLine := Format('%s /c "%s"', [Comspec, CmdLine]);
  end;

  AuditPopen(Executable, HasExecutable, CmdLine, Opt);

  { Start the process }
  AttrList := nil;
  try
    try
      { fill the record for CreateProcessW }
      FillChar(SIEx, SizeOf(SIEx), 0);
      SIEx.StartupInfo.cb := SizeOf(SIEx);
      SIEx.StartupInfo.dwFlags := SI.dwFlags;
      SIEx.StartupInfo.wShowWindow := SI.wShowWindow;
      if SI.HasStdInput then
        SIEx.StartupInfo.hStdInput := SI.hStdInput;
      if SI.HasStdOutput then
        SIEx.StartupInfo.hStdOutput := SI.hStdOutput;
      if SI.HasStdError then
        SIEx.StartupInfo.hStdError := SI.hStdError;
      PEnv := nil;
      { without an own environment nil lets the child inherit ours }
      if Opt.HasEnv then
      begin
        Env := GetEnvironment(Opt.EnvNames, Opt.EnvValues);
        PEnv := PWideChar(Env);
      end;
      if Length(SI.HandleList) > 0 then
      begin
        { the first call only tells the size of the list }
        AttrSize := 0;
        InitializeProcThreadAttributeList(nil, 1, 0, AttrSize);
        GetMem(AttrList, AttrSize);
        if not InitializeProcThreadAttributeList(AttrList, 1, 0, AttrSize)
        then
        begin
          Err := GetLastError;
          FreeMem(AttrList);
          AttrList := nil;
          raise PyWindowsError(Err);
        end;
        if not UpdateProcThreadAttribute(AttrList, 0,
          PROC_THREAD_ATTRIBUTE_HANDLE_LIST, @SI.HandleList[0],
          Length(SI.HandleList) * SizeOf(THandle), nil, nil) then
          raise WinErr;
        SIEx.lpAttributeList := AttrList;
      end;
      if Pos(#0, CmdLine) > 0 then
        raise EPyValueError.Create('embedded null character');
      { CreateProcessW may change the command line, so it gets its own copy }
      WCmd := WS(CmdLine);
      UniqueString(WCmd);
      PExe := nil;
      if HasExecutable then
      begin
        WExe := WS(Executable);
        PExe := PWideChar(WExe);
      end;
      PCwd := nil;
      if Opt.HasCwd then
      begin
        WCwd := WS(Opt.Cwd);
        PCwd := PWideChar(WCwd);
      end;
      { inherit handles unless they were to be closed }
      OK := CreateProcessW(PExe, PWideChar(WCmd), nil, nil, not CloseFds,
        Opt.CreationFlags or EXTENDED_STARTUPINFO_PRESENT or
        CREATE_UNICODE_ENVIRONMENT_, PEnv, PCwd, SIEx.StartupInfo, PI);
      if not OK then
        raise WinErr;
    finally
      if AttrList <> nil then
      begin
        DeleteProcThreadAttributeList(AttrList);
        FreeMem(AttrList);
      end;
    end;
  finally
    { Child is launched. Close the parent's copy of those pipe handles
      that only the child should have open. You need to make sure that
      no handles to the write end of the output pipe are maintained in
      this process or else the pipe will not close when the child process
      exits and the ReadFile will hang. }
    ClosePipeFds(P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite);
  end;

  { Retain the process handle, but close the thread handle }
  FChildCreated := True;
  FHandle := PI.hProcess;
  FPid := PI.dwProcessId;
  CloseHandle(PI.hThread);
end;

{ the dead state is not used on Windows, where asking cannot fail }
function TPopen.InternalPoll(HasDeadState: Boolean; DeadState: Int64):
  Boolean;
var
  Code: DWORD;
begin
  { Check if child process has terminated. Returns returncode attribute.
    This method is called by __del__, so it can only refer to objects in
    its local scope. }
  if not FHasReturnCode then
    { a wait of 0 ms only asks }
    if WaitForSingleObject(FHandle, 0) = WAIT_OBJECT_0 then
    begin
      GetExitCodeProcess(FHandle, Code);
      FReturnCode := Code;
      FHasReturnCode := True;
    end;
  Result := FHasReturnCode;
end;

function TPopen.DoWait(HasTimeout: Boolean; Timeout: Double): Int64;
var
  TimeoutMillis: DWORD;
  Code: DWORD;
begin
  { Internal implementation of wait() on Windows. }
  { the wait in milliseconds; a time already past becomes 0 }
  if not HasTimeout then
    TimeoutMillis := INFINITE
  else if Timeout <= 0 then
    TimeoutMillis := 0
  else
    TimeoutMillis := DWORD(Trunc(Timeout * 1000));
  if not FHasReturnCode then
  begin
    { API note: Returns immediately if timeout_millis == 0. }
    if WaitForSingleObject(FHandle, TimeoutMillis) = WAIT_TIMEOUT then
      raise ETimeoutExpired.Create(FArgs, Timeout);
    GetExitCodeProcess(FHandle, Code);
    FReturnCode := Code;
    FHasReturnCode := True;
  end;
  Result := FReturnCode;
end;

function TPopen.DoCommunicate(const Input: string; HasInput: Boolean;
  EndTime: Double; HasEnd: Boolean; OrigTimeout: Double): TCommunicateResult;
var
  T: TReaderThread;
begin
  { Start reader threads feeding into a list hanging off of this object,
    unless they've already been started. }
  if (FStdout <> nil) and (FStdoutThread = nil) then
  begin
    { one thread for each pipe, as Windows cannot wait on pipes }
    T := TReaderThread.Create;
    T.Fh := FStdout;
    T.Owner := Self;
    T.Daemon := True;
    FStdoutThread := T;
    T.Start;
  end;
  if (FStderr <> nil) and (FStderrThread = nil) then
  begin
    T := TReaderThread.Create;
    T.Fh := FStderr;
    T.Owner := Self;
    T.Daemon := True;
    FStderrThread := T;
    T.Start;
  end;

  if FStdin <> nil then
    StdinWrite(Input, HasInput);

  { Wait for the reader threads, or time out. If we time out, the threads
    remain reading and the fds left open in case the user calls
    communicate again. }
  if FStdout <> nil then
  begin
    { a negative rest means the time is up: just look }
    if HasEnd then
      TReaderThread(FStdoutThread).Join(Max(RemainingTime(EndTime, True), 0))
    else
      TReaderThread(FStdoutThread).Join;
    if TReaderThread(FStdoutThread).IsAlive then
      raise ETimeoutExpired.Create(FArgs, OrigTimeout);
  end;
  if FStderr <> nil then
  begin
    if HasEnd then
      TReaderThread(FStderrThread).Join(Max(RemainingTime(EndTime, True), 0))
    else
      TReaderThread(FStderrThread).Join;
    if TReaderThread(FStderrThread).IsAlive then
      raise ETimeoutExpired.Create(FArgs, OrigTimeout);
  end;

  { Collect the output from and close both pipes, now that we know both
    have been read successfully. }
  Result := Default(TCommunicateResult);
  if FStdout <> nil then
  begin
    Result.Stdout := TReaderThread(FStdoutThread).Buffer;
    Result.HasStdout := True;
    FStdout.Close;
  end;
  if FStderr <> nil then
  begin
    Result.Stderr := TReaderThread(FStderrThread).Buffer;
    Result.HasStderr := True;
    FStderr.Close;
  end;
end;

procedure TPopen.SendSignal(Sig: Integer);
begin
  { Send a signal to the process. Don't signal a process that we know has
    already died. }
  if FHasReturnCode then
    Exit;
  { the only real signal; the two others are console events }
  if Sig = SIGTERM_ then
    Terminate
  else if Sig = CTRL_C_EVENT then
    OsKill(FPid, CTRL_C_EVENT)
  else if Sig = CTRL_BREAK_EVENT then
    OsKill(FPid, CTRL_BREAK_EVENT)
  else
    raise EPyValueError.CreateFmt('Unsupported signal: %d', [Sig]);
end;

procedure TPopen.Terminate;
var
  Rc: DWORD;
  E: EPyOSError;
begin
  { Terminates the process. Don't terminate a process that we know has
    already died. }
  if FHasReturnCode then
    Exit;
  { exit code 1 is what Python uses }
  if not TerminateProcess(FHandle, 1) then
  begin
    E := WinErr;
    if E is EPyPermissionError then
    begin
      { ERROR_ACCESS_DENIED (winerror 5) is received when the process
        already died. }
      E.Free;
      GetExitCodeProcess(FHandle, Rc);
      if Rc = STILL_ACTIVE_ then
        raise WinErr;
      FReturnCode := Rc;
      FHasReturnCode := True;
    end
    else
      raise E;
  end;
end;

{ on Windows there is nothing stronger than Terminate }
procedure TPopen.Kill;
begin
  Terminate;
end;

{$ELSE}

{ ---- POSIX methods ---- }

{ -1 means that the stream is not redirected }
procedure TPopen.GetHandles(const AStdin, AStdout, AStderr: TStdArg;
  out P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt);
var
  ErrCloseFds: array of Integer;
  R, W, I: Integer;

  { both ends, to be closed if something fails }
  procedure Track(A, B: Integer);
  begin
    ErrCloseFds := Concat(ErrCloseFds, [A, B]);
  end;

  { a wish of the caller for the size of the pipe buffer, Linux only }
  procedure SetPipeSize(Fd: Integer);
  begin
    {$IFDEF LINUX}
    if FPipeSize > 0 then
      if FpFcntl(Fd, F_SETPIPE_SZ, FPipeSize) = -1 then
        raise PyOSError(fpgeterrno);
    {$ENDIF}
  end;

begin
  { Construct and return tuple with IO objects: p2cread, p2cwrite,
    c2pread, c2pwrite, errread, errwrite }
  P2CRead := -1;
  P2CWrite := -1;
  C2PRead := -1;
  C2PWrite := -1;
  ErrRead := -1;
  ErrWrite := -1;
  ErrCloseFds := nil;
  try
    { stdin: the child reads, so the write end is ours }
    case AStdin.Kind of
      skNone: ;
      skPipe:
        begin
          OsPipe(R, W);
          P2CRead := R;
          P2CWrite := W;
          Track(R, W);
          SetPipeSize(W);
        end;
      skDevnull: P2CRead := GetDevnull;
      skFd: P2CRead := AStdin.Fd;
      skFile: P2CRead := AStdin.FileObj.Fileno;
      { STDOUT is an int, so the child is given fd -2 }
      skStdout: P2CRead := Subprocess.STDOUT;
    end;

    { stdout: the child writes, so the read end is ours }
    case AStdout.Kind of
      skNone: ;
      skPipe:
        begin
          OsPipe(R, W);
          C2PRead := R;
          C2PWrite := W;
          Track(R, W);
          SetPipeSize(W);
        end;
      skDevnull: C2PWrite := GetDevnull;
      skFd: C2PWrite := AStdout.Fd;
      skFile: C2PWrite := AStdout.FileObj.Fileno;
      skStdout: C2PWrite := Subprocess.STDOUT;
    end;

    { stderr: the same, but it may also go where the output goes }
    case AStderr.Kind of
      skNone: ;
      skPipe:
        begin
          OsPipe(R, W);
          ErrRead := R;
          ErrWrite := W;
          Track(R, W);
          SetPipeSize(W);
        end;
      skStdout:
        if C2PWrite <> -1 then
          ErrWrite := C2PWrite
        else
          { sys.__stdout__.fileno() }
          ErrWrite := 1;
      skDevnull: ErrWrite := GetDevnull;
      skFd: ErrWrite := AStderr.Fd;
      skFile: ErrWrite := AStderr.FileObj.Fileno;
    end;
  { close all that was opened so far }
  except
    if FHasDevnull then
    begin
      ErrCloseFds := Concat(ErrCloseFds, [FDevnull]);
      FHasDevnull := False;
    end;
    for I := 0 to High(ErrCloseFds) do
      try
        OsClose(ErrCloseFds[I]);
      except
        on E: EPyOSError do ;
      end;
    raise;
  end;
end;

{ a pointer for the C library, which would stop at a null byte }
function CStr(const S: string): PChar;
begin
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null byte');
  Result := PChar(S);
end;

procedure TPopen.ExecuteChild(const Opt: TPopenOptions; P2CRead, P2CWrite,
  C2PRead, C2PWrite, ErrRead, ErrWrite: PtrInt; Gid: Int64;
  const Gids: array of Int64; HasGids: Boolean; Uid: Int64);
var
  ArgList, EnvList, ExecutableList, Dirs: TStringArray;
  Executable, OrigExecutable, Key: string;
  ErrpipeRead, ErrpipeWrite, LowFd: Integer;
  LowFdsToClose: array of Integer;
  FdsToKeep: TCIntArray;
  I, J, Tmp, WPid, Sts: Integer;
  ErrpipeData, Part: RawByteString;
  B: TByteArray;
  Parts: array of RawByteString;
  ExceptionName, HexErrno, ErrMsg, ErrFilename: string;
  HasFilename, Found: Boolean;
  ErrnoNum: Integer;
  A: TChildArgs;
  Names, Values: TStringArray;
  P: TPathLib;
  PidOut: pid_t;
begin
  { Execute program (POSIX version) }
  { one text is a list with just the program }
  if FArgs.IsText then
    ArgList := TStringArray.Create(FArgs.Text)
  else
    ArgList := Copy(FArgs.List);

  { the shell gets the command as the argument of -c }
  if Opt.Shell then
  begin
    ArgList := Concat(TStringArray.Create('/bin/sh', '-c'), ArgList);
    if Opt.HasExecutable and (Opt.Executable <> '') then
      ArgList[0] := Opt.Executable;
  end;

  { the program to run may differ from the first argument }
  if Opt.HasExecutable then
    Executable := Opt.Executable
  else
    Executable := ArgList[0];

  AuditPopen(Executable, True, ArgsRepr(ArgsOf(ArgList)), Opt);

  OrigExecutable := Executable;

  { For transferring possible exec failure from child to parent. Data
    format: "exception name:hex errno:description". Pickle is not used;
    it is complex and involves memory allocation. }
  OsPipe(ErrpipeRead, ErrpipeWrite);
  { errpipe_write must not be in the standard io 0, 1, or 2 fd range. }
  LowFdsToClose := nil;
  { each dup gives a higher number; the low ones are closed afterwards }
  while ErrpipeWrite < 3 do
  begin
    LowFdsToClose := Concat(LowFdsToClose, [ErrpipeWrite]);
    ErrpipeWrite := OsDup(ErrpipeWrite);
  end;
  for LowFd in LowFdsToClose do
    OsClose(LowFd);
  ErrpipeData := '';
  try
    try
      { We must avoid complex work that could involve malloc or free in
        the child process to avoid potential deadlocks, thus we do all
        this here. and pass it to fork_exec() }
      A := Default(TChildArgs);
      { the environment as NAME=value texts }
      if Opt.HasEnv then
      begin
        EnvList := nil;
        for I := 0 to High(Opt.EnvNames) do
        begin
          Key := Opt.EnvNames[I];
          if Pos('=', Key) > 0 then
            raise EPyValueError.Create('illegal environment variable name');
          EnvList := Concat(EnvList, [Key + '=' + Opt.EnvValues[I]]);
        end;
        Names := Opt.EnvNames;
        Values := Opt.EnvValues;
      end
      else
      begin
        { os.environ, which putenv() keeps for the child in Python }
        OsEnviron.Copy(Names, Values);
        EnvList := nil;
        for I := 0 to High(Names) do
          EnvList := Concat(EnvList, [Names[I] + '=' + Values[I]]);
      end;
      P := PosixPathLib;
      try
        { a path with a directory is used as it is, else PATH is searched }
        if P.DirName(Executable) <> '' then
          ExecutableList := TStringArray.Create(Executable)
        else
        begin
          { This matches the behavior of os._execvpe(). }
          if Opt.HasEnv then
            Dirs := OsGetExecPath(Opt.EnvNames, Opt.EnvValues)
          else
            Dirs := OsGetExecPath;
          ExecutableList := nil;
          for I := 0 to High(Dirs) do
            ExecutableList := Concat(ExecutableList,
              [P.Join([Dirs[I], Executable])]);
        end;
      finally
        P.Free;
      end;
      { the descriptors to keep: each once, and sorted }
      { fds_to_keep = set(pass_fds); fds_to_keep.add(errpipe_write) }
      FdsToKeep := nil;
      for I := -1 to High(Opt.PassFds) do
      begin
        if I = -1 then
          Tmp := ErrpipeWrite
        else
          Tmp := Opt.PassFds[I];
        if Tmp < 0 then
          raise EPyValueError.Create('bad value(s) in fds_to_keep');
        Found := False;
        for J := 0 to High(FdsToKeep) do
          if FdsToKeep[J] = Tmp then
            Found := True;
        if not Found then
          FdsToKeep := Concat(FdsToKeep, [cint(Tmp)]);
      end;
      { an insertion sort, as there are few }
      for I := 1 to High(FdsToKeep) do
      begin
        J := I;
        while (J > 0) and (FdsToKeep[J - 1] > FdsToKeep[J]) do
        begin
          Tmp := FdsToKeep[J - 1];
          FdsToKeep[J - 1] := FdsToKeep[J];
          FdsToKeep[J] := Tmp;
          Dec(J);
        end;
      end;

      { what fork_exec converts, and keeps alive until the fork }
      { lists that end with nil, as execve wants them }
      SetLength(A.Argv, Length(ArgList) + 1);
      for I := 0 to High(ArgList) do
        A.Argv[I] := CStr(ArgList[I]);
      A.Argv[Length(ArgList)] := nil;
      SetLength(A.ExecArray, Length(ExecutableList));
      for I := 0 to High(ExecutableList) do
        A.ExecArray[I] := CStr(ExecutableList[I]);
      SetLength(A.Envp, Length(EnvList) + 1);
      for I := 0 to High(EnvList) do
        A.Envp[I] := CStr(EnvList[I]);
      A.Envp[Length(EnvList)] := nil;
      A.HasEnvp := True;
      A.Cwd := nil;
      if Opt.HasCwd then
        A.Cwd := CStr(Opt.Cwd);
      A.P2CRead := P2CRead;
      A.P2CWrite := P2CWrite;
      A.C2PRead := C2PRead;
      A.C2PWrite := C2PWrite;
      A.ErrRead := ErrRead;
      A.ErrWrite := ErrWrite;
      A.ErrpipeRead := ErrpipeRead;
      A.ErrpipeWrite := ErrpipeWrite;
      A.CloseFds := Opt.CloseFds;
      A.RestoreSignals := Opt.RestoreSignals;
      A.CallSetsid := Opt.StartNewSession;
      A.PgidToSet := Opt.ProcessGroup;
      A.Gid := Gid;
      { -1: leave the groups alone; 0 would remove all of them }
      A.ExtraGroupSize := -1;
      if HasGids then
      begin
        A.ExtraGroupSize := Length(Gids);
        SetLength(A.ExtraGroups, Length(Gids));
        for I := 0 to High(Gids) do
          A.ExtraGroups[I] := cuint(Gids[I]);
      end;
      A.Uid := Uid;
      A.ChildUmask := Opt.Umask;
      A.FdsToKeep := FdsToKeep;
      A.PreexecFn := Opt.PreexecFn;

      { from here the child runs ChildExec, which never returns }
      PidOut := c_fork;
      if PidOut = 0 then
        ChildExec(A);
      { no child was made }
      if PidOut = -1 then
        raise PyOSError(c_errno^);
      FPid := PidOut;
      FChildCreated := True;
    finally
      { be sure the FD is closed no matter what }
      { the pipe must have no writer here, or the read below would never end }
      OsClose(ErrpipeWrite);
    end;

    ClosePipeFds(P2CRead, P2CWrite, C2PRead, C2PWrite, ErrRead, ErrWrite);

    { Wait for exec to fail or succeed; possibly raising an exception
      (limited in size) }
    { a successful exec closes the pipe, so nothing arrives }
    repeat
      B := OsRead(ErrpipeRead, 50000);
      Part := StrOf(B);
      ErrpipeData := ErrpipeData + Part;
    until (Part = '') or (Length(ErrpipeData) > 50000);
  finally
    { be sure the FD is closed no matter what }
    OsClose(ErrpipeRead);
  end;

  { the child told of an error: collect it, then raise the same here }
  if ErrpipeData <> '' then
  begin
    try
      WPid := OsWaitpid(FPid, 0, Sts);
      if WPid = FPid then
        HandleExitStatus(Sts)
      else
      begin
        { not our child any more, so the code is unknown }
        FReturnCode := High(Int64);
        FHasReturnCode := True;
      end;
    except
      on E: EPyChildProcessError do ;
    end;

    { split at the first two colons; the message may hold more of them }
    { exception_name, hex_errno, err_msg = errpipe_data.split(b':', 2) }
    Parts := nil;
    Part := ErrpipeData;
    for I := 1 to 2 do
    begin
      J := Pos(':', Part);
      if J = 0 then
        Break;
      Parts := Concat(Parts, [Copy(Part, 1, J - 1)]);
      Part := Copy(Part, J + 1, MaxInt);
    end;
    if Length(Parts) = 2 then
    begin
      ExceptionName := Parts[0];
      HexErrno := Parts[1];
      { err_msg.decode(): the messages of the child are ASCII }
      ErrMsg := Part;
    end
    { something else wrote to the pipe }
    else
    begin
      ExceptionName := 'SubprocessError';
      HexErrno := '0';
      ErrMsg := 'Bad exception data from child: ' +
        PythonReprBytes(ErrpipeData);
    end;
    if (ExceptionName = 'OSError') and (HexErrno <> '') then
    begin
      ErrnoNum := StrToInt('$' + HexErrno);
      HasFilename := True;
      { a text of the child's own says which step failed }
      if ErrMsg = 'noexec:chdir' then
      begin
        ErrMsg := '';
        { The error must be from chdir(cwd). }
        ErrFilename := Opt.Cwd;
        HasFilename := Opt.HasCwd;
      end
      else if ErrMsg = 'noexec' then
      begin
        ErrMsg := '';
        HasFilename := False;
      end
      else
        ErrFilename := OrigExecutable;
      if ErrnoNum <> 0 then
        ErrMsg := OsStrerror(ErrnoNum);
      { the class follows the number: FileNotFoundError, PermissionError, ...
        }
      if HasFilename then
        raise PyOSErrorClass(ErrnoNum).CreateFile(ErrnoNum, ErrMsg,
          PythonReprStr(ErrFilename))
      else
        raise PyOSErrorClass(ErrnoNum).CreateErrno(ErrnoNum, ErrMsg);
    end;
    raise ESubprocessError.Create(ErrMsg);
  end;
end;

{ turns the status of waitpid into a return code }
procedure TPopen.HandleExitStatus(Sts: Integer);
begin
  { All callers to this function MUST hold self._waitpid_lock. This method
    is called (indirectly) by __del__, so it cannot reference anything
    outside of the local scope (nor can any methods it calls). }
  if WIFSTOPPED(Sts) then
    FReturnCode := -WSTOPSIG(Sts)
  else
    FReturnCode := OsWaitstatusToExitcode(Sts);
  FHasReturnCode := True;
end;

{ asks without waiting; HasDeadState tells what to store on an error }
function TPopen.InternalPoll(HasDeadState: Boolean; DeadState: Int64):
  Boolean;
var
  WPid, Sts: Integer;
begin
  { Check if child process has terminated. Returns returncode attribute.
    This method is called by __del__, so it cannot reference anything
    outside of the local scope (nor can any methods it calls). }
  if not FHasReturnCode then
  begin
    if TryEnterCriticalSection(FWaitpidLock) = 0 then
      { Something else is busy calling waitpid. Don't allow two at once.
        We know nothing yet. }
      Exit(False);
    try
      if FHasReturnCode then
        Exit(True);  { Another thread waited. }
      { WNOHANG: 0 comes back while the child runs }
      try
        WPid := OsWaitpid(FPid, WNOHANG, Sts);
        if WPid = FPid then
          HandleExitStatus(Sts);
      except
        on E: EPyOSError do
          if HasDeadState then
          begin
            FReturnCode := DeadState;
            FHasReturnCode := True;
          end
          else if E.Errno = PY_ECHILD then
          begin
            { This happens if SIGCLD is set to be ignored or waiting for
              child processes has otherwise been disabled for our process.
              This child is dead, we can't get the status.
              http://bugs.python.org/issue15756 }
            FReturnCode := 0;
            FHasReturnCode := True;
          end;
      end;
    finally
      LeaveCriticalSection(FWaitpidLock);
    end;
  end;
  Result := FHasReturnCode;
end;

procedure TPopen.TryWait(WaitFlags: Integer; out Pid, Sts: Integer);
begin
  { All callers to this function MUST hold self._waitpid_lock. }
  try
    Pid := OsWaitpid(FPid, WaitFlags, Sts);
  except
    on E: EPyChildProcessError do
    begin
      { This happens if SIGCLD is set to be ignored or waiting for child
        processes has otherwise been disabled for our process. This child
        is dead, we can't get the status. }
      Pid := FPid;
      Sts := 0;
    end;
  end;
end;

{ waits for the child, with or without a limit }
function TPopen.DoWait(HasTimeout: Boolean; Timeout: Double): Int64;
var
  EndTime, Delay, Remaining: Double;
  WPid, Sts: Integer;
  Done: Boolean;
begin
  { Internal implementation of wait() on POSIX. }
  if FHasReturnCode then
    Exit(FReturnCode);

  if HasTimeout then
  begin
    EndTime := MonoTime + Timeout;
    { Enter a busy loop if we have a timeout. This busy loop was cribbed
      from Lib/threading.py in Thread.wait() at r71065. }
    Delay := 0.0005;  { 500 us -> initial delay of 1 ms }
    repeat
      Done := False;
      { when another thread holds the lock, just try again later }
      if TryEnterCriticalSection(FWaitpidLock) <> 0 then
        try
          if FHasReturnCode then
            Done := True  { Another thread waited. }
          else
          begin
            TryWait(WNOHANG, WPid, Sts);
            if WPid = FPid then
            begin
              HandleExitStatus(Sts);
              Done := True;
            end;
          end;
        finally
          LeaveCriticalSection(FWaitpidLock);
        end;
      if Done then
        Break;
      { wait twice as long each time, up to 50 ms and never past the end }
      Remaining := RemainingTime(EndTime, True);
      if Remaining <= 0 then
        raise ETimeoutExpired.Create(FArgs, Timeout);
      Delay := Min(Min(Delay * 2, Remaining), 0.05);
      Sleep(Max(1, Round(Delay * 1000)));
    until False;
  end
  else
    while not FHasReturnCode do
    begin
      EnterCriticalSection(FWaitpidLock);
      try
        if FHasReturnCode then
          Break;  { Another thread waited. }
        TryWait(0, WPid, Sts);
        { Check the pid and loop as waitpid has been known to return 0
          even without WNOHANG in odd situations. http://bugs.python.org/
          issue14396. }
        if WPid = FPid then
          HandleExitStatus(Sts);
      finally
        LeaveCriticalSection(FWaitpidLock);
      end;
    end;
  Result := FReturnCode;
end;

{ keeps the input and how much of it was sent }
procedure TPopen.SaveInput(const Input: string; HasInput: Boolean);
begin
  { This method is called from the _communicate_with_*() methods so that
    if we time out while communicating, we can continue sending input if
    we retry. }
  if (FStdin <> nil) and not FHasInput then
  begin
    FInputOffset := 0;
    FInput := Input;
    FHasInput := HasInput;
    if HasInput and FTextMode then
      FInput := StrOf(CodecEncodeText(Input, TTextIOBase(FStdin).Encoding,
        TTextIOBase(FStdin).Errors));
  end;
end;

{ moves data on all three pipes at once, so none of them can block }
function TPopen.DoCommunicate(const Input: string; HasInput: Boolean;
  EndTime: Double; HasEnd: Boolean; OrigTimeout: Double): TCommunicateResult;
var
  Selector: TPollSelector;
  Ready: TSelectorReadyArray;
  K: Integer;
  Fd: Integer;
  Timeout: Double;
  Chunk: RawByteString;
  Data: TByteArray;
  N: Integer;
  StdinFd, StdoutFd, StderrFd: Integer;
begin
  if (FStdin <> nil) and not FCommunicationStarted then
  begin
    { Flush stdio buffer. This might block, if the user has been writing
      to .stdin in an uncontrolled fashion. }
    try
      FStdin.Flush;
    except
      on E: EPyBrokenPipeError do
        { communicate() must ignore BrokenPipeError. };
    end;
    { no input: closing the pipe tells the child so }
    if not HasInput or (Input = '') then
      try
        FStdin.Close;
      except
        on E: EPyBrokenPipeError do
          { communicate() must ignore BrokenPipeError. };
      end;
  end;

  { Only create this mapping if we haven't already. }
  if not FCommunicationStarted then
  begin
    FOutStarted := FStdout <> nil;
    FErrStarted := FStderr <> nil;
    FOutBuff := '';
    FErrBuff := '';
    FOutChunks := False;
    FErrChunks := False;
  end;

  SaveInput(Input, HasInput);

  StdinFd := -1;
  StdoutFd := -1;
  StderrFd := -1;
  Selector := TPollSelector.Create;
  try
    { wait on each pipe that is still in use }
    if (FStdin <> nil) and HasInput and (Input <> '') then
    begin
      StdinFd := FStdin.Fileno;
      Selector.RegisterFd(StdinFd, EVENT_WRITE);
    end;
    if (FStdout <> nil) and not FStdout.Closed then
    begin
      StdoutFd := FStdout.Fileno;
      Selector.RegisterFd(StdoutFd, EVENT_READ);
    end;
    if (FStderr <> nil) and not FStderr.Closed then
    begin
      StderrFd := FStderr.Fileno;
      Selector.RegisterFd(StderrFd, EVENT_READ);
    end;

    { each pipe is unregistered when it ends, so this stops by itself }
    while Selector.GetMap.Count > 0 do
    begin
      { the time that is left for this round }
      Timeout := RemainingTime(EndTime, HasEnd);
      if HasEnd and (Timeout < 0) then
      begin
        CheckTimeout(EndTime, HasEnd, OrigTimeout, True);
        raise EPyRuntimeError.Create('_check_timeout(..., ' +
          'skip_check_and_raise=True) failed to raise TimeoutExpired.');
      end;

      if HasEnd then
        Ready := Selector.SelectTimeout(Timeout)
      else
        Ready := Selector.SelectNone;
      CheckTimeout(EndTime, HasEnd, OrigTimeout);

      { XXX Rewrite these to use non-blocking I/O on the file objects;
        they are no longer using C stdio! }

      for K := 0 to High(Ready) do
      begin
        Fd := Ready[K].Key.Fd;
        if (Fd = StdinFd) and (FStdin <> nil) then
        begin
          { never more than the pipe takes at once, or the write could block }
          Chunk := Copy(FInput, FInputOffset + 1, PIPE_BUF);
          try
            N := OsWrite(Fd, BytesOf(Chunk));
            Inc(FInputOffset, N);
            { all sent: closing the pipe tells the child so }
            if FInputOffset >= Length(FInput) then
            begin
              Selector.Unregister(Fd);
              FStdin.Close;
            end;
          except
            { the child does not read any more, which is no error }
            on E: EPyBrokenPipeError do
            begin
              Selector.Unregister(Fd);
              FStdin.Close;
            end;
          end;
        end
        else if (Fd = StdoutFd) or (Fd = StderrFd) then
        begin
          Data := OsRead(Fd, 32768);
          { no data means that the child closed its end }
          if Data = nil then
          begin
            Selector.Unregister(Fd);
            if Fd = StdoutFd then
              FStdout.Close
            else
              FStderr.Close;
          end;
          { collect the data; a timeout shows what there is so far }
          if Fd = StdoutFd then
          begin
            FOutBuff := FOutBuff + StrOf(Data);
            FOutChunks := True;
          end
          else
          begin
            FErrBuff := FErrBuff + StrOf(Data);
            FErrChunks := True;
          end;
        end;
      end;
    end;
  finally
    Selector.Free;
  end;

  { the pipes are closed, now wait for the end }
  if HasEnd then
    DoWait(True, RemainingTime(EndTime, True))
  else
    DoWait(False, 0);

  { All data exchanged. Translate lists into strings. }
  Result := Default(TCommunicateResult);
  if FOutStarted then
  begin
    Result.Stdout := FOutBuff;
    Result.HasStdout := True;
  end;
  if FErrStarted then
  begin
    Result.Stderr := FErrBuff;
    Result.HasStderr := True;
  end;

  { Translate newlines, if requested. This also turns bytes into strings. }
  if FTextMode then
  begin
    if Result.HasStdout then
      Result.Stdout := TranslateNewlines(Result.Stdout,
        TTextIOBase(FStdout).Encoding, TTextIOBase(FStdout).Errors);
    if Result.HasStderr then
      Result.Stderr := TranslateNewlines(Result.Stderr,
        TTextIOBase(FStderr).Encoding, TTextIOBase(FStderr).Errors);
  end;
end;

{ a signal goes to the child only while its pid is surely its own }
procedure TPopen.SendSignal(Sig: Integer);
begin
  { bpo-38630: Polling reduces the risk of sending a signal to the wrong
    process: if the process completed, the Popen.returncode attribute is
    updated. }
  Poll;
  if FHasReturnCode then
    { Skip signalling a process that we know has already died. }
    Exit;
  try
    OsKill(FPid, Sig);
  except
    on E: EPyProcessLookupError do
      { Suppress the race condition error; bpo-40550. };
  end;
end;

procedure TPopen.Terminate;
begin
  { Terminate the process with SIGTERM }
  SendSignal(SIGTERM_);
end;

procedure TPopen.Kill;
begin
  { Kill the process with SIGKILL }
  SendSignal(SIGKILL_);
end;

{$ENDIF}

{ ---- functions ---- }

{ runs the command and gives its return code }
function Call(const AArgs: TSubprocessArgs; const Opt: TRunOptions): Int64;
var
  P: TPopen;
begin
  P := TPopen.Create(AArgs, Opt.Popen);
  try
    try
      try
        if Opt.HasTimeout then
          Result := P.Wait(Opt.Timeout)
        else
          Result := P.Wait;
      except
        { Including KeyboardInterrupt, wait handled that. }
        { a timeout, for one: do not leave the child running }
        P.Kill;
        { We don't call p.wait() again as p.__exit__ does that for us. }
        raise;
      end;
    finally
      P.ExitContext;
    end;
  finally
    P.Free;
  end;
end;

{ like Call, but a code other than 0 is an error }
function CheckCall(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): Int64;
var
  RetCode: Int64;
begin
  RetCode := Call(AArgs, Opt);
  if RetCode <> 0 then
    raise ECalledProcessError.Create(RetCode, AArgs);
  Result := 0;
end;

{ the output as the result; both options below are set here }
function CheckOutput(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): string;
var
  O: TRunOptions;
  R: TCompletedProcess;
begin
  if Opt.Popen.Stdout.Kind <> skNone then
    raise EPyValueError.Create(
      'stdout argument not allowed, it will be overridden.');
  if Opt.Check then
    raise EPyValueError.Create(
      'check argument not allowed, it will be overridden.');
  O := Opt;
  O.Popen.Stdout := StdPipe;
  O.Check := True;
  R := Run(AArgs, O);
  try
    Result := R.Stdout;
  finally
    R.Free;
  end;
end;

{ runs the command and collects everything about it }
function Run(const AArgs: TSubprocessArgs;
  const Opt: TRunOptions): TCompletedProcess;
var
  O: TPopenOptions;
  P: TPopen;
  Res: TCommunicateResult;
  RetCode: Int64;
begin
  O := Opt.Popen;
  { input needs a pipe to go through }
  if Opt.HasInput then
  begin
    if O.Stdin.Kind <> skNone then
      raise EPyValueError.Create(
        'stdin and input arguments may not both be used.');
    O.Stdin := StdPipe;
  end;

  { capture_output is short for two pipes }
  if Opt.CaptureOutput then
  begin
    if (O.Stdout.Kind <> skNone) or (O.Stderr.Kind <> skNone) then
      raise EPyValueError.Create('stdout and stderr arguments may not be ' +
        'used with capture_output.');
    O.Stdout := StdPipe;
    O.Stderr := StdPipe;
  end;

  { the child is killed on any error, and waited for in all cases }
  P := TPopen.Create(AArgs, O);
  try
    try
      try
        Res := P.Communicate(Opt.Input, Opt.HasInput, Opt.Timeout,
          Opt.HasTimeout);
      except
        on E: ETimeoutExpired do
        begin
          P.Kill;
          {$IFDEF WINDOWS}
          { Windows accumulates the output in a single blocking read()
            call run on child threads, with the timeout being done in a
            join() on those threads. communicate() _after_ kill() is
            required to collect that and add it to the exception. }
          Res := P.Communicate;
          E.HasOutput := Res.HasStdout;
          E.Output := Res.Stdout;
          E.HasStderr := Res.HasStderr;
          E.Stderr := Res.Stderr;
          E.IsText := P.TextMode;
          {$ELSE}
          { POSIX _communicate already populated the output so far into
            the TimeoutExpired exception. }
          P.Wait;
          {$ENDIF}
          raise;
        end;
        on E: Exception do
        begin
          { Including KeyboardInterrupt, communicate handled that. }
          P.Kill;
          { We don't call process.wait() as .__exit__ does that for us. }
          raise;
        end;
      end;
      P.Poll;
      RetCode := P.ReturnCode;
      { the exception carries the output as well }
      if Opt.Check and (RetCode <> 0) then
        raise ECalledProcessError.CreateOutput(RetCode, P.Args,
          Res.HasStdout, Res.Stdout, Res.HasStderr, Res.Stderr, P.TextMode);
    finally
      P.ExitContext;
    end;
    { the caller frees the result }
    Result := TCompletedProcess.Create(P.Args, RetCode);
    Result.Stdout := Res.Stdout;
    Result.HasStdout := Res.HasStdout;
    Result.Stderr := Res.Stderr;
    Result.HasStderr := Res.HasStderr;
    Result.IsText := P.TextMode;
  finally
    P.Free;
  end;
end;

{ quotes the arguments as the C library of Microsoft reads them back }
function List2Cmdline(const Seq: array of string): string;
var
  I, K: Integer;
  Arg, BsBuf: string;
  NeedQuote: Boolean;
  C: Char;
begin
  { See
    http://msdn.microsoft.com/en-us/library/17w5ykft.aspx
    or search http://msdn.microsoft.com for
    "Parsing C++ Command-Line Arguments" }
  Result := '';
  for I := 0 to High(Seq) do
  begin
    Arg := Seq[I];
    { backslashes wait here until it is known what follows them }
    BsBuf := '';

    { Add a space to separate this argument from the others }
    if I > 0 then
      Result := Result + ' ';

    { only blanks, tabs and empty arguments need quotes }
    NeedQuote := (Pos(' ', Arg) > 0) or (Pos(#9, Arg) > 0) or (Arg = '');
    if NeedQuote then
      Result := Result + '"';

    for K := 1 to Length(Arg) do
    begin
      C := Arg[K];
      if C = '\' then
        { Don't know if we need to double yet. }
        BsBuf := BsBuf + C
      { a quote needs a backslash, and those before it must be doubled }
      else if C = '"' then
      begin
        { Double backslashes. }
        Result := Result + StringOfChar('\', Length(BsBuf) * 2);
        BsBuf := '';
        Result := Result + '\"';
      end
      else
      begin
        { Normal char }
        if BsBuf <> '' then
        begin
          Result := Result + BsBuf;
          BsBuf := '';
        end;
        Result := Result + C;
      end;
    end;

    { Add remaining backslashes, if any. }
    if BsBuf <> '' then
      Result := Result + BsBuf;

    { those before the closing quote are doubled as well }
    if NeedQuote then
    begin
      Result := Result + BsBuf;
      Result := Result + '"';
    end;
  end;
end;

{ runs a command in the shell; output and errors go together }
function GetStatusOutput(const Cmd: string; const Encoding: string;
  const Errors: string): TStatusOutput;
var
  O: TRunOptions;
  Data: string;
begin
  O := RunOptions;
  O.Popen.Shell := True;
  O.Popen.Text := tsTrue;
  O.Popen.Stderr := StdStdout;
  O.Popen.Encoding := Encoding;
  O.Popen.HasEncoding := Encoding <> '';
  O.Popen.Errors := Errors;
  O.Popen.HasErrors := Errors <> '';
  { a failing command is no error here, its code is part of the result }
  try
    Data := CheckOutput(ArgsOf(Cmd), O);
    Result.ExitCode := 0;
  except
    on E: ECalledProcessError do
    begin
      Data := E.Output;
      Result.ExitCode := E.ReturnCode;
    end;
  end;
  { only the last line end is removed }
  if Copy(Data, Length(Data), 1) = #10 then
    SetLength(Data, Length(Data) - 1);
  Result.Output := Data;
end;

{ the output alone, without the code }
function GetOutput(const Cmd: string; const Encoding: string;
  const Errors: string): string;
begin
  Result := GetStatusOutput(Cmd, Encoding, Errors).Output;
end;

{$IFDEF UNIX}
initialization
  { learn the present handler by setting another, then put it back }
  InitCriticalSection(ActiveLock);
  { a Python process starts with SIGPIPE ignored }
  OldPipeAction := c_signal(C_SIGPIPE, C_SIG_IGN);
  if OldPipeAction <> C_SIG_DFL then
    c_signal(C_SIGPIPE, OldPipeAction);
finalization
  DoneCriticalSection(ActiveLock);
{$ENDIF}
end.
