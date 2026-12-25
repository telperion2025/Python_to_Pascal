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
  { the values that pexpect starts with: seconds, bytes, seconds }
  FTimeout := 30;
  FMaxRead := 2000;
  { a program that asks for a password first turns the echo off; without this
    pause the answer could come before that and be shown }
  FDelay := 0.05;
  FLineSep := #10;
  { -1 as long as nothing has matched }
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

{ a log is optional, and an empty string has no first byte to point at }
procedure TExpecter.ToLog(Stream: TStream; const Text: string);
begin
  if (Stream <> nil) and (Text <> '') then
    Stream.WriteBuffer(Text[1], Length(Text));
end;

{ EOF or TIMEOUT: the result of the call if it is among the patterns }
procedure TExpecter.Finish(const Pattern: string; Index: Integer);
begin
  { Before is all that came without fitting, with the part that was set aside
    }
  FBefore := FSkipped + FBuffer;
  FAfter := '';
  FMatchIndex := Index;
  { after the end the text cannot match any more; after a timeout it stays, so
    that the next Expect searches it again }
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
  { larger than any position, so that the first match wins }
  Best := High(SizeInt);
  BestEnd := 0;
  Window := '';
  { with a window only the last bytes are searched, which keeps the search
    quick after long output }
  if not Exact then
    if (FWindow > 0) and (Length(FBuffer) > FWindow) then
      Window := Copy(FBuffer, Length(FBuffer) - FWindow + 1, FWindow)
    else
      Window := FBuffer;
  for I := 0 to High(Patterns) do
  begin
    { these two are no text to look for }
    if (Patterns[I] = EXPECT_EOF) or (Patterns[I] = EXPECT_TIMEOUT) then
      Continue;
    if Exact then
    begin
      { the search starts where a match could reach into the new bytes: a text
        of N characters can begin at most N - 1 before them }
      if FWindow > 0 then
        From := Length(FBuffer) - FWindow + 1
      else
        From := Length(FBuffer) - Fresh - Length(Patterns[I]) + 1;
      if From < 1 then
        From := 1;
      { an empty text fits anywhere }
      if Patterns[I] = '' then
        P := From
      else
        P := Pos(Patterns[I], FBuffer, From);
      { strictly earlier, so that at the same place the first pattern in the
        list wins }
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
      { from a place in the window to one in the buffer; ByteStart counts from
        0 }
      P := Length(FBuffer) - Length(Window) + M.ByteStart + 1;
      if P < Best then
      begin
        Best := P;
        BestEnd := P + M.ByteEnd - M.ByteStart;
        Result := I;
        { only the match object of the winner is kept }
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
    { what follows the match stays for the next call }
    Delete(FBuffer, 1, BestEnd - 1);
    FSkipped := '';
    FMatchIndex := Result;
  end;
end;

{ the work behind all the Expect functions: search, read more, search again,
  until a match, the end or the timeout }
function TExpecter.Loop(const Patterns: TStringArray; Exact: Boolean;
  Seconds: Double): Integer;
