unit InvokeX;

{ InvokeX - command line programs made of tasks, after the Python package
  invoke (port of its parser and program modules, version 3.0,
  units/extras).

    procedure Distance(C: TTaskContext);
    begin
      WriteLn(Measure(C.Str('p1'), C.Str('p2'), C.Str('u')));
    end;

    Tasks := TTaskProgram.Create('trip', '1.0');
    Tasks.Add('distance', @Distance, 'Compute distance between two points.')
      .Arg('p1', 'Lat,Lon').Arg('p2', 'Lat,Lon')
      .Opt('u', 'KM', 'Unit: KM, MI, NM');
    Code := Tasks.Run;

  A task's parameters become options: "trip distance 1,2 3,4 -u NM" and
  "trip distance --p1 1,2 --p2=3,4 -uNM" are the same. Several tasks can
  follow each other. "trip --list", "trip --help" and "trip distance
  --help" are made from the descriptions. The core options are
  --command-timeout, --dry, --echo, --help, --hide, --list, --version and
  --warn-only.

  A task runs programs with C.Run('git status'), which shows the output
  and gives it back too. A bad exit code raises EUnexpectedExit, unless
  Warn is set; Run of the program then ends with that code. PushDir and
  PushPrefix are the with blocks of cd() and prefix().

  Differences: tasks are added by calls and not found in tasks.py; all are
  in one collection, so no names with dots; a value that is no number is
  an error message and exit code 1, not a traceback, and so is a command
  that takes too long; Run returns the exit code instead of ending the
  program; environment variables are texts 'NAME=value'; no pty, sudo,
  watchers, configuration files, shell completion or background commands.
  The output of a command is passed on as it comes, in bytes. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  TArgKind = (akStr, akInt, akFloat, akBool, akList);

  { the value of a parameter; IsNone is None }
  TTaskValue = record
    IsNone: Boolean;
    Kind: TArgKind;
    Text: string;
    Int: Int64;
    Float: Double;
    Bool: Boolean;
    List: TStringArray;
    function Repr: string;
    function Same(const Other: TTaskValue): Boolean;
  end;

  THideOutput = (hoNothing, hoStdout, hoStderr, hoBoth);

  { the keyword arguments of run() }
  TCommandOptions = record
    { more variables, or all of them: 'NAME=value' }
    Env: TStringArray;
    ReplaceEnv: Boolean;
    Hide: THideOutput;
    { do not raise for a bad exit code }
    Warn: Boolean;
    { show the command before it runs, or do nothing else }
    Echo, Dry: Boolean;
    { what the command reads; without it the input of this program }
    Input: string;
    HasInput: Boolean;
    { in seconds; 0 for no limit }
    Timeout: Double;
    { bash, or cmd on Windows }
    Shell: string;
  end;

  { Result }
  TCommandResult = record
    Command, Stdout, Stderr: string;
    Exited: Int64;
    Hide: THideOutput;
    function Ok: Boolean;
    function Failed: Boolean;
    { the last lines, after an empty one }
    function TailOut(Count: Integer = 10): string;
    function TailErr(Count: Integer = 10): string;
  end;

  { ends the program: with 0 without a message, else with 1 or Code }
  ETaskExit = class(EPyError)
  public
    Code: Integer;
    constructor Create(const AMessage: string = ''; ACode: Integer = -1);
  end;

  ETaskParseError = class(EPyError);

  { Failure }
  ECommandFailure = class(EPyError)
  public
    CommandResult: TCommandResult;
  end;
  EUnexpectedExit = class(ECommandFailure)
  public
    constructor Create(const AResult: TCommandResult);
  end;
  ECommandTimedOut = class(ECommandFailure)
  public
    Timeout: Double;
    constructor Create(const AResult: TCommandResult; ATimeout: Double);
  end;

  { gets what is shown, for tests and windows }
  TTaskOutput = procedure(const Text: string; ToStderr: Boolean) of object;

  { Argument }
  TTaskArgument = record
    { the first name, with - for _ , and the short one }
    Names: TStringArray;
    { with _ }
    AttrName: string;
    Kind: TArgKind;
    Help: string;
    Positional, Optional, Counter: Boolean;
    Default, Value: TTaskValue;
    { raw_value is not None }
    HasRaw: Boolean;
  end;

  TTaskContext = class
  private
    FNames: TStringArray;
    FValues: array of TTaskValue;
    FDirs, FPrefixes: TStringArray;
    FRemainder: string;
    FDefaults: TCommandOptions;
    FOnOutput: TTaskOutput;
    procedure Show(const Text: string; ToStderr: Boolean);
    function Start(const Command: string; const Options: TCommandOptions):
      TCommandResult;
  public
    constructor Create;
    { the value of a parameter; KeyError without it }
    function Value(const Name: string): TTaskValue;
    function Str(const Name: string): string;
    function Int(const Name: string): Int64;
    function Float(const Name: string): Double;
    { a flag; for an optional value whether it was given }
    function Bool(const Name: string): Boolean;
    function List(const Name: string): TStringArray;
    function IsNone(const Name: string): Boolean;
    { all values as keyword arguments }
    function Repr: string;
    { the options of the core: --hide, --warn-only, --echo, ... }
    function Options: TCommandOptions;
    { runs a command in the shell and waits for it }
    function Run(const Command: string): TCommandResult; overload;
    function Run(const Command: string; const AOptions: TCommandOptions):
      TCommandResult; overload;
    { with cd(path) and its end }
    procedure PushDir(const Path: string);
    procedure PopDir;
    function Cwd: string;
    { with prefix(command) and its end }
    procedure PushPrefix(const Command: string);
    procedure PopPrefix;
    { the arguments after -- }
    property Remainder: string read FRemainder;
    property OnOutput: TTaskOutput read FOnOutput write FOnOutput;
  end;

  TTaskProc = procedure(C: TTaskContext);
  TTaskMethod = procedure(C: TTaskContext) of object;

  { a task; the functions that return it describe it }
  TTask = class
  private
    FName: string;
    FProc: TTaskProc;
    FMethod: TTaskMethod;
    FDescription: string;
    FAliases: TStringArray;
    FArgs: array of TTaskArgument;
    FPre, FPost: array of TTask;
    FIsDefault, FNoShortFlags: Boolean;
    function AddArg(const AName, AHelp: string; AKind: TArgKind;
      APositional: Boolean): Integer;
    function Last: Integer;
    procedure CheckNew(const AName: string);
  public
    { a parameter without default: it can be given by its place }
    function Arg(const AName: string; const AHelp: string = ''): TTask;
    { a parameter with a default, which says what type it has }
    function Opt(const AName: string; const ADefault: string;
      const AHelp: string = ''): TTask; overload;
    function Opt(const AName: string; ADefault: Int64;
      const AHelp: string = ''): TTask; overload;
    function Opt(const AName: string; ADefault: Double;
      const AHelp: string = ''): TTask; overload;
    function Opt(const AName: string; ADefault: Boolean;
      const AHelp: string = ''): TTask; overload;
    { a text whose default is None }
    function OptNone(const AName: string; const AHelp: string = ''): TTask;
    { a list: the option can be given again and again }
    function OptList(const AName: string; const AHelp: string = ''): TTask;
    { counts how often it is given, as -vvv }
    function OptCount(const AName: string; const AHelp: string = ''): TTask;
    { the last parameter can also be given without a value, as a flag }
    function OptionalValue: TTask;
    function Aliases(const ANames: array of string): TTask;
    { tasks to run before and after this one }
    function Before(const ATasks: array of TTask): TTask;
    function After(const ATasks: array of TTask): TTask;
    { runs when no task is given }
    function MakeDefault: TTask;
    function NoShortFlags: TTask;
    property Name: string read FName;
    property Description: string read FDescription;
  end;

  TTaskProgram = class
  private
    FName, FVersion: string;
    FTasks: array of TTask;
    FOnOutput: TTaskOutput;
    FColumns: Integer;
    FNoDedupe: Boolean;
    procedure Print(const Line: string);
    procedure PrintColumns(const Names, Helps: TStringArray);
    procedure ListTasks;
    procedure PrintHelp;
    procedure PrintTaskHelp(ATask: TTask; const CalledAs: string);
    procedure Show(const Text: string; ToStderr: Boolean);
    function Work(const Args: array of string): Integer;
    function NewTask(const AName, ADescription: string): TTask;
  public
    { AName is the program's name in its help }
    constructor Create(const AName: string; const AVersion: string = '');
    destructor Destroy; override;
    { the program owns the tasks }
    function Add(const AName: string; Proc: TTaskProc;
      const ADescription: string = ''): TTask; overload;
    function Add(const AName: string; Method: TTaskMethod;
      const ADescription: string = ''): TTask; overload;
    { the task with this name or alias, or nil }
    function Find(const AName: string): TTask;
    { does what the arguments say and returns the exit code }
    function Run: Integer; overload;
    function Run(const Args: array of string): Integer; overload;
    property OnOutput: TTaskOutput read FOnOutput write FOnOutput;
    { width of the help; 0 for that of the terminal }
    property Columns: Integer read FColumns write FColumns;
    { run a task again when it is given twice }
    property NoDedupe: Boolean read FNoDedupe write FNoDedupe;
  end;

{ options as run() has them without a program }
function CommandOptions: TCommandOptions;

implementation

uses
  Classes, Csv, Json, PyIO, Shutil, Subprocess, TextWrap;

const
  { of a program's own options, by their index }
  CORE_TIMEOUT = 0;
  CORE_DRY = 1;
  CORE_ECHO = 2;
  CORE_HELP = 3;
  CORE_HIDE = 4;
  CORE_LIST = 5;
  CORE_VERSION = 6;
  CORE_WARN = 7;

type
  { ParserContext }
  TParserContext = class
    Name: string;
    { nil for the core }
    Task: TTask;
    Args: array of TTaskArgument;
    procedure Add(const Arg: TTaskArgument);
    function FindFlag(const Flag: string): Integer;
    { the argument whose --no- form this is }
    function FindInverse(const Flag: string): Integer;
    function MissingPositionals: string;
    procedure HelpColumns(out Names, Helps: TStringArray);
  end;

  { ParseMachine }
  TTaskParser = class
  private
    FProgram: TTaskProgram;
    FInitial, FContext: TParserContext;
    FUnknown, FIgnoreUnknown: Boolean;
    { the flag seen last }
    FFlagContext: TParserContext;
    FFlag: Integer;
    FFlagGotValue: Boolean;
    function WaitingForValue: Boolean;
    procedure CompleteFlag;
    procedure CompleteContext;
    procedure CheckAmbiguity(const Token: string);
    procedure SwitchToFlag(const Flag: string; Inverse: Boolean);
    procedure Handle(const Token: string);
  public
    Contexts: array of TParserContext;
    Unparsed: TStringArray;
    Remainder: string;
    constructor Create(AProgram: TTaskProgram; IgnoreUnknown: Boolean);
    destructor Destroy; override;
    procedure Parse(const Args: array of string);
  end;

  { Call }
  TTaskCall = record
    Task: TTask;
    Names: TStringArray;
    Values: array of TTaskValue;
  end;

  { reads one stream of a command, or writes its input }
  TPumpThread = class(TThread)
  private
    FContext: TTaskContext;
    FStream: TIOBase;
    FHide, FToStderr: Boolean;
    FLock: PRTLCriticalSection;
  protected
    procedure Execute; override;
  public
    Text: string;
    Problem: string;
    constructor Create(AContext: TTaskContext; AStream: TIOBase;
      AHide, AToStderr: Boolean; ALock: PRTLCriticalSection);
  end;

  TFeedThread = class(TThread)
  private
    FProcess: TPopen;
    FInput: string;
  protected
    procedure Execute; override;
  public
    constructor Create(AProcess: TPopen; const AInput: string);
  end;

{ ---- names and values ---- }

{ translate_underscores }
function Dashed(const Name: string): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(Name);
  { underscores at both ends go away, those inside become dashes }
  while (First <= Last) and (Name[First] = '_') do
    Inc(First);
  while (Last >= First) and (Name[Last] = '_') do
    Dec(Last);
  Result := StringReplace(System.Copy(Name, First, Last - First + 1), '_', '-',
    [rfReplaceAll]);
end;

{ to_flag }
function ToFlag(const Name: string): string;
begin
  Result := Dashed(Name);
  { one letter has one dash, a longer name two }
  if Length(Result) = 1 then
    Result := '-' + Result
  else
    Result := '--' + Result;
end;

procedure Append(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function Contains(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 0 to High(A) do
    if A[I] = S then
      Exit;
  Result := False;
end;

{ splitlines() }
function SplitLines(const S: string): TStringArray;
var
  I, First: Integer;
begin
  Result := nil;
  First := 1;
  I := 1;
  while I <= Length(S) do
  begin
    { CR, LF, or both together end a line }
    if S[I] in [#10, #13] then
    begin
      Append(Result, System.Copy(S, First, I - First));
      { CR and LF together are one end }
      if (S[I] = #13) and (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      First := I + 1;
    end;
    Inc(I);
  end;
  { the last line may have no end; an empty rest is no line }
  if First <= Length(S) then
    Append(Result, System.Copy(S, First, MaxInt));
end;

function NewValue(Kind: TArgKind; IsNone: Boolean): TTaskValue;
begin
  Result := Default(TTaskValue);
  Result.Kind := Kind;
  Result.IsNone := IsNone;
end;

function FloatText(D: Double): string;
begin
  Result := Json.PythonFloatRepr(D);
end;

function TTaskValue.Repr: string;
var
  I: Integer;
begin
  { None comes before the kind, for each kind can be None }
  if IsNone then
    Exit('None');
  case Kind of
    akStr: Result := Csv.PyStrRepr(Text);
    akInt: Result := IntToStr(Int);
    akFloat: Result := FloatText(Float);
    akBool: Result := BoolToStr(Bool, 'True', 'False');
    akList:
      begin
        Result := '[';
        for I := 0 to High(List) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + Csv.PyStrRepr(List[I]);
        end;
        Result := Result + ']';
      end;
  end;
end;

function TTaskValue.Same(const Other: TTaskValue): Boolean;
begin
  { two values are the same when Python would write them in the same way }
  Result := (IsNone = Other.IsNone) and (IsNone or (Repr = Other.Repr));
end;

{ int(text) }
function IntOf(const S: string): Int64;
var
  T, Digits: string;
  I: Integer;
  Good: Boolean;
begin
  { blanks around the number are allowed }
  T := Trim(S);
  Digits := '';
  Good := T <> '';
  for I := 1 to Length(T) do
    if T[I] in ['0'..'9'] then
      Digits := Digits + T[I]
    else if (T[I] in ['+', '-']) and (I = 1) then
      { a sign only in front }
      Digits := T[I]
    { an underscore only between two digits, as in Python }
    else if not ((T[I] = '_') and (I > 1) and (I < Length(T)) and
      (T[I - 1] in ['0'..'9']) and (T[I + 1] in ['0'..'9'])) then
      Good := False;
  Result := 0;
  { also numbers that need more than 64 bits }
  if not Good or not TryStrToInt64(Digits, Result) then
    raise ETaskParseError.Create(
      'invalid literal for int() with base 10: ' + Csv.PyStrRepr(S));
end;

function FloatOf(const S: string): Double;
var
  Format: TFormatSettings;
begin
  Format := DefaultFormatSettings;
  { a point, whatever the settings of the machine }
  Format.DecimalSeparator := '.';
  Result := 0;
  if not TryStrToFloat(Trim(S), Result, Format) then
    raise ETaskParseError.Create('could not convert string to float: ' +
      Csv.PyStrRepr(S));
end;

{ ---- arguments ---- }

function TakesValue(const Arg: TTaskArgument): Boolean;
begin
  Result := (Arg.Kind <> akBool) and not Arg.Counter;
end;

{ value: the one set, or the default }
function ValueOf(const Arg: TTaskArgument): TTaskValue;
begin
  Result := Arg.Value;
  { a value from the command line goes before the default }
  if Result.IsNone then
    Result := Arg.Default;
end;

procedure SetText(var Arg: TTaskArgument; const S: string);
var
  V: TTaskValue;
begin
  V := NewValue(Arg.Kind, False);
  case Arg.Kind of
    akStr, akBool: V.Text := S;
    akInt: V.Int := IntOf(S);
    akFloat: V.Float := FloatOf(S);
    akList:
      begin
        { a list grows with each use of its flag }
        V.List := System.Copy(Arg.Value.List);
        Append(V.List, S);
      end;
  end;
  Arg.HasRaw := True;
  Arg.Value := V;
end;

procedure SetFlag(var Arg: TTaskArgument; On_: Boolean);
begin
  Arg.HasRaw := True;
  { a counter such as -v counts how often it comes }
  if Arg.Counter then
    Inc(Arg.Value.Int)
  else
  begin
    Arg.Value := NewValue(akBool, False);
    Arg.Value.Bool := On_;
  end;
end;

{ repr() of an argument, for the messages }
function ArgumentRepr(const Arg: TTaskArgument): string;
const
  KINDS: array[TArgKind] of string = ('', ' [int]', ' [float]', ' [bool]',
    ' [list]');
begin
  { the name in Python, if it is not the same as the flag }
  if Arg.AttrName <> '' then
    Result := Arg.AttrName
  else
    Result := Arg.Names[0];
  Result := '<Argument: ' + Result;
  if Length(Arg.Names) > 1 then
    Result := Result + ' (' + Arg.Names[1] + ')';
  Result := Result + KINDS[Arg.Kind];
  { the marks of invoke: * for a place, ? for a value that can be left out }
  if Arg.Positional or Arg.Optional then
    Result := Result + ' ';
  if Arg.Positional then
    Result := Result + '*';
  if Arg.Optional then
    Result := Result + '?';
  Result := Result + '>';
end;

function ArgumentName(const Arg: TTaskArgument): string;
begin
  Result := Arg.AttrName;
  if Result = '' then
    Result := Arg.Names[0];
end;

{ ---- TParserContext ---- }

procedure TParserContext.Add(const Arg: TTaskArgument);
begin
  SetLength(Args, Length(Args) + 1);
  Args[High(Args)] := Arg;
end;

function TParserContext.FindFlag(const Flag: string): Integer;
var
  I, J: Integer;
begin
  { each argument can have a long name and a short one }
  for I := 0 to High(Args) do
    for J := 0 to High(Args[I].Names) do
      if ToFlag(Args[I].Names[J]) = Flag then
        Exit(I);
  Result := -1;
end;

function TParserContext.FindInverse(const Flag: string): Integer;
var
  I: Integer;
begin
  { only a switch that is on by default has a --no- form }
  for I := 0 to High(Args) do
    if (Args[I].Kind = akBool) and Args[I].Default.Bool and
      (ToFlag('no-' + Args[I].Names[0]) = Flag) then
      Exit(I);
  Result := -1;
end;

function TParserContext.MissingPositionals: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Args) do
    { a value or a default is enough }
    if Args[I].Positional and ValueOf(Args[I]).IsNone then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + '''' + ArgumentName(Args[I]) + '''';
    end;
end;

{ flag_key: what the options are sorted by }
function SortKey(const Arg: TTaskArgument): string;
var
  I, J: Integer;
  Best, Inverse: string;
begin
  Best := '';
  for I := 0 to High(Arg.Names) do
    { the short name, or the first one if there is no short one }
    if (Best = '') or (Length(Arg.Names[I]) = 1) then
      Best := Arg.Names[I];
  Inverse := '';
  { small and capital letters change places, so that -h stands before -H }
  for J := 1 to Length(Best) do
    if Best[J] in ['A'..'Z'] then
      Inverse := Inverse + LowerCase(Best[J])
    else
      Inverse := Inverse + UpperCase(Best[J]);
  { long names come first, then the short ones }
  Result := IntToStr(Ord(Length(Best) = 1)) + LowerCase(Best) + #0 + Inverse;
end;

procedure TParserContext.HelpColumns(out Names, Helps: TStringArray);
const
  VALUES: array[TArgKind] of string = ('STRING', 'INT', '', '', '');
var
  Order: array of Integer;
  I, J, N: Integer;
  Text, Part, Kind: string;
begin
  { sorted by the key, one after the other }
  SetLength(Order, Length(Args));
  for I := 0 to High(Args) do
  begin
    J := I;
    while (J > 0) and
      (CompareStr(SortKey(Args[Order[J - 1]]), SortKey(Args[I])) > 0) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
  end;
  Names := nil;
  Helps := nil;
  for I := 0 to High(Order) do
  begin
    N := Order[I];
    { a switch, a list and a number with a point show no kind }
    Kind := VALUES[Args[N].Kind];
    Text := '';
    { the short name comes first }
    for J := High(Args[N].Names) downto 0 do
    begin
      Part := ToFlag(Args[N].Names[J]);
      { a short flag has a blank before its value, a long one an = }
      if (Kind <> '') and (Length(Part) = 2) then
        { brackets when the value can be left out }
        if Args[N].Optional then
          Part := Part + ' [' + Kind + ']'
        else
          Part := Part + ' ' + Kind
      else if Kind <> '' then
        if Args[N].Optional then
          Part := Part + '[=' + Kind + ']'
        else
          Part := Part + '=' + Kind
      { a switch that is on shows how to turn it off }
      else if (Args[N].Kind = akBool) and Args[N].Default.Bool and
        (J = 0) then
        Part := '--[no-]' + System.Copy(Part, 3, MaxInt);
      if Text <> '' then
        Text := Text + ', ';
      Text := Text + Part;
    end;
    Append(Names, Text);
    Append(Helps, Args[N].Help);
  end;
end;

{ ---- the parser ---- }

{ get_arguments: the short flags of a task's parameters are the first free
  letters of their names, and those that can be given by place come first }
function ContextOf(Task: TTask; const CalledAs: string): TParserContext;
{ names that cannot be used for a short flag any more }
var
  Taken: TStringArray;
  All: array of TTaskArgument;
  I, J: Integer;
begin
  Result := TParserContext.Create;
  Result.Name := CalledAs;
  Result.Task := Task;
  Taken := nil;
  for I := 0 to High(Task.FArgs) do
    Append(Taken, ArgumentName(Task.FArgs[I]));
  SetLength(All, Length(Task.FArgs));
  for I := 0 to High(All) do
  begin
    { the task itself keeps its arguments without values, for it can be called
      again }
    All[I] := Task.FArgs[I];
    All[I].Names := System.Copy(All[I].Names);
    if not Task.FNoShortFlags then
      for J := 1 to Length(All[I].Names[0]) do
        { the first letter that is still free; a name of one letter needs none
          }
        if (All[I].Names[0] <> All[I].Names[0][J]) and
          not Contains(Taken, All[I].Names[0][J]) then
        begin
          Append(All[I].Names, All[I].Names[0][J]);
          Break;
        end;
    for J := 0 to High(All[I].Names) do
      Append(Taken, All[I].Names[J]);
  end;
  { in two rounds, so that the order within each group stays }
  for I := 0 to High(All) do
    if All[I].Positional then
      Result.Add(All[I]);
  for I := 0 to High(All) do
    if not All[I].Positional then
      Result.Add(All[I]);
end;

{ the options of the program itself }
function CoreContext: TParserContext;

  procedure Option(const Name, Short: string; Kind: TArgKind;
    Optional: Boolean; const Help: string);
  var
    Arg: TTaskArgument;
  begin
    Arg := Default(TTaskArgument);
    Append(Arg.Names, Name);
    if Short <> '' then
      Append(Arg.Names, Short);
    Arg.Kind := Kind;
    Arg.Optional := Optional;
    Arg.Help := Help;
    { a switch is False by default, all others are None }
    Arg.Default := NewValue(Kind, Kind <> akBool);
    { no value was given yet }
    Arg.Value := NewValue(Kind, True);
    Result.Add(Arg);
  end;

begin
  Result := TParserContext.Create;
  Option('command-timeout', 'T', akInt, False,
    'Specify a global command execution timeout, in seconds.');
  Option('dry', 'R', akBool, False, 'Echo commands instead of running.');
  Option('echo', 'e', akBool, False,
    'Echo executed commands before running.');
  Option('help', 'h', akStr, True, 'Show core or per-task help and exit.');
  Option('hide', '', akStr, False,
    'Set default value of run()''s ''hide'' kwarg.');
  Option('list', 'l', akStr, True,
    'List available tasks, optionally limited to a namespace.');
  Option('version', 'V', akBool, False, 'Show version and exit.');
  Option('warn-only', 'w', akBool, False,
    'Warn, instead of failing, when shell commands fail.');
end;

constructor TTaskParser.Create(AProgram: TTaskProgram;
  IgnoreUnknown: Boolean);
begin
  inherited Create;
  FProgram := AProgram;
  FIgnoreUnknown := IgnoreUnknown;
  { -1: no flag was seen }
  FFlag := -1;
  FInitial := CoreContext;
  FContext := FInitial;
  { the options of the program are the first context }
  CompleteContext;
end;

destructor TTaskParser.Destroy;
var
  I: Integer;
begin
  { contexts that are done }
  for I := 0 to High(Contexts) do
    Contexts[I].Free;
  { the last one was perhaps not finished because of an error }
  if (Length(Contexts) = 0) or (Contexts[High(Contexts)] <> FContext) then
    FContext.Free;
  inherited Destroy;
end;

function TTaskParser.WaitingForValue: Boolean;
begin
  { only a flag that needs a value can wait for one }
  if (FFlag < 0) or not TakesValue(FFlagContext.Args[FFlag]) then
    Exit(False);
  { a list has its flag again and again, and needs a value each time }
  Result := not FFlagContext.Args[FFlag].HasRaw or
    ((FFlagContext.Args[FFlag].Kind = akList) and not FFlagGotValue);
end;

procedure TTaskParser.CompleteFlag;
begin
  { no flag, or its value was there }
  if (FFlag < 0) or FFlagContext.Args[FFlag].HasRaw then
    Exit;
  { a value that was left out makes it a switch }
  if FFlagContext.Args[FFlag].Optional then
    SetFlag(FFlagContext.Args[FFlag], True)
  else if TakesValue(FFlagContext.Args[FFlag]) and
    (FFlagContext.Args[FFlag].Kind <> akList) then
    raise ETaskParseError.Create('Flag ' +
      ArgumentRepr(FFlagContext.Args[FFlag]) +
      ' needed value and was not given one!');
end;

procedure TTaskParser.CompleteContext;
var
  Missing: string;
begin
  Missing := FContext.MissingPositionals;
  if Missing <> '' then
    raise ETaskParseError.CreateFmt('''%s'' did not receive required ' +
      'positional arguments: %s', [FContext.Name, Missing]);
  { the present context is added once }
  if (Length(Contexts) = 0) or (Contexts[High(Contexts)] <> FContext) then
  begin
    SetLength(Contexts, Length(Contexts) + 1);
    Contexts[High(Contexts)] := FContext;
  end;
end;

procedure TTaskParser.CheckAmbiguity(const Token: string);
begin
  { only for a flag whose value can be left out }
  if (FFlag < 0) or not FFlagContext.Args[FFlag].Optional or
    FFlagContext.Args[FFlag].HasRaw then
    Exit;
  { the word could be the value, a place of the task or another task }
  if (FContext.MissingPositionals <> '') or
    (not FIgnoreUnknown and (FProgram.Find(Token) <> nil)) then
    raise ETaskParseError.Create(Csv.PyStrRepr(Token) +
      ' is ambiguous when given after an optional-value flag');
end;

procedure TTaskParser.SwitchToFlag(const Flag: string; Inverse: Boolean);
begin
  { the flag before this one has to be finished first }
  CheckAmbiguity(Flag);
  CompleteFlag;
  FFlagContext := FContext;
  if Inverse then
    FFlag := FContext.FindInverse(Flag)
  else
    FFlag := FContext.FindFlag(Flag);
  { not of the task: it must be one of the program }
  if FFlag < 0 then
  begin
    FFlagContext := FInitial;
    FFlag := FInitial.FindFlag(Flag);
  end;
  FFlagGotValue := False;
  { a switch needs nothing more }
  if not TakesValue(FFlagContext.Args[FFlag]) then
    SetFlag(FFlagContext.Args[FFlag], not Inverse);
end;

procedure TTaskParser.Handle(const Token: string);
var
  I: Integer;
begin
  { after the first unknown word all is left to the second parser }
  if FUnknown then
  begin
    Append(Unparsed, Token);
    Exit;
  end;
  { a flag of the present task goes first }
  if FContext.FindFlag(Token) >= 0 then
    SwitchToFlag(Token, False)
  else if FContext.FindInverse(Token) >= 0 then
    SwitchToFlag(Token, True)
  else if WaitingForValue then
  begin
    CheckAmbiguity(Token);
    SetText(FFlagContext.Args[FFlag], Token);
    FFlagGotValue := True;
  end
  { a word without a flag fills the first free place }
  else if FContext.MissingPositionals <> '' then
  begin
    for I := 0 to High(FContext.Args) do
      if FContext.Args[I].Positional and
        ValueOf(FContext.Args[I]).IsNone then
      begin
        SetText(FContext.Args[I], Token);
        Break;
      end;
  end
  { the name of a task: the one before it is complete }
  else if not FIgnoreUnknown and (FProgram.Find(Token) <> nil) then
  begin
    CompleteFlag;
    CompleteContext;
    FContext := ContextOf(FProgram.Find(Token), Token);
  end
  else if FInitial.FindFlag(Token) = CORE_HELP then
    { of the task before it }
    SetText(FInitial.Args[CORE_HELP], FContext.Name)
  else if FInitial.FindFlag(Token) >= 0 then
    SwitchToFlag(Token, False)
  { the parser for the program's own options stops here, the other one
    complains }
  else if not FIgnoreUnknown then
    raise ETaskParseError.Create('No idea what ' + Csv.PyStrRepr(Token) +
      ' is!')
  else
  begin
    CompleteFlag;
    CompleteContext;
    FUnknown := True;
    Append(Unparsed, Token);
  end;
end;

procedure TTaskParser.Parse(const Args: array of string);
var
  Body, More: TStringArray;
  I, J, P, Known: Integer;
  Token, Original: string;
begin
  Body := nil;
  Remainder := '';
  I := 0;
  { what stands after -- is not looked at, tasks get it as one text }
  while (I <= High(Args)) and (Args[I] <> '--') do
  begin
    Append(Body, Args[I]);
    Inc(I);
  end;
  for J := I + 1 to High(Args) do
  begin
    if J > I + 1 then
      Remainder := Remainder + ' ';
    Remainder := Remainder + Args[J];
  end;
  I := 0;
  while I <= High(Body) do
  begin
    Token := Body[I];
    Original := Token;
    More := nil;
    { only words with a dash can hold a value, and only as long as they are
      understood }
    if (System.Copy(Token, 1, 1) = '-') and (Length(Unparsed) = 0) then
    begin
      { --name=value becomes two words }
      P := Pos('=', Token);
      if P > 0 then
      begin
        Append(More, System.Copy(Token, P + 1, MaxInt));
        Token := System.Copy(Token, 1, P - 1);
      end
      else if (Length(Token) > 2) and (Token[2] <> '-') then
      begin
        { -abc: a and its value, or three flags }
        Token := System.Copy(Token, 1, 2);
        Known := FContext.FindFlag(Token);
        if (Known >= 0) and not FUnknown and
          TakesValue(FContext.Args[Known]) then
          Append(More, System.Copy(Original, 3, MaxInt))
        else
          for J := 3 to Length(Original) do
            Append(More, '-' + Original[J]);
      end;
    end;
    { the flag before still waits: then this word is its value as it stands,
      dashes and all }
    if WaitingForValue and not (FFlagContext.Args[FFlag].Optional and
      (FContext.FindFlag(Token) >= 0)) then
    begin
      Token := Original;
      More := nil;
    end;
    if More <> nil then
      { the new words are handled next }
      Insert(More, Body, I + 1);
    Handle(Token);
    Inc(I);
  end;
  { the last flag and the last task are finished at the end }
  CompleteFlag;
  CompleteContext;
end;

{ ---- commands ---- }

function CommandOptions: TCommandOptions;
begin
  Result := Default(TCommandOptions);
end;

function TCommandResult.Ok: Boolean;
begin
  Result := Exited = 0;
end;

function TCommandResult.Failed: Boolean;
begin
  Result := Exited <> 0;
end;

function TailOf(const Text: string; Count: Integer): string;
var
  Lines: TStringArray;
  I, First: Integer;
begin
  { only the last lines, for the output can be long }
  Lines := SplitLines(Text);
  First := Length(Lines) - Count;
  if First < 0 then
    First := 0;
  Result := #10#10;
  for I := First to High(Lines) do
  begin
    if I > First then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
end;

function TCommandResult.TailOut(Count: Integer): string;
begin
  Result := TailOf(Stdout, Count);
end;

function TCommandResult.TailErr(Count: Integer): string;
begin
  Result := TailOf(Stderr, Count);
end;

{ streams_for_display }
function StreamTexts(const R: TCommandResult): string;
begin
  Result := #10#10'Stdout:';
  { what was not hidden the user has seen already }
  if R.Hide in [hoStdout, hoBoth] then
    Result := Result + R.TailOut
  else
    Result := Result + ' already printed';
  Result := Result + #10#10'Stderr:';
  if R.Hide in [hoStderr, hoBoth] then
    Result := Result + R.TailErr
  else
    Result := Result + ' already printed';
  Result := Result + #10#10;
end;

constructor EUnexpectedExit.Create(const AResult: TCommandResult);
begin
  CommandResult := AResult;
  inherited Create('Encountered a bad command exit code!'#10#10'Command: ' +
    Csv.PyStrRepr(AResult.Command) + #10#10'Exit code: ' +
    IntToStr(AResult.Exited) + StreamTexts(AResult));
end;

constructor ECommandTimedOut.Create(const AResult: TCommandResult;
  ATimeout: Double);
var
  Seconds: string;
begin
  CommandResult := AResult;
  Timeout := ATimeout;
  { a whole number of seconds without a point }
  if Frac(ATimeout) = 0 then
    Seconds := IntToStr(Trunc(ATimeout))
  else
    Seconds := FloatText(ATimeout);
  inherited Create('Command did not complete within ' + Seconds +
    ' seconds!'#10#10'Command: ' + Csv.PyStrRepr(AResult.Command) +
    StreamTexts(AResult));
end;

constructor ETaskExit.Create(const AMessage: string; ACode: Integer);
begin
  inherited Create(AMessage);
  Code := ACode;
  { without a code: 1 when there is a message, else 0 }
  if ACode < 0 then
    Code := Ord(AMessage <> '');
end;

constructor TPumpThread.Create(AContext: TTaskContext; AStream: TIOBase;
  AHide, AToStderr: Boolean; ALock: PRTLCriticalSection);
begin
  FContext := AContext;
  FStream := AStream;
  FHide := AHide;
  FToStderr := AToStderr;
  FLock := ALock;
  { last, for the thread starts at once }
  inherited Create(False);
end;

procedure TPumpThread.Execute;
var
  Chunk: TByteArray;
  Part: string;
begin
  try
    repeat
      { as soon as there is something, not only when 4096 bytes are there }
      Chunk := (FStream as TBinaryIOBase).Read1(4096);
      if Length(Chunk) = 0 then
        Break;
      SetString(Part, PChar(@Chunk[0]), Length(Chunk));
      Text := Text + Part;
      if not FHide then
      begin
        { both streams write to the same place, so one at a time }
        EnterCriticalSection(FLock^);
        try
          FContext.Show(Part, FToStderr);
        finally
          LeaveCriticalSection(FLock^);
        end;
      end;
    until False;
  except
    { an error cannot leave the thread; the main program looks at Problem }
    on E: Exception do
      Problem := E.Message;
  end;
end;

constructor TFeedThread.Create(AProcess: TPopen; const AInput: string);
begin
  FProcess := AProcess;
  FInput := AInput;
  inherited Create(False);
end;

procedure TFeedThread.Execute;
begin
  try
    if FInput <> '' then
      (FProcess.Stdin as TBinaryIOBase).WriteBuf(PByte(PChar(FInput)),
        Length(FInput));
    { so that the command sees the end of its input }
    FProcess.Stdin.Close;
  except
    { the command does not want to read all of it }
    on E: Exception do ;
  end;
end;

constructor TTaskContext.Create;
begin
  inherited Create;
  FDefaults := CommandOptions;
end;

procedure TTaskContext.Show(const Text: string; ToStderr: Boolean);
begin
  { a handler takes the place of the console }
  if Assigned(FOnOutput) then
    FOnOutput(Text, ToStderr)
  else if ToStderr then
  begin
    Write(StdErr, Text);
    { at once, or the two streams would be mixed up }
    Flush(StdErr);
  end
  else
  begin
    Write(Output, Text);
    Flush(Output);
  end;
end;

function TTaskContext.Options: TCommandOptions;
begin
  Result := FDefaults;
end;

function TTaskContext.Value(const Name: string): TTaskValue;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
      Exit(FValues[I]);
  { a name that the task does not have }
  raise EPyKeyError.Create(Csv.PyStrRepr(Name));
end;

function TTaskContext.Str(const Name: string): string;
var
  V: TTaskValue;
begin
  V := Value(Name);
  if V.IsNone then
    Result := ''
  else if V.Kind = akStr then
    Result := V.Text
  else
    { other kinds are shown as Python writes them }
    Result := V.Repr;
end;

function TTaskContext.Int(const Name: string): Int64;
var
  V: TTaskValue;
begin
  V := Value(Name);
  case V.Kind of
    akInt: Result := V.Int;
    { as in Python, True is 1 }
    akBool: Result := Ord(V.Bool);
    akFloat: Result := Trunc(V.Float);
    akStr: Result := IntOf(V.Text);
  else
    raise EPyTypeError.Create('not an int: ' + V.Repr);
  end;
end;

function TTaskContext.Float(const Name: string): Double;
var
  V: TTaskValue;
begin
  V := Value(Name);
  case V.Kind of
    akFloat: Result := V.Float;
    akStr: Result := FloatOf(V.Text);
  else
    Result := Int(Name);
  end;
end;

function TTaskContext.Bool(const Name: string): Boolean;
var
  V: TTaskValue;
begin
  V := Value(Name);
  { None, an empty text, 0 and an empty list are all False }
  if V.IsNone then
    Exit(False);
  case V.Kind of
    akStr: Result := V.Text <> '';
    akInt: Result := V.Int <> 0;
    akFloat: Result := V.Float <> 0;
    akList: Result := V.List <> nil;
  else
    Result := V.Bool;
  end;
end;

function TTaskContext.List(const Name: string): TStringArray;
begin
  Result := Value(Name).List;
end;

function TTaskContext.IsNone(const Name: string): Boolean;
begin
  Result := Value(Name).IsNone;
end;

function TTaskContext.Repr: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FNames) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + FNames[I] + '=' + FValues[I].Repr;
  end;
end;

procedure TTaskContext.PushDir(const Path: string);
begin
  Append(FDirs, Path);
end;

procedure TTaskContext.PopDir;
begin
  SetLength(FDirs, Length(FDirs) - 1);
end;

procedure TTaskContext.PushPrefix(const Command: string);
begin
  Append(FPrefixes, Command);
end;

procedure TTaskContext.PopPrefix;
begin
  SetLength(FPrefixes, Length(FPrefixes) - 1);
end;

{ cwd: from the last absolute path on, joined }
function TTaskContext.Cwd: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FDirs) do
    { an absolute path, or one from the home folder, starts anew }
    if (Result = '') or (System.Copy(FDirs[I], 1, 1) = '/') or
      (System.Copy(FDirs[I], 1, 1) = '~') then
      Result := FDirs[I]
    else if Result[Length(Result)] = '/' then
      Result := Result + FDirs[I]
    else
      Result := Result + '/' + FDirs[I];
  { the path goes into a shell command }
  Result := StringReplace(Result, ' ', '\ ', [rfReplaceAll]);
end;

function TTaskContext.Run(const Command: string): TCommandResult;
begin
  Result := Run(Command, FDefaults);
end;

function TTaskContext.Run(const Command: string;
  const AOptions: TCommandOptions): TCommandResult;
var
  Full: string;
  I: Integer;
begin
  Full := '';
  if Cwd <> '' then
    { the folder and the prefixes come first; each has to succeed for the next
      one to run }
    Full := 'cd ' + Cwd + ' && ';
  for I := 0 to High(FPrefixes) do
    Full := Full + FPrefixes[I] + ' && ';
  Full := Full + Command;
  if AOptions.Dry or AOptions.Echo then
    { the command in bold white }
    Show(#27'[1;37m' + Full + #27'[0m'#10, False);
  { a dry run shows the command and reports success }
  if AOptions.Dry then
  begin
    Result := Default(TCommandResult);
    Result.Command := Full;
    Result.Hide := AOptions.Hide;
    Exit;
  end;
  Result := Start(Full, AOptions);
  { with Warn the caller looks at the result }
  if Result.Failed and not AOptions.Warn then
    raise EUnexpectedExit.Create(Result);
end;

function TTaskContext.Start(const Command: string;
  const Options: TCommandOptions): TCommandResult;
var
  Popen: TPopenOptions;
  Process: TPopen;
  OutPump, ErrPump: TPumpThread;
  Feed: TFeedThread;
  Lock: TRTLCriticalSection;
  TimedOut: Boolean;
  I, P: Integer;
  Name: string;

  procedure SetVariable(const Name, Value: string);
  var
    J: Integer;
  begin
    for J := 0 to High(Popen.EnvNames) do
      if Popen.EnvNames[J] = Name then
      begin
        Popen.EnvValues[J] := Value;
        Exit;
      end;
    Append(Popen.EnvNames, Name);
    Append(Popen.EnvValues, Value);
  end;

  procedure SetVariables(const Text: string);
  begin
    { Windows has some whose names begin with = }
    P := Pos('=', Text, 2);
    if P = 0 then
      raise EPyValueError.Create('an environment variable is ' +
        '''NAME=value'', not ' + Csv.PyStrRepr(Text));
    { the part before the = is the name }
    Name := System.Copy(Text, 1, P - 1);
    SetVariable(Name, System.Copy(Text, P + 1, MaxInt));
  end;

begin
  Result := Default(TCommandResult);
  Result.Command := Command;
  Result.Hide := Options.Hide;
  Popen := Subprocess.PopenOptions;
  Popen.Shell := True;
  if Options.Shell <> '' then
  begin
    Popen.HasExecutable := True;
    Popen.Executable := Options.Shell;
  end
  {$IFDEF UNIX}
  { bash if it is there, as invoke does; otherwise the usual shell }
  else if Shutil.Which('bash') <> '' then
  begin
    Popen.HasExecutable := True;
    Popen.Executable := 'bash';
  end
  {$ENDIF};
  { both streams go through this program, also when they are shown }
  Popen.Stdout := Subprocess.StdPipe;
  Popen.Stderr := Subprocess.StdPipe;
  { without an input the command reads from the console }
  if Options.HasInput then
    Popen.Stdin := Subprocess.StdPipe;
  if Options.ReplaceEnv or (Options.Env <> nil) then
  begin
    Popen.HasEnv := True;
    { the present variables first, so that those of the caller replace them }
    if not Options.ReplaceEnv then
      for I := 1 to GetEnvironmentVariableCount do
        SetVariables(GetEnvironmentString(I));
    for I := 0 to High(Options.Env) do
      SetVariables(Options.Env[I]);
  end;
  { the text so far, before that of the command }
  if not Assigned(FOnOutput) then
  begin
    Flush(Output);
    Flush(StdErr);
  end;
  { nil, so that the end can free them after an error, too }
  OutPump := nil;
  ErrPump := nil;
  Feed := nil;
  TimedOut := False;
  InitCriticalSection(Lock);
  Process := TPopen.Create(Subprocess.ArgsOf(Command), Popen);
  try
    { each stream has a thread, for a full pipe would stop the command }
    OutPump := TPumpThread.Create(Self, Process.Stdout,
      Options.Hide in [hoStdout, hoBoth], False, @Lock);
    ErrPump := TPumpThread.Create(Self, Process.Stderr,
      Options.Hide in [hoStderr, hoBoth], True, @Lock);
    if Options.HasInput then
      Feed := TFeedThread.Create(Process, Options.Input);
    if Options.Timeout > 0 then
      try
        Result.Exited := Process.Wait(Options.Timeout);
      except
        on E: ETimeoutExpired do
        begin
          TimedOut := True;
          { the shell is ended; programs that it has started may go on and
            hold the output open }
          Process.Kill;
          Result.Exited := Process.Wait;
        end;
      end
    else
      Result.Exited := Process.Wait;
    { all output has to be there before it is used }
    OutPump.WaitFor;
    ErrPump.WaitFor;
    if Feed <> nil then
      Feed.WaitFor;
    Result.Stdout := OutPump.Text;
    Result.Stderr := ErrPump.Text;
    if OutPump.Problem + ErrPump.Problem <> '' then
      raise EPyRuntimeError.Create(OutPump.Problem + ErrPump.Problem);
  finally
    OutPump.Free;
    ErrPump.Free;
    Feed.Free;
    Process.Free;
    DoneCriticalSection(Lock);
  end;
  { after the cleaning up, with the output so far }
  if TimedOut then
    raise ECommandTimedOut.Create(Result, Options.Timeout);
end;

{ ---- TTask ---- }

procedure TTask.CheckNew(const AName: string);
var
  I: Integer;
begin
  for I := 0 to High(FArgs) do
    if FArgs[I].Names[0] = Dashed(AName) then
      raise EPyValueError.CreateFmt('Tried to add an argument named %s ' +
        'but one already exists!', [Csv.PyStrRepr(AName)]);
end;

function TTask.AddArg(const AName, AHelp: string; AKind: TArgKind;
  APositional: Boolean): Integer;
begin
  CheckNew(AName);
  SetLength(FArgs, Length(FArgs) + 1);
  Result := High(FArgs);
  FArgs[Result] := Default(TTaskArgument);
  Append(FArgs[Result].Names, Dashed(AName));
  { the name with underscores is kept for the program }
  if Pos('_', AName) > 0 then
    FArgs[Result].AttrName := AName;
  FArgs[Result].Help := AHelp;
  FArgs[Result].Kind := AKind;
  FArgs[Result].Positional := APositional;
  FArgs[Result].Default := NewValue(AKind, True);
  { no value was given yet }
  FArgs[Result].Value := NewValue(AKind, True);
end;

function TTask.Last: Integer;
begin
  Result := High(FArgs);
  if Result < 0 then
    raise EPyValueError.Create('the task has no parameters yet');
end;

function TTask.Arg(const AName: string; const AHelp: string): TTask;
begin
  AddArg(AName, AHelp, akStr, True);
  Result := Self;
end;

function TTask.Opt(const AName: string; const ADefault: string;
  const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akStr, False);
  FArgs[I].Default.IsNone := False;
  FArgs[I].Default.Text := ADefault;
  Result := Self;
end;

function TTask.Opt(const AName: string; ADefault: Int64;
  const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akInt, False);
  FArgs[I].Default.IsNone := False;
  FArgs[I].Default.Int := ADefault;
  Result := Self;
end;

function TTask.Opt(const AName: string; ADefault: Double;
  const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akFloat, False);
  FArgs[I].Default.IsNone := False;
  FArgs[I].Default.Float := ADefault;
  Result := Self;
end;

function TTask.Opt(const AName: string; ADefault: Boolean;
  const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akBool, False);
  FArgs[I].Default.IsNone := False;
  FArgs[I].Default.Bool := ADefault;
  Result := Self;
end;

function TTask.OptNone(const AName: string; const AHelp: string): TTask;
begin
  AddArg(AName, AHelp, akStr, False);
  Result := Self;
end;

function TTask.OptList(const AName: string; const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akList, False);
  { a list starts empty, not as None }
  FArgs[I].Default.IsNone := False;
  FArgs[I].Value.IsNone := False;
  { so nobody complains when the flag never comes }
  FArgs[I].HasRaw := True;
  Result := Self;
end;

function TTask.OptCount(const AName: string; const AHelp: string): TTask;
var
  I: Integer;
begin
  I := AddArg(AName, AHelp, akInt, False);
  FArgs[I].Counter := True;
  FArgs[I].Default.IsNone := False;
  FArgs[I].Value.IsNone := False;
  FArgs[I].HasRaw := True;
  Result := Self;
end;

function TTask.OptionalValue: TTask;
var
  I: Integer;
begin
  I := Last;
  FArgs[I].Optional := True;
  { a flag that can have a text, too }
  { the kind of a switch has no place for a text }
  if FArgs[I].Kind = akBool then
    FArgs[I].Kind := akStr;
  Result := Self;
end;

function TTask.Aliases(const ANames: array of string): TTask;
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    Append(FAliases, Dashed(ANames[I]));
  Result := Self;
end;

function TTask.Before(const ATasks: array of TTask): TTask;
var
  I: Integer;
begin
  for I := 0 to High(ATasks) do
  begin
    SetLength(FPre, Length(FPre) + 1);
    FPre[High(FPre)] := ATasks[I];
  end;
  Result := Self;
end;

function TTask.After(const ATasks: array of TTask): TTask;
var
  I: Integer;
begin
  for I := 0 to High(ATasks) do
  begin
    SetLength(FPost, Length(FPost) + 1);
    FPost[High(FPost)] := ATasks[I];
  end;
  Result := Self;
end;

function TTask.MakeDefault: TTask;
begin
  FIsDefault := True;
  Result := Self;
end;

function TTask.NoShortFlags: TTask;
begin
  FNoShortFlags := True;
  Result := Self;
end;

{ ---- TTaskProgram ---- }

constructor TTaskProgram.Create(const AName: string;
  const AVersion: string);
begin
  inherited Create;
  FName := AName;
  FVersion := AVersion;
  { as invoke says without a version }
  if FVersion = '' then
    FVersion := 'unknown';
end;

destructor TTaskProgram.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FTasks) do
    { the program owns its tasks }
    FTasks[I].Free;
  inherited Destroy;
end;

function TTaskProgram.NewTask(const AName, ADescription: string): TTask;
begin
  { a dot would mean a collection inside of another one }
  if (Dashed(AName) = '') or (Pos('.', AName) > 0) then
    raise EPyValueError.Create('not a name for a task: ' +
      Csv.PyStrRepr(AName));
  { a name or an alias that is used already }
  if Find(Dashed(AName)) <> nil then
    raise EPyValueError.CreateFmt('A context named/aliased %s is already ' +
      'in this parser!', [Csv.PyStrRepr(Dashed(AName))]);
  Result := TTask.Create;
  Result.FName := Dashed(AName);
  Result.FDescription := ADescription;
  SetLength(FTasks, Length(FTasks) + 1);
  FTasks[High(FTasks)] := Result;
end;

function TTaskProgram.Add(const AName: string; Proc: TTaskProc;
  const ADescription: string): TTask;
begin
  Result := NewTask(AName, ADescription);
  Result.FProc := Proc;
end;

function TTaskProgram.Add(const AName: string; Method: TTaskMethod;
  const ADescription: string): TTask;
begin
  Result := NewTask(AName, ADescription);
  Result.FMethod := Method;
end;

function TTaskProgram.Find(const AName: string): TTask;
var
  I: Integer;
begin
  for I := 0 to High(FTasks) do
    { the name or one of the aliases }
    if (FTasks[I].FName = AName) or
      Contains(FTasks[I].FAliases, AName) then
      Exit(FTasks[I]);
  Result := nil;
end;

procedure TTaskProgram.Show(const Text: string; ToStderr: Boolean);
begin
  if Assigned(FOnOutput) then
    FOnOutput(Text, ToStderr)
  else if ToStderr then
    Write(StdErr, Text)
  else
    Write(Output, Text);
end;

procedure TTaskProgram.Print(const Line: string);
begin
  Show(Line + #10, False);
end;

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { all bytes but the following ones of UTF-8 }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

procedure TTaskProgram.PrintColumns(const Names, Helps: TStringArray);
var
  I, J, Width, Room: Integer;
  Lines: TStringArray;
  Start: string;
begin
  Width := 0;
  for I := 0 to High(Names) do
    if CharCount(Names[I]) > Width then
      Width := CharCount(Names[I]);
  Room := FColumns;
  { without a wish the width of the console counts }
  if Room <= 0 then
    Room := Shutil.GetTerminalSize.Columns;
  { the width of the first column and the blanks around it }
  Room := Room - Width - 6;
  if Room < 1 then
    Room := 1;
  for I := 0 to High(Names) do
  begin
    { the blanks bring all texts to the same column }
    Start := '  ' + Names[I] + StringOfChar(' ',
      Width - CharCount(Names[I]) + 3);
    Lines := TextWrap.Wrap(Helps[I], Room);
    if Length(Lines) = 0 then
      Print(TrimRight(Start))
    else
      Print(Start + Lines[0]);
    { further lines of a text start below the first one }
    for J := 1 to High(Lines) do
      Print(StringOfChar(' ', Width + 5) + Lines[J]);
  end;
  Print('');
end;

{ the first line of a description }
function HelpLine(const Text: string): string;
var
  Lines: TStringArray;
begin
  Lines := SplitLines(TrimLeft(Text));
  Result := '';
  if Length(Lines) > 0 then
    Result := Lines[0];
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  S: string;
begin
  for I := 1 to High(A) do
  begin
    S := A[I];
    J := I;
    while (J > 0) and (CompareStr(A[J - 1], S) > 0) do
    begin
      A[J] := A[J - 1];
      Dec(J);
    end;
    A[J] := S;
  end;
end;

procedure TTaskProgram.ListTasks;
var
  Sorted, Others, Names, Helps: TStringArray;
  I, J: Integer;
  Task: TTask;
  Text, Usual: string;
begin
  Sorted := nil;
  Usual := '';
  for I := 0 to High(FTasks) do
  begin
    Append(Sorted, FTasks[I].FName);
    { the last task marked as the default wins }
    if FTasks[I].FIsDefault then
      Usual := FTasks[I].FName;
  end;
  SortStrings(Sorted);
  Names := nil;
  Helps := nil;
  for I := 0 to High(Sorted) do
  begin
    Task := Find(Sorted[I]);
    Text := Sorted[I];
    Others := System.Copy(Task.FAliases);
    SortStrings(Others);
    { the aliases stand in brackets behind the name }
    for J := 0 to High(Others) do
      if J = 0 then
        Text := Text + ' (' + Others[J]
      else
        Text := Text + ', ' + Others[J];
    if Length(Others) > 0 then
      Text := Text + ')';
    Append(Names, Text);
    Append(Helps, HelpLine(Task.FDescription));
  end;
  Print('Subcommands:'#10);
  PrintColumns(Names, Helps);
  if Usual <> '' then
    Print('Default task: ' + Usual + #10);
end;

procedure TTaskProgram.PrintHelp;
var
  Core: TParserContext;
  Names, Helps: TStringArray;
begin
  Print('Usage: ' + FName +
    ' [--core-opts] <subcommand> [--subcommand-opts] ...');
  Print('');
  Print('Core options:');
  Print('');
  Core := CoreContext;
  try
    Core.HelpColumns(Names, Helps);
  finally
    Core.Free;
  end;
  PrintColumns(Names, Helps);
  ListTasks;
end;

procedure TTaskProgram.PrintTaskHelp(ATask: TTask; const CalledAs: string);
var
  Context: TParserContext;
  Names, Helps, Lines: TStringArray;
  I: Integer;
  Opts: string;
begin
  { made as for a call, so the short flags are the same }
  Context := ContextOf(ATask, CalledAs);
  try
    Context.HelpColumns(Names, Helps);
  finally
    Context.Free;
  end;
  Opts := '';
  if Length(Names) > 0 then
    Opts := '[--options] ';
  Print('Usage: ' + FName + ' [--core-opts] ' + CalledAs + ' ' + Opts +
    '[other tasks here ...]');
  Print('');
  Print('Docstring:');
  if ATask.FDescription = '' then
    Print('  none')
  else
  begin
    Lines := SplitLines(ATask.FDescription);
    for I := 0 to High(Lines) do
      { empty lines stay, but without blanks }
      if Trim(Lines[I]) <> '' then
        Print('  ' + Lines[I])
      else
        Print('');
  end;
  Print('');
  Print('Options:');
  if Length(Names) > 0 then
    PrintColumns(Names, Helps)
  else
  begin
    Print('  none');
    Print('');
  end;
end;

function TTaskProgram.Work(const Args: array of string): Integer;
var
  First, Second: TTaskParser;
  Core: TParserContext;
  Options: TCommandOptions;
  Calls: array of TTaskCall;
  Only: TTaskCall;
  Help: TTaskValue;
  Usual: TTask;
  I: Integer;

  function SameCall(const A, B: TTaskCall): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    if (A.Task <> B.Task) or (Length(A.Values) <> Length(B.Values)) then
      Exit;
    for J := 0 to High(A.Values) do
      if not A.Values[J].Same(B.Values[J]) then
        Exit;
    Result := True;
  end;

  procedure Expand(const Call: TTaskCall);
  var
    J: Integer;
    Other: TTaskCall;
    Again: Boolean;
  begin
    { the tasks before and after are called without arguments }
    Other := Default(TTaskCall);
    for J := 0 to High(Call.Task.FPre) do
    begin
      Other.Task := Call.Task.FPre[J];
      Expand(Other);
    end;
    Again := False;
    { the same task with the same values runs only once }
    if not FNoDedupe then
      for J := 0 to High(Calls) do
        Again := Again or SameCall(Calls[J], Call);
    if not Again then
    begin
      SetLength(Calls, Length(Calls) + 1);
      Calls[High(Calls)] := Call;
    end;
    for J := 0 to High(Call.Task.FPost) do
    begin
      Other.Task := Call.Task.FPost[J];
      Expand(Other);
    end;
  end;

  function CallOf(Context: TParserContext): TTaskCall;
  var
    J: Integer;
  begin
    Result := Default(TTaskCall);
    Result.Task := Context.Task;
    { the name and the value of each parameter }
    SetLength(Result.Values, Length(Context.Args));
    for J := 0 to High(Context.Args) do
    begin
      Append(Result.Names, ArgumentName(Context.Args[J]));
      Result.Values[J] := ValueOf(Context.Args[J]);
    end;
  end;

  procedure Execute(const Call: TTaskCall; const Remainder: string);
  var
    Context: TTaskContext;
    J: Integer;
  begin
    Context := TTaskContext.Create;
    try
      { the options of the program are the defaults for each command }
      Context.FDefaults := Options;
      Context.FRemainder := Remainder;
      Context.FOnOutput := FOnOutput;
      if Length(Call.Names) > 0 then
      begin
        Context.FNames := Call.Names;
        Context.FValues := System.Copy(Call.Values);
      end
      { a call from Before, After or by default has no values }
      else
        { without arguments: every parameter has its default }
        for J := 0 to High(Call.Task.FArgs) do
        begin
          { a parameter without a default cannot be filled here }
          if Call.Task.FArgs[J].Positional then
            raise EPyTypeError.CreateFmt('%s() needs a value for %s',
              [Call.Task.FName, ArgumentName(Call.Task.FArgs[J])]);
          Append(Context.FNames, ArgumentName(Call.Task.FArgs[J]));
          SetLength(Context.FValues, J + 1);
          Context.FValues[J] := Call.Task.FArgs[J].Default;
        end;
      if Assigned(Call.Task.FMethod) then
        Call.Task.FMethod(Context)
      else
        Call.Task.FProc(Context);
    finally
      Context.Free;
    end;
  end;

begin
  Result := 0;
  Second := nil;
  { the first parser takes only the options of the program and leaves the rest
    }
  First := TTaskParser.Create(Self, True);
  try
    First.Parse(Args);
    Core := First.Contexts[0];
    { the version goes before all else, even before mistakes in the rest }
    if ValueOf(Core.Args[CORE_VERSION]).Bool then
    begin
      Print(UpperCase(System.Copy(FName, 1, 1)) + LowerCase(System.Copy(FName, 2,
        MaxInt)) + ' ' + FVersion);
      Exit;
    end;
    Second := TTaskParser.Create(Self, False);
    Second.Parse(First.Unparsed);
    { options of the program can stand after a task, too }
    for I := 0 to High(Core.Args) do
      { only those that were really given there }
      if not Second.Contexts[0].Args[I].Value.IsNone then
        Core.Args[I].Value := Second.Contexts[0].Args[I].Value;
    Help := ValueOf(Core.Args[CORE_HELP]);
    if not Help.IsNone then
    begin
      { --help without a name is about the program }
      if Help.Kind = akBool then
        PrintHelp
      else if Find(Help.Text) <> nil then
        PrintTaskHelp(Find(Help.Text), Help.Text)
      else if Help.Text <> '' then
        raise ETaskParseError.CreateFmt('No idea what ''%s'' is!',
          [Help.Text]);
      if (Help.Kind = akBool) or (Help.Text <> '') then
        Exit;
    end;
    Help := ValueOf(Core.Args[CORE_LIST]);
    if not Help.IsNone and ((Help.Kind = akBool) or (Help.Text <> '')) then
    begin
      { there are no collections here, so no name can fit }
      if Help.Kind <> akBool then
        raise ETaskExit.Create('Sub-collection ''' + Help.Text +
          ''' not found!');
      ListTasks;
      Exit;
    end;
    Options := CommandOptions;
    Options.Warn := ValueOf(Core.Args[CORE_WARN]).Bool;
    Options.Echo := ValueOf(Core.Args[CORE_ECHO]).Bool;
    Options.Dry := ValueOf(Core.Args[CORE_DRY]).Bool;
    Options.Timeout := ValueOf(Core.Args[CORE_TIMEOUT]).Int;
    Help := ValueOf(Core.Args[CORE_HIDE]);
    case Help.Text of
      '': ;
      'out', 'stdout': Options.Hide := hoStdout;
      'err', 'stderr': Options.Hide := hoStderr;
      'both': Options.Hide := hoBoth;
    else
      raise ETaskParseError.Create('''hide'' got ' + Help.Repr +
        ' which is not in (None, False, ''out'', ''stdout'', ''err'', ' +
        '''stderr'', ''both'', True)');
    end;
    Calls := nil;
    { context 0 holds the options of the program }
    for I := 1 to High(Second.Contexts) do
      Expand(CallOf(Second.Contexts[I]));
    { no task was named: the default one, or the help }
    if Length(Calls) = 0 then
    begin
      Usual := nil;
      for I := 0 to High(FTasks) do
        if FTasks[I].FIsDefault then
          Usual := FTasks[I];
      if Usual = nil then
      begin
        PrintHelp;
        Exit;
      end;
      Only := Default(TTaskCall);
      Only.Task := Usual;
      Expand(Only);
    end;
    for I := 0 to High(Calls) do
      { one after the other; an error stops the rest }
      Execute(Calls[I], First.Remainder);
  finally
    First.Free;
    Second.Free;
  end;
end;

function TTaskProgram.Run(const Args: array of string): Integer;
begin
  try
    Result := Work(Args);
  except
    on E: ETaskParseError do
    begin
      { a wrong command line shows only its message }
      Show(E.Message + #10, True);
      Result := 1;
    end;
    on E: ETaskExit do
    begin
      if E.Message <> '' then
        Show(E.Message + #10, True);
      Result := E.Code;
    end;
    on E: EUnexpectedExit do
    begin
      { the user has not seen what the command said }
      if E.CommandResult.Hide <> hoNothing then
        Show(E.Message, True);
      { the program ends with the code of the command }
      Result := E.CommandResult.Exited;
    end;
    on E: ECommandTimedOut do
    begin
      Show(E.Message, True);
      Result := 1;
    end;
  end;
end;

function TTaskProgram.Run: Integer;
var
  Args: TStringArray;
  I: Integer;
begin
  Args := nil;
  for I := 1 to ParamCount do
    Append(Args, ParamStr(I));
  Result := Run(Args);
end;

end.
