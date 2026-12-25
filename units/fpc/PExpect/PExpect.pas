unit PExpect;

{ Talks to an interactive program as a person would: waits for a prompt,
  sends a line, reads what came before the next prompt.

  Port of pexpect 4.9.0 and of the parts of ptyprocess that it needs (both
  ISC license, LICENSE-pexpect.txt): spawn, expect, expect_exact, run,
  split_command_line and replwrap.REPLWrapper.

  Adaptations:
    - TExpecter holds all of expect and can be put on anything that reads
      and writes text; TSpawn is the one for a program in a terminal of its
      own (a pty). NetDevices uses TExpecter over SSH and Telnet.
    - EOF and TIMEOUT in a list of patterns are the constants EXPECT_EOF and
      EXPECT_TIMEOUT. If they are not in the list the errors EExpectEof and
      EExpectTimeout are raised, as in pexpect.
    - Before and After are strings, empty after EOF and TIMEOUT. Match is a
      TReMatch that belongs to the TExpecter and lives until the next call.
    - Text is handled as UTF-8, as with encoding='utf-8'; bytes that are not
      UTF-8 are kept as they are.
    - Regular expressions are compiled with DOTALL, and with IGNORECASE if
      IgnoreCase is set, as in pexpect. '$' matches at the end of what has
      come so far and is of little use.
    - RunProgram is run(); the answers to events are strings only.

  TSpawn needs a pty and raises ENotSupportedException on Windows, where
  pexpect has none either. The rest works there.

  Not ported: interact, which hands the terminal to the user; expect_async;
  pxssh, for which NetDevices and Ssh are the better way; the ANSI screen;
  popen_spawn and fdpexpect, for which one derives from TExpecter. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF UNIX}BaseUnix, Unix, TermIO,{$ENDIF}
  SysUtils, Classes, PyTypes, Re, TimeX;

const
  { may stand among the patterns }
  EXPECT_EOF = #0'EOF';
  EXPECT_TIMEOUT = #0'TIMEOUT';
  { the timeout of the object }
  DEFAULT_TIMEOUT = -1.0;
  { waits as long as it takes; None in Python }
  NO_TIMEOUT = -2.0;
  { of a program that a signal ended, or that still runs }
  NO_EXIT_STATUS = -1;
  REPL_PROMPT = '[PEXPECT_PROMPT>';
  REPL_CONTINUATION_PROMPT = '[PEXPECT_PROMPT+';