var
  Compiled: array of TRePattern;
  I, EofIndex, TimeoutIndex, Flags, Keep: Integer;
  Deadline, Left: Double;
  Text, List: string;
  AtEnd: Boolean;

  { the text of an exception: what went wrong, for what program, what was
    looked for and the last 200 bytes that came }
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
  { how many bytes at the end can still be part of a match of an exact text }
  Keep := 0;
  List := '';
  { DEFAULT_TIMEOUT stands for the property Timeout, NO_TIMEOUT for ever }
  if Seconds = DEFAULT_TIMEOUT then
    Seconds := FTimeout;
  Deadline := 0;
  if Seconds <> NO_TIMEOUT then
    Deadline := TimeX.Monotonic + Seconds;
  { a dot fits line ends as well, as in pexpect }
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
      { the list is only for the text of an exception }
      List := List + ' "' + Patterns[I] + '"';
      if Length(Patterns[I]) > Keep then
        Keep := Length(Patterns[I]);
      if not Exact then
        { compiled once here and not at every search; the regex unit owns the
          compiled patterns }
        Compiled[I] := Re.ReCompile(Patterns[I], Flags);
    end;
  end;
  { there may be a match in what an earlier call has left }
  Result := FindFirst(Patterns, Compiled, Exact, Length(FBuffer));
  while Result < 0 do
  begin
    { what no match can reach any more needs no search }
    if FWindow > 0 then
      Keep := FWindow;
    { not for regexes without a window, since these can match any length }
    if ((FWindow > 0) or Exact) and (Length(FBuffer) > 2 * Keep + 4096) then
    begin
      I := Length(FBuffer) - Keep;
      FSkipped := FSkipped + Copy(FBuffer, 1, I);
      Delete(FBuffer, 1, I);
    end;
    Left := NO_TIMEOUT;
    if Seconds <> NO_TIMEOUT then
    begin
      { what is left of the time, for one wait }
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
      { look at the clock only now, after the text was searched }
      if (Result >= 0) or (Seconds = NO_TIMEOUT) or
        (TimeX.Monotonic < Deadline) then
        Continue;
      { this was no end, just the timeout }
      AtEnd := False;
    end;
    { the program has ended or closed its terminal }
    if AtEnd then
    begin
      { Before must be set in either case, also for the text of the exception
        }
      Finish(EXPECT_EOF, EofIndex);
      if EofIndex < 0 then
        { without EOF among the patterns it is an error }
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

{ one piece of output without looking for anything }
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

{ as the read of a file: Size bytes, or fewer at the end }
function TExpecter.Read(Size: Integer): string;
begin
  if Size = 0 then
    Exit('');
  { all until the end }
  if Size < 0 then
  begin
    Expect(EXPECT_EOF);
    Exit(FBefore);
  end;
  { the dot fits every byte, so this means exactly Size bytes }
  if Expect(['.{' + IntToStr(Size) + '}', EXPECT_EOF]) = 0 then
    Result := FAfter
  else
    Result := FBefore;
end;

