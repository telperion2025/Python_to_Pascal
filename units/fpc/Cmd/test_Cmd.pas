program test_Cmd;

{ Console test runner for Cmd. Expected values from real
  CPython 3.12 cmd probed 2026-12-13. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Cmd;

type
  TMyCmd = class(TCmd)
  public
    function DoGreet(const Arg: string): Boolean;
    function DoQuit(const Arg: string): Boolean;
    function DoSecret(const Arg: string): Boolean;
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

begin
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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
