program test_Readline;

{ Console test runner for Readline. readline_goldens.inc has what CPython with
  GNU readline did (src/readline_goldens.py): calls about the history, and
  scenes in which keys are typed in a terminal. For a scene this program runs
  itself in a terminal of its own, by the unit SceneKit.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}
  cthreads, SceneKit, Signal,
  {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, StringX, PyIO, Sys, TestKit,
  Readline;

{$IFDEF UNIX}
{$I readline_goldens.inc}

{ ---- the program of the scenes ---- }

type
  TScene = class
  private
    FLog: TFileStream;
    FMode: string;
  public
    procedure Say(const Text: string);
    function Has(const Word: string): Boolean;
    function Complete(const Text: string; State: Integer;
      out Match: string): Boolean;
    procedure Show(const Substitution: string; const Matches: TStringArray;
      Longest: Integer);
    function Startup: Integer;
    function PreInput: Integer;
    procedure OnSignal(Signum: Integer);
    procedure Run;
  end;

procedure TScene.Say(const Text: string);
var
  Line: string;
begin
  Line := Text + #10;
  FLog.WriteBuffer(Line[1], Length(Line));
end;

function TScene.Has(const Word: string): Boolean;
begin
  Result := Pos(' ' + Word + ' ', ' ' + FMode + ' ') > 0;
end;

function TScene.Complete(const Text: string; State: Integer;
  out Match: string): Boolean;
const
  WORDS: array[0..5] of string = ('gr'#$C3#$B6#$C3#$9F'e', 'gr'#$C3#$BC'n',
    'print', 'private', 'os.path', 'x y');
var
  Word: string;
begin
  if State = 0 then
  begin
    Say(Format('C|%s|%s|%d|%d|%d', [Text, Readline.GetLineBuffer,
      Readline.GetBegIdx, Readline.GetEndIdx, Readline.GetCompletionType]));
    if Text = 'bad' then
      raise EPyValueError.Create('no');
  end;
  Match := '';
  for Word in WORDS do
    if Copy(Word, 1, Length(Text)) = Text then
    begin
      if State = 0 then
      begin
        Match := Word;
        Exit(True);
      end;
      Dec(State);
    end;
  Result := False;
end;

procedure TScene.Show(const Substitution: string;
  const Matches: TStringArray; Longest: Integer);
begin
  Say(Format('D|%s|%s|%d', [Substitution, string.Join(',', Matches),
    Longest]));
  if Has('redraw') then
    Readline.Redisplay;
end;

function TScene.Startup: Integer;
begin
  Say('S');
  if Has('insert') then
    Readline.InsertText('abc ');
  Result := 0;
end;

function TScene.PreInput: Integer;
begin
  Say('P|' + Readline.GetLineBuffer);
  Result := 0;
end;

procedure TScene.OnSignal(Signum: Integer);
begin
  Say('SIG' + IntToStr(Signum));
end;

procedure TScene.Run;
var
  N, I: Integer;
  Line, Text: string;
begin
  FLog := TFileStream.Create(GetEnvironmentVariable('RL_LOG'),
    fmCreate or fmShareDenyNone);
  FMode := GetEnvironmentVariable('RL_MODE');
  if not Has('nocomplete') then
  begin
    Readline.SetCompleter(@Complete);
    Readline.ParseAndBind('tab: complete');
  end;
  if Has('show') then
    Readline.SetCompletionDisplayMatchesHook(@Show);
  if Has('startup') or Has('insert') then
    Readline.SetStartupHook(@Startup);
  if Has('pre') then
    Readline.SetPreInputHook(@PreInput);
  if Has('delims') then
    Readline.SetCompleterDelims('/');
  if Has('noauto') then
    Readline.SetAutoHistory(False);
  if Has('vi') then
    Readline.ParseAndBind('set editing-mode vi');
  if Has('handler') then
    Signal.SignalSetHandler(2, @OnSignal);
  Say('delims|' + StringX.PythonReprStr(Readline.GetCompleterDelims));
  N := 0;
  while True do
  begin
    Inc(N);
    try
      Line := Readline.PyInput(Format('N%d> ', [N]));
      Say('L|' + Line);
    except
      on E: EPyEOFError do
      begin
        Say('EOF|' + E.Message);
        Break;
      end;
      on E: ESignalKeyboardInterrupt do
        Say('INT|' + Readline.GetLineBuffer);
    end;
  end;
  Line := 'H';
  for I := 1 to Readline.GetCurrentHistoryLength do
  begin
    Readline.GetHistoryItem(I, Text);
    Line := Line + '|' + Text;
  end;
  Say(Line);
  FLog.Free;
end;

procedure RunScene;
var
  Scene: TScene;
begin
  Scene := TScene.Create;
  try
    Scene.Run;
  finally
    Scene.Free;
  end;
end;

{ ---- the tests ---- }

procedure TestScene(const Mode, Keys, Expected: string);
var
  Terminal: string;
begin
  CheckStr(Expected, SceneKit.PlayScene(Mode, Keys, 'N%d> ', Terminal),
    'scene "' + Mode + '" ' + StringX.PythonReprStr(Keys));
  { no escape sequence for bracketed paste }
  Check(Pos(#27'[?2004h', Terminal) = 0, 'bracketed paste');
end;

procedure TestScenes;
var
  I: Integer;
begin
  for I := 0 to High(SCENES) do
    TestScene(SCENES[I].Mode, SCENES[I].Keys, SCENES[I].Log);
  { a handler of the program does not end the line }
  TestScene('handler delims', 'ab'#3'c'#13#30#4, 'delims|''/'''#10 +
    'SIG2'#10'L|abc'#10'EOF|'#10'H|abc'#10);
end;

type
  TSteps = class
  private
    FFolder: string;
    function Completer(const Text: string; State: Integer;
      out Match: string): Boolean;
    function Run(const Call, Arg1, Arg2: string): string;
  public
    procedure Test;
  end;

function TSteps.Completer(const Text: string; State: Integer;
  out Match: string): Boolean;
begin
  Match := Text;
  Result := State = 0;
end;

function TSteps.Run(const Call, Arg1, Arg2: string): string;

  function FileOf(const Name: string): string;
  begin
    if Name = '@none' then
      Result := FFolder + '/none/x'
    else
      Result := FFolder + '/' + Copy(Name, 2, Length(Name));
  end;

begin
  Result := 'None';
  if Call = 'get_history_length' then
    Result := IntToStr(Readline.GetHistoryLength)
  else if Call = 'set_history_length' then
    Readline.SetHistoryLength(StrToInt(Arg1))
  else if Call = 'get_current_history_length' then
    Result := IntToStr(Readline.GetCurrentHistoryLength)
  else if Call = 'get_history_item' then
  begin
    if not Readline.GetHistoryItem(StrToInt(Arg1), Result) then
      Result := 'None';
  end
  else if Call = 'add_history' then
    Readline.AddHistory(Arg1)
  else if Call = 'replace_history_item' then
    Readline.ReplaceHistoryItem(StrToInt(Arg1), Arg2)
  else if Call = 'remove_history_item' then
    Readline.RemoveHistoryItem(StrToInt(Arg1))
  else if Call = 'clear_history' then
    Readline.ClearHistory
  else if Call = 'read_history_file' then
    Readline.ReadHistoryFile(FileOf(Arg1))
  else if Call = 'write_history_file' then
    Readline.WriteHistoryFile(FileOf(Arg1))
  else if Call = 'append_history_file' then
    Readline.AppendHistoryFile(StrToInt(Arg1), FileOf(Arg2))
  else if Call = 'read_init_file' then
    Readline.ReadInitFile(FileOf(Arg1))
  else if Call = 'file' then
    Result := SceneKit.ReadAll(FileOf(Arg1))
  else if Call = 'get_completer' then
  begin
    if Assigned(Readline.GetCompleter()) then
      Result := 'a completer';
  end
  else if Call = 'get_completer_delims' then
    Result := Readline.GetCompleterDelims
  else if Call = 'set_completer_delims' then
    Readline.SetCompleterDelims(Arg1)
  else if Call = 'get_begidx' then
    Result := IntToStr(Readline.GetBegIdx)
  else if Call = 'get_endidx' then
    Result := IntToStr(Readline.GetEndIdx)
  else if Call = 'insert_text' then
    Readline.InsertText(Arg1)
  else if Call = 'get_line_buffer' then
    Result := Readline.GetLineBuffer
  else
    Result := 'no such call';
end;

procedure TSteps.Test;
var
  I: Integer;
  Got: string;
begin
  FFolder := GetTempDir + 'readline_' + IntToStr(GetProcessID);
  CreateDir(FFolder);
  for I := 0 to High(HISTORY_STEPS) do
  begin
    try
      Got := Run(HISTORY_STEPS[I].Call, HISTORY_STEPS[I].Arg1,
        HISTORY_STEPS[I].Arg2);
    except
      on E: EPyOSError do
        Got := Format('%s: [Errno %d]', [E.PyName, E.Errno]);
      on E: EPyValueError do
        Got := 'ValueError: ' + E.Message;
    end;
    CheckStr(HISTORY_STEPS[I].Expected, Got, Format('step %d %s(%s, %s)',
      [I, HISTORY_STEPS[I].Call, HISTORY_STEPS[I].Arg1,
      HISTORY_STEPS[I].Arg2]));
  end;
  { a check that is newer than the Python of the goldens }
  try
    Readline.AppendHistoryFile(-1, FFolder + '/b');
    Check(False, 'append_history_file(-1)');
  except
    on E: EPyValueError do
      CheckStr('nelements must be positive', E.Message,
        'append_history_file(-1)');
  end;
  Readline.SetCompleter(@Completer);
  Check(TMethod(Readline.GetCompleter()).Data = Pointer(Self),
    'get_completer');
  Readline.SetCompleter(nil);
  Check(not Assigned(Readline.GetCompleter()), 'set_completer(None)');
  CheckStr('Importing this module enables command line editing using GNU ' +
    'readline.', Readline.ModuleDoc, 'doc');
  Check(Readline.RuntimeVersion >= $600, 'version');
  Check(Readline.LibraryVersion <> '', 'version of the library');
  DeleteFile(FFolder + '/a');
  DeleteFile(FFolder + '/b');
  RemoveDir(FFolder);
end;

procedure TestSteps;
var
  Steps: TSteps;
begin
  Steps := TSteps.Create;
  try
    Steps.Test;
  finally
    Steps.Free;
  end;
end;
{$ENDIF}

{ input() without a terminal; the answers are those of CPython 3.12.13 }
procedure TestInput;
var
  OldIn, OldOut: TTextIOBase;
  Output: TStringIO;

  procedure EndOfInput;
  begin
    try
      Readline.PyInput('? ');
      Check(False, 'input at the end');
    except
      on E: EPyEOFError do
        CheckStr('EOF when reading a line', E.Message, 'input at the end');
    end;
  end;

begin
  OldIn := Sys.SysStdin;
  OldOut := Sys.SysStdout;
  Output := TStringIO.Create('');
  Sys.SysStdin := TStringIO.Create('one'#10#10'last');
  Sys.SysStdout := Output;
  try
    CheckStr('one', Readline.PyInput('? '), 'input');
    CheckStr('', Readline.PyInput, 'an empty line');
    CheckStr('last', Readline.PyInput('> '), 'a line without an end');
    EndOfInput;
    CheckStr('? > ? ', Output.GetValue, 'the prompts');
    Sys.SysStdin.Free;
    Sys.SysStdin := nil;
    try
      Readline.PyInput('');
      Check(False, 'no sys.stdin');
    except
      on E: EPyRuntimeError do
        CheckStr('lost sys.stdin', E.Message, 'no sys.stdin');
    end;
  finally
    Sys.SysStdin.Free;
    Sys.SysStdin := OldIn;
    Sys.SysStdout := OldOut;
    Output.Free;
  end;
end;

procedure TestMissing;
begin
  try
    Readline.ClearHistory;
    Check(False, 'without the library');
  except
    on E: EPyModuleNotFoundError do
      CheckStr('No module named ''readline''', E.Message,
        'without the library');
  end;
end;

begin
  {$IFDEF UNIX}
  if ParamStr(1) = '--scene' then
  begin
    RunScene;
    Halt(0);
  end;
  {$ENDIF}
  TestInput;
  if not Readline.ReadlineAvailable then
  begin
    WriteLn('note: there is no library readline here');
    TestMissing;
  end
  {$IFDEF UNIX}
  else if Pos('GNU', Readline.ModuleDoc) = 0 then
    WriteLn('note: libedit is no GNU readline; checks skipped')
  else
  begin
    TestSteps;
    TestScenes;
  end
  {$ENDIF};
  Halt(TestFinish);
end.