{ a terminal ends each line with CR LF }
function TExpecter.ReadLine: string;
begin
  if ExpectExact([#13#10, EXPECT_EOF]) = 0 then
    Result := FBefore + #13#10
  else
    { the last line, without an end }
    Result := FBefore;
end;

{ sends the text and returns its length }
function TExpecter.Send(const Text: string): Integer;
begin
  { see Create: time for the program to turn off its echo }
  if FDelay > 0 then
    TimeX.PySleep(FDelay);
  ToLog(FLog, Text);
  ToLog(FLogSend, Text);
  if Text <> '' then
    { the ancestor knows no program; a descendant writes the bytes }
    WriteAll(Text);
  Result := Length(Text);
end;

function TExpecter.SendLine(const Text: string): Integer;
begin
  { the end of a line is a property, since Telnet and serial lines want others
    }
  Result := Send(Text + FLineSep);
end;

procedure TExpecter.WriteLines(const Lines: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    Send(Lines[I]);
end;

{ the control characters: Ctrl-A is 1, Ctrl-Z 26, and the others as on a
  keyboard }
function TExpecter.SendControl(Key: Char): Integer;
begin
  Key := LowerCase(Key);
  case Key of
    { the keys after the letters follow in ASCII order, from 27 on }
    'a'..'z': Result := Send(Chr(Ord(Key) - Ord('a') + 1));
    '@', '`': Result := Send(#0);
    '[', '{': Result := Send(#27);
    '\', '|': Result := Send(#28);
    ']', '}': Result := Send(#29);
    '^', '~': Result := Send(#30);
    '_': Result := Send(#31);
    '?': Result := Send(#127);
  { no such control character: nothing is sent, as in pexpect }
  else
    Result := 0;
  end;
end;

{ ---- Command lines ---- }

{ splits a line as pexpect does: blanks part the arguments, quotes and
  backslashes keep them together. No variables, no wildcards }
function SplitCommandLine(const Line: string): TStringArray;
type
  TState = (stBasic, stEscape, stSingle, stDouble, stSpace);
var
  Arg: string;
  State: TState;
  C: Char;

  { ends an argument }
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
      { stSpace is like stBasic, except that another blank does not end one
        more argument }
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
      { the character after a backslash is taken as it is }
      stEscape:
        begin
          Arg := Arg + C;
          State := stBasic;
        end;
      { in quotes a backslash has no meaning here }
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
  { an empty argument at the end is dropped }
  if Arg <> '' then
    Add;
end;

{ a file, no folder, and with the right to run it }
function IsExecutable(const FileName: string): Boolean;
begin
  Result := SysUtils.FileExists(FileName) and
    not SysUtils.DirectoryExists(FileName);
  {$IFDEF UNIX}
  { on Windows there is no such right }
  Result := Result and (BaseUnix.FpAccess(FileName, X_OK) = 0);
  {$ENDIF}
end;

{ the full name of a program, as the shell finds it; '' if there is none }
function Which(const FileName: string; const SearchPath: string): string;
var
  Paths, Dir: string;
  P: SizeInt;
begin
  if FileName = '' then
    Exit('');
  { with a folder in the name the search path does not matter }
  if (ExtractFilePath(FileName) <> '') and IsExecutable(FileName) then
    Exit(FileName);
  Paths := SearchPath;
  if Paths = '' then
    Paths := SysUtils.GetEnvironmentVariable('PATH');
  { without any PATH the usual places }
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
  { -1 means that there is no terminal open }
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
  { the arguments follow the name of the program, without being split }
  for I := 0 to High(Args) do
    FArgs[I + 1] := Args[I];
  Start(Cwd, Env, Echo, Rows, Columns);
end;

destructor TSpawn.Destroy;
begin
  { closing may fail for a program that cannot be ended, but a destructor must
    not raise }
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

{ called in libc directly, because the FPC units have no functions for
  terminals like these, and after fork the child must stay clear of the
  runtime library }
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
{ the handler as a number: 0 is SIG_DFL }
function c_signal(Sig: cint; Handler: PtrInt): PtrInt; cdecl;
  external 'c' name 'signal';
function c_execve(Path: PChar; Argv, Envp: PPChar): cint; cdecl;
  external 'c' name 'execve';
function c_write(Fd: cint; Buf: Pointer; Count: csize_t): ssize_t; cdecl;
  external 'c' name 'write';
procedure c_exit(Status: cint); cdecl; external 'c' name '_exit';
{$IFDEF LINUX}
{ the place of errno has another name on each system }
function c_errno: pcint; cdecl; external 'c' name '__errno_location';
{$ELSE}
function c_errno: pcint; cdecl; external 'c' name '__error';
{$ENDIF}

const
  { closes a descriptor when another program is started }
  C_FD_CLOEXEC = 1;

{ The child: only system calls from fork to exec }
procedure RunChild(Slave, Dir, Exe: PChar; Argv, Envp: PPChar;
  Master, Report, MaxFd: cint);
var
  Fd, Error: cint;
begin
  { the child does not need the side of the parent }
  c_close(Master);
  { a new session, without a controlling terminal }
  c_setsid;
  Fd := c_open(Slave, O_RDWR);
  if Fd >= 0 then
  begin
    { the terminal becomes the controlling one, so that Ctrl-C works and
      programs may open /dev/tty }
    c_ioctl(Fd, TIOCSCTTY, Pointer(nil));
    { input, output and error output are the terminal }
    c_dup2(Fd, 0);
    c_dup2(Fd, 1);
    c_dup2(Fd, 2);
    { nothing else that the parent has open must be kept open in the child }
    for Fd := 3 to MaxFd do
      if Fd <> Report then
        c_close(Fd);
    { FPC programs ignore SIGPIPE; the child should not }
    c_signal(SIGPIPE, 0);
    c_signal(SIGINT, 0);
    c_signal(SIGQUIT, 0);
    c_signal(SIGHUP, 0);
    { execve returns only if it fails }
    if (Dir = nil) or (c_chdir(Dir) = 0) then
      c_execve(Exe, Argv, Envp);
  end;
  Error := c_errno^;
  { the reason goes to the parent through the pipe }
  c_write(Report, @Error, SizeOf(Error));
  { _exit, so that no code of the parent runs at the end; 127 is what a shell
    gives }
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
  { a PATH in the new environment is used for the search too, as the program
    will see that one }
  for Item in Env do
    if Copy(Item, 1, 5) = 'PATH=' then
      Path := Copy(Item, 6, MaxInt);
  Exe := Which(FArgs[0], Path);
  if Exe = '' then
    raise EExpectError.Create('The command was not found or was not ' +
      'executable: ' + FArgs[0] + '.');
  FArgs[0] := Exe;
  { only for messages }
  FCommand := '';
  for I := 0 to High(FArgs) do
  begin
    if I > 0 then
      FCommand := FCommand + ' ';
    FCommand := FCommand + FArgs[I];
  end;

  { the side of the master; O_NOCTTY, so that it does not become the terminal
    of this program }
  FFd := c_posix_openpt(O_RDWR or O_NOCTTY);
  { these set the owner of the other side and unlock it }
  if (FFd < 0) or (c_grantpt(FFd) <> 0) or (c_unlockpt(FFd) <> 0) then
    raise EExpectError.Create('No terminal: ' + SysErrorMessage(c_errno^));
  P := c_ptsname(FFd);
  if P = nil then
    raise EExpectError.Create('No terminal: ' + SysErrorMessage(c_errno^));
  { copied at once, for ptsname has only one buffer }
  Slave := P;
  { no other program that is started meanwhile gets the terminal }
  BaseUnix.FpFcntl(FFd, F_SETFD, C_FD_CLOEXEC);
  { before the start, so that the program finds the right size from the
    beginning }
  SetWinSize(Rows, Columns);
  FEcho := Echo;
  if not Echo then
    SetEcho(False);

  Argv := nil;
  Envp := nil;
  { one more for the nil at the end, which execve expects }
  SetLength(Argv, Length(FArgs) + 1);
  for I := 0 to High(FArgs) do
    Argv[I] := PChar(FArgs[I]);
  Argv[High(Argv)] := nil;
  { without an environment of its own the child gets that of this program }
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
  { through this pipe the child reports if exec fails. Both ends close
    themselves at exec, so an empty pipe means that it worked }
  if BaseUnix.FpPipe(Pipes) <> 0 then
    raise EExpectError.Create('No pipe: ' + SysErrorMessage(fpGetErrno));
  BaseUnix.FpFcntl(Pipes[0], F_SETFD, C_FD_CLOEXEC);
  BaseUnix.FpFcntl(Pipes[1], F_SETFD, C_FD_CLOEXEC);
  { all strings are ready now: after fork the child must not ask for memory,
    since another thread may have held the lock of the heap }
  FPid := c_fork;
  if FPid = 0 then
    { the child never returns from here }
    RunChild(PChar(Slave), Dir, PChar(Exe), @Argv[0], EnvPointer, FFd,
      Pipes[1], 1023);
  { or the read below would never see the end }
  c_close(Pipes[1]);
  if FPid < 0 then
  begin
    c_close(Pipes[0]);
    raise EExpectError.Create('No process: ' + SysErrorMessage(c_errno^));
  end;
  { closed by exec, or the reason why there was none }
  Error := 0;
  repeat
    { a signal can interrupt the read }
    I := BaseUnix.FpRead(Pipes[0], Error, SizeOf(Error));
  until (I >= 0) or (fpGetErrno <> ESysEINTR);
  c_close(Pipes[0]);
  if I = SizeOf(Error) then
  begin
    { the child has ended with 127 and has to be fetched }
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
  { WNOHANG: only look, do not wait }
  Options := WNOHANG;
  if Block then
    Options := 0;
  Status := 0;
  repeat
    Got := BaseUnix.FpWaitPid(FPid, Status, Options);
  { another try only after a signal }
  until (Got >= 0) or (fpGetErrno <> ESysEINTR);
  { it is still running }
  if Got = 0 then
    Exit(False);
  FEnded := True;
  { below 0: somebody else has fetched it, and the status is lost }
  if Got > 0 then
    if BaseUnix.wifexited(Status) then
      FExitStatus := BaseUnix.wexitstatus(Status)
    else
      { ended by a signal, so there is no exit status }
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
  { after Close }
  if FFd < 0 then
    raise EExpectError.Create('I/O operation on closed file.');
  if AtEnd then
    Exit;
  Deadline := 0;
  if Seconds <> NO_TIMEOUT then
    Deadline := TimeX.Monotonic + Seconds;
  repeat
    { at most a minute per call, also when there is no limit }
    Millis := 60000;
    if Seconds <> NO_TIMEOUT then
    begin
      Seconds := Deadline - TimeX.Monotonic;
      if Seconds < 0 then
        Seconds := 0;
      if Seconds < 60 then
        { rounded up, so that a short rest of time does not turn into a loop
          without waiting }
        Millis := Round(Seconds * 1000 + 0.499);
    end;
    Fds.fd := FFd;
    Fds.events := POLLIN;
    Fds.revents := 0;
    Got := BaseUnix.FpPoll(@Fds, 1, Millis);
    Error := fpGetErrno;
    { a signal is no error, the loop just goes on }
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
      { the string was only made to have room }
      Result := '';
      { Linux says EIO once nobody has the other end open, others 0 }
      if (Got = 0) or (Error = ESysEIO) then
      begin
        FAtEof := True;
        AtEnd := True;
        Exit;
      end;
      { nothing there after all: wait on }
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
  { a terminal takes only a few KB at a time }
  while Done < Length(Text) do
  begin
    Got := BaseUnix.FpWrite(FFd, Text[Done + 1], Length(Text) - Done);
    Error := fpGetErrno;
    if Got > 0 then
      Inc(Done, Got)
    { its buffer is full until the program reads }
    else if Error = ESysEAGAIN then
      TimeX.PySleep(0.001)
    else if Error <> ESysEINTR then
      raise EExpectError.Create('write: ' + SysErrorMessage(Error));
  end;
end;

{ any signal, as with os.kill; the name comes from pexpect }
procedure TSpawn.Kill(Signal: Integer);
begin
  if IsAlive then
    BaseUnix.FpKill(FPid, Signal);
end;

{ from the friendly signals to the one that cannot be caught: HUP, CONT, INT,
  and KILL only with Force. A tenth of a second for each }
function TSpawn.Terminate(Force: Boolean): Boolean;
begin
  if not IsAlive then
    Exit(True);
  BaseUnix.FpKill(FPid, SIGHUP);
  if WaitEnd(0.1) then
    Exit(True);
  { a program that was stopped would not see the other signals }
  BaseUnix.FpKill(FPid, SIGCONT);
  if WaitEnd(0.1) then
    Exit(True);
  BaseUnix.FpKill(FPid, SIGINT);
  if WaitEnd(0.1) then
    Exit(True);
  if not Force then
    Exit(False);
  BaseUnix.FpKill(FPid, SIGKILL);
  { KILL works at once, except for a program that hangs in the kernel }
  Result := WaitEnd(5);
end;

{ Force also uses SIGKILL }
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

{ whether the terminal repeats what is sent to it }
function TSpawn.GetEcho: Boolean;
var
  Attributes: TermIO.Termios;
begin
  if TermIO.TCGetAttr(FFd, Attributes) <> 0 then
    raise EExpectError.Create('tcgetattr: ' + SysErrorMessage(fpGetErrno));
  Result := Attributes.c_lflag and TermIO.ECHO <> 0;
end;

{ only the one bit is changed }
procedure TSpawn.SetEcho(Value: Boolean);
var
  Attributes: TermIO.Termios;
begin
  if TermIO.TCGetAttr(FFd, Attributes) <> 0 then
    raise EExpectError.Create('tcgetattr: ' + SysErrorMessage(fpGetErrno));
  { xor turns the bit over, if it is not yet as wanted }
  if (Attributes.c_lflag and TermIO.ECHO <> 0) <> Value then
    Attributes.c_lflag := Attributes.c_lflag xor TermIO.ECHO;
  if TermIO.TCSetAttr(FFd, TCSANOW, Attributes) <> 0 then
    raise EExpectError.Create('tcsetattr: ' + SysErrorMessage(fpGetErrno));
  FEcho := Value;
end;

{ the program is told by the signal SIGWINCH, which the kernel sends }
procedure TSpawn.SetWinSize(Rows, Columns: Integer);
var
  Size: TermIO.TWinSize;
begin
  { the two fields for pixels stay 0 }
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

{ Ctrl-D: the end of the input, if the line is empty }
procedure TSpawn.SendEof;
begin
  WriteAll(#4);
end;

{ Ctrl-C, which the terminal turns into SIGINT }
procedure TSpawn.SendIntr;
begin
  WriteAll(#3);
end;

{$ELSE}

{ Windows: the class exists, but every use says that it cannot work }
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

{ waits for the end of the program; looks every two milliseconds }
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

{ NO_EXIT_STATUS if a signal ended it }
function TSpawn.Wait: Integer;
begin
  Reap(True);
  Result := FExitStatus;
end;

{ waits until the program asks for a password: that is when the echo goes off
  }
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
  { with an echo each command would be in its own answer }
  if FChild.FEcho then
  begin
    FChild.SetEcho(False);
    FChild.WaitNoEcho;
  end;
  FPrompt := OrigPrompt;
  FContinuation := ContinuationPrompt;
  { a prompt of our own cannot be mistaken for output }
  if PromptChange <> '' then
  begin
    FChild.Expect(OrigPrompt);
    { the first pair of braces gets the prompt, the second the one for a line
      that goes on }
    Line := StringReplace(PromptChange, '{}', NewPrompt, []);
    Line := StringReplace(Line, '{}', ContinuationPrompt, []);
    FChild.SendLine(Line);
    FPrompt := NewPrompt;
  end;
  { now the program is ready }
  ExpectPrompt(DEFAULT_TIMEOUT);
  if ExtraInitCmd <> '' then
    RunCommand(ExtraInitCmd);
end;

destructor TReplWrapper.Destroy;
begin
  { the wrapper owns the program }
  FChild.Free;
  inherited Destroy;
end;

{ 0 for the prompt, 1 for the one that wants more input }
function TReplWrapper.ExpectPrompt(Seconds: Double): Integer;
begin
  Result := FChild.ExpectExact([FPrompt, FContinuation], Seconds);
end;

{ runs one command, which may have several lines, and returns its output }
function TReplWrapper.RunCommand(const Command: string; Seconds: Double):
  string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Result := '';
  if Command = '' then
    raise EExpectError.Create('No command was given');
  { each line is sent after the prompt for the one before }
  Lines := AdjustLineBreaks(Command, tlbsLF).Split([#10]);
  FChild.SendLine(Lines[0]);
  for I := 1 to High(Lines) do
  begin
    { either prompt is right here }
    ExpectPrompt(Seconds);
    Result := Result + FChild.Before;
    FChild.SendLine(Lines[I]);
  end;
  if ExpectPrompt(Seconds) = 1 then
  begin
    { give the half command up, so that the wrapper can be used again }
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
    { without the settings of the user, which could change the prompt. The
      last False is the echo }
    '--noprofile'), '', nil, False);
  Result := TReplWrapper.Create(Child, '[$#]', 'PS1=''' + PS1 +
    { PROMPT_COMMAND could change the prompt, and bracketed paste would put
      escape sequences around it }
    ''' PS2=''' + PS2 + ''' PROMPT_COMMAND=''''; bind ''set ' +
    'enable-bracketed-paste off'' 2>/dev/null', REPL_PROMPT,
    { a pager would wait for a key }
    REPL_CONTINUATION_PROMPT, 'export PAGER=cat');
end;

function PythonRepl(const Command: string): TReplWrapper;
begin
  Result := TReplWrapper.Create(TSpawn.Create(Command, '', nil, False),
    '>>> ', 'import sys; sys.ps1="{}"; sys.ps2="{}"');
end;

{ ---- run ---- }

{ runs a program to its end and answers its questions }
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
  { the end and the timeout end the loop, and give no exception }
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
        { the answer goes with the pattern }
        Child.Send(Answers[I]);
    until I > High(Patterns);
    { fetches the status, and ends the program if it still runs after a
      timeout }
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