type
  { ExceptionPexpect }
  EExpectError = class(Exception);
  EExpectEof = class(EExpectError);
  EExpectTimeout = class(EExpectError);

  { expect() over any two-way stream of text }
  TExpecter = class
  private
    FBuffer: string;            { what is still to be searched }
    FSkipped: string;           { came before FBuffer, no longer searched }
    FBefore, FAfter: string;
    FMatch: TReMatch;
    FMatchIndex: Integer;
    FTimeout: Double;
    FWindow, FMaxRead: Integer;
    FIgnoreCase: Boolean;
    FDelay: Double;
    FLineSep: string;
    FLog, FLogRead, FLogSend: TStream;
    procedure Finish(const Pattern: string; Index: Integer);
    function Loop(const Patterns: TStringArray; Exact: Boolean;
      Seconds: Double): Integer;
    function FindFirst(const Patterns: TStringArray;
      const Compiled: array of TRePattern; Exact: Boolean;
      Fresh: SizeInt): Integer;
    procedure ToLog(Stream: TStream; const Text: string);
  protected
    { Some text, at most Max bytes. '' and AtEnd False if none came within
      Seconds (NO_TIMEOUT: no limit), '' and AtEnd True at the end }
    function ReadSome(Max: Integer; Seconds: Double; out AtEnd: Boolean):
      string; virtual; abstract;
    procedure WriteAll(const Text: string); virtual; abstract;
    { for the text of errors }
    function Describe: string; virtual;
  public
    constructor Create;
    destructor Destroy; override;
    { Waits until one of the patterns, which are regular expressions, comes.
      The result is its index; if several match, the one that starts first
      counts, and among those the first in the list }
    function Expect(const Pattern: string;
      Seconds: Double = DEFAULT_TIMEOUT): Integer; overload;
    function Expect(const Patterns: array of string;
      Seconds: Double = DEFAULT_TIMEOUT): Integer; overload;
    { the same with plain text }
    function ExpectExact(const Text: string;
      Seconds: Double = DEFAULT_TIMEOUT): Integer; overload;
    function ExpectExact(const Texts: array of string;
      Seconds: Double = DEFAULT_TIMEOUT): Integer; overload;
    { some text, read past expect; raises EExpectTimeout and EExpectEof }
    function ReadNonBlocking(Size: Integer = 1;
      Seconds: Double = DEFAULT_TIMEOUT): string;
    { up to Size bytes, or all until the end }
    function Read(Size: Integer = -1): string;
    { up to and with CR LF; '' at the end }
    function ReadLine: string;
    { these return the number of bytes }
    function Send(const Text: string): Integer; virtual;
    function SendLine(const Text: string = ''): Integer;
    procedure WriteLines(const Lines: array of string);
    { Ctrl and a key: 'c', '[', '?' ...; 0 if there is no such }
    function SendControl(Key: Char): Integer;
    { the text up to the match, and the match itself }
    property Before: string read FBefore;
    property After: string read FAfter;
    { nil after ExpectExact, EOF and TIMEOUT }
    property Match: TReMatch read FMatch;
    { -1 if the last call raised an error }
    property MatchIndex: Integer read FMatchIndex;
    { read, but not yet part of a match }
    property Buffer: string read FBuffer write FBuffer;
    { seconds, 30 at first }
    property Timeout: Double read FTimeout write FTimeout;
    { search only this many of the last bytes; 0 searches all }
    property SearchWindowSize: Integer read FWindow write FWindow;
    property MaxRead: Integer read FMaxRead write FMaxRead;
    property IgnoreCase: Boolean read FIgnoreCase write FIgnoreCase;
    { waits before each Send, so that a program that asks for a password
      has time to turn off the echo }
    property DelayBeforeSend: Double read FDelay write FDelay;
    property LineSep: string read FLineSep write FLineSep;
    { copies of the talk; the streams stay with the caller }
    property LogFile: TStream read FLog write FLog;
    property LogFileRead: TStream read FLogRead write FLogRead;
    property LogFileSend: TStream read FLogSend write FLogSend;
  end;

  { spawn: a program in a terminal of its own }
  TSpawn = class(TExpecter)
  private
    FCommand: string;
    FArgs: TStringArray;
    FPid: LongInt;
    FFd: LongInt;
    FEnded: Boolean;
    FExitStatus, FSignalStatus: Integer;
    FAtEof: Boolean;
    FEcho: Boolean;
    procedure Start(const Cwd: string; const Env: TStringArray; Echo:
      Boolean; Rows, Columns: Integer);
    function Reap(Block: Boolean): Boolean;
    function WaitEnd(Seconds: Double): Boolean;
  protected
    function ReadSome(Max: Integer; Seconds: Double; out AtEnd: Boolean):
      string; override;
    procedure WriteAll(const Text: string); override;
    function Describe: string; override;
  public
    { Command is split as by SplitCommandLine; no shell is involved. Env
      holds NAME=value and replaces the whole environment, nil keeps it }
    constructor Create(const Command: string; const Cwd: string = '';
      const Env: TStringArray = nil; Echo: Boolean = True;
      Rows: Integer = 24; Columns: Integer = 80);
    constructor CreateArgs(const FileName: string; const Args:
      TStringArray; const Cwd: string = ''; const Env: TStringArray = nil;
      Echo: Boolean = True; Rows: Integer = 24; Columns: Integer = 80);
    { also ends the program, see Close }
    destructor Destroy; override;
    { the character that means end of input, or interrupt }
    procedure SendEof;
    procedure SendIntr;
    function IsAlive: Boolean;
    { waits for the end; the exit status. Read all output first, else the
      program may wait for a reader }
    function Wait: Integer;
    procedure Kill(Signal: Integer);
    { asks with SIGHUP, SIGCONT and SIGINT, with Force at last with SIGKILL;
      True if the program has ended }
    function Terminate(Force: Boolean = False): Boolean;
    { closes the terminal and ends the program }
    procedure Close(Force: Boolean = True);
    function GetEcho: Boolean;
    procedure SetEcho(Value: Boolean);
    { waits until the program has turned the echo off, as for a password }
    function WaitNoEcho(Seconds: Double = DEFAULT_TIMEOUT): Boolean;
    procedure SetWinSize(Rows, Columns: Integer);
    procedure GetWinSize(out Rows, Columns: Integer);
    property Command: string read FCommand;
    property Args: TStringArray read FArgs;
    property Pid: LongInt read FPid;
    property AtEof: Boolean read FAtEof;
    { known once IsAlive has been False, or after Wait or Close }
    property ExitStatus: Integer read FExitStatus;
    property SignalStatus: Integer read FSignalStatus;
  end;

  { REPLWrapper: a command line whose prompt is replaced by one that cannot
    be mistaken }
  TReplWrapper = class
  private
    FChild: TSpawn;
    FPrompt, FContinuation: string;
    function ExpectPrompt(Seconds: Double): Integer;
  public
    { Child belongs to the wrapper from now on. In PromptChange the first pair
      of braces is the new prompt and the second that of a line to be continued; an
      empty one keeps the prompt }
    constructor Create(Child: TSpawn; const OrigPrompt, PromptChange: string;
      const NewPrompt: string = REPL_PROMPT;
      const ContinuationPrompt: string = REPL_CONTINUATION_PROMPT;
      const ExtraInitCmd: string = '');
    destructor Destroy; override;
    { the output; EExpectError if the command is not complete }
    function RunCommand(const Command: string;
      Seconds: Double = DEFAULT_TIMEOUT): string;
    property Child: TSpawn read FChild;
    property Prompt: string read FPrompt;
  end;

{ run(): the whole output of a program. Each time Patterns[I] comes,
  Answers[I] is sent }
function RunProgram(const Command: string; Seconds: Double = 30): string;
  overload;
function RunProgram(const Command: string; const Patterns,
  Answers: array of string; out ExitStatus: Integer; Seconds: Double = 30;
  const Cwd: string = ''): string; overload;
{ a new object }
function BashRepl(const Command: string = 'bash'): TReplWrapper;
function PythonRepl(const Command: string = 'python3'): TReplWrapper;
{ blanks separate, quotes and backslashes keep together }
function SplitCommandLine(const Line: string): TStringArray;
{ the file that would be run, or '' }
function Which(const FileName: string; const SearchPath: string = ''):
  string;

implementation

{ ---- TExpecter ---- }

constructor TExpecter.Create;
begin
  inherited Create;
  FTimeout := 30;
  FMaxRead := 2000;
  FDelay := 0.05;
  FLineSep := #10;
  FMatchIndex := -1;
