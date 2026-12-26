program test_Smtplib;

{ Console test runner for Smtplib. The steps in smtplib_goldens.inc talk
  to the scripted server of ServerKit, as src/smtplib_goldens.py did in
  real CPython 3.12. The cases over a TStream, further down, are from
  CPython 3.12 too, probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  StringX, SocketX, Ssl, TestKit, ServerKit, Email, Smtplib;

{$I smtplib_goldens.inc}

var Acc: string;
var Cli: TSMTPClient;
var Ctrl: TStringStream;
var SentStream: TStringStream;
var R: TSmtpReply;
var Ref: TSmtpRefused;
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
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrToBytesS2(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function ErrCat(E: Exception): string;
begin
  if E is ESMTPRecipientsRefused then
    Result := 'SMTPRecipientsRefused ' + E.Message
  else if E is ESMTPSenderRefused then
    Result := 'SMTPSenderRefused ' + E.Message
  else if E is ESMTPDataError then
    Result := 'SMTPDataError ' + E.Message
  else if E is ESMTPConnectError then
    Result := 'SMTPConnectError ' + E.Message
  else if E is ESMTPHeloError then
    Result := 'SMTPHeloError ' + E.Message
  else if E is ESMTPAuthenticationError then
    Result := 'SMTPAuthenticationError ' + E.Message
  else if E is ESMTPResponseException then
    Result := 'SMTPResponseException ' + E.Message
  else if E is ESMTPNotSupportedError then
    Result := 'SMTPNotSupportedError ' + E.Message
  else if E is ESMTPServerDisconnected then
    Result := 'SMTPServerDisconnected ' + E.Message
  else if E is ESMTPValueError then
    Result := 'ValueError ' + E.Message
  else if E is ESMTPException then
    Result := 'SMTPException ' + E.Message
  else
    Result := 'Other ' + E.ClassName + ' ' + E.Message;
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
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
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
    else Result := Result + '\x' + LowerCase(IntToHex(V, 2));
  end;
  Result := Result + Q;
end;
function ReplyRepr(const R: TSmtpReply): string;
begin
  Result := '(' + IntToStr(R.Code) + ', ' + BytesReprOf(R.Msg) + ')';
end;
function FeaturesRepr(C: TSMTPClient): string;
begin
  Result := C.FeaturesRepr;
end;
function RefusedRepr(const R: TSmtpRefused): string;
var J: Integer;
begin
  Result := '{';
  for J := 0 to High(R.Keys) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(R.Keys[J]) + ': (' +
      IntToStr(R.Codes[J]) + ', ' + BytesReprOf(R.Msgs[J]) + ')';
  end;
  Result := Result + '}';
end;

type
  THelper = class
    Answer: string;
    procedure Print(const Line: string);
    { an authobject that prints the challenge }
    function Auth(const Challenge: TByteArray; HasChallenge: Boolean;
      out Resp: string): Boolean;
  end;

var
  Smtp: TSMTPClient;
  SevenBit: Email.TPolicy = nil;
  Helper: THelper;
  Checking, Strict: TSSLContext;

{ the port and the time are different every time }
procedure THelper.Print(const Line: string);
var
  S: string;
begin
  S := StringReplace(Line, IntToStr(KitPort), '<port>', []);
  if (Length(S) > 16) and (S[1] in ['0'..'9']) and (S[3] = ':') and
    (S[6] = ':') and (S[9] = '.') and (S[16] = ' ') then
    S := '<time> ' + Copy(S, 17, MaxInt);
  KitPrint(S);
end;

function THelper.Auth(const Challenge: TByteArray; HasChallenge: Boolean;
  out Resp: string): Boolean;
var
  S: string;
begin
  S := '';
  SetString(S, PAnsiChar(Challenge), Length(Challenge));
  if HasChallenge then
    KitPrint('challenge ' + PythonReprBytes(S))
  else
    KitPrint('challenge -');
  Resp := Answer;
  Result := HasChallenge or (Answer <> '-');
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

{ 'a;b' to a list }
function Listed(const S: string): TStringArray;
begin
  Result := nil;
  if S <> '' then
    Result := S.Split([';']);
end;

function StateText: string;
begin
  Result := Format('(%s, %s, %s, %s, %s, %s)', [
    PythonReprBytes(Smtp.HeloResp), PythonReprBytes(Smtp.EhloResp),
    KitBool(Smtp.DoesEsmtp), Smtp.FeaturesRepr,
    PythonReprStr(Smtp.CommandEncoding), KitBool(Smtp.Sock = nil)]);
end;

procedure Drop;
var
  Was: TSMTPClient;
begin
  Was := Smtp;
  Smtp := nil;
  Was.Free;
end;

function MakeClient(const Verb: string; const A: TStringArray): TSMTPClient;
const
  ME = 'me.example.com';
var
  Host: string;
  Timeout: Double;
begin
  Host := KitArg(A, 0, '127.0.0.1');
  Timeout := StrToFloat(KitArg(A, 1, '20'));
  case Verb of
    'connect':
      Result := TSMTPClient.Create(Host, KitPort, ME, Timeout);
    'connectssl':
      Result := TSMTPSSLClient.Create(Host, KitPort, ME, Timeout,
        ContextOf(KitArg(A, 2)));
    'lmtp':
      Result := TLMTPClient.Create(Host, KitPort, ME, Timeout);
    'lmtppath':
      Result := TLMTPClient.Create(KitPath, 0, ME);
  else
    case KitArg(A, 0) of
      'ssl': Result := TSMTPSSLClient.Create('', 0, ME, Timeout);
      'lmtp': Result := TLMTPClient.Create('', 0, ME, Timeout);
    else
      Result := TSMTPClient.Create('', 0, ME, Timeout);
    end;
  end;
  Result.OnDebug := @Helper.Print;
end;

function PolicyOf(const Name: string): Email.TPolicy;
begin
  case Name of
    'compat32': Result := Email.compat32;
    'default': Result := Email.policy_default;
    'SMTP': Result := Email.policy_SMTP;
    'SMTPUTF8': Result := Email.policy_SMTPUTF8;
  else
    if SevenBit = nil then
      SevenBit := Email.policy_default.Clone(['cte_type', '7bit',
        'max_line_length', '40']);
    Result := SevenBit;
  end;
end;

{ a message read with a policy }
function SendParsed(const Policy, Text, Sender: string;
  const Recipients, MailOptions, RcptOptions: TStringArray): string;
var
  M: Email.TMessage;
  Before: string;
begin
  M := Email.MessageFromBytes(Text, nil, PolicyOf(Policy));
  try
    Before := M.AsBytes;
    try
      Result := RefusedRepr(Smtp.SendMessage(M, Sender, Recipients,
        MailOptions, RcptOptions));
    finally
      Check(M.AsBytes = Before, 'the message keeps its blind copies');
    end;
  finally
    M.Free;
  end;
end;

{ a message with two bodies and an attachment }
function SendBuilt(const Policy, Sender, Recipient, Bcc,
  Subject: string): string;
var
  M: Email.TEmailMessage;
  Args: Email.TContentArgs;
  Data: string;
  I: Integer;
begin
  M := Email.TEmailMessage.Create(PolicyOf(Policy));
  try
    M.SetItem('From', Sender);
    M.SetItem('To', Recipient);
    if Bcc <> '' then
      M.SetItem('Bcc', Bcc);
    M.SetItem('Subject', Subject);
    M.SetContent(Email.ContentStr('caf'#$C3#$A9#10'From here'#10'.dot'#10));
    Args := Default(Email.TContentArgs);
    Args.Subtype := Email.OS('html');
    M.AddAlternative(Email.ContentStr('<p>caf'#$C3#$A9'</p>'#10), Args);
    Data := '';
    for I := 0 to 255 do
      Data := Data + Chr(I);
    Args := Default(Email.TContentArgs);
    Args.Maintype := Email.OS('application');
    Args.Subtype := Email.OS('octet-stream');
    Args.Filename := Email.OS('d'#$C3#$A4'ta.bin');
    M.AddAttachment(Email.ContentBytes(Data), Args);
    M.SetBoundary('=outer');
    M.GetPayloadItem(0).SetBoundary('=inner');
    Result := RefusedRepr(Smtp.SendMessage(M));
  finally
    M.Free;
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  A0, A1, A2, A3, A4: string;
begin
  Result := '';
  A0 := KitArg(A, 0);
  A1 := KitArg(A, 1);
  A2 := KitArg(A, 2);
  A3 := KitArg(A, 3);
  A4 := KitArg(A, 4);
  case Verb of
    '':
      Drop;
    'connect', 'connectssl', 'lmtp', 'lmtppath', 'new':
      begin
        Drop;
        Smtp := MakeClient(Verb, A);
        Result := 'ok';
      end;
    'dial':
      Result := ReplyRepr(Smtp.Connect(KitArg(A, 0, '127.0.0.1'), KitPort));
    'dialtext':
      Result := ReplyRepr(Smtp.Connect('127.0.0.1:' + IntToStr(KitPort)));
    'dialfrom':
      Result := ReplyRepr(Smtp.ConnectFrom('127.0.0.1', KitPort,
        InetAddr('127.0.0.1', 0)));
    'dialraw': Result := ReplyRepr(Smtp.Connect(A0));
    'debug': Smtp.SetDebuglevel(StrToInt(A0));
    'state': Result := StateText;
    'ehlo': Result := ReplyRepr(Smtp.Ehlo(A0));
    'helo': Result := ReplyRepr(Smtp.Helo(A0));
    'has_extn': Result := KitBool(Smtp.HasExtn(A0));
    'needed': Smtp.EhloOrHeloIfNeeded;
    'mail': Result := ReplyRepr(Smtp.Mail(A0, Listed(A1)));
    'rcpt': Result := ReplyRepr(Smtp.Rcpt(A0, Listed(A1)));
    'data': Result := ReplyRepr(Smtp.Data(A0));
    'databytes': Result := ReplyRepr(Smtp.Data(StrToBytesS2(A0)));
    'verify': Result := ReplyRepr(Smtp.Verify(A0));
    'expn': Result := ReplyRepr(Smtp.Expn(A0));
    'help': Result := PythonReprBytes(Smtp.Help(A0));
    'noop': Result := ReplyRepr(Smtp.Noop);
    'rset': Result := ReplyRepr(Smtp.Rset);
    'quietrset': Smtp.RsetQuiet;
    'docmd': Result := ReplyRepr(Smtp.Docmd(A0, A1));
    'login':
      Result := ReplyRepr(Smtp.Login(A0, A1, KitArg(A, 2, '1') = '1'));
    'auth':
      begin
        Helper.Answer := A1;
        Result := ReplyRepr(Smtp.Auth(A0, @Helper.Auth));
      end;
    'starttls': Result := ReplyRepr(Smtp.StartTls(ContextOf(A0)));
    'sendmail':
      Result := RefusedRepr(Smtp.SendMail(A0, Listed(A1), A2, Listed(A3),
        Listed(A4)));
    'sendone': Result := RefusedRepr(Smtp.SendMail(A0, A1, A2));
    'sendbytes':
      Result := RefusedRepr(Smtp.SendMail(A0, Listed(A1),
        StrToBytesS2(A2)));
    'sendmessage':
      Result := RefusedRepr(Smtp.SendMessage(A0, A1, Listed(A2),
        Listed(A3), Listed(A4)));
    'sendparsed':
      Result := SendParsed(A0, A1, A2, Listed(A3), Listed(A4),
        Listed(ServerKit.KitArg(A, 5)));
    'sendbuilt':
      Result := SendBuilt(A0, A1, A2, A3, ServerKit.KitArg(A, 4, 'report'));
    'quit': Result := ReplyRepr(Smtp.Quit);
    'exit': Smtp.CloseWithQuit;
    'close': Smtp.Close;
    'quoteaddr':
      Result := '(' + PythonReprStr(SmtpQuoteAddr(A0)) + ', ' +
        PythonReprStr(SmtpAddrOnly(A0)) + ')';
    'quotedata':
      Result := '(' + PythonReprStr(SmtpQuotedata(A0)) + ', ' +
        PythonReprStr(SmtpFixEols(A0)) + ', ' +
        PythonReprBytes(SmtpQuotePeriods(A0)) + ')';
  else
    Result := 'unknown verb';
  end;
end;

{ Python names binascii.Error just Error }
function ErrorText(E: Exception): string;
begin
  Result := '';
  if E.ClassName = 'EBinasciiError' then
    Result := 'Error: ' + E.Message;
end;

{ addresses that are not ASCII, where CPython with the default policy has
  an error; and what the constructor finds out about this computer }
procedure TestOwn;
const
  OWN_STEPS: array[0..2] of TKitStep = (
    (C: 'server|send 220 hi\r\n'#10'line'#10 +
      'send 250-mx\r\n250 SMTPUTF8\r\n'#10'line'#10'send 250 ok\r\n'#10 +
      'line'#10'send 250 ok\r\n'#10'line'#10'send 354 go\r\n'#10'dot'#10 +
      'send 250 done\r\n'; R: ''),
    (C: 'connect'; R: 'ok'),
    (C: 'sendmessage|From: \xc3\xa9@x\nTo: b@x\n\nbody'; R: '{}')
  );
  OWN_END: array[0..0] of TKitStep = (
    (C: 'end'; R: 'b''ehlo me.example.com\r\n'''#10 +
      'b''mail FROM:<\xc3\xa9@x> SMTPUTF8 BODY=8BITMIME\r\n'''#10 +
      'b''rcpt TO:<b@x>\r\n'''#10'b''data\r\n'''#10 +
      'b''From: \xc3\xa9@x\r\nTo: b@x\r\n\r\nbody\r\n.\r\n''')
  );
var
  C: TSMTPClient;
begin
  KitRun(OWN_STEPS, @Handle);
  KitRun(OWN_END, @Handle);
  C := TSMTPClient.Create;
  Check((Pos('.', C.LocalHostname) > 0) or (C.LocalHostname[1] = '['),
    'local host name ' + C.LocalHostname);
  C.Free;
end;

procedure RunGoldens;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Helper := THelper.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Strict := CreateDefaultContext;
  KitRun(STEPS, @Handle, @ErrorText);
  TestOwn;
  SevenBit.Free;
  Strict.Free;
  Checking.Free;
  Helper.Free;
end;

begin
  Acc := '';
    Ctrl := TStringStream.Create('220 mail.example.com ESMTP ready' + Chr(13) + '' + Chr(10) + '250-localhost' + Chr(13) + '' + Chr(10) + '250 AUTH PLAIN LOGIN' + Chr(13) + '' + Chr(10) + '250 SIZE 1000' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''mail.example.com ESMTP ready''' + Chr(10) + 'ehlo (250, b''localhost' + Chr(92) + 'nAUTH PLAIN LOGIN'') feats=[(''auth'', '' PLAIN LOGIN'')]' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('554 Service unavailable' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'ERR SMTPConnectError (554, b''Service unavailable'')' + Chr(10) + 'sent ');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '500 Command unrecognized' + Chr(13) + '' + Chr(10) + '250 HELO ok' + Chr(13) + '' + Chr(10) + '250 Mail OK' + Chr(13) + '' + Chr(10) + '250 Rcpt OK' + Chr(13) + '' + Chr(10) + '354 Start mail input' + Chr(13) + '' + Chr(10) + '250 Queued' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Ref := Cli.SendMail('a@x.org', ['b@y.org'], 'Subject: hi' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'body' + Chr(13) + '' + Chr(10) + '', [], []);
      AddLog('sendmail ' + RefusedRepr(Ref));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'sendmail {}' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a68656c6f206d79686f73742e6578616d706c652e636f6d0d0a6d61696c2046524f4d3a3c6140782e6f72673e0d0a7263707420544f3a3c6240792e6f72673e0d0a646174610d0a5375626a6563743a2068690d0a0d0a626f64790d0a2e0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '334 ' + Chr(13) + '' + Chr(10) + '235 Authentication successful' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('login ' + ReplyRepr(Cli.Login('bob', 'secret')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'login (235, b''Authentication successful'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a41555448204352414d2d4d44350d0a596d39694944566a4f4752694d444e6d4d44526a5a574d775a6a517a596d4e694d4459774d44497a4f5445304d546b770d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '334 VXNlcm5hbWU6' + Chr(13) + '' + Chr(10) + '334 UGFzc3dvcmQ6' + Chr(13) + '' + Chr(10) + '235 Authentication successful' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('login ' + ReplyRepr(Cli.Login('bob', 'secret')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'login (235, b''Authentication successful'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a41555448204352414d2d4d44350d0a596d3969494451354d474d7a5a474a695a4463774e324a6b5a546b305a5756695932526a4e54466b5a6a6b32597a4e6a0d0a596d3969494441325a44566d596d55335a5745335a6a4579596a63334e7a59794e54466a4f5751324e325269597a41330d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-mh' + Chr(13) + '' + Chr(10) + '250-AUTH CRAM-MD5 PLAIN' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '334 PDE4OTY0LjEyOTk3MTI3NjFAbWFpbC5leGFtcGxlPg==' + Chr(13) + '' + Chr(10) + '235 ok' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('login ' + ReplyRepr(Cli.Login('bob', 'secret')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''mh' + Chr(92) + 'nAUTH CRAM-MD5 PLAIN' + Chr(92) + 'nHELP'') feats=[(''auth'', '' CRAM-MD5 PLAIN''), (''help'', '''')]' + Chr(10) + 'login (235, b''ok'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a41555448204352414d2d4d44350d0a596d396949474d354f444978595449794e5752694e7a55794e6d4a6a5a6d59314e6d51784e574a6b4f54426c4f4451790d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-mh' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('login ' + ReplyRepr(Cli.Login('bob', 'secret')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''mh' + Chr(92) + 'nHELP'') feats=[(''help'', '''')]' + Chr(10) + 'ERR SMTPNotSupportedError SMTP AUTH extension not supported by server.' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '250 Sender OK' + Chr(13) + '' + Chr(10) + '251 User not local; will forward' + Chr(13) + '' + Chr(10) + '550 Mailbox unavailable' + Chr(13) + '' + Chr(10) + '250 Rcpt OK' + Chr(13) + '' + Chr(10) + '354 End data with <CR><LF>.<CR><LF>' + Chr(13) + '' + Chr(10) + '250 Message accepted' + Chr(13) + '' + Chr(10) + '221 Bye' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Ref := Cli.SendMail('me@my.org', ['one@one.org','three@three.org','two@two.org'], 'From: me@my.org' + Chr(13) + '' + Chr(10) + 'Subject: test' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '', [], []);
      AddLog('sendmail ' + RefusedRepr(Ref));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('quit ' + ReplyRepr(Cli.Quit));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'sendmail {''three@three.org'': (550, b''Mailbox unavailable'')}' + Chr(10) + 'quit (221, b''Bye'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a6d61696c2046524f4d3a3c6d65406d792e6f72673e2073697a653d34310d0a7263707420544f3a3c6f6e65406f6e652e6f72673e0d0a7263707420544f3a3c74687265654074687265652e6f72673e0d0a7263707420544f3a3c74776f4074776f2e6f72673e0d0a646174610d0a46726f6d3a206d65406d792e6f72670d0a5375626a6563743a20746573740d0a0d0a68656c6c6f0d0a2e0d0a717569740d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '550 Sender rejected' + Chr(13) + '' + Chr(10) + '250 RSET ok' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Ref := Cli.SendMail('bad@x.org', ['b@y.org'], 'hi' + Chr(13) + '' + Chr(10) + '', [], []);
      AddLog('sendmail ' + RefusedRepr(Ref));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'ERR SMTPSenderRefused (550, b''Sender rejected'', ''bad@x.org'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a6d61696c2046524f4d3a3c62616440782e6f72673e2073697a653d340d0a727365740d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '550 No such user' + Chr(13) + '' + Chr(10) + '550 No such user2' + Chr(13) + '' + Chr(10) + '250 RSET ok' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Ref := Cli.SendMail('me@my.org', ['gone1@y.org','gone2@y.org'], 'hi' + Chr(13) + '' + Chr(10) + '', [], []);
      AddLog('sendmail ' + RefusedRepr(Ref));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'ERR SMTPRecipientsRefused {''gone1@y.org'': (550, b''No such user''), ''gone2@y.org'': (550, b''No such user2'')}' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a6d61696c2046524f4d3a3c6d65406d792e6f72673e2073697a653d340d0a7263707420544f3a3c676f6e653140792e6f72673e0d0a7263707420544f3a3c676f6e653240792e6f72673e0d0a727365740d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '354 Go ahead' + Chr(13) + '' + Chr(10) + '250 Queued' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('data ' + ReplyRepr(Cli.Data(StrToBytesS2(SmtpFixEols('.leading dot' + Chr(10) + 'second line' + Chr(13) + '' + Chr(10) + 'third' + Chr(13) + 'fourth' + Chr(10) + '')))));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'ERR SMTPDataError (250, b''OK'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a646174610d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-mh' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '252 Send some mail, I''ll send it myself' + Chr(13) + '' + Chr(10) + '252 Cannot VRFY, but will accept message' + Chr(13) + '' + Chr(10) + '214 Help text' + Chr(13) + '' + Chr(10) + '250 Reset OK' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('verify ' + ReplyRepr(Cli.Verify('Bob <bob@x.org>')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('expn ' + ReplyRepr(Cli.Expn('staff')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('help ' + BytesReprOf(Cli.Help('')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('rset ' + ReplyRepr(Cli.Rset));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''mh' + Chr(92) + 'nHELP'') feats=[(''help'', '''')]' + Chr(10) + 'verify (252, b"Send some mail, I''ll send it myself")' + Chr(10) + 'expn (252, b''Cannot VRFY, but will accept message'')' + Chr(10) + 'help b''Help text''' + Chr(10) + 'rset (250, b''Reset OK'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a7672667920626f6240782e6f72670d0a6578706e2073746166660d0a68656c700d0a727365740d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '250 OK' + Chr(13) + '' + Chr(10) + '354 Go' + Chr(13) + '' + Chr(10) + '250 Queued' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Ref := Cli.SendMessage('From: Alice <alice@x.org>' + Chr(13) + '' + Chr(10) + 'To: bob@y.org, Carol <carol@y.org>' + Chr(13) + '' + Chr(10) + 'Cc: dave@y.org' + Chr(13) + '' + Chr(10) + 'Bcc: hidden@y.org' + Chr(13) + '' + Chr(10) + 'Subject: Hi' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'Body text' + Chr(13) + '' + Chr(10) + '', '', nil);
      AddLog('sendmsg ' + RefusedRepr(Ref));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'ERR SMTPServerDisconnected Connection unexpectedly closed' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a6d61696c2046524f4d3a3c616c69636540782e6f72673e2073697a653d3130350d0a7263707420544f3a3c626f6240792e6f72673e0d0a7263707420544f3a3c6361726f6c40792e6f72673e0d0a7263707420544f3a3c68696464656e40792e6f72673e0d0a7263707420544f3a3c6461766540792e6f72673e0d0a646174610d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-myhost.example.com greets' + Chr(13) + '' + Chr(10) + '250-AUTH PLAIN LOGIN CRAM-MD5' + Chr(13) + '' + Chr(10) + '250-SIZE 35882577' + Chr(13) + '' + Chr(10) + '250-8BITMIME' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '334 ' + Chr(13) + '' + Chr(10) + '535 Authentication credentials invalid' + Chr(13) + '' + Chr(10) + '334 ' + Chr(13) + '' + Chr(10) + '535 Authentication credentials invalid' + Chr(13) + '' + Chr(10) + '334 ' + Chr(13) + '' + Chr(10) + '535 Authentication credentials invalid' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('login ' + ReplyRepr(Cli.Login('bob', 'wrong')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''myhost.example.com greets' + Chr(92) + 'nAUTH PLAIN LOGIN CRAM-MD5' + Chr(92) + 'nSIZE 35882577' + Chr(92) + 'n8BITMIME' + Chr(92) + 'nHELP'') feats=[(''8bitmime'', ''''), (''auth'', '' PLAIN LOGIN CRAM-MD5''), (''help'', ''''), (''size'', ''35882577'')]' + Chr(10) + 'ERR SMTPAuthenticationError (535, b''Authentication credentials invalid'')' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a41555448204352414d2d4d44350d0a596d396949444e6c597a41304d5751334d5751784d474d794e6a4a6b4f444d784e6a4d785a474d79597a4a695a54557a0d0a4155544820504c41494e2041474a7659674233636d39755a773d3d0d0a41474a7659674233636d39755a773d3d0d0a41555448204c4f47494e20596d39690d0a64334a76626d633d0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Cli.PutCmd('bad' + Chr(10) + 'cmd');
      AddLog('putcmd ok');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ERR ValueError command and arguments contain prohibited newline characters: bad' + Chr(92) + 'ncmd' + Chr(10) + 'sent ');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '250-mh' + Chr(13) + '' + Chr(10) + '250-AUTH=LOGIN PLAIN' + Chr(13) + '' + Chr(10) + '250 HELP' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ehlo (250, b''mh' + Chr(92) + 'nAUTH=LOGIN PLAIN' + Chr(92) + 'nHELP'') feats=[(''auth'', '' LOGIN PLAIN''), (''help'', '''')]' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220-line one' + Chr(13) + '' + Chr(10) + '220-line two' + Chr(13) + '' + Chr(10) + '220 ready' + Chr(13) + '' + Chr(10) + '250 helo ok' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('helo ' + ReplyRepr(Cli.Helo));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''line one' + Chr(92) + 'nline two' + Chr(92) + 'nready''' + Chr(10) + 'helo (250, b''helo ok'')' + Chr(10) + 'sent 68656c6f206d79686f73742e6578616d706c652e636f6d0d0a');
  Acc := '';
    Ctrl := TStringStream.Create('220 ready' + Chr(13) + '' + Chr(10) + '');
    SentStream := TStringStream.Create('');
    Cli := TSMTPClient.Create(TRecStream.Create(Ctrl, SentStream), 'myhost.example.com');
    try
      R := Cli.ConnectWelcome;
      AddLog('welcome ' + IntToStr(R.Code) + ' ' + BytesReprOf(R.Msg));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      R := Cli.Ehlo;
      AddLog('ehlo ' + ReplyRepr(R) + ' feats=' + FeaturesRepr(Cli));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrToBytesS2(SentStream.DataString)));
    Cli.Close;
    Cli.Free;
    Ctrl.Free;
    SentStream.Free;
  Chk(Acc, 'welcome 220 b''ready''' + Chr(10) + 'ERR SMTPServerDisconnected Connection unexpectedly closed' + Chr(10) + 'sent 65686c6f206d79686f73742e6578616d706c652e636f6d0d0a');
  Acc := '';
  RunGoldens;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
