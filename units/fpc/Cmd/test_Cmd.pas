program test_Cmd;

{ Console test runner for Cmd. Expected values from real
  CPython 3.12 cmd probed 2026-12-13. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}
  cthreads, SceneKit, Readline,
  {$ENDIF}
  SysUtils, Classes, Cmd, Json;

{$I cmd_goldens.inc}
{$IFDEF UNIX}
{$I cmd_readline_goldens.inc}
{$ENDIF}

type
  TMyCmd = class(TCmd)
  public
    function DoGreet(const Arg: string): Boolean;
    function DoQuit(const Arg: string): Boolean;
    function DoSecret(const Arg: string): Boolean;
  end;

  { a stream whose reads fail, such as a closed standard input }
  TBrokenStream = class(TMemoryStream)
  public
    function Read(var Buffer; Count: LongInt): LongInt; override;
  end;

function TBrokenStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := -1;
end;

function TMyCmd.DoGreet(const Arg: string): Boolean;
var
  LineOut: string;
begin
  LineOut := 'hi ' + Arg + #10;
  StdOut.Write(LineOut[1], Length(LineOut));
  Result := False;
end;

function TMyCmd.DoQuit(const Arg: string): Boolean;
begin
  Result := True;
end;

function TMyCmd.DoSecret(const Arg: string): Boolean;
begin
  Result := False;
end;

{ ---- commands as published methods; the same as the program of
  src/cmd_readline_goldens.py ---- }

type
  TBaseShell = class(TCmd)
  protected
    procedure Say(const Text: string);
  published
    function do_quit(const Arg: string): Boolean;
    function do_base(const Arg: string): Boolean;
  end;

  TShell = class(TBaseShell)
  public
    constructor CreateShell(Output: TStream);
    function CompleteDefault(const Text, Line: string;
      BegIdx, EndIdx: Integer): TStringArrayT; override;
  published
    function do_greet(const Arg: string): Boolean;
    function do_grow(const Arg: string): Boolean;
    procedure help_grow;
    procedure help_topic;
    function do_base(const Arg: string): Boolean;
    function do_shell(const Arg: string): Boolean;
    function do_EOF(const Arg: string): Boolean;
    function complete_greet(Cmd: TCmd; const Text, Line: string;
      BegIdx, EndIdx: Integer): TStringArrayT;
  end;

procedure TBaseShell.Say(const Text: string);
var
  Line: string;
begin
  Line := Text + #10;
  StdOut.WriteBuffer(Line[1], Length(Line));
end;

function TBaseShell.do_quit(const Arg: string): Boolean;
begin
  Result := True;
end;

function TBaseShell.do_base(const Arg: string): Boolean;
begin
  Say('base ' + Arg);
  Result := False;
end;

constructor TShell.CreateShell(Output: TStream);
begin
  inherited Create(nil, Output);
  Prompt := '$ ';
  SetDoc('quit', 'Leave.');
  SetDoc('greet', 'Greet someone.');
end;

function TShell.do_greet(const Arg: string): Boolean;
begin
  Say('greet ' + Arg);
  Result := False;
end;

function TShell.do_grow(const Arg: string): Boolean;
begin
  Say('grow ' + Arg);
  Result := False;
end;

procedure TShell.help_grow;
begin
  Say('how to grow');
end;

procedure TShell.help_topic;
begin
  Say('a topic');
end;

function TShell.do_base(const Arg: string): Boolean;
begin
  Say('shell base ' + Arg);
  Result := False;
end;

function TShell.do_shell(const Arg: string): Boolean;
begin
  Say('shell ' + Arg);
  Result := False;
end;

function TShell.do_EOF(const Arg: string): Boolean;
begin
  Say('end');
  Result := True;
end;

function TShell.complete_greet(Cmd: TCmd; const Text, Line: string;
  BegIdx, EndIdx: Integer): TStringArrayT;