end;

destructor TExpecter.Destroy;
begin
  FMatch.Free;
  inherited Destroy;
end;

function TExpecter.Describe: string;
begin
  Result := ClassName;
end;

procedure TExpecter.ToLog(Stream: TStream; const Text: string);
begin
  if (Stream <> nil) and (Text <> '') then
    Stream.WriteBuffer(Text[1], Length(Text));
end;

{ EOF or TIMEOUT: the result of the call if it is among the patterns }
procedure TExpecter.Finish(const Pattern: string; Index: Integer);
begin
  FBefore := FSkipped + FBuffer;
  FAfter := '';
  FMatchIndex := Index;
  if Pattern = EXPECT_EOF then
  begin
    FBuffer := '';
    FSkipped := '';
  end;
end;

{ The pattern that matches first, or -1. Fresh is how many of the last
  bytes of FBuffer were not searched before }
function TExpecter.FindFirst(const Patterns: TStringArray;
  const Compiled: array of TRePattern; Exact: Boolean; Fresh: SizeInt):
  Integer;
var
  I: Integer;
  From, P, Best, BestEnd: SizeInt;
  Window: string;
  M: TReMatch;
begin
  Result := -1;
  Best := High(SizeInt);
  BestEnd := 0;
  Window := '';
  if not Exact then
    if (FWindow > 0) and (Length(FBuffer) > FWindow) then
      Window := Copy(FBuffer, Length(FBuffer) - FWindow + 1, FWindow)
    else
      Window := FBuffer;
  for I := 0 to High(Patterns) do
  begin
    if (Patterns[I] = EXPECT_EOF) or (Patterns[I] = EXPECT_TIMEOUT) then
      Continue;
    if Exact then
    begin
      if FWindow > 0 then
        From := Length(FBuffer) - FWindow + 1
      else
        From := Length(FBuffer) - Fresh - Length(Patterns[I]) + 1;
      if From < 1 then
        From := 1;
      if Patterns[I] = '' then
        P := From
      else
        P := Pos(Patterns[I], FBuffer, From);
      if (P > 0) and (P < Best) then
      begin
        Best := P;
        BestEnd := P + Length(Patterns[I]);
        Result := I;
      end;
    end
    else
    begin
      M := Compiled[I].Search(Window);
      if M = nil then
        Continue;
      P := Length(FBuffer) - Length(Window) + M.ByteStart + 1;
      if P < Best then
      begin
        Best := P;
        BestEnd := P + M.ByteEnd - M.ByteStart;
        Result := I;
        FMatch.Free;
        FMatch := M;
      end
      else
        M.Free;
    end;
  end;
  if Result >= 0 then
  begin
    FBefore := FSkipped + Copy(FBuffer, 1, Best - 1);
    FAfter := Copy(FBuffer, Best, BestEnd - Best);
    Delete(FBuffer, 1, BestEnd - 1);
    FSkipped := '';
    FMatchIndex := Result;
  end;
end;

function TExpecter.Loop(const Patterns: TStringArray; Exact: Boolean;
  Seconds: Double): Integer;
var
  Compiled: array of TRePattern;
  I, EofIndex, TimeoutIndex, Flags, Keep: Integer;
  Deadline, Left: Double;
  Text, List: string;
  AtEnd: Boolean;

  function Explain(const What: string): string;
  begin
    Result := What + LineEnding + Describe + LineEnding + 'searched for:' +
      List + LineEnding + 'before: ' + Copy(FBefore,
      Length(FBefore) - 199, 200);
  end;

begin
  Compiled := nil;
  FreeAndNil(FMatch);
  FMatchIndex := -1;
  EofIndex := -1;
  TimeoutIndex := -1;
  Keep := 0;
  List := '';
  if Seconds = DEFAULT_TIMEOUT then
    Seconds := FTimeout;
  Deadline := 0;
  if Seconds <> NO_TIMEOUT then
    Deadline := TimeX.Monotonic + Seconds;
  Flags := RE_DOTALL;
  if FIgnoreCase then
    Flags := Flags or RE_IGNORECASE;
  SetLength(Compiled, Length(Patterns));
  for I := 0 to High(Patterns) do
  begin
    Compiled[I] := nil;
    if Patterns[I] = EXPECT_EOF then
    begin
      EofIndex := I;
      List := List + ' EOF';
    end
    else if Patterns[I] = EXPECT_TIMEOUT then
    begin
      TimeoutIndex := I;
      List := List + ' TIMEOUT';
    end
    else
    begin
      List := List + ' "' + Patterns[I] + '"';
      if Length(Patterns[I]) > Keep then
        Keep := Length(Patterns[I]);
      if not Exact then
        Compiled[I] := Re.ReCompile(Patterns[I], Flags);
    end;
  end;
  Result := FindFirst(Patterns, Compiled, Exact, Length(FBuffer));
  while Result < 0 do
  begin
    { what no match can reach any more needs no search }
    if FWindow > 0 then
      Keep := FWindow;
    if ((FWindow > 0) or Exact) and (Length(FBuffer) > 2 * Keep + 4096) then
    begin
      I := Length(FBuffer) - Keep;
      FSkipped := FSkipped + Copy(FBuffer, 1, I);
      Delete(FBuffer, 1, I);
    end;
    Left := NO_TIMEOUT;
    if Seconds <> NO_TIMEOUT then
    begin
      Left := Deadline - TimeX.Monotonic;
      if Left < 0 then
        Left := 0;
    end;
    Text := ReadSome(FMaxRead, Left, AtEnd);
    if Text <> '' then
    begin
      ToLog(FLog, Text);
      ToLog(FLogRead, Text);
      FBuffer := FBuffer + Text;
      Result := FindFirst(Patterns, Compiled, Exact, Length(Text));
      { a program that never stops talking must not hold up the end }
      if (Result >= 0) or (Seconds = NO_TIMEOUT) or
        (TimeX.Monotonic < Deadline) then
        Continue;
      AtEnd := False;
    end;
    if AtEnd then
    begin
      Finish(EXPECT_EOF, EofIndex);
      if EofIndex < 0 then
        raise EExpectEof.Create(Explain('End of output.'));
      Exit(EofIndex);
    end;
    Finish(EXPECT_TIMEOUT, TimeoutIndex);
    if TimeoutIndex < 0 then
      raise EExpectTimeout.Create(Explain('Timeout exceeded.'));
    Exit(TimeoutIndex);
  end;
