program test_Imaplib;

{ Console test runner for Imaplib. The steps in imaplib_goldens.inc talk to
  the scripted server of ServerKit, as src/imaplib_goldens.py did in real
  CPython 3.12. The cases over a TStream are from CPython 3.12 too, probed
  2026-12-14 over scripted fake-server streams. TZ is pinned to
  UTC0 for the Internaldate2Tuple cases.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  SocketX, Ssl, StringX, Binascii, TestKit, ServerKit, Imaplib;

{$I imaplib_goldens.inc}

{ Pin the C runtime's time zone (the one Imaplib's localtime reads). }
{$IFDEF WINDOWS}
function c_putenv(s: PChar): Longint;
  cdecl; external 'msvcrt.dll' name '_putenv';
procedure c_tzset; cdecl; external 'msvcrt.dll' name '_tzset';
{$ELSE}
function c_setenv(name, value: PChar;
  overwrite: Longint): Longint;
  cdecl; external 'c' name 'setenv';
procedure c_tzset; cdecl; external 'c' name 'tzset';
{$ENDIF}
var Acc: string;
var Cli: TIMAP4Client;
var CliOK: Boolean;
var Ctrl: TStringStream;
var SentStream: TStringStream;
var Res: TImapResult;
var CapsCopy: TStringArray;
var Parts: TImapDateParts;
var FlagsArr: TStringArray;
type
  TRecStream = class(TStream)
  private
    FIn: TStringStream;
    FOut: TStringStream;
  public
    constructor Create(AIn, AOut: TStringStream);
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;
  TAuthObj = class
    RespText: string;
    procedure Cb(const Challenge: string; out Response: string;
      out Abort: Boolean);
  end;
var AuthObj: TAuthObj;
constructor TRecStream.Create(AIn, AOut: TStringStream);
begin
  inherited Create;
  FIn := AIn;
  FOut := AOut;
end;
function TRecStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := FIn.Read(Buffer, Count);
end;
function TRecStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FOut.Write(Buffer, Count);
end;
function TRecStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FIn.Seek(Offset, Origin);
end;
procedure TAuthObj.Cb(const Challenge: string; out Response: string;
  out Abort: Boolean);
begin
  Response := RespText;
  Abort := False;