const
  NAMES: array[0..2] of string = ('anna', 'anton', #$C3#$B6'zil');
var
  Name: string;
begin
  Say(Format('C|%s|%s|%d|%d', [Text, Line, BegIdx, EndIdx]));
  Result := nil;
  for Name in NAMES do
    if Copy(Name, 1, Length(Text)) = Text then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Name;
    end;
end;

function TShell.CompleteDefault(const Text, Line: string;
  BegIdx, EndIdx: Integer): TStringArrayT;
begin
  Say(Format('D|%s|%s|%d|%d', [Text, Line, BegIdx, EndIdx]));
  Result := nil;
end;

{$IFDEF UNIX}
procedure RunScene;
var
  Shell: TShell;
  Log: TFileStream;
begin
  Log := TFileStream.Create(GetEnvironmentVariable('RL_LOG'),
    fmCreate or fmShareDenyNone);
  Shell := TShell.CreateShell(Log);
  try
    Shell.UseRawInput := True;
    if GetEnvironmentVariable('RL_MODE') = 'nokey' then
      Shell.CompleteKey := '';
    Shell.CmdLoop('Welcome');
    Shell.Say('last ' + Shell.LastCmd);
  finally
    Shell.Free;
    Log.Free;
  end;
end;
{$ENDIF}

var
  PassCount, FailCount: Integer;
  InS, OutS: TStringStream;
  C: TMyCmd;
  Names: TStringArrayT;
  CmdName, Arg, Rest: string;
  Ok: Boolean;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

{ a class whose commands are published methods }
procedure TestMethods;
var
  Shell: TShell;
  Output: TStringStream;
  List: TStringArrayT;

  procedure Line(const Text, Expected: string);
  begin
    Output.Size := 0;
    Shell.OneCmd(Text);
    CheckStr(Expected, Output.DataString, 'line ' + Text);
  end;

begin
  Output := TStringStream.Create('');
  Shell := TShell.CreateShell(Output);
  try
    Check(not Shell.UseRawInput, 'a stream of its own');
    Line('greet you', 'greet you'#10);
    Line('GREET you', '*** Unknown syntax: GREET you'#10);
    { the class itself comes before its parent }
    Line('base x', 'shell base x'#10);
    Line('help greet', 'Greet someone.'#10);
    Line('help grow', 'how to grow'#10);
    Line('help topic', 'a topic'#10);
    Line('help base', '*** No help on base'#10);
    Line('! ls -l', 'shell ls -l'#10);
    List := Shell.CompleteNames('g');
    Check((Length(List) = 2) and (List[0] = 'greet') and
      (List[1] = 'grow'), 'completenames');
    List := Shell.Complete('g', 'help g', 5, 6);
    Check((Length(List) = 2) and (List[0] = 'greet') and
      (List[1] = 'grow'), 'complete_help');
    List := Shell.Complete('to', 'help to', 5, 7);
    Check((Length(List) = 1) and (List[0] = 'topic'),
      'complete_help with a topic');
  finally
    Shell.Free;
    Output.Free;
  end;
end;

{$IFDEF UNIX}
procedure TestScenes;
var
  I: Integer;
  Terminal: string;
begin
  if not Readline.ReadlineAvailable or
    (Pos('GNU', Readline.ModuleDoc) = 0) then
  begin
    WriteLn('note: GNU readline is not here; checks skipped');
    Exit;
  end;
  for I := 0 to High(READLINE_SCENES) do
    CheckStr(READLINE_SCENES[I].Log, SceneKit.PlayScene(
      READLINE_SCENES[I].Mode, READLINE_SCENES[I].Keys, '$ ', Terminal),
      'scene ' + IntToStr(I));
end;
{$ENDIF}

{ ---- CPython 3.12.13 goldens (src/cmd_goldens.py) ---- }

type
  TGCmd = class(TCmd)
  private
    procedure Emit(const Name, Arg: string);
  public
    function DoGreet(const Arg: string): Boolean;
    function DoAdd(const Arg: string): Boolean;
    function DoQuitG(const Arg: string): Boolean;
    function DoEOFG(const Arg: string): Boolean;
    function DoShell(const Arg: string): Boolean;
    function DoXY(const Arg: string): Boolean;
    function DoA1(const Arg: string): Boolean;
    function DoLonger(const Arg: string): Boolean;
    function DoZ(const Arg: string): Boolean;
    procedure RegisterPool(const Name, Doc: string);
  end;

procedure TGCmd.Emit(const Name, Arg: string);
var
  S: string;
begin
  S := Name + '[' + Arg + ']' + #10;
  StdOut.Write(S[1], Length(S));
end;

function TGCmd.DoGreet(const Arg: string): Boolean;
begin Emit('greet', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoAdd(const Arg: string): Boolean;
begin Emit('add', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoQuitG(const Arg: string): Boolean;
begin Emit('quit', Arg); Result := True; end;
function TGCmd.DoEOFG(const Arg: string): Boolean;
begin Emit('EOF', Arg); Result := True; end;
function TGCmd.DoShell(const Arg: string): Boolean;
begin Emit('shell', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoXY(const Arg: string): Boolean;
begin Emit('x_y', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoA1(const Arg: string): Boolean;
begin Emit('a1', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoLonger(const Arg: string): Boolean;
begin Emit('longer_command_name', Arg); Result := Arg = 'stop'; end;
function TGCmd.DoZ(const Arg: string): Boolean;
begin Emit('z', Arg); Result := Arg = 'stop'; end;

procedure TGCmd.RegisterPool(const Name, Doc: string);
begin
  if Name = 'greet' then RegisterCommand(Name, @DoGreet, Doc)
  else if Name = 'add' then RegisterCommand(Name, @DoAdd, Doc)
  else if Name = 'quit' then RegisterCommand(Name, @DoQuitG, Doc)
  else if Name = 'EOF' then RegisterCommand(Name, @DoEOFG, Doc)
  else if Name = 'shell' then RegisterCommand(Name, @DoShell, Doc)
  else if Name = 'x_y' then RegisterCommand(Name, @DoXY, Doc)
  else if Name = 'a1' then RegisterCommand(Name, @DoA1, Doc)
  else if Name = 'longer_command_name' then RegisterCommand(Name, @DoLonger, Doc)
  else if Name = 'z' then RegisterCommand(Name, @DoZ, Doc)
  else raise Exception.Create('pool name ' + Name);
end;

function StrOrEmpty(const V: TJsonValue): string;
begin
  if V.Kind = jkString then
    Result := V.StringValue
  else
    Result := '';
end;

function OutText(S: TStringStream): string;
begin
  Result := S.DataString;
end;

function RunCmdCase(const C: TJsonValue): string;
var
  K, Doc: string;
  Inp, Outp: TStringStream;
  G: TGCmd;
  Cmds, Docs, Topics, L: TJsonValue;
  I, J: Integer;
  List: TStringArrayT;
  CmdName, Arg, Rest: string;
begin
  K := JsonGet(C, 'k').StringValue;
  Outp := TStringStream.Create('');
  Inp := TStringStream.Create('');
  try
    if K = 'loop' then
    begin
      Inp.Free;
      Inp := TStringStream.Create(JsonGet(C, 'in').StringValue);
    end;
    G := TGCmd.Create(Inp, Outp);
    try
      if K = 'col' then
      begin
        L := JsonGet(C, 'l');
        List := nil;
        SetLength(List, Length(L.Items));
        for I := 0 to High(L.Items) do
          List[I] := L.Items[I].StringValue;
        G.Columnize(List, JsonGet(C, 'w').IntValue);
        Exit(OutText(Outp));
      end;
      if K = 'parse' then
      begin
        if JsonGet(C, 'sh').BoolValue then
          G.RegisterPool('shell', '');
        if G.ParseLine(JsonGet(C, 'line').StringValue, CmdName, Arg, Rest) then
          Exit(JsonDump(JsonArray([JsonString(CmdName), JsonString(Arg),
            JsonString(Rest)])))
        else
          Exit(JsonDump(JsonArray([JsonNull, JsonNull, JsonString(Rest)])));
      end;
      Cmds := JsonGet(C, 'cmds');
      if K = 'names' then
      begin
        for I := 0 to High(Cmds.Items) do
          G.RegisterPool(Cmds.Items[I].StringValue, '');
        List := G.CompleteNames(JsonGet(C, 't').StringValue);
        L := JsonArray([]);
        SetLength(L.Items, Length(List));
        for I := 0 to High(List) do
          L.Items[I] := JsonString(List[I]);
        Exit(JsonDump(L));
      end;
      { loop }
      Docs := JsonGet(C, 'docs');
      for I := 0 to High(Cmds.Items) do
      begin
        Doc := '';
        for J := 0 to High(Docs.Keys) do
          if Docs.Keys[J] = Cmds.Items[I].StringValue then
            Doc := Docs.Values[J].StringValue;
        G.RegisterPool(Cmds.Items[I].StringValue, Doc);
      end;
      Topics := JsonGet(C, 'topics');
      for I := 0 to High(Topics.Items) do
        G.RegisterHelpTopic(Topics.Items[I].Items[0].StringValue,
          Topics.Items[I].Items[1].StringValue);
      G.Prompt := JsonGet(C, 'prompt').StringValue;
      G.Intro := StrOrEmpty(JsonGet(C, 'intro'));
      G.Ruler := JsonGet(C, 'ruler').StringValue;
      G.DocLeader := JsonGet(C, 'doc_leader').StringValue;
      G.DocHeader := JsonGet(C, 'doc_header').StringValue;
      G.MiscHeader := JsonGet(C, 'misc_header').StringValue;
      G.UndocHeader := JsonGet(C, 'undoc_header').StringValue;
      G.NoHelp := JsonGet(C, 'nohelp').StringValue;
      G.CmdLoop;
      Result := OutText(Outp);
    finally
      G.Free;
    end;
  finally
    Inp.Free;
    Outp.Free;
  end;
end;

{ a read error ends the loop like the end of the input }
procedure TestReadError;
var
  Broken: TBrokenStream;
  Written: TStringStream;
  Shell: TMyCmd;
begin
  Broken := TBrokenStream.Create;
  Written := TStringStream.Create('');
  Shell := TMyCmd.Create(Broken, Written);
  try
    Shell.RegisterCommand('EOF', @Shell.DoEOF, '');
    Shell.CmdLoop;
    Check(Written.DataString = '(Cmd) ', 'a read error ends the loop');
  finally
    Shell.Free;
    Written.Free;
    Broken.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to CmdCaseCount - 1 do
  begin
    Got := RunCmdCase(JsonParse(CmdCases[I]));
    if Got <> CmdExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 12 then
        WriteLn('golden ', I, ': ', Copy(CmdCases[I], 1, 400), LineEnding,
          '  got      ', Copy(Got, 1, 600), LineEnding,
          '  expected ', Copy(CmdExpected[I], 1, 600));
    end;
    Check(Got = CmdExpected[I], 'cmd golden ' + IntToStr(I));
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
  PassCount := 0;
  FailCount := 0;

  InS := TStringStream.Create(
    'help' + #10 + 'greet Bob' + #10 + '?greet' + #10 +
    'unknowncmd' + #10 + #10 + 'quit' + #10);
  OutS := TStringStream.Create('');
  C := TMyCmd.Create(InS, OutS);
  C.RegisterCommand('greet', @C.DoGreet, 'Greet someone.');
  C.RegisterCommand('quit', @C.DoQuit, 'Quit.');
  C.RegisterCommand('secret', @C.DoSecret, '');
  C.RegisterHelpTopic('secret', 'secret help text' + #10);
  C.CmdLoop;
  CheckStr('(Cmd) ' + #10 +
    'Documented commands (type help <topic>):' + #10 +
    '========================================' + #10 +
    'greet  help  quit  secret' + #10 +
    #10 +
    '(Cmd) hi Bob' + #10 +
    '(Cmd) Greet someone.' + #10 +
    '(Cmd) *** Unknown syntax: unknowncmd' + #10 +
    '(Cmd) *** Unknown syntax: unknowncmd' + #10 +
    '(Cmd) ', OutS.DataString, 'cmdloop transcript golden');
  CheckStr('quit', C.LastCmd, 'lastcmd golden');
  C.Free;
  InS.Free;
  OutS.Free;

  { parseline }
  InS := TStringStream.Create('');
  OutS := TStringStream.Create('');
  C := TMyCmd.Create(InS, OutS);
  Ok := C.ParseLine('  greet   Bob  ', CmdName, Arg, Rest);
  Check(Ok and (CmdName = 'greet') and (Arg = 'Bob'),
    'parseline basic golden');
  CheckStr('greet   Bob', Rest, 'parseline rest golden');
  Ok := C.ParseLine('?greet', CmdName, Arg, Rest);
  Check(Ok and (CmdName = 'help') and (Arg = 'greet'),
    'parseline question golden');
  Ok := C.ParseLine('   ', CmdName, Arg, Rest);
  Check(not Ok and (Rest = ''), 'parseline empty golden');
  Ok := C.ParseLine('!ls', CmdName, Arg, Rest);
  Check(not Ok, 'parseline bang no shell golden');
  C.RegisterCommand('shell', @C.DoGreet, '');
  Ok := C.ParseLine('!ls -l', CmdName, Arg, Rest);
  Check(Ok and (CmdName = 'shell') and (Arg = 'ls -l'),
    'parseline bang shell golden');

  { completion names }
  C.RegisterCommand('greet', @C.DoGreet, 'Greet someone.');
  C.RegisterCommand('quit', @C.DoQuit, 'Quit.');
  Names := C.CompleteNames('gr');
  Check((Length(Names) = 1) and (Names[0] = 'greet'),
    'completenames golden');
  Names := C.Complete('gr', 'gr', 0, 2);
  Check((Length(Names) = 1) and (Names[0] = 'greet'),
    'complete golden');
  Names := C.Complete('Bo', 'greet Bo', 6, 8);
  Check(Length(Names) = 0, 'complete default empty golden');

  { help topic and doc }
  C.RegisterHelpTopic('secret', 'secret help text' + #10);
  OutS.Seek(0, soFromBeginning);
  OutS.Size := 0;
  C.OneCmd('help secret');
  CheckStr('secret help text' + #10, OutS.DataString,
    'help topic golden');
  OutS.Seek(0, soFromBeginning);
  OutS.Size := 0;
  C.OneCmd('help greet');
  CheckStr('Greet someone.' + #10, OutS.DataString, 'help doc golden');
  OutS.Seek(0, soFromBeginning);
  OutS.Size := 0;
  C.OneCmd('help nosuch');
  CheckStr('*** No help on nosuch' + #10, OutS.DataString,
    'help missing golden');

  { EOF loop ends with trailing prompt }
  InS.Seek(0, soFromBeginning);
  OutS.Seek(0, soFromBeginning);
  OutS.Size := 0;
  InS.Seek(0, soFromBeginning);
  InS.Size := 0;
  C.RegisterCommand('EOF', @C.DoEOF, '');
  C.CmdLoop('Welcome!');
  CheckStr('Welcome!' + #10 + '(Cmd) ', OutS.DataString,
    'eof loop golden');

  C.Free;
  InS.Free;
  OutS.Free;

  TestReadError;
  TestMethods;
  {$IFDEF UNIX}
  TestScenes;
  {$ENDIF}
  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
