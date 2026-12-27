program test_Telnetlib;

{ Console test runner for Telnetlib. The steps in telnetlib_goldens.inc talk
  to the scripted server of ServerKit, as src/telnetlib_goldens.py did in
  real CPython 3.12. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, BaseUnix, {$ENDIF} SysUtils, PyTypes, SocketX,
  Selectors, StringX, Re, TestKit, ServerKit, Telnetlib;

{$I telnetlib_goldens.inc}

type
  { shows on the current step }
  TTestTelnet = class(TTelnet)
  protected
    procedure Show(const Text: string); override;
  public
    procedure Print(const Line: string);
    procedure OnOption(ASock: TPySocket; Command, Option: Byte);
  end;

var
  Client: TTestTelnet;

procedure TTestTelnet.Show(const Text: string);
begin
  { KitPrint adds the line end }
  if Copy(Text, Length(Text), 1) = #10 then
    KitPrint(Copy(Text, 1, Length(Text) - 1))
  else
    KitPrint(Text);
end;

procedure TTestTelnet.Print(const Line: string);
begin
  KitPrint(StringReplace(Line, ',' + IntToStr(Port) + ')', ',<port>)', []));
end;

procedure TTestTelnet.OnOption(ASock: TPySocket; Command, Option: Byte);
var
  Data: string;
begin
  Data := '-';
  if Command = TELNET_SE then
    Data := PythonReprBytes(ReadSbData);
  KitPrint(Format('%s %d %d %s', [KitBool(ASock = Sock), Command, Option,
    Data]));
end;

function About: string;
var
  Name, Sock: string;
begin
  Name := Client.Host;
  if Name = '' then
    Name := 'None';
  Sock := 'None';
  if Client.GetSocket <> nil then
    Sock := 'socket';
  Result := Name + ' ' + Sock + ' ' + KitBool(Client.Eof);
end;

procedure UseClient(NewClient: TTestTelnet);
begin
  Client := NewClient;
  Client.OnDebug := @Client.Print;
end;

procedure DropClient;
var
  Was: TTestTelnet;
begin
  TelnetDebugLevel := 0;
  Was := Client;
  Client := nil;
  Was.Free;
end;

{ until the server has sent something or has closed }
procedure WaitForServer;
var
  Selector: {$IFDEF UNIX} TPollSelector {$ELSE} TSelectSelector {$ENDIF};
begin
  Selector := {$IFDEF UNIX} TPollSelector {$ELSE} TSelectSelector
    {$ENDIF}.Create;
  Selector.RegisterFd(Client.Fileno, EVENT_READ);
  Check(Length(Selector.SelectTimeout(20)) = 1, 'the server sends');
  Selector.Free;
end;

function TimeoutOf(const S: string): Double;
begin
  Result := TimeoutNone;
  if S <> '' then
    Result := StrToFloat(S);
end;

function ExpectText(const Timeout: string; const Patterns: TStringArray):
  string;
var
  M: TTelnetMatch;
  I: Integer;
begin
  Result := IntToStr(Client.Expect(Patterns, M, TimeoutOf(Timeout)));
  if M.Index < 0 then
    Result := Result + ' None'
  else
  begin
    Result := Result + ' [';
    for I := 0 to High(M.Groups) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Format('((%d, %d), %s)', [M.Starts[I], M.Ends[I],
        PythonReprBytes(M.Groups[I])]);
    end;
    Result := Result + ']';
  end;
  Result := Result + ' ' + PythonReprBytes(M.Text);
end;

{ with Text on the standard input, which then ends if CloseIt }
procedure Interact(const Text: string; CloseIt: Boolean);
{$IFDEF UNIX}
var
  Ends: TFilDes;
  Old: LongInt;
begin
  FpPipe(Ends);
  if Text <> '' then
    FpWrite(Ends[1], Text[1], Length(Text));
  if CloseIt then
    FpClose(Ends[1]);
  Old := FpDup(StdInputHandle);
  FpDup2(Ends[0], StdInputHandle);
  FpClose(Ends[0]);
  try
    if CloseIt then
      Client.MtInteract
    else
      Client.Interact;
  finally
    FpDup2(Old, StdInputHandle);
    FpClose(Old);
    if not CloseIt then
      FpClose(Ends[1]);
  end;
end;
{$ELSE}
begin
  if CloseIt or (Text <> '') then
    Client.Interact;
end;
{$ENDIF}

function Handle(const Verb: string; const A: TStringArray): string;
var
  Text: string;
begin
  Result := 'None';
  Text := KitArg(A, 0);
  case Verb of
    '': DropClient;
    'connect', 'connectdebug', 'new':
      begin
        DropClient;
        case Verb of
          'connect':
            UseClient(TTestTelnet.Create(KitArg(A, 0, '127.0.0.1'), KitPort,
              StrToFloat(KitArg(A, 1, '20'))));
          'new':
            UseClient(TTestTelnet.Create);
        else
          TelnetDebugLevel := StrToInt(Text);
          UseClient(TTestTelnet.Create('127.0.0.1', KitPort, 20));
        end;
        Result := About;
      end;
    'open':
      begin
        Client.Open('127.0.0.1', KitPort, 20);
        Result := About;
      end;
    'close':
      begin
        Client.Close;
        Result := About;
      end;
    'about': Result := About;
    'debug': Client.SetDebuglevel(StrToInt(Text));
    'fileno': Result := KitBool(Client.Fileno >= 0);
    'wait': WaitForServer;
    'write': Client.Write(Text);
    'until':
      Result := PythonReprBytes(Client.ReadUntil(Text,
        TimeoutOf(KitArg(A, 1))));
    'all': Result := PythonReprBytes(Client.ReadAll);
    'some': Result := PythonReprBytes(Client.ReadSome);
    'very_eager': Result := PythonReprBytes(Client.ReadVeryEager);
    'eager': Result := PythonReprBytes(Client.ReadEager);
    'lazy': Result := PythonReprBytes(Client.ReadLazy);
    'very_lazy': Result := PythonReprBytes(Client.ReadVeryLazy);
    'sb': Result := PythonReprBytes(Client.ReadSbData);
    'callback':
      if Text = '0' then
        Client.SetOptionNegotiationCallback(nil)
      else
        Client.SetOptionNegotiationCallback(@Client.OnOption);
    'expect': Result := ExpectText(Text, Copy(A, 1, MaxInt));
    'interact': Interact(Text, KitArg(A, 1) <> '');
  else
    Result := 'unknown verb';
  end;
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is EReError then
    Result := 'error: ' + E.Message;
end;

procedure CheckShortExpect;
var
  Text: string;
begin
  UseClient(TTestTelnet.Create);
  try
    Client.Expect(['x'], Text, 0);
    Check(False, 'Expect without a connection');
  except
    on E: Exception do
      CheckStr('Invalid file object', E.Message, 'Expect with a text');
  end;
  DropClient;
end;

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  KitRun(STEPS, @Handle, @ErrorText);
  CheckShortExpect;
  Halt(TestFinish);
end.
