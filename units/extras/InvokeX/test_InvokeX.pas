program test_InvokeX;

{ Compares programs of tasks with what the Python package invoke prints
  (invokex_goldens.inc), and checks how tasks run commands. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, PyErrors, TestKit, Csv, InvokeX;

{$I invokex_goldens.inc}

type
  TCatcher = class
    Output, Errors: string;
    procedure Add(const Text: string; ToStderr: Boolean);
    procedure Greet(C: TTaskContext);
  end;

var
  Catcher: TCatcher;

procedure TCatcher.Add(const Text: string; ToStderr: Boolean);
begin
  if ToStderr then
    Errors := Errors + Text
  else
    Output := Output + Text;
end;

procedure TCatcher.Greet(C: TTaskContext);
begin
  Output := Output + 'hello(' + C.Repr + ') [' + C.Remainder + ']'#10;
end;

procedure Show(const Name: string; C: TTaskContext);
begin
  Catcher.Add(Name + '(' + C.Repr + ') [' + C.Remainder + ']'#10, False);
end;

procedure Clean(C: TTaskContext);
begin
  Show('clean', C);
end;

procedure Report(C: TTaskContext);
begin
  Show('report', C);
end;

procedure Distance(C: TTaskContext);
begin
  Show('distance', C);
end;

procedure BuildAll(C: TTaskContext);
begin
  Show('build_all', C);
end;

procedure Plain(C: TTaskContext);
begin
  Show('plain', C);
end;

procedure Stop(C: TTaskContext);
begin
  Show('stop', C);
  if C.Int('code') <> 0 then
    raise ETaskExit.Create(C.Str('message'), C.Int('code'));
  raise ETaskExit.Create(C.Str('message'));
end;

procedure Shell(C: TTaskContext);
var
  R: TCommandResult;
begin
  R := C.Run(C.Str('command'));
  Catcher.Add(Format('%d %s %s'#10, [R.Exited, Csv.PyStrRepr(R.Stdout),
    Csv.PyStrRepr(R.Stderr)]), False);
end;

function Every: TTaskProgram;
var
  First, Last: TTask;
begin
  Result := TTaskProgram.Create('trip', '1.0');
  First := Result.Add('clean', @Clean).Opt('deep', False);
  Last := Result.Add('report', @Report);
  Result.Add('distance', @Distance, 'Compute distance between two points.')
    .Arg('p1', 'Lat,Lon').Arg('p2', 'Lat,Lon')
    .Opt('u', 'KM', 'Unit: KM, MI, NM');
  Result.Add('build_all', @BuildAll, 'Build everything.'#10#10 +
    'The target is a name; see the list of names.')
    .Aliases(['b', 'make_it']).Before([First]).After([Last])
    .Arg('target')
    .Opt('out_dir', 'build', 'Where to')
    .Opt('jobs', 4)
    .Opt('fast', False, 'Leave out the checks, which take a long time ' +
      'and are seldom needed twice in a day')
    .Opt('color', True)
    .OptList('only')
    .OptCount('verbose')
    .OptNone('log', 'Écrire un journal').OptionalValue
    .Opt('ratio', 0.5)
    .OptNone('tag');
  Result.Add('plain', @Plain).NoShortFlags.Opt('name', 'x')
    .Opt('loud', False);
  Result.Add('stop', @Stop).Opt('message', '').Opt('code', 0);
  Result.Add('shell', @Shell).Arg('command');
  Result.Add('hello', @Catcher.Greet, 'Say hello.').MakeDefault
    .Opt('who', 'World');
  Result.OnOutput := @Catcher.Add;
  Result.Columns := 80;
end;

function Small: TTaskProgram;
begin
  Result := TTaskProgram.Create('trip');
  Result.Add('clean', @Clean).Opt('deep', False);
  Result.Add('distance', @Distance, 'Compute distance between two points.')
    .Arg('p1', 'Lat,Lon').Arg('p2', 'Lat,Lon')
    .Opt('u', 'KM', 'Unit: KM, MI, NM');
  Result.OnOutput := @Catcher.Add;
  Result.Columns := 80;
end;

procedure TestLines;
var
  I, Code: Integer;
  P: array[0..1] of TTaskProgram;
  What: string;
  Args: TStringArray;
begin
  P[0] := Every;
  P[1] := Small;
  for I := 0 to High(LINES) do
  begin
    Catcher.Output := '';
    Catcher.Errors := '';
    Args := nil;
    if LINES[I] <> '' then
      Args := LINES[I].Split([#31]);
    What := StringReplace(LINES[I], #31, ' ', [rfReplaceAll]);
    Code := P[StrToInt(PROGRAMS[I])].Run(Args);
    TestKit.CheckStr(OUTPUTS[I], Catcher.Output, 'trip ' + What);
    TestKit.CheckStr(ERRORS[I], Catcher.Errors, 'errors of trip ' + What);
    TestKit.CheckStr(CODES[I], IntToStr(Code), 'code of trip ' + What);
  end;
  P[0].Free;
  P[1].Free;
end;

{ a task that is run twice when the program says so }
procedure TestAgain;
var
  P: TTaskProgram;
begin
  P := Every;
  P.NoDedupe := True;
  Catcher.Output := '';
  P.Run(['clean', 'clean']);
  TestKit.CheckStr('clean(deep=False) []'#10'clean(deep=False) []'#10,
    Catcher.Output, 'clean clean');
  P.Free;
end;

procedure TestCommands;
var
  C: TTaskContext;
  O: TCommandOptions;
  R: TCommandResult;
  Raised: string;
begin
  C := TTaskContext.Create;
  C.OnOutput := @Catcher.Add;
  O := C.Options;
  O.Hide := hoBoth;

  O.Env := ['APP_UNITS=NM', 'PATH_TO=a=b'];
  R := C.Run('echo $APP_UNITS $PATH_TO', O);
  TestKit.CheckStr('NM a=b'#10, R.Stdout, 'env');
  R := C.Run('test -n "$PATH"', O);
  TestKit.Check(R.Ok, 'the other variables stay');
  O.ReplaceEnv := True;
  R := C.Run('echo "$APP_UNITS$HOME"', O);
  TestKit.CheckStr('NM'#10, R.Stdout, 'replaced env');
  O.ReplaceEnv := False;
  O.Env := nil;

  O.HasInput := True;
  O.Input := StringOfChar('x', 200000);
  R := C.Run('cat; wc -c < /dev/null >&2', O);
  TestKit.CheckInt(200000, Length(R.Stdout), 'input');
  TestKit.CheckStr('0', Trim(R.Stderr), 'stderr');
  R := C.Run('true', O);
  TestKit.Check(R.Ok, 'input that is not read');
  O.HasInput := False;

  C.PushDir('/usr');
  C.PushDir('share');
  R := C.Run('pwd', O);
  TestKit.CheckStr('/usr/share'#10, R.Stdout, 'cd');
  TestKit.CheckStr('cd /usr/share && pwd', R.Command, 'command');
  C.PushPrefix('X=5');
  R := C.Run('echo $X', O);
  TestKit.CheckStr('5'#10, R.Stdout, 'prefix');
  C.PopPrefix;
  C.PushDir('/a b/');
  C.PushDir('c');
  TestKit.CheckStr('/a\ b/c', C.Cwd, 'path with a space');
  C.PopDir;
  C.PopDir;
  C.PopDir;
  TestKit.CheckStr('/usr', C.Cwd, 'one directory left');
  C.PopDir;

  O.Warn := True;
  R := C.Run('exit 7', O);
  TestKit.CheckInt(7, R.Exited, 'exit code with warn');
  TestKit.Check(R.Failed, 'failed');
  O.Warn := False;

  O.Timeout := 0.2;
  Raised := '';
  try
    C.Run('echo a; exec sleep 60', O);
  except
    on E: ECommandTimedOut do
      Raised := E.Message;
  end;
  TestKit.CheckStr('Command did not complete within 0.2 seconds!'#10#10 +
    'Command: ''echo a; exec sleep 60'''#10#10'Stdout:'#10#10'a'#10#10 +
    'Stderr:'#10#10#10#10, Raised, 'timeout');
  O.Timeout := 60;
  TestKit.Check(C.Run('true', O).Ok, 'in time');

  Raised := '';
  try
    C.Str('nothing');
  except
    on E: EPyKeyError do
      Raised := E.Message;
  end;
  TestKit.CheckStr('''nothing''', Raised, 'no parameter');
  C.Free;
end;

procedure TestMistakes;
var
  P: TTaskProgram;
  Raised: string;
begin
  P := Small;
  Raised := '';
  try
    P.Add('clean', @Clean);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  TestKit.CheckStr('A context named/aliased ''clean'' is already in this ' +
    'parser!', Raised, 'the same name');
  Raised := '';
  try
    P.Add('other', @Clean).Arg('a').Opt('a', 1);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  TestKit.CheckStr('Tried to add an argument named ''a'' but one already ' +
    'exists!', Raised, 'the same parameter');
  P.Free;
end;

begin
  Catcher := TCatcher.Create;
  TestLines;
  TestAgain;
  TestCommands;
  TestMistakes;
  Catcher.Free;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
