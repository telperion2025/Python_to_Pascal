program test_PExpect;

{ Console test runner for PExpect. The talks were recorded from pexpect
  (src/pexpect_goldens.py). The programs in a terminal are sh, stty and cat,
  and run only where there is a pty.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PExpect;

{$I pexpect_goldens.inc}

type
  { says the pieces it is given; an empty piece is a timeout }
  TScript = class(TExpecter)
  private
    FPieces: TStringArray;
    FNext: Integer;
    FSent: string;
  protected
    function ReadSome(Max: Integer; Seconds: Double; out AtEnd: Boolean):
      string; override;
    procedure WriteAll(const Text: string); override;
  end;

function TScript.ReadSome(Max: Integer; Seconds: Double;
  out AtEnd: Boolean): string;
begin
  Result := '';
  AtEnd := FNext > High(FPieces);
  if AtEnd then
    Exit;
  Result := FPieces[FNext];
  Inc(FNext);
end;

procedure TScript.WriteAll(const Text: string);
begin
  FSent := FSent + Text;
end;

procedure Same(const What, Got, Want: string);
begin
  TestKit.CheckStr(Want, Got, What);
end;

procedure SameInt(const What: string; Got, Want: Integer);
begin
  TestKit.CheckInt(Want, Got, What);
end;

procedure Holds(const What: string; Cond: Boolean);
begin
  TestKit.Check(Cond, What);
end;

function UnHex(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(HexStr(Ord(C), 2));
end;

function Items(const S: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Result := S.Split([',']);
  for I := 0 to High(Result) do
    if Result[I] = '-' then
      Result[I] := ''
    else
      Result[I] := UnHex(Result[I]);
end;

procedure TestSplit;
var
  Row, Got, Part: string;
  Cut: Integer;
begin
  for Row in SPLITS do
  begin
    Cut := Pos('|', Row);
    Got := '';
    for Part in PExpect.SplitCommandLine(UnHex(Copy(Row, 1, Cut - 1))) do
    begin
      if Got <> '' then
        Got := Got + ',';
      if Part = '' then
        Got := Got + '-'
      else
        Got := Got + Hex(Part);
    end;
    Same('split ' + UnHex(Copy(Row, 1, Cut - 1)), Got,
      Copy(Row, Cut + 1, MaxInt));
  end;
end;

procedure TestTalks;
var
  I, J, K, Got: Integer;
  Fields, Step, Patterns: TStringArray;
  Script: TScript;
  Name: string;
  Seconds: Double;
begin
  for I := 0 to High(TALKS) do
  begin
    Fields := TALKS[I].Split(['|']);
    Script := TScript.Create;
    try
      Script.FPieces := Items(Fields[0]);
      Script.SearchWindowSize := StrToInt(Fields[1]);
      for J := 2 to High(Fields) do
      begin
        Step := Fields[J].Split([';']);
        Name := Format('talk %d.%d', [I, J - 2]);
        if Step[0] = 'r' then
        begin
          Same(Name, Script.ReadLine, UnHex(Step[3]));
          Continue;
        end;
        Patterns := Items(Step[1]);
        for K := 0 to High(Patterns) do
          if Patterns[K] = 'EOF' then
            Patterns[K] := EXPECT_EOF
          else if Patterns[K] = 'TIMEOUT' then
            Patterns[K] := EXPECT_TIMEOUT;
        { a piece that is late ends the call at once: the time is over }
        Seconds := 1E6;
        try
          if Step[0] = 'e' then
            Got := Script.Expect(Patterns, Seconds)
          else
            Got := Script.ExpectExact(Patterns, Seconds);
        except
          on EExpectEof do
            Got := -1;
          on EExpectTimeout do
            Got := -2;
        end;
        SameInt(Name + ' index', Got, StrToInt(Step[2]));
        Same(Name + ' before', Hex(Script.Before), Step[3]);
        Same(Name + ' after', Hex(Script.After), Step[4]);
      end;
    finally
      Script.Free;
    end;
  end;
end;

procedure TestScript;
var
  S: TScript;
  Log, Sent: TMemoryStream;
  Text: string;
begin
  S := TScript.Create;
  Log := TMemoryStream.Create;
  Sent := TMemoryStream.Create;
  try
    S.DelayBeforeSend := 0;
    S.LogFile := Log;
    S.LogFileSend := Sent;
    S.FPieces := TStringArray.Create('Version 15.6(3)', ' UPTIME 4', 'rest');
    SameInt('groups', S.Expect('Version (\d+)\.(\S+)'), 0);
    Same('group 1', S.Match.Group(1), '15');
    Same('group 2', S.Match.Group(2), '6(3)');
    S.IgnoreCase := True;
    SameInt('ignore case', S.Expect(['no', 'uptime']), 1);
    Same('buffer', S.Buffer, ' 4');
    Same('read 3', S.Read(3), ' 4r');
    Same('read all', S.Read, 'est');
    Same('read at end', S.Read(5), '');
    SameInt('send', S.Send('abc'), 3);
    SameInt('sendline', S.SendLine('x'), 2);
    S.LineSep := #13#10;
    SameInt('sendline crlf', S.SendLine, 2);
    SameInt('control', S.SendControl('C'), 1);
    SameInt('control [', S.SendControl('['), 1);
    SameInt('control ?', S.SendControl('?'), 1);
    SameInt('control 1', S.SendControl('1'), 0);
    S.WriteLines(['p', 'q']);
    Text := 'abcx'#10#13#10#3#27#127'pq';
    Same('sent', Hex(S.FSent), Hex(Text));
    SetString(Text, PChar(Sent.Memory), Sent.Size);
    Same('log of sent', Hex(Text), Hex(S.FSent));
    SetString(Text, PChar(Log.Memory), Log.Size);
    Same('log', Hex(Text),
      Hex('Version 15.6(3) UPTIME 4rest' + S.FSent));
    try
      S.ReadNonBlocking;
      Holds('end raises', False);
    except
      on EExpectEof do
        Holds('end raises', True);
    end;
  finally
    S.Free;
    Log.Free;
    Sent.Free;
  end;
end;

{$IFDEF UNIX}
const
  { asks as a login does }
  LOGIN = 'printf "login: "; read u; stty -echo; printf "Password: "; ' +
    'read p; stty echo; echo; if [ "$p" = secret ]; then echo "Hi $u"; ' +
    'exit 3; else echo "Login incorrect"; exit 1; fi';

procedure TestSpawn;
var
  P: TSpawn;
  Rows, Columns: Integer;
  Text: string;
begin
  P := TSpawn.CreateArgs('sh', TStringArray.Create('-c', LOGIN));
  try
    P.ExpectExact('login: ');
    P.SendLine('ann');
    P.ExpectExact('Password: ');
    Same('echo', P.Before, 'ann'#13#10);
    Holds('no echo', P.WaitNoEcho(5));
    P.SendLine('secret');
    SameInt('answer', P.Expect(['incorrect', 'Hi (\w+)']), 1);
    Same('name', P.Match.Group(1), 'ann');
    P.Expect(EXPECT_EOF);
    Same('rest', P.Before, #13#10);
    Holds('at eof', P.AtEof);
    SameInt('exit status', P.Wait, 3);
    Holds('ended', not P.IsAlive);
  finally
    P.Free;
  end;

  P := TSpawn.Create('sh -c "stty size; pwd; echo $A-$PATH; read x; ' +
    'stty size"', '/', TStringArray.Create('PATH=/bin:/usr/bin', 'A=b'),
    False, 30, 100);
  try
    Same('size', P.ReadLine, '30 100'#13#10);
    Same('cwd', P.ReadLine, '/'#13#10);
    Same('env', P.ReadLine, 'b-/bin:/usr/bin'#13#10);
    P.SetWinSize(50, 132);
    P.GetWinSize(Rows, Columns);
    SameInt('rows', Rows, 50);
    SameInt('columns', Columns, 132);
    P.SendLine('hidden');
    Same('no echo of input', P.Read, '50 132'#13#10);
    P.Close;
    SameInt('status 0', P.ExitStatus, 0);
  finally
    P.Free;
  end;

  P := TSpawn.Create('cat');
  try
    Holds('alive', P.IsAlive);
    try
      P.Expect('never', 0.05);
      Holds('timeout raises', False);
    except
      on E: EExpectTimeout do
        Holds('timeout raises', Pos('"never"', E.Message) > 0);
    end;
    SameInt('timeout', P.Expect(['never', EXPECT_TIMEOUT], 0), 1);
    P.SetEcho(False);
    P.SendLine('one');
    P.SendEof;
    Same('cat', P.Read, 'one'#13#10);
    SameInt('cat ends', P.Wait, 0);
  finally
    P.Free;
  end;

  P := TSpawn.Create('cat');
  try
    P.SetEcho(False);
    P.SendIntr;
    P.Expect(EXPECT_EOF);
    SameInt('interrupted', P.Wait, NO_EXIT_STATUS);
    SameInt('by SIGINT', P.SignalStatus, 2);
  finally
    P.Free;
  end;

  { one that does not want to go }
  P := TSpawn.Create('sh -c "trap '''' HUP INT TERM; echo on; ' +
    'while :; do sleep 0.05; done"');
  try
    P.ReadLine;
    Holds('will not end', not P.Terminate);
    Holds('has to end', P.Terminate(True));
    SameInt('by SIGKILL', P.SignalStatus, 9);
  finally
    P.Free;
  end;

  for Text in TStringArray.Create('no-such-program x', '/etc/passwd', '') do
    try
      TSpawn.Create(Text).Free;
      Holds('refused ' + Text, False);
    except
      on EExpectError do
        Holds('refused ' + Text, True);
    end;
  try
    TSpawn.Create('cat', '/no/such/dir').Free;
    Holds('no such directory', False);
  except
    on EExpectError do
      Holds('no such directory', True);
  end;
end;

procedure TestLong;
var
  P: TSpawn;
  Text: string;
begin
  P := TSpawn.Create('sh -c "i=0; while [ $i -lt 20000 ]; do echo line$i; ' +
    'i=$((i+1)); done"');
  try
    Text := P.Read;
    SameInt('long output', Length(Text), 208890);
    Same('its end', Copy(Text, Length(Text) - 10, 11),
      'line19999'#13#10);
  finally
    P.Free;
  end;
end;

procedure TestRun;
var
  Status: Integer;
  Text: string;
begin
  Same('run', PExpect.RunProgram('echo "a  b"'), 'a  b'#13#10);
  Text := PExpect.RunProgram('sh -c ''' + LOGIN + '''',
    ['(?i)login: ', '(?i)password: '], ['bob'#10, 'wrong'#10], Status);
  Same('run with answers', Text,
    'login: bob'#13#10'Password: '#13#10'Login incorrect'#13#10);
  SameInt('run status', Status, 1);
  Text := PExpect.RunProgram('sh -c "echo x; sleep 20"', 0.2);
  Same('run out of time', Text, 'x'#13#10);
end;

procedure TestRepl;
var
  R: TReplWrapper;
begin
  if PExpect.Which('bash') = '' then
    Exit;
  R := PExpect.BashRepl;
  try
    Same('bash', R.RunCommand('echo hello'), 'hello'#13#10);
    Same('bash lines', R.RunCommand(
      'for i in 1 2'#10'do echo $i'#10'done'), '1'#13#10'2'#13#10);
    Holds('env', Pos('PATH=', R.RunCommand('env')) > 0);
    try
      R.RunCommand('echo "open');
      Holds('incomplete', False);
    except
      on EExpectTimeout do
        Holds('incomplete', False);
      on EExpectError do
        Holds('incomplete', True);
    end;
    Same('bash goes on', R.RunCommand('echo $((6*7))'),
      '42'#13#10);
  finally
    R.Free;
  end;
end;
{$ELSE}
procedure TestNoPty;
begin
  try
    TSpawn.Create('cmd').Free;
    Holds('no pty', False);
  except
    on ENotSupportedException do
      Holds('no pty', True);
  end;
end;
{$ENDIF}

begin
  TestSplit;
  TestTalks;
  TestScript;
  {$IFDEF UNIX}
  TestSpawn;
  TestLong;
  TestRun;
  TestRepl;
  {$ELSE}
  TestNoPty;
  {$ENDIF}
  Halt(TestKit.TestFinish);
end.