end;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function BytesReprOf(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + Format('\x%02x', [V]);
  end;
  Result := Result + Q;
end;
function ErrCat(E: Exception): string;
begin
  if E is EIMAP4ReadOnly then Result := 'readonly ' + E.Message
  else if E is EIMAP4Abort then Result := 'abort ' + E.Message
  else if E is EIMAP4Error then Result := 'error ' + E.Message
  else if E is EPyValueError then Result := 'ValueError ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;
function DataItemRepr(const Item: TImapData): string;
var J: Integer;
begin
  if Item.IsNone then Exit('None');
  if Item.IsList then
  begin
    Result := '[';
    for J := 0 to High(Item.SubList) do
    begin
      if J > 0 then Result := Result + ', ';
      Result := Result + DataItemRepr(Item.SubList[J]);
    end;
    Result := Result + ']';
    Exit;
  end;
  if Item.IsTuple then
    Result := '(' + BytesReprOf(Item.Text) + ', ' +
      BytesReprOf(Item.Literal) + ')'
  else
    Result := BytesReprOf(Item.Text);
end;
function ResultRepr(const R: TImapResult): string;
var J: Integer;
begin
  Result := '(' + PythonReprStr(R.Typ) + ', [';
  for J := 0 to High(R.Data) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + DataItemRepr(R.Data[J]);
  end;
  Result := Result + '])';
end;
function StrListRepr(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
  Result := Result + ']';
end;
function StrTupleRepr(const A: TStringArray): string;
var J: Integer;
begin
  Result := '(';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
  if System.Length(A) = 1 then Result := Result + ',';
  Result := Result + ')';
end;
function BytesTupleRepr(const A: TStringArray): string;
var J: Integer;
begin
  Result := '(';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + BytesReprOf(A[J]);
  end;
  if System.Length(A) = 1 then Result := Result + ',';
  Result := Result + ')';
end;
function StructTimeRepr(const P: TImapDateParts): string;
begin
  Result := 'time.struct_time(tm_year=' + IntToStr(P.Year) +
    ', tm_mon=' + IntToStr(P.Month) +
    ', tm_mday=' + IntToStr(P.Day) +
    ', tm_hour=' + IntToStr(P.Hour) +
    ', tm_min=' + IntToStr(P.Minute) +
    ', tm_sec=' + IntToStr(P.Second) +
    ', tm_wday=' + IntToStr(P.WeekDay) +
    ', tm_yday=' + IntToStr(P.YearDay) +
    ', tm_isdst=' + IntToStr(P.IsDst) + ')';
end;

{ ---- steps recorded from CPython, against the server of ServerKit ---- }

type
  TPlayer = class
  public
    Answers: TStringArray;
    procedure Print(const Line: string);
    procedure Answer(const Challenge: string; out Response: string;
      out Abort: Boolean);
  end;

var
  Client: TIMAP4Client;
  Player: TPlayer;
  Checking, Strict: TSSLContext;

{ replaces the time in front of each line, as the generator does }
procedure TPlayer.Print(const Line: string);
begin
  KitPrint('  <time> ' + Copy(Line, 12, MaxInt));
end;

procedure TPlayer.Answer(const Challenge: string; out Response: string;
  out Abort: Boolean);
begin
  KitPrint(BytesReprOf(Challenge));
  Response := Answers[0];
  Answers := Copy(Answers, 1, MaxInt);
  Abort := Response = '*';
end;

procedure SetZone(const Zone: string);
begin
  {$IFDEF WINDOWS}
  c_putenv(PChar('TZ=' + Zone));
  {$ELSE}
  c_setenv('TZ', PChar(Zone), 1);
  {$ENDIF}
  c_tzset;
end;

function ContextOf(const Kind: string): TSSLContext;
begin
  case Kind of
    'check': Result := Checking;
    'strict': Result := Strict;
  else
    Result := nil;
  end;
end;

procedure DropClient;
var
  Was: TIMAP4Client;
begin
  ImapDefaultDebug := 0;
  Was := Client;
  Client := nil;
  Was.Free;
end;

function About: string;
var
  I: Integer;
begin
  Result := Client.StateName + ' ' + BytesReprOf(Client.Welcome) + ' ' +
    Client.ProtocolVersion + ' ';
  for I := 0 to High(Client.CapabilitiesList) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + Client.CapabilitiesList[I];
  end;
end;

function Shown(const R: TImapResult): string;
begin
  Result := '(' + PythonReprStr(R.Typ) + ', ' + ImapDataRepr(R.Data) + ')';
end;

function DateText(const S: string): string;
var
  P: TImapDateParts;
begin
  if Internaldate2Tuple(S, P) then
    Result := Format('(%d, %d, %d, %d, %d, %d, %d, %d, %d)', [P.Year,
      P.Month, P.Day, P.Hour, P.Minute, P.Second, P.WeekDay, P.YearDay,
      P.IsDst])
  else
    Result := 'None';
end;

{ what makes a client, and the functions of the unit; False if Verb is
  something else }
function HandleNew(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
const
  Tags = 'BCDE';
begin
  Result := True;
  Answer := 'None';
  case Verb of
    '':
      DropClient;
    'connect', 'connectany', 'connectssl', 'connectdebug', 'stream':
      begin
        DropClient;
        case Verb of
          'connect':
            Client := TIMAP4Client.Create(KitArg(A, 0, '127.0.0.1'), KitPort,
              StrToFloat(KitArg(A, 1, '20')), Tags);
          'connectany':
            Client := TIMAP4Client.Create('', KitPort, TimeoutDefault, Tags);
          'stream': Client := TIMAP4StreamClient.Create(A[0], Tags);
          'connectssl':
            Client := TIMAP4SSLClient.Create(KitArg(A, 0, '127.0.0.1'),
              KitPort, ContextOf(KitArg(A, 2)),
              StrToFloat(KitArg(A, 1, '20')), Tags);
        else
          ImapDefaultDebug := StrToInt(A[0]);
          Client := TIMAP4Client.Create('127.0.0.1', KitPort, 20, Tags);
        end;
        Answer := About;
      end;
    'tz': SetZone(A[0]);
    'int2ap': Answer := BytesReprOf(Int2AP(StrToInt64(A[0])));
    'parseflags': Answer := KitBytesList(ParseFlags(KitArg(A, 0)));
    'todate': Answer := Time2Internaldate(StrToFloat(A[0]));
    'todatetext': Answer := Time2Internaldate(KitArg(A, 0));
    'fromdate': Answer := DateText(KitArg(A, 0));
  else
    Result := False;
  end;
end;

{ the commands that give (typ, data) }
function Run(const Verb: string; const A: TStringArray): TImapResult;
var
  Rest: TStringArray;
begin
  Rest := Copy(A, 1, MaxInt);
  case Verb of
    'append': Result := Client.Append(KitArg(A, 0), KitArg(A, 1),
      KitArg(A, 2), KitArg(A, 3));
    'auth':
      begin
        Player.Answers := Rest;
        Result := Client.Authenticate(A[0], @Player.Answer);
      end;
    'capability': Result := Client.Capability;
    'check': Result := Client.Check;
    'close': Result := Client.CloseCmd;
    'copy': Result := Client.CopyCmd(A[0], A[1]);
    'create': Result := Client.CreateMailbox(A[0]);
    'delete': Result := Client.DeleteMailbox(A[0]);
    'deleteacl': Result := Client.DeleteAcl(A[0], A[1]);
    'enable': Result := Client.Enable(A[0]);
    'expunge': Result := Client.Expunge;
    'fetch': Result := Client.Fetch(A[0], A[1]);
    'getacl': Result := Client.GetAcl(A[0]);
    'getannotation': Result := Client.GetAnnotation(A[0], A[1], A[2]);
    'getquota': Result := Client.GetQuota(KitArg(A, 0));
    'getquotaroot': Result := Client.GetQuotaRoot(A[0]);
    'list': Result := Client.ListCmd(KitArg(A, 0, '""'), KitArg(A, 1, '*'));
    'login': Result := Client.Login(A[0], A[1]);
    'login_cram_md5': Result := Client.LoginCramMd5(A[0], A[1]);
    'logout': Result := Client.Logout;
    'lsub': Result := Client.Lsub(KitArg(A, 0, '""'), KitArg(A, 1, '*'));
    'myrights': Result := Client.MyRights(A[0]);
    'namespace': Result := Client.NamespaceCmd;
    'noop': Result := Client.Noop;
    'partial': Result := Client.Partial(A[0], A[1], A[2], A[3]);
    'proxyauth': Result := Client.ProxyAuth(A[0]);
    'readonly': Result := Client.Select(A[0], True);
    'recent': Result := Client.Recent;
    'rename': Result := Client.Rename(A[0], A[1]);
    'response': Result := Client.Response(A[0]);
    'search': Result := Client.Search(A[0], Rest);
    'select': Result := Client.Select(KitArg(A, 0, 'INBOX'));
    'setacl': Result := Client.SetAcl(A[0], A[1], A[2]);
    'setannotation': Result := Client.SetAnnotation(A);
    'setquota': Result := Client.SetQuota(A[0], A[1]);
    'sort': Result := Client.Sort(A[0], A[1], Copy(A, 2, MaxInt));
    'status': Result := Client.Status(A[0], A[1]);
    'store': Result := Client.Store(A[0], A[1], A[2]);
    'subscribe': Result := Client.Subscribe(A[0]);
    'thread': Result := Client.ThreadCmd(A[0], A[1], Copy(A, 2, MaxInt));
    'tls': Result := Client.StartTls(ContextOf(KitArg(A, 0)));
    'uid': Result := Client.Uid(A[0], Rest);
    'unsubscribe': Result := Client.Unsubscribe(A[0]);
    'unselect': Result := Client.Unselect;
    'xatom': Result := Client.Xatom(A[0], Rest);
  else
    Result.Typ := 'unknown verb';
    Result.Data := nil;
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  R: TImapResult;
  Literal: string;
begin
  if HandleNew(Verb, A, Result) then
    Exit;
  Result := 'None';
  case Verb of
    'about':
      Result := About + ' ' + KitBool(Client.IsReadonly) + ' ' +
        KitBool(Client.Utf8Enabled);
    'debug': Client.SetDebuglevel(StrToInt(A[0]));
    'log': Client.PrintLog;
    'literal': Client.SetLiteral(KitArg(A, 0));
    'exit':
      begin
        Client.CloseWithLogout;
        Result := Client.StateName;
      end;
    'big':
      begin
        R := Client.Fetch(A[0], A[1]);
        Literal := R.Data[0].Literal;
        Result := Format('%s %s %d %s ', [R.Typ, BytesReprOf(R.Data[0].Text),
          Length(Literal), BytesReprOf(Copy(Literal, Length(Literal) - 2, 3))]);
        Result := Result + ImapDataRepr(Copy(R.Data, 1, MaxInt));
      end;
  else
    R := Run(Verb, A);
    Result := Shown(R);
  end;
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is EBinasciiError then
    Result := 'Error: ' + E.Message;
end;

procedure RunGoldens;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Player := TPlayer.Create;
  ImapDefaultOnDebug := @Player.Print;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Strict := CreateDefaultContext;
  KitRun(STEPS, @Handle, @ErrorText);
  ImapDefaultOnDebug := nil;
  Strict.Free;
  Checking.Free;
  Player.Free;
end;

begin
  {$IFDEF WINDOWS}
  c_putenv('TZ=UTC0');
  {$ELSE}
  c_setenv('TZ', 'UTC0', 1);
  {$ENDIF}
  c_tzset;
  PassCount := 0;
  FailCount := 0;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK [CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE] Logged in' + Chr(13) + '' + Chr(10) + 'BAAA2 OK NOOP completed' + Chr(13) + '' + Chr(10) + '* BYE Logging out' + Chr(13) + '' + Chr(10) + 'BAAA3 OK LOGOUT completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('bob', 'p"ass' + Chr(92) + 'word')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('noop ' + ResultRepr(Cli.Noop));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('logout ' + ResultRepr(Cli.Logout));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''[CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE] Logged in''])' + Chr(10) + 'noop (''OK'', [b''NOOP completed''])' + Chr(10) + 'logout (''BYE'', [b''Logging out''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e20626f622022705c226173735c5c776f7264220d0a4241414132204e4f4f500d0a4241414133204c4f474f55540d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 23 EXISTS' + Chr(13) + '' + Chr(10) + '* FLAGS (' + Chr(92) + 'Answered ' + Chr(92) + 'Flagged ' + Chr(92) + 'Deleted ' + Chr(92) + 'Seen ' + Chr(92) + 'Draft)' + Chr(13) + '' + Chr(10) + '* OK [PERMANENTFLAGS ()] Read-only ok' + Chr(13) + '' + Chr(10) + '* 1 RECENT' + Chr(13) + '' + Chr(10) + 'BAAA2 OK [READ-WRITE] SELECT completed' + Chr(13) + '' + Chr(10) + '* 1 FETCH (UID 44 FLAGS (' + Chr(92) + 'Seen))' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Fetch completed' + Chr(13) + '' + Chr(10) + '* 1 FETCH (FLAGS (' + Chr(92) + 'Seen ' + Chr(92) + 'Deleted))' + Chr(13) + '' + Chr(10) + 'BAAA4 OK Store completed' + Chr(13) + '' + Chr(10) + 'BAAA5 OK CLOSE completed' + Chr(13) + '' + Chr(10) + '* BYE Logging out' + Chr(13) + '' + Chr(10) + 'BAAA6 OK LOGOUT completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('INBOX', False)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('response ' + ResultRepr(Cli.Response('FLAGS')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('fetch ' + ResultRepr(Cli.Fetch('1', '(UID FLAGS)')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('store ' + ResultRepr(Cli.Store('1', '+FLAGS', '' + Chr(92) + 'Deleted')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('close ' + ResultRepr(Cli.CloseCmd));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('logout ' + ResultRepr(Cli.Logout));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'select (''OK'', [b''23''])' + Chr(10) + 'response (''FLAGS'', [b''(' + Chr(92) + '' + Chr(92) + 'Answered ' + Chr(92) + '' + Chr(92) + 'Flagged ' + Chr(92) + '' + Chr(92) + 'Deleted ' + Chr(92) + '' + Chr(92) + 'Seen ' + Chr(92) + '' + Chr(92) + 'Draft)''])' + Chr(10) + 'fetch (''OK'', [b''1 (UID 44 FLAGS (' + Chr(92) + '' + Chr(92) + 'Seen))''])' + Chr(10) + 'store (''OK'', [b''1 (FLAGS (' + Chr(92) + '' + Chr(92) + 'Seen ' + Chr(92) + '' + Chr(92) + 'Deleted))''])' + Chr(10) + 'close (''OK'', [b''CLOSE completed''])' + Chr(10) + 'logout (''BYE'', [b''Logging out''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322053454c45435420494e424f580d0a42414141332046455443482031202855494420464c414753290d0a42414141342053544f52452031202b464c41475320285c44656c65746564290d0a424141413520434c4f53450d0a4241414136204c4f474f55540d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 5 EXISTS' + Chr(13) + '' + Chr(10) + '* OK [READ-ONLY] Mailbox is read-only' + Chr(13) + '' + Chr(10) + 'BAAA2 OK [READ-ONLY] EXAMINE completed' + Chr(13) + '' + Chr(10) + 'BAAA3 OK SELECT completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('Docs', False)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'ERR readonly Docs is not writable' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322053454c45435420446f63730d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 5 EXISTS' + Chr(13) + '' + Chr(10) + '* OK [READ-ONLY] Mailbox is read-only' + Chr(13) + '' + Chr(10) + 'BAAA2 OK [READ-ONLY] EXAMINE completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('Docs', True)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'select (''OK'', [b''5''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a4241414132204558414d494e4520446f63730d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + 'BAAA2 OK Create completed' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Delete completed' + Chr(13) + '' + Chr(10) + 'BAAA4 OK Rename completed' + Chr(13) + '' + Chr(10) + 'BAAA5 OK Subscribe completed' + Chr(13) + '' + Chr(10) + 'BAAA6 OK Unsubscribe completed' + Chr(13) + '' + Chr(10) + '* LIST (' + Chr(92) + 'HasNoChildren) "/" INBOX' + Chr(13) + '' + Chr(10) + '* LIST (' + Chr(92) + 'HasNoChildren) "/" INBOX.Sent' + Chr(13) + '' + Chr(10) + 'BAAA7 OK List completed' + Chr(13) + '' + Chr(10) + '* LSUB (' + Chr(92) + 'HasNoChildren) "/" INBOX' + Chr(13) + '' + Chr(10) + 'BAAA8 OK Lsub completed' + Chr(13) + '' + Chr(10) + '* STATUS INBOX (MESSAGES 3 UNSEEN 1)' + Chr(13) + '' + Chr(10) + 'BAAA9 OK Status completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('create ' + ResultRepr(Cli.CreateMailbox('INBOX.Archive')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('delete ' + ResultRepr(Cli.DeleteMailbox('INBOX.Archive')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('rename ' + ResultRepr(Cli.Rename('INBOX.Old', 'INBOX.New')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('subscribe ' + ResultRepr(Cli.Subscribe('INBOX.New')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('unsubscribe ' + ResultRepr(Cli.Unsubscribe('INBOX.New')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('list ' + ResultRepr(Cli.ListCmd('""', '*')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('lsub ' + ResultRepr(Cli.Lsub('""', '*')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('status ' + ResultRepr(Cli.Status('INBOX', '(MESSAGES UNSEEN)')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'create (''OK'', [b''Create completed''])' + Chr(10) + 'delete (''OK'', [b''Delete completed''])' + Chr(10) + 'rename (''OK'', [b''Rename completed''])' + Chr(10) + 'subscribe (''OK'', [b''Subscribe completed''])' + Chr(10) + 'unsubscribe (''OK'', [b''Unsubscribe completed''])' + Chr(10) + 'list (''OK'', [b''(' + Chr(92) + '' + Chr(92) + 'HasNoChildren) "/" INBOX'', b''(' + Chr(92) + '' + Chr(92) + 'HasNoChildren) "/" INBOX.Sent''])' + Chr(10) + 'lsub (''OK'', [b''(' + Chr(92) + '' + Chr(92) + 'HasNoChildren) "/" INBOX''])' + Chr(10) + 'status (''OK'', [b''INBOX (MESSAGES 3 UNSEEN 1)''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322043524541544520494e424f582e417263686976650d0a42414141332044454c45544520494e424f582e417263686976650d0a42414141342052454e414d4520494e424f582e4f6c6420494e424f582e4e65770d0a42414141352053554253435249424520494e424f582e4e65770d0a424141413620554e53554253435249424520494e424f582e4e65770d0a4241414137204c495354202222202a0d0a4241414138204c535542202222202a0d0a42414141392053544154555320494e424f5820284d4553534147455320554e5345454e290d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 1 EXISTS' + Chr(13) + '' + Chr(10) + 'BAAA2 OK SELECT completed' + Chr(13) + '' + Chr(10) + '* 1 FETCH (BODY[TEXT] {12}' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + 'world)' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Fetch completed' + Chr(13) + '' + Chr(10) + '* 1 EXPUNGE' + Chr(13) + '' + Chr(10) + 'BAAA4 OK Expunge completed' + Chr(13) + '' + Chr(10) + 'BAAA5 OK CHECK completed' + Chr(13) + '' + Chr(10) + 'BAAA6 OK Copy completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('INBOX', False)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('fetch ' + ResultRepr(Cli.Fetch('1', '(BODY[TEXT])')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('expunge ' + ResultRepr(Cli.Expunge));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('check ' + ResultRepr(Cli.Check));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('copy ' + ResultRepr(Cli.CopyCmd('1', 'Archive')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'select (''OK'', [b''1''])' + Chr(10) + 'fetch (''OK'', [(b''1 (BODY[TEXT] {12}'', b''hello' + Chr(92) + 'r' + Chr(92) + 'nworld''), b'')''])' + Chr(10) + 'expunge (''OK'', [b''1''])' + Chr(10) + 'check (''OK'', [b''CHECK completed''])' + Chr(10) + 'copy (''OK'', [b''Copy completed''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322053454c45435420494e424f580d0a424141413320464554434820312028424f44595b544558545d290d0a424141413420455850554e47450d0a424141413520434845434b0d0a424141413620434f5059203120417263686976650d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '+ Ready for literal data' + Chr(13) + '' + Chr(10) + 'BAAA2 OK Append completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('append ' + ResultRepr(Cli.Append('INBOX', '' + Chr(92) + 'Seen', '"02-Jan-2024 03:04:05 +0000"', 'Subject: x' + Chr(10) + '' + Chr(10) + 'line1' + Chr(13) + 'line2' + Chr(13) + '' + Chr(10) + 'end')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'append (''OK'', [b''Append completed''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a424141413220415050454e4420494e424f5820285c5365656e29202230322d4a616e2d323032342030333a30343a3035202b3030303022207b33317d0d0a5375626a6563743a20780d0a0d0a6c696e65310d0a6c696e65320d0a656e640d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + 'BAAA2 NO Append failed: quota exceeded' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('append ' + ResultRepr(Cli.Append('INBOX', '', '', 'data')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'append (''NO'', [b''Append failed: quota exceeded''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a424141413220415050454e4420494e424f58207b347d0d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 1 EXISTS' + Chr(13) + '' + Chr(10) + 'BAAA2 OK SELECT completed' + Chr(13) + '' + Chr(10) + '* SEARCH 1 2 3' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Search completed' + Chr(13) + '' + Chr(10) + '* SORT 3 2 1' + Chr(13) + '' + Chr(10) + 'BAAA4 OK Sort completed' + Chr(13) + '' + Chr(10) + '* THREAD (1 (2 3))' + Chr(13) + '' + Chr(10) + 'BAAA5 OK Thread completed' + Chr(13) + '' + Chr(10) + '* SEARCH 7 8' + Chr(13) + '' + Chr(10) + 'BAAA6 OK UID completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('INBOX', False)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('search ' + ResultRepr(Cli.Search('UTF-8', ['SUBJECT', 'hello'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('sort ' + ResultRepr(Cli.Sort('REVERSE DATE', 'UTF-8', ['ALL'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('thread ' + ResultRepr(Cli.ThreadCmd('REFERENCES', 'UTF-8', ['ALL'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('uid ' + ResultRepr(Cli.Uid('SEARCH', ['ALL'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'select (''OK'', [b''1''])' + Chr(10) + 'search (''OK'', [b''1 2 3''])' + Chr(10) + 'sort (''OK'', [b''3 2 1''])' + Chr(10) + 'thread (''OK'', [b''(1 (2 3))''])' + Chr(10) + 'uid (''OK'', [b''7 8''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322053454c45435420494e424f580d0a4241414133205345415243482043484152534554205554462d38205355424a4543542068656c6c6f0d0a424141413420534f5254202852455645525345204441544529205554462d3820414c4c0d0a424141413520544852454144205245464552454e434553205554462d3820414c4c0d0a4241414136205549442053454152434820414c4c0d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + '+ ' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Authenticated' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AuthObj.RespText := Chr(0) + 'bob' + Chr(0) + 'secret';
      AddLog('authplain ' + ResultRepr(Cli.Authenticate('PLAIN', @AuthObj.Cb)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'authplain (''OK'', [b''Authenticated''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a42414141312041555448454e54494341544520504c41494e0d0a41474a765967427a5a574e795a58513d0d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + '+ PDEyMzQuNTY3OEBob3N0Pg==' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Authenticated' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login_cram ' + ResultRepr(Cli.LoginCramMd5('bob', 'secret')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login_cram (''OK'', [b''Authenticated''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a42414141312041555448454e544943415445204352414d2d4d44350d0a596d3969494441784d6a4d325a444a6a5a5459304e446c694f4746685a6d513559325a6a5a4463334e446c6b4d446c6c0d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + 'BAAA2 OK ENABLE completed' + Chr(13) + '' + Chr(10) + '+ Ready' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Append completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('enable ' + ResultRepr(Cli.Enable('UTF8=ACCEPT')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('append ' + ResultRepr(Cli.Append('INBOX', '', '', 'payload')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('search ' + ResultRepr(Cli.Search('UTF-8', ['ALL'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'enable (''OK'', [b''ENABLE completed''])' + Chr(10) + 'append (''OK'', [b''Append completed''])' + Chr(10) + 'ERR error Non-None charset not valid in UTF8 mode' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a424141413220454e41424c4520555446383d4143434550540d0a424141413320415050454e4420494e424f58207b31347d0d0a5554463820287061796c6f6164290d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('enable ' + ResultRepr(Cli.Enable('UTF8=ACCEPT')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'ERR error Server does not support ENABLE' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('fetch ' + ResultRepr(Cli.Fetch('1', '(BODY[])')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'ERR error command FETCH illegal in state NONAUTH, only allowed in states SELECTED' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + 'BAAA2 BAD Unknown command' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('noop ' + ResultRepr(Cli.Noop));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'ERR error NOOP command error: BAD [b''Unknown command'']' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a4241414132204e4f4f500d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* BYE Server shutting down' + Chr(13) + '' + Chr(10) + 'BAAA2 OK NOOP completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('noop ' + ResultRepr(Cli.Noop));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'ERR abort command: NOOP => Server shutting down' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a4241414132204e4f4f500d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* PREAUTH IMAP4rev1 logged in as alice' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + '* 3 RECENT' + Chr(13) + '' + Chr(10) + 'BAAA1 OK NOOP completed' + Chr(13) + '' + Chr(10) + '* BYE Logging out' + Chr(13) + '' + Chr(10) + 'BAAA2 OK LOGOUT completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('recent ' + ResultRepr(Cli.Recent));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('logout ' + ResultRepr(Cli.Logout));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* PREAUTH IMAP4rev1 logged in as alice'' state=AUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'recent (''OK'', [b''3''])' + Chr(10) + 'logout (''BYE'', [b''Logging out''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204e4f4f500d0a4241414132204c4f474f55540d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* 1 EXISTS' + Chr(13) + '' + Chr(10) + 'BAAA2 OK SELECT completed' + Chr(13) + '' + Chr(10) + '* 2 RECENT' + Chr(13) + '' + Chr(10) + 'BAAA3 OK NOOP completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('select ' + ResultRepr(Cli.Select('INBOX', False)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('recent ' + ResultRepr(Cli.Recent));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'select (''OK'', [b''1''])' + Chr(10) + 'recent (''OK'', [b''2''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322053454c45435420494e424f580d0a4241414133204e4f4f500d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK Logged in' + Chr(13) + '' + Chr(10) + '* QUOTA "" (STORAGE 10 100)' + Chr(13) + '' + Chr(10) + 'BAAA2 OK Getquota completed' + Chr(13) + '' + Chr(10) + '* QUOTAROOT INBOX' + Chr(13) + '' + Chr(10) + '* QUOTA INBOX (STORAGE 3 100)' + Chr(13) + '' + Chr(10) + 'BAAA3 OK Getquotaroot completed' + Chr(13) + '' + Chr(10) + '* NAMESPACE (("" "/") ("#md/" "/"))' + Chr(13) + '' + Chr(10) + 'BAAA4 OK Namespace completed' + Chr(13) + '' + Chr(10) + '* MYRIGHTS INBOX lrws' + Chr(13) + '' + Chr(10) + 'BAAA5 OK Myrights completed' + Chr(13) + '' + Chr(10) + '* ACL INBOX alice lrws' + Chr(13) + '' + Chr(10) + 'BAAA6 OK Getacl completed' + Chr(13) + '' + Chr(10) + 'BAAA7 OK Setacl completed' + Chr(13) + '' + Chr(10) + 'BAAA8 OK Deleteacl completed' + Chr(13) + '' + Chr(10) + '* ANNOTATION INBOX /shared/comment (VALUE ("hi"))' + Chr(13) + '' + Chr(10) + 'BAAA9 OK Getannotation completed' + Chr(13) + '' + Chr(10) + 'BAAA10 OK Setannotation completed' + Chr(13) + '' + Chr(10) + 'BAAA11 OK Setquota completed' + Chr(13) + '' + Chr(10) + 'BAAA12 OK ProxyAuth completed' + Chr(13) + '' + Chr(10) + 'BAAA13 OK Create completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('u', 'p')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('getquota ' + ResultRepr(Cli.GetQuota('""')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('getquotaroot ' + ResultRepr(Cli.GetQuotaRoot('INBOX')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('namespace ' + ResultRepr(Cli.NamespaceCmd));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('myrights ' + ResultRepr(Cli.MyRights('INBOX')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('getacl ' + ResultRepr(Cli.GetAcl('INBOX')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('setacl ' + ResultRepr(Cli.SetAcl('INBOX', 'alice', 'lrws')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('deleteacl ' + ResultRepr(Cli.DeleteAcl('INBOX', 'alice')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('getannotation ' + ResultRepr(Cli.GetAnnotation('INBOX', '/shared/comment', 'VALUE')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('setannotation ' + ResultRepr(Cli.SetAnnotation(['INBOX', '/shared/comment', '("VALUE" ("hi"))'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('setquota ' + ResultRepr(Cli.SetQuota('""', '(STORAGE 100)')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('proxyauth ' + ResultRepr(Cli.ProxyAuth('alice')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('create ' + ResultRepr(Cli.CreateMailbox('AfterProxy')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'login (''OK'', [b''Logged in''])' + Chr(10) + 'getquota (''OK'', [b''"" (STORAGE 10 100)''])' + Chr(10) + 'getquotaroot (''OK'', [[b''INBOX''], [b''INBOX (STORAGE 3 100)'']])' + Chr(10) + 'namespace (''OK'', [b''(("" "/") ("#md/" "/"))''])' + Chr(10) + 'myrights (''OK'', [b''INBOX lrws''])' + Chr(10) + 'getacl (''OK'', [b''INBOX alice lrws''])' + Chr(10) + 'setacl (''OK'', [b''Setacl completed''])' + Chr(10) + 'deleteacl (''OK'', [b''Deleteacl completed''])' + Chr(10) + 'getannotation (''OK'', [b''INBOX /shared/comment (VALUE ("hi"))''])' + Chr(10) + 'setannotation (''OK'', [None])' + Chr(10) + 'setquota (''OK'', [None])' + Chr(10) + 'proxyauth (''OK'', [b''ProxyAuth completed''])' + Chr(10) + 'create (''OK'', [b''Create completed''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e2075202270220d0a42414141322047455451554f54412022220d0a42414141332047455451554f5441524f4f5420494e424f580d0a4241414134204e414d4553504143450d0a4241414135204d5952494748545320494e424f580d0a42414141362047455441434c20494e424f580d0a42414141372053455441434c20494e424f5820616c696365206c7277730d0a42414141382044454c45544541434c20494e424f5820616c6963650d0a424141413920474554414e4e4f544154494f4e20494e424f58202f7368617265642f636f6d6d656e742056414c55450d0a42414141313020534554414e4e4f544154494f4e20494e424f58202f7368617265642f636f6d6d656e7420282256414c55452220282268692229290d0a4241414131312053455451554f5441202222202853544f5241474520313030290d0a4241414131322050524f58594155544820616c6963650d0a4241414131332043524541544520416674657250726f78790d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 NO Invalid credentials' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('login ' + ResultRepr(Cli.Login('bob', 'wrong')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'ERR error b''Invalid credentials''' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131204c4f47494e20626f62202277726f6e67220d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1 AUTH=PLAIN ENABLE UTF8=ACCEPT IDLE MOVE CHILDREN NAMESPACE QUOTA ACL ANNOTATION SORT THREAD UIDPLUS' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + 'BAAA1 OK ID completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('xatom ' + ResultRepr(Cli.Xatom('ID', ['("name" "testclient")'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'', ''AUTH=PLAIN'', ''ENABLE'', ''UTF8=ACCEPT'', ''IDLE'', ''MOVE'', ''CHILDREN'', ''NAMESPACE'', ''QUOTA'', ''ACL'', ''ANNOTATION'', ''SORT'', ''THREAD'', ''UIDPLUS'')' + Chr(10) + 'xatom (''OK'', [b''ID completed''])' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a42414141312049442028226e616d6522202274657374636c69656e7422290d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + 'BAAA0 NO Capability unsupported' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'ERR error server not IMAP4 compliant');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* BAD Service unavailable' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'ERR error b''* BAD Service unavailable''');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('* OK IMAP4rev1 Service Ready' + Chr(13) + '' + Chr(10) + '* CAPABILITY IMAP4REV1' + Chr(13) + '' + Chr(10) + 'BAAA0 OK Capability completed' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    CapsCopy := Cli.GetCapabilities;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome) + Format(' state=%s proto=%s caps=%s', [Cli.StateName, PythonReprStr(Cli.ProtocolVersion), StrTupleRepr(CapsCopy)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('int2ap ' + BytesReprOf(Int2AP(0)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('int2ap ' + BytesReprOf(Int2AP(4096)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('int2ap ' + BytesReprOf(Int2AP(-255)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('int2ap ' + BytesReprOf(Int2AP(65535)));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      FlagsArr := ParseFlags('* 1 FETCH (FLAGS (' + Chr(92) + 'Seen ' + Chr(92) + 'Answered))');
      AddLog('parseflags ' + BytesTupleRepr(FlagsArr));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      FlagsArr := ParseFlags('no flags here');
      AddLog('parseflags ' + BytesTupleRepr(FlagsArr));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('time2int ' + PythonReprStr(Time2Internaldate('"02-Jan-2024 03:04:05 +0000"')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('time2int ' + PythonReprStr(Time2Internaldate('unquoted')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      if Internaldate2Tuple('* 1 FETCH (INTERNALDATE "02-Jan-2024 03:04:05 +0200")', Parts) then
        AddLog('internaldate ' + StructTimeRepr(Parts))
      else AddLog('internaldate None');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      if Internaldate2Tuple('* 9 FETCH (INTERNALDATE "31-Dec-1999 23:59:58 -0530")', Parts) then
        AddLog('internaldate ' + StructTimeRepr(Parts))
      else AddLog('internaldate None');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      if Internaldate2Tuple('nothing parseable', Parts) then
        AddLog('internaldate ' + StructTimeRepr(Parts))
      else AddLog('internaldate None');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK IMAP4rev1 Service Ready'' state=NONAUTH proto=''IMAP4REV1'' caps=(''IMAP4REV1'',)' + Chr(10) + 'int2ap b''''' + Chr(10) + 'int2ap b''BAAA''' + Chr(10) + 'int2ap b''PP''' + Chr(10) + 'int2ap b''PPPP''' + Chr(10) + 'parseflags (b''' + Chr(92) + '' + Chr(92) + 'Seen'', b''' + Chr(92) + '' + Chr(92) + 'Answered'')' + Chr(10) + 'parseflags ()' + Chr(10) + 'time2int ''"02-Jan-2024 03:04:05 +0000"''' + Chr(10) + 'ERR ValueError date_time not of a known type' + Chr(10) + 'internaldate time.struct_time(tm_year=2024, tm_mon=1, tm_mday=2, tm_hour=1, tm_min=4, tm_sec=5, tm_wday=1, tm_yday=2, tm_isdst=0)' + Chr(10) + 'internaldate time.struct_time(tm_year=2000, tm_mon=1, tm_mday=1, tm_hour=5, tm_min=29, tm_sec=58, tm_wday=5, tm_yday=1, tm_isdst=0)' + Chr(10) + 'internaldate None' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;

  { Deviation case: StartTls raises EIMAP4Error immediately
    (no TLS backend; CPython without ssl behaves the same). }
  Acc := '';
  Ctrl := TStringStream.Create('* OK Ready' + #13#10 + '* CAPABILITY IMAP4REV1 STARTTLS' + #13#10 + 'BAAA0 OK Capability completed' + #13#10 + '');
  SentStream := TStringStream.Create('');
  AuthObj := TAuthObj.Create;
  CliOK := False;
  try
    Cli := TIMAP4Client.Create(TRecStream.Create(Ctrl, SentStream), 'BAAA');
    CliOK := True;
    AddLog('welcome ' + BytesReprOf(Cli.Welcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('starttls ' + ResultRepr(Cli.StartTls));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome b''* OK Ready''' + Chr(10) + 'ERR abort command: STARTTLS => socket error: EOF' + Chr(10) + 'sent 4241414130204341504142494c4954590d0a4241414131205354415254544c530d0a');
  if CliOK then
  begin
    try Cli.Shutdown; except on E: Exception do ; end;
    Cli.Free;
  end;
  AuthObj.Free;
  Ctrl.Free;
  SentStream.Free;
  { Pascal addition: Time2InternaldateParts goldens from
    CPython aware-datetime strftime probe 2026-12-14. }
  Chk(Time2InternaldateParts(2024, 1, 2, 3, 4, 5, 0),
    '"02-Jan-2024 03:04:05 +0000"');
  Chk(Time2InternaldateParts(2024, 12, 31, 23, 59, 58, -19800),
    '"31-Dec-2024 23:59:58 -0530"');
  Chk(Time2InternaldateParts(1999, 6, 9, 0, 0, 0, 20700),
    '"09-Jun-1999 00:00:00 +0545"');
  Chk(Time2InternaldateParts(2000, 2, 29, 12, 0, 0, -3600),
    '"29-Feb-2000 12:00:00 -0100"');
  RunGoldens;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