end;

function ToArray(const Items: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := Items[I];
end;

function TExpecter.Expect(const Pattern: string; Seconds: Double): Integer;
begin
  Result := Loop(TStringArray.Create(Pattern), False, Seconds);
end;

function TExpecter.Expect(const Patterns: array of string;
  Seconds: Double): Integer;
begin
  Result := Loop(ToArray(Patterns), False, Seconds);
end;

function TExpecter.ExpectExact(const Text: string; Seconds: Double):
  Integer;
begin
  Result := Loop(TStringArray.Create(Text), True, Seconds);
end;

function TExpecter.ExpectExact(const Texts: array of string;
  Seconds: Double): Integer;
begin
  Result := Loop(ToArray(Texts), True, Seconds);
end;

function TExpecter.ReadNonBlocking(Size: Integer; Seconds: Double): string;
var
  AtEnd: Boolean;
begin
  if Seconds = DEFAULT_TIMEOUT then
    Seconds := FTimeout;
  Result := ReadSome(Size, Seconds, AtEnd);
  if Result = '' then
    if AtEnd then
      raise EExpectEof.Create('End of output. ' + Describe)
    else
      raise EExpectTimeout.Create('Timeout exceeded. ' + Describe);
  ToLog(FLog, Result);
  ToLog(FLogRead, Result);
end;

function TExpecter.Read(Size: Integer): string;
begin
  if Size = 0 then
    Exit('');
  if Size < 0 then
  begin
    Expect(EXPECT_EOF);
    Exit(FBefore);
  end;
  if Expect(['.{' + IntToStr(Size) + '}', EXPECT_EOF]) = 0 then
    Result := FAfter
  else
    Result := FBefore;
end;

function TExpecter.ReadLine: string;
begin
  if ExpectExact([#13#10, EXPECT_EOF]) = 0 then
    Result := FBefore + #13#10
  else
    Result := FBefore;
end;

function TExpecter.Send(const Text: string): Integer;
begin
  if FDelay > 0 then
    TimeX.PySleep(FDelay);
  ToLog(FLog, Text);
  ToLog(FLogSend, Text);
  if Text <> '' then
    WriteAll(Text);
  Result := Length(Text);
end;

function TExpecter.SendLine(const Text: string): Integer;
begin
  Result := Send(Text + FLineSep);
end;

procedure TExpecter.WriteLines(const Lines: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    Send(Lines[I]);
end;

function TExpecter.SendControl(Key: Char): Integer;
begin
  Key := LowerCase(Key);
  case Key of
    'a'..'z': Result := Send(Chr(Ord(Key) - Ord('a') + 1));
    '@', '`': Result := Send(#0);
    '[', '{': Result := Send(#27);
    '\', '|': Result := Send(#28);
    ']', '}': Result := Send(#29);
    '^', '~': Result := Send(#30);
    '_': Result := Send(#31);
    '?': Result := Send(#127);
  else
    Result := 0;
  end;
end;

{ ---- Command lines ---- }

function SplitCommandLine(const Line: string): TStringArray;
type
  TState = (stBasic, stEscape, stSingle, stDouble, stSpace);
var
  Arg: string;
  State: TState;
  C: Char;

  procedure Add;
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Arg;
    Arg := '';
  end;

begin
  Result := nil;
  Arg := '';
  State := stBasic;
  for C in Line do
    case State of
      stBasic, stSpace:
        case C of
          '\': State := stEscape;
          '''': State := stSingle;
          '"': State := stDouble;
          ' ', #9..#13:
            if State = stBasic then
            begin
              Add;
              State := stSpace;
            end;
        else
          Arg := Arg + C;
          State := stBasic;
        end;
      stEscape:
        begin
          Arg := Arg + C;
          State := stBasic;
        end;
      stSingle:
        if C = '''' then
          State := stBasic
        else
          Arg := Arg + C;
      stDouble:
        if C = '"' then
          State := stBasic
        else
          Arg := Arg + C;
    end;
  if Arg <> '' then
    Add;
end;

function IsExecutable(const FileName: string): Boolean;
begin
  Result := SysUtils.FileExists(FileName) and
    not SysUtils.DirectoryExists(FileName);
  {$IFDEF UNIX}
  Result := Result and (BaseUnix.FpAccess(FileName, X_OK) = 0);
  {$ENDIF}
end;

function Which(const FileName: string; const SearchPath: string): string;
var
  Paths, Dir: string;
  P: SizeInt;
begin
  if FileName = '' then
    Exit('');
  if (ExtractFilePath(FileName) <> '') and IsExecutable(FileName) then
    Exit(FileName);
  Paths := SearchPath;
  if Paths = '' then
    Paths := SysUtils.GetEnvironmentVariable('PATH');
  if Paths = '' then
    Paths := '/bin' + PathSeparator + '/usr/bin';
  while Paths <> '' do
  begin
    P := Pos(PathSeparator, Paths);
    if P = 0 then
      P := Length(Paths) + 1;
    Dir := Copy(Paths, 1, P - 1);
    Delete(Paths, 1, P);
    if Dir = '' then
      Continue;
    Result := IncludeTrailingPathDelimiter(Dir) + FileName;
    if IsExecutable(Result) then
      Exit;
  end;
  Result := '';
end;

{ ---- TSpawn ---- }

constructor TSpawn.Create(const Command, Cwd: string;
  const Env: TStringArray; Echo: Boolean; Rows, Columns: Integer);
begin
  inherited Create;
  FFd := -1;
  FExitStatus := NO_EXIT_STATUS;
  FArgs := SplitCommandLine(Command);
  if FArgs = nil then
    raise EExpectError.Create('No command was given');
  Start(Cwd, Env, Echo, Rows, Columns);
end;

constructor TSpawn.CreateArgs(const FileName: string; const Args:
  TStringArray; const Cwd: string; const Env: TStringArray; Echo: Boolean;
  Rows, Columns: Integer);
var
  I: Integer;
begin
  inherited Create;
  FFd := -1;
  FExitStatus := NO_EXIT_STATUS;
  FArgs := nil;
  SetLength(FArgs, Length(Args) + 1);
  FArgs[0] := FileName;
  for I := 0 to High(Args) do
    FArgs[I + 1] := Args[I];
  Start(Cwd, Env, Echo, Rows, Columns);
end;

destructor TSpawn.Destroy;
begin
  if (FPid > 0) or (FFd >= 0) then
    try
      Close(True);
    except
      on EExpectError do ;
    end;
  inherited Destroy;
end;

function TSpawn.Describe: string;
begin
  Result := 'command: ' + FCommand + ', pid ' + IntToStr(FPid);
end;

{$IFDEF UNIX}

function c_posix_openpt(Flags: cint): cint; cdecl;
  external 'c' name 'posix_openpt';
function c_grantpt(Fd: cint): cint; cdecl; external 'c' name 'grantpt';
function c_unlockpt(Fd: cint): cint; cdecl; external 'c' name 'unlockpt';
function c_ptsname(Fd: cint): PChar; cdecl; external 'c' name 'ptsname';
function c_fork: TPid; cdecl; external 'c' name 'fork';
function c_setsid: TPid; cdecl; external 'c' name 'setsid';
function c_open(Path: PChar; Flags: cint): cint; cdecl; varargs;
  external 'c' name 'open';
function c_close(Fd: cint): cint; cdecl; external 'c' name 'close';
function c_dup2(Fd, Fd2: cint): cint; cdecl; external 'c' name 'dup2';
function c_ioctl(Fd: cint; Request: culong): cint; cdecl; varargs;
  external 'c' name 'ioctl';
function c_chdir(Path: PChar): cint; cdecl; external 'c' name 'chdir';
function c_signal(Sig: cint; Handler: PtrInt): PtrInt; cdecl;
  external 'c' name 'signal';
function c_execve(Path: PChar; Argv, Envp: PPChar): cint; cdecl;
  external 'c' name 'execve';
function c_write(Fd: cint; Buf: Pointer; Count: csize_t): ssize_t; cdecl;
  external 'c' name 'write';
procedure c_exit(Status: cint); cdecl; external 'c' name '_exit';
{$IFDEF LINUX}
function c_errno: pcint; cdecl; external 'c' name '__errno_location';
{$ELSE}
function c_errno: pcint; cdecl; external 'c' name '__error';
{$ENDIF}

const
  C_FD_CLOEXEC = 1;

{ The child: only system calls from fork to exec }
procedure RunChild(Slave, Dir, Exe: PChar; Argv, Envp: PPChar;
  Master, Report, MaxFd: cint);
var
  Fd, Error: cint;
begin
  c_close(Master);
  c_setsid;
  Fd := c_open(Slave, O_RDWR);
  if Fd >= 0 then
  begin
    c_ioctl(Fd, TIOCSCTTY, Pointer(nil));
    c_dup2(Fd, 0);
    c_dup2(Fd, 1);
    c_dup2(Fd, 2);
    for Fd := 3 to MaxFd do
      if Fd <> Report then
        c_close(Fd);
    { FPC programs ignore SIGPIPE; the child should not }
    c_signal(SIGPIPE, 0);
    c_signal(SIGINT, 0);
    c_signal(SIGQUIT, 0);
    c_signal(SIGHUP, 0);
    if (Dir = nil) or (c_chdir(Dir) = 0) then
      c_execve(Exe, Argv, Envp);
  end;
  Error := c_errno^;
  c_write(Report, @Error, SizeOf(Error));
  c_exit(127);
end;

procedure TSpawn.Start(const Cwd: string; const Env: TStringArray;
  Echo: Boolean; Rows, Columns: Integer);
var
  Exe, Slave, Path, Item: string;
  Argv, Envp: array of PChar;
  Pipes: TFilDes;
  I, Error: cint;
  EnvPointer: PPChar;
  Dir: PChar;
  P: PChar;
begin
  Path := '';
  for Item in Env do
    if Copy(Item, 1, 5) = 'PATH=' then
      Path := Copy(Item, 6, MaxInt);
  Exe := Which(FArgs[0], Path);
  if Exe = '' then
    raise EExpectError.Create('The command was not found or was not ' +
      'executable: ' + FArgs[0] + '.');
  FArgs[0] := Exe;
  FCommand := '';
  for I := 0 to High(FArgs) do
  begin
    if I > 0 then
      FCommand := FCommand + ' ';
    FCommand := FCommand + FArgs[I];
  end;

  FFd := c_posix_openpt(O_RDWR or O_NOCTTY);
  if (FFd < 0) or (c_grantpt(FFd) <> 0) or (c_unlockpt(FFd) <> 0) then
    raise EExpectError.Create('No terminal: ' + SysErrorMessage(c_errno^));
  P := c_ptsname(FFd);
  if P = nil then
    raise EExpectError.Create('No terminal: ' + SysErrorMessage(c_errno^));
  Slave := P;
  BaseUnix.FpFcntl(FFd, F_SETFD, C_FD_CLOEXEC);
  SetWinSize(Rows, Columns);
  FEcho := Echo;
  if not Echo then
    SetEcho(False);

  Argv := nil;
  Envp := nil;
  SetLength(Argv, Length(FArgs) + 1);
  for I := 0 to High(FArgs) do
    Argv[I] := PChar(FArgs[I]);
  Argv[High(Argv)] := nil;
  EnvPointer := System.envp;
  if Env <> nil then
  begin
    SetLength(Envp, Length(Env) + 1);
    for I := 0 to High(Env) do
      Envp[I] := PChar(Env[I]);
    Envp[High(Envp)] := nil;
    EnvPointer := @Envp[0];
  end;
  Dir := nil;
  if Cwd <> '' then
    Dir := PChar(Cwd);
  if BaseUnix.FpPipe(Pipes) <> 0 then
    raise EExpectError.Create('No pipe: ' + SysErrorMessage(fpGetErrno));
  BaseUnix.FpFcntl(Pipes[0], F_SETFD, C_FD_CLOEXEC);
  BaseUnix.FpFcntl(Pipes[1], F_SETFD, C_FD_CLOEXEC);
  FPid := c_fork;
  if FPid = 0 then
    RunChild(PChar(Slave), Dir, PChar(Exe), @Argv[0], EnvPointer, FFd,
      Pipes[1], 1023);
  c_close(Pipes[1]);
  if FPid < 0 then
  begin
    c_close(Pipes[0]);
    raise EExpectError.Create('No process: ' + SysErrorMessage(c_errno^));
  end;
  { closed by exec, or the reason why there was none }
  Error := 0;
  repeat
    I := BaseUnix.FpRead(Pipes[0], Error, SizeOf(Error));
  until (I >= 0) or (fpGetErrno <> ESysEINTR);
  c_close(Pipes[0]);
  if I = SizeOf(Error) then
  begin
    Reap(True);
    raise EExpectError.Create('The command could not be started: ' +
      FArgs[0] + ': ' + SysErrorMessage(Error));
  end;
end;

{ True if the program has ended }
function TSpawn.Reap(Block: Boolean): Boolean;
var
  Status: cint;
  Options, Got: cint;
begin
  if FEnded or (FPid <= 0) then
    Exit(True);
  Options := WNOHANG;
  if Block then
    Options := 0;
  Status := 0;
  repeat
    Got := BaseUnix.FpWaitPid(FPid, Status, Options);
  until (Got >= 0) or (fpGetErrno <> ESysEINTR);
  if Got = 0 then
    Exit(False);
  FEnded := True;
  if Got > 0 then
    if BaseUnix.wifexited(Status) then
      FExitStatus := BaseUnix.wexitstatus(Status)
    else
      FSignalStatus := BaseUnix.wtermsig(Status);
  Result := True;
end;

function TSpawn.ReadSome(Max: Integer; Seconds: Double;
  out AtEnd: Boolean): string;
var
  Fds: TPollFd;
  Got, Millis, Error: cint;
  Deadline: Double;
begin
  Result := '';
  AtEnd := FAtEof;
  if FFd < 0 then
    raise EExpectError.Create('I/O operation on closed file.');
  if AtEnd then
    Exit;
  Deadline := 0;
  if Seconds <> NO_TIMEOUT then
    Deadline := TimeX.Monotonic + Seconds;
  repeat
    Millis := 60000;
    if Seconds <> NO_TIMEOUT then
    begin
      Seconds := Deadline - TimeX.Monotonic;
      if Seconds < 0 then
        Seconds := 0;
      if Seconds < 60 then
        Millis := Round(Seconds * 1000 + 0.499);
    end;
    Fds.fd := FFd;
    Fds.events := POLLIN;
    Fds.revents := 0;
    Got := BaseUnix.FpPoll(@Fds, 1, Millis);
    Error := fpGetErrno;
    if (Got < 0) and (Error <> ESysEINTR) then
      raise EExpectError.Create('poll: ' + SysErrorMessage(Error));
    if Got > 0 then
    begin
      SetLength(Result, Max);
      Got := BaseUnix.FpRead(FFd, Result[1], Max);
      Error := fpGetErrno;
      if Got > 0 then
      begin
        SetLength(Result, Got);
        Exit;
      end;
      Result := '';
      { Linux says EIO once nobody has the other end open, others 0 }
      if (Got = 0) or (Error = ESysEIO) then
      begin
        FAtEof := True;
        AtEnd := True;
        Exit;
      end;
      if (Error <> ESysEINTR) and (Error <> ESysEAGAIN) then
        raise EExpectError.Create('read: ' + SysErrorMessage(Error));
    end;
  until (Seconds <> NO_TIMEOUT) and (TimeX.Monotonic >= Deadline);
end;

procedure TSpawn.WriteAll(const Text: string);
var
  Done, Got, Error: cint;
begin
  if FFd < 0 then
    raise EExpectError.Create('I/O operation on closed file.');
  Done := 0;
  while Done < Length(Text) do
  begin
    Got := BaseUnix.FpWrite(FFd, Text[Done + 1], Length(Text) - Done);
    Error := fpGetErrno;
    if Got > 0 then
      Inc(Done, Got)
    else if Error = ESysEAGAIN then
      TimeX.PySleep(0.001)
    else if Error <> ESysEINTR then
      raise EExpectError.Create('write: ' + SysErrorMessage(Error));
  end;
end;

procedure TSpawn.Kill(Signal: Integer);
begin
  if IsAlive then
    BaseUnix.FpKill(FPid, Signal);
end;

function TSpawn.Terminate(Force: Boolean): Boolean;
begin
  if not IsAlive then
    Exit(True);
  BaseUnix.FpKill(FPid, SIGHUP);
  if WaitEnd(0.1) then
    Exit(True);
  BaseUnix.FpKill(FPid, SIGCONT);
  if WaitEnd(0.1) then
    Exit(True);
  BaseUnix.FpKill(FPid, SIGINT);
  if WaitEnd(0.1) then
    Exit(True);
  if not Force then
    Exit(False);
  BaseUnix.FpKill(FPid, SIGKILL);
  Result := WaitEnd(5);
end;

procedure TSpawn.Close(Force: Boolean);
begin
  if FFd >= 0 then
  begin
    c_close(FFd);
    FFd := -1;
    { a closed terminal ends most programs by itself }
    WaitEnd(0.1);
  end;
  if not Terminate(Force) then
    raise EExpectError.Create('Could not terminate the child.');
end;

function TSpawn.GetEcho: Boolean;
var
  Attributes: TermIO.Termios;
begin
  if TermIO.TCGetAttr(FFd, Attributes) <> 0 then
    raise EExpectError.Create('tcgetattr: ' + SysErrorMessage(fpGetErrno));
  Result := Attributes.c_lflag and TermIO.ECHO <> 0;
end;

procedure TSpawn.SetEcho(Value: Boolean);
var
  Attributes: TermIO.Termios;
begin
  if TermIO.TCGetAttr(FFd, Attributes) <> 0 then
    raise EExpectError.Create('tcgetattr: ' + SysErrorMessage(fpGetErrno));
  if (Attributes.c_lflag and TermIO.ECHO <> 0) <> Value then
    Attributes.c_lflag := Attributes.c_lflag xor TermIO.ECHO;
  if TermIO.TCSetAttr(FFd, TCSANOW, Attributes) <> 0 then
    raise EExpectError.Create('tcsetattr: ' + SysErrorMessage(fpGetErrno));
  FEcho := Value;
end;

procedure TSpawn.SetWinSize(Rows, Columns: Integer);
var
  Size: TermIO.TWinSize;
begin
  FillChar(Size, SizeOf(Size), 0);
  Size.ws_row := Rows;
  Size.ws_col := Columns;
  BaseUnix.FpIOCtl(FFd, TIOCSWINSZ, @Size);
end;

procedure TSpawn.GetWinSize(out Rows, Columns: Integer);
var
  Size: TermIO.TWinSize;
begin
  FillChar(Size, SizeOf(Size), 0);
  BaseUnix.FpIOCtl(FFd, TIOCGWINSZ, @Size);
  Rows := Size.ws_row;
  Columns := Size.ws_col;
end;

procedure TSpawn.SendEof;
begin
  WriteAll(#4);
end;

procedure TSpawn.SendIntr;
begin
  WriteAll(#3);
end;

{$ELSE}

procedure NoPty;
begin
  raise ENotSupportedException.Create('This system has no pty');
end;

procedure TSpawn.Start(const Cwd: string; const Env: TStringArray;
  Echo: Boolean; Rows, Columns: Integer);
begin
  NoPty;
end;

function TSpawn.Reap(Block: Boolean): Boolean;
begin
  Result := True;
end;

function TSpawn.ReadSome(Max: Integer; Seconds: Double;
  out AtEnd: Boolean): string;
begin
  Result := '';
  AtEnd := True;
end;

procedure TSpawn.WriteAll(const Text: string);
begin
  NoPty;
end;

procedure TSpawn.Kill(Signal: Integer);
begin
  NoPty;
end;

function TSpawn.Terminate(Force: Boolean): Boolean;
begin
  Result := True;
end;

procedure TSpawn.Close(Force: Boolean);
begin
  FFd := -1;
end;

function TSpawn.GetEcho: Boolean;
begin
  Result := FEcho;
end;

procedure TSpawn.SetEcho(Value: Boolean);
begin
  NoPty;
end;

procedure TSpawn.SetWinSize(Rows, Columns: Integer);
begin
  NoPty;
end;

procedure TSpawn.GetWinSize(out Rows, Columns: Integer);
begin
  Rows := 0;
  Columns := 0;
end;

procedure TSpawn.SendEof;
begin
  NoPty;
end;

procedure TSpawn.SendIntr;
begin
  NoPty;
end;

{$ENDIF}

function TSpawn.WaitEnd(Seconds: Double): Boolean;
var
  Deadline: Double;
begin
  Deadline := TimeX.Monotonic + Seconds;
  Result := Reap(False);
  while (not Result) and (TimeX.Monotonic < Deadline) do
  begin
    TimeX.PySleep(0.002);
    Result := Reap(False);
  end;
end;

function TSpawn.IsAlive: Boolean;
begin
  Result := not Reap(False);
end;

function TSpawn.Wait: Integer;
begin
  Reap(True);
  Result := FExitStatus;
end;

function TSpawn.WaitNoEcho(Seconds: Double): Boolean;
var
  Deadline: Double;
begin
  if Seconds = DEFAULT_TIMEOUT then
    Seconds := FTimeout;
  Deadline := TimeX.Monotonic + Seconds;
  repeat
    if not GetEcho then
      Exit(True);
    if (Seconds <> NO_TIMEOUT) and (TimeX.Monotonic >= Deadline) then
      Exit(False);
    TimeX.PySleep(0.01);
  until False;
end;

{ ---- TReplWrapper ---- }

constructor TReplWrapper.Create(Child: TSpawn; const OrigPrompt,
  PromptChange, NewPrompt, ContinuationPrompt, ExtraInitCmd: string);
var
  Line: string;
begin
  inherited Create;
  FChild := Child;
  if FChild.FEcho then
  begin
    FChild.SetEcho(False);
    FChild.WaitNoEcho;
  end;
  FPrompt := OrigPrompt;
  FContinuation := ContinuationPrompt;
  if PromptChange <> '' then
  begin
    FChild.Expect(OrigPrompt);
    Line := StringReplace(PromptChange, '{}', NewPrompt, []);
    Line := StringReplace(Line, '{}', ContinuationPrompt, []);
    FChild.SendLine(Line);
    FPrompt := NewPrompt;
  end;
  ExpectPrompt(DEFAULT_TIMEOUT);
  if ExtraInitCmd <> '' then
    RunCommand(ExtraInitCmd);
end;

destructor TReplWrapper.Destroy;
begin
  FChild.Free;
  inherited Destroy;
end;

function TReplWrapper.ExpectPrompt(Seconds: Double): Integer;
begin
  Result := FChild.ExpectExact([FPrompt, FContinuation], Seconds);
end;

function TReplWrapper.RunCommand(const Command: string; Seconds: Double):
  string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Result := '';
  if Command = '' then
    raise EExpectError.Create('No command was given');
  Lines := AdjustLineBreaks(Command, tlbsLF).Split([#10]);
  FChild.SendLine(Lines[0]);
  for I := 1 to High(Lines) do
  begin
    ExpectPrompt(Seconds);
    Result := Result + FChild.Before;
    FChild.SendLine(Lines[I]);
  end;
  if ExpectPrompt(Seconds) = 1 then
  begin
    FChild.SendIntr;
    ExpectPrompt(1);
    raise EExpectError.Create('Continuation prompt found - input was ' +
      'incomplete:'#10 + Command);
  end;
  Result := Result + FChild.Before;
end;

function BashRepl(const Command: string): TReplWrapper;
const
  { bash shows \[ and \] nowhere, but 'env' prints them, so that the prompt
    is not found in the output of 'env' }
  PS1 = '[PEXP\[\]ECT_PROMPT>';
  PS2 = '[PEXP\[\]ECT_PROMPT+';
var
  Child: TSpawn;
begin
  Child := TSpawn.CreateArgs(Command, TStringArray.Create('--norc',
    '--noprofile'), '', nil, False);
  Result := TReplWrapper.Create(Child, '[$#]', 'PS1=''' + PS1 +
    ''' PS2=''' + PS2 + ''' PROMPT_COMMAND=''''; bind ''set ' +
    'enable-bracketed-paste off'' 2>/dev/null', REPL_PROMPT,
    REPL_CONTINUATION_PROMPT, 'export PAGER=cat');
end;

function PythonRepl(const Command: string): TReplWrapper;
begin
  Result := TReplWrapper.Create(TSpawn.Create(Command, '', nil, False),
    '>>> ', 'import sys; sys.ps1="{}"; sys.ps2="{}"');
end;

{ ---- run ---- }

function RunProgram(const Command: string; const Patterns,
  Answers: array of string; out ExitStatus: Integer; Seconds: Double;
  const Cwd: string): string;
var
  Child: TSpawn;
  List: TStringArray;
  I: Integer;
begin
  if Length(Patterns) <> Length(Answers) then
    raise EExpectError.Create('As many answers as patterns are needed');
  Result := '';
  List := ToArray(Patterns);
  SetLength(List, Length(List) + 2);
  List[Length(List) - 2] := EXPECT_EOF;
  List[Length(List) - 1] := EXPECT_TIMEOUT;
  Child := TSpawn.Create(Command, Cwd);
  try
    Child.Timeout := Seconds;
    repeat
      I := Child.Expect(List);
      Result := Result + Child.Before + Child.After;
      if I <= High(Patterns) then
        Child.Send(Answers[I]);
    until I > High(Patterns);
    Child.Close;
    ExitStatus := Child.ExitStatus;
  finally
    Child.Free;
  end;
end;

function RunProgram(const Command: string; Seconds: Double): string;
var
  Status: Integer;
begin
  Result := RunProgram(Command, [], [], Status, Seconds);
end;

end.
