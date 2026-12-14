unit Smtplib;

{ Smtplib - Pascal port of CPython 3.12 Lib/smtplib.py
  (SMTP client, sans TLS/LMTP) over an injected control
  TStream: the role of CPython's sock.makefile('rb').

  Deviations:
  - No socket creation (connect() to a host) and no
    STARTTLS/SMTP_SSL (TLS backend): construct over a
    connected stream and call ConnectWelcome; starttls
    raises ESMTPNotSupportedError after the STARTTLS
    exchange would have completed.
  - LMTP is not ported.
  - send_message() transmits the caller's raw message
    text with Bcc/Resent-Bcc header blocks removed and
    EOLs normalized, instead of CPython's parse and
    BytesGenerator reserialization (formatting of other
    headers is preserved verbatim).
  - The default local hostname is the libc gethostname()
    value (or '[127.0.0.1]' when it contains no dot);
    no DNS resolution is attempted.
  - Debug output goes to stderr without CPython's
    timestamp prefix at level > 1 (level 1 output matches).
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StringX, Re;

type
  ESMTPException = class(Exception);
  ESMTPNotSupportedError = class(ESMTPException);
  ESMTPServerDisconnected = class(ESMTPException);
  ESMTPResponseException = class(ESMTPException)
  public
    SmtpCode: Integer;
    SmtpError: string;
    constructor Create(Code: Integer;
      const Msg: string);
  end;
  ESMTPSenderRefused = class(ESMTPResponseException)
  public
    Sender: string;
    constructor Create(Code: Integer;
      const Msg, ASender: string);
  end;
  ESMTPRecipientsRefused = class(ESMTPException)
  public
    RecipKeys: TStringArray;
    RecipCodes: array of Integer;
    RecipMsgs: TStringArray;
    constructor Create(const Keys, Msgs: TStringArray;
      const Codes: array of Integer);
  end;
  ESMTPDataError = class(ESMTPResponseException);
  ESMTPConnectError = class(ESMTPResponseException);
  ESMTPHeloError = class(ESMTPResponseException);
  ESMTPAuthenticationError = class(ESMTPResponseException);
  ESMTPValueError = class(Exception);

const
  SMTP_PORT = 25;
  SMTP_SSL_PORT = 465;
  SmtpMaxLine = 8192;
  SmtpMaxChallenge = 5;

type
  TSmtpReply = record
    Code: Integer;
    Msg: string;
  end;

function SmtpQuoteAddr(const AddrString: string): string;
function SmtpAddrOnly(const AddrString: string): string;
function SmtpQuotedata(const Data: string): string;
function SmtpQuotePeriods(const Data: string): string;
function SmtpFixEols(const Data: string): string;
function ParseAddrSmtp(const S: string;
  out DisplayName, Addr: string): Boolean;

type
  TAuthResult = record
    Has: Boolean;
    Resp: string;
  end;
  TAuthObject = function(const Challenge: TByteArray;
    HasChallenge: Boolean;
    out Resp: string): Boolean of object;

  TSmtpRefused = record
    Keys: TStringArray;
    Codes: array of Integer;
    Msgs: TStringArray;
  end;

  TSMTPClient = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FEof: Boolean;
    FDebug: Integer;
    FLocalHostname: string;
    FHeloResp: string;
    FEhloResp: string;
    FHasHelo: Boolean;
    FHasEhlo: Boolean;
    FDoesEsmtp: Boolean;
    FFeatureKeys: TStringArray;
    FFeatureVals: TStringArray;
    FCommandEncoding: string;
    FAuthCount: Integer;
    FUser, FPassword: string;
    FClosed: Boolean;
    function FillOnce: Boolean;
    function ReadRawLine(MaxLen: Integer): string;
    procedure WriteAll(const Data: TByteArray);
    procedure SendLine(const S: string);
    procedure DebugReplyLine(const Line: string);
    function FeatureGet(const Name: string;
      out Val: string): Boolean;
    procedure SetFeature(const K, V: string);
    procedure AddFeatureAuth(const Params: string);
    function AuthPlain(const Challenge: TByteArray;
      HasChallenge: Boolean;
      out Resp: string): Boolean;
    function AuthLogin(const Challenge: TByteArray;
      HasChallenge: Boolean;
      out Resp: string): Boolean;
    function AuthCramMd5(const Challenge: TByteArray;
      HasChallenge: Boolean;
      out Resp: string): Boolean;
  public
    constructor Create(Stream: TStream;
      const LocalHostname: string = '');
    destructor Destroy; override;
    property LocalHostname: string read FLocalHostname;
    property HeloResp: string read FHeloResp;
    property EhloResp: string read FEhloResp;
    property DoesEsmtp: Boolean read FDoesEsmtp;
    property DebugLevel: Integer read FDebug;
    procedure SetDebuglevel(Level: Integer);
    function ConnectWelcome: TSmtpReply;
    procedure PutCmd(const Cmd: string;
      const Args: string = '');
    function GetReply: TSmtpReply;
    function Docmd(const Cmd: string;
      const Args: string = ''): TSmtpReply;
    function Helo(const Name: string = ''): TSmtpReply;
    function Ehlo(const Name: string = ''): TSmtpReply;
    function HasExtn(const Opt: string): Boolean;
    function FeatureValue(const Opt: string;
      out Val: string): Boolean;
    function FeaturesRepr: string;
    procedure EhloOrHeloIfNeeded;
    function Help(const Args: string = ''): string;
    function Rset: TSmtpReply;
    procedure RsetQuiet;
    function Noop: TSmtpReply;
    function Mail(const Sender: string;
      const Options: TStringArray = nil): TSmtpReply;
    function Rcpt(const Recip: string;
      const Options: TStringArray = nil): TSmtpReply;
    function Data(const Msg: TByteArray): TSmtpReply;
    function Verify(const Address: string): TSmtpReply;
    function Expn(const Address: string): TSmtpReply;
    function Auth(const Mechanism: string;
      AuthObj: TAuthObject;
      InitialResponseOk: Boolean = True): TSmtpReply;
    function Login(const User, Password: string;
      InitialResponseOk: Boolean = True): TSmtpReply;
    function StartTls: TSmtpReply;
    function SendMail(const FromAddr: string;
      const ToAddrs: TStringArray;
      const Msg: string;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused;
    function SendMessage(const RawMsg: string;
      const FromAddr: string = '';
      const ToAddrs: TStringArray = nil;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused;
    function Quit: TSmtpReply;
    procedure Close;
    procedure CloseWithQuit;
  end;

implementation

uses
  Codecs, HashLib, Email;

{$IFDEF UNIX}
function libc_gethostname_h(Name: PChar;
  Len: Integer): Integer; cdecl;
  external 'c' name 'gethostname';
{$ENDIF}

{ ---- byte/string helpers ---- }

function StrToBytesS(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrS(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function BytesReprSmtp(const B: string): string;
var
  I, V: Integer;
  Q: Char;
  HasSq, HasDq: Boolean;
begin
  HasSq := False;
  HasDq := False;
  for I := 1 to System.Length(B) do
  begin
    if B[I] = Chr(39) then
      HasSq := True;
    if B[I] = '"' then
      HasDq := True;
  end;
  if HasSq and (not HasDq) then
    Q := '"'
  else
    Q := Chr(39);
  Result := 'b' + Q;
  for I := 1 to System.Length(B) do
  begin
    V := Byte(B[I]);
    if V = Byte(Q) then
      Result := Result + '\' + Q
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Format('\x%02x', [V]);
  end;
  Result := Result + Q;
end;

function FixEolsStr(const Data: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= System.Length(Data) do
  begin
    if Data[I] = #13 then
    begin
      Result := Result + #13#10;
      if (I < System.Length(Data)) and
        (Data[I + 1] = #10) then
        Inc(I);
    end
    else if Data[I] = #10 then
      Result := Result + #13#10
    else
      Result := Result + Data[I];
    Inc(I);
  end;
end;

function SmtpFixEols(const Data: string): string;
begin
  Result := FixEolsStr(Data);
end;

function SmtpQuotedata(const Data: string): string;
var
  Fixed: string;
  I: Integer;
  Bol: Boolean;
begin
  Fixed := FixEolsStr(Data);
  Result := '';
  Bol := True;
  for I := 1 to System.Length(Fixed) do
  begin
    if Bol and (Fixed[I] = '.') then
      Result := Result + '.';
    Result := Result + Fixed[I];
    Bol := Fixed[I] = #10;
  end;
end;

function SmtpQuotePeriods(const Data: string): string;
var
  I: Integer;
  Bol: Boolean;
begin
  Result := '';
  Bol := True;
  for I := 1 to System.Length(Data) do
  begin
    if Bol and (Data[I] = '.') then
      Result := Result + '.';
    Result := Result + Data[I];
    Bol := Data[I] = #10;
  end;
end;

{ ---- exceptions ---- }

constructor ESMTPResponseException.Create(Code: Integer;
  const Msg: string);
begin
  inherited Create('');
  SmtpCode := Code;
  SmtpError := Msg;
  Message := Format('(%d, %s)', [Code, BytesReprSmtp(Msg)]);
end;

constructor ESMTPSenderRefused.Create(Code: Integer;
  const Msg, ASender: string);
begin
  inherited Create(Code, Msg);
  Sender := ASender;
  Message := Format('(%d, %s, %s)',
    [Code, BytesReprSmtp(Msg), PythonReprStr(ASender)]);
end;

function RecipientsRepr(const Keys, Msgs: TStringArray;
  const Codes: array of Integer): string;
var
  I: Integer;
begin
  Result := '{';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(Keys[I]) + ': (' +
      IntToStr(Codes[I]) + ', ' + BytesReprSmtp(Msgs[I]) + ')';
  end;
  Result := Result + '}';
end;

constructor ESMTPRecipientsRefused.Create(
  const Keys, Msgs: TStringArray;
  const Codes: array of Integer);
var
  I: Integer;
begin
  inherited Create('');
  RecipKeys := System.Copy(Keys);
  RecipMsgs := System.Copy(Msgs);
  SetLength(RecipCodes, System.Length(Codes));
  for I := 0 to High(Codes) do
    RecipCodes[I] := Codes[I];
  Message := RecipientsRepr(Keys, Msgs, Codes);
end;

{ ---- address parsing (email.utils.parseaddr subset) ---- }

function TrimWsS(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9, #13, #10]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #13, #10]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function ParseAddrSmtp(const S: string;
  out DisplayName, Addr: string): Boolean;
var
  T: string;
  Lt, Gt: Integer;
  Inner: string;
begin
  Result := False;
  DisplayName := '';
  Addr := '';
  T := TrimWsS(S);
  if T = '' then
    Exit;
  Lt := Pos('<', T);
  if Lt > 0 then
  begin
    Gt := Pos('>', Copy(T, Lt + 1,
      System.Length(T) - Lt)) + Lt;
    if Gt <= Lt then
      Exit;
    Inner := TrimWsS(Copy(T, Lt + 1, Gt - Lt - 1));
    DisplayName := TrimWsS(Copy(T, 1, Lt - 1));
    { strip surrounding quotes from display name }
    if (System.Length(DisplayName) >= 2) and
      (DisplayName[1] = '"') and
      (DisplayName[System.Length(DisplayName)] = '"') then
    begin
      DisplayName := Copy(DisplayName, 2,
        System.Length(DisplayName) - 2);
      { unescape backslash pairs }
      Addr := Inner;
      Result := True;
      Exit;
    end;
    { comments in display name: crude strip of (...) groups }
    Addr := Inner;
    Result := True;
    Exit;
  end;
  { bare addr (possibly with trailing comment) }
  Addr := T;
  Result := True;
  { validate roughly: must contain '@' or be a single token }
  if (Pos(' ', Addr) > 0) and (Pos('@', Addr) = 0) then
    Result := False;
end;

function SmtpQuoteAddr(const AddrString: string): string;
var
  Disp, Addr: string;
begin
  if ParseAddrSmtp(AddrString, Disp, Addr) and
    not ((Disp = '') and (Addr = '')) then
    Exit('<' + Addr + '>');
  if Copy(TrimWsS(AddrString), 1, 1) = '<' then
    Exit(AddrString);
  Result := '<' + AddrString + '>';
end;

function SmtpAddrOnly(const AddrString: string): string;
var
  Disp, Addr: string;
begin
  if ParseAddrSmtp(AddrString, Disp, Addr) and
    not ((Disp = '') and (Addr = '')) then
    Exit(Addr);
  Result := AddrString;
end;

{ ---- client ---- }

constructor TSMTPClient.Create(Stream: TStream;
  const LocalHostname: string = '');
var
  HN: string;
  Buf: array[0..255] of Char;
begin
  inherited Create;
  FStream := Stream;
  FBuf := nil;
  FHead := 0;
  FEof := False;
  FDebug := 0;
  FHeloResp := '';
  FEhloResp := '';
  FHasHelo := False;
  FHasEhlo := False;
  FDoesEsmtp := False;
  FFeatureKeys := nil;
  FFeatureVals := nil;
  FCommandEncoding := 'ascii';
  FAuthCount := 0;
  FUser := '';
  FPassword := '';
  FClosed := False;
  if LocalHostname <> '' then
    FLocalHostname := LocalHostname
  else
  begin
    {$IFDEF UNIX}
    if libc_gethostname_h(@Buf[0], System.Length(Buf)) = 0 then
      HN := StrPas(@Buf[0])
    else
      HN := '';
    {$ELSE}
    HN := GetEnvironmentVariable('COMPUTERNAME');
    {$ENDIF}
    if Pos('.', HN) > 0 then
      FLocalHostname := HN
    else
      FLocalHostname := '[127.0.0.1]';
  end;
end;

destructor TSMTPClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TSMTPClient.SetDebuglevel(Level: Integer);
begin
  FDebug := Level;
end;

function TSMTPClient.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N, AvailNow: Integer;
begin
  Result := False;
  if FEof then
    Exit;
  if FHead > 0 then
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow > 0 then
      Move(FBuf[FHead], FBuf[0], AvailNow);
    SetLength(FBuf, AvailNow);
    FHead := 0;
  end;
  SetLength(Tmp, 8192);
  N := FStream.Read(Tmp[0], 8192);
  if N <= 0 then
  begin
    FEof := True;
    Exit;
  end;
  SetLength(FBuf, System.Length(FBuf) + N);
  Move(Tmp[0], FBuf[System.Length(FBuf) - N], N);
  Result := True;
end;

function TSMTPClient.ReadRawLine(MaxLen: Integer): string;
var
  Out: TByteArray;
  AvailNow, Take, I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := '';
  Out := nil;
  if MaxLen = 0 then
    Exit('');
  while True do
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow = 0 then
      if not FillOnce then
        Break;
    AvailNow := System.Length(FBuf) - FHead;
    ScanEnd := System.Length(FBuf);
    if (MaxLen > 0) and
      (FHead + (MaxLen - System.Length(Out)) < ScanEnd) then
      ScanEnd := FHead + (MaxLen - System.Length(Out));
    Found := False;
    I := FHead;
    while I < ScanEnd do
    begin
      if FBuf[I] = 10 then
      begin
        Inc(I);
        Found := True;
        Break;
      end;
      Inc(I);
    end;
    Take := I - FHead;
    if Take > 0 then
    begin
      SetLength(Out, System.Length(Out) + Take);
      Move(FBuf[FHead], Out[System.Length(Out) - Take], Take);
      Inc(FHead, Take);
    end;
    if Found then
      Break;
    if (MaxLen > 0) and
      (System.Length(Out) >= MaxLen) then
      Break;
  end;
  Result := BytesToStrS(Out);
end;

procedure TSMTPClient.WriteAll(const Data: TByteArray);
begin
  if System.Length(Data) > 0 then
    FStream.Write(Data[0], System.Length(Data));
end;

procedure TSMTPClient.DebugReplyLine(const Line: string);
begin
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, 'reply: ', BytesReprSmtp(Line));
    Flush(ErrOutput);
  end;
end;

procedure TSMTPClient.SendLine(const S: string);
var
  DBytes: TByteArray;
begin
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, 'send: ', BytesReprSmtp(S));
    Flush(ErrOutput);
  end;
  if FStream = nil then
    raise ESMTPServerDisconnected.Create(
      'please run connect() first');
  DBytes := CodecEncodeText(S, FCommandEncoding);
  try
    WriteAll(DBytes);
  except
    on E: Exception do
    begin
      Close;
      raise ESMTPServerDisconnected.Create(
        'Server not connected');
    end;
  end;
end;

procedure TSMTPClient.PutCmd(const Cmd: string;
  const Args: string = '');
var
  S, Esc: string;
  I: Integer;
begin
  if Args = '' then
    S := Cmd
  else
    S := Cmd + ' ' + Args;
  if (Pos(#13, S) > 0) or (Pos(#10, S) > 0) then
  begin
    Esc := '';
    for I := 1 to System.Length(S) do
    begin
      if S[I] = #10 then
        Esc := Esc + '\' + 'n'
      else if S[I] = #13 then
        Esc := Esc + '\' + 'r'
      else
        Esc := Esc + S[I];
    end;
    raise ESMTPValueError.Create(Format(
      'command and arguments contain prohibited newline characters: %s',
      [Esc]));
  end;
  SendLine(S + #13#10);
end;

function ParseReplyCode(const S: string;
  out Code: Integer): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: Integer;
begin
  Result := False;
  Code := -1;
  T := S;
  I := 1;
  Neg := False;
  if (System.Length(T) > 0) and
    ((T[1] = '+') or (T[1] = '-')) then
  begin
    Neg := T[1] = '-';
    I := 2;
  end;
  if I > System.Length(T) then
    Exit;
  Acc := 0;
  while I <= System.Length(T) do
  begin
    if (T[I] < '0') or (T[I] > '9') then
      Exit;
    Acc := Acc * 10 + (Ord(T[I]) - 48);
    Inc(I);
  end;
  if Neg then
    Code := -Acc
  else
    Code := Acc;
  Result := True;
end;

function StripRespLine(const Line: string): string;
var
  Rest: string;
  A, B: Integer;
begin
  if System.Length(Line) > 4 then
    Rest := Copy(Line, 5, System.Length(Line) - 4)
  else
    Rest := '';
  A := 1;
  B := System.Length(Rest);
  while (A <= B) and
    (Rest[A] in [' ', #9, #13, #10]) do
    Inc(A);
  while (B >= A) and
    (Rest[B] in [' ', #9, #13, #10]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(Rest, A, B - A + 1);
end;

function TSMTPClient.GetReply: TSmtpReply;
var
  Resp: TStringArray;
  Line, CodeStr: string;
  ErrCode: Integer;
  I: Integer;
begin
  Resp := nil;
  ErrCode := -1;
  while True do
  begin
    Line := '';
    try
      Line := ReadRawLine(SmtpMaxLine + 1);
    except
      on E: Exception do
      begin
        Close;
        raise ESMTPServerDisconnected.Create(
          'Connection unexpectedly closed: ' + E.Message);
      end;
    end;
    if Line = '' then
    begin
      Close;
      raise ESMTPServerDisconnected.Create(
        'Connection unexpectedly closed');
    end;
    DebugReplyLine(Line);
    if System.Length(Line) > SmtpMaxLine then
    begin
      Close;
      raise ESMTPResponseException.Create(
        500, 'Line too long.');
    end;
    SetLength(Resp, System.Length(Resp) + 1);
    Resp[High(Resp)] := StripRespLine(Line);
    if System.Length(Line) >= 3 then
      CodeStr := Copy(Line, 1, 3)
    else
      CodeStr := Line;
    if not ParseReplyCode(CodeStr, ErrCode) then
    begin
      ErrCode := -1;
      Break;
    end;
    if (System.Length(Line) < 4) or (Line[4] <> '-') then
      Break;
  end;
  Result.Code := ErrCode;
  Result.Msg := '';
  for I := 0 to High(Resp) do
  begin
    if I > 0 then
      Result.Msg := Result.Msg + #10;
    Result.Msg := Result.Msg + Resp[I];
  end;
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, Format(
      'reply: retcode (%d); Msg: %s',
      [ErrCode, BytesReprSmtp(Result.Msg)]));
    Flush(ErrOutput);
  end;
end;

function TSMTPClient.Docmd(const Cmd: string;
  const Args: string = ''): TSmtpReply;
begin
  PutCmd(Cmd, Args);
  Result := GetReply;
end;

function TSMTPClient.ConnectWelcome: TSmtpReply;
begin
  Result := GetReply;
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, 'connect: ', BytesReprSmtp(Result.Msg));
    Flush(ErrOutput);
  end;
  if Result.Code <> 220 then
  begin
    Close;
    raise ESMTPConnectError.Create(Result.Code, Result.Msg);
  end;
end;

function TSMTPClient.Helo(const Name: string = ''): TSmtpReply;
var
  N: string;
begin
  if Name <> '' then
    N := Name
  else
    N := FLocalHostname;
  PutCmd('helo', N);
  Result := GetReply;
  FHeloResp := Result.Msg;
  FHasHelo := True;
end;

function LowerAsciiS(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

procedure TSMTPClient.SetFeature(const K, V: string);
var
  I: Integer;
  LK: string;
begin
  LK := LowerAsciiS(K);
  for I := 0 to High(FFeatureKeys) do
    if FFeatureKeys[I] = LK then
    begin
      FFeatureVals[I] := V;
      Exit;
    end;
  SetLength(FFeatureKeys, System.Length(FFeatureKeys) + 1);
  SetLength(FFeatureVals, System.Length(FFeatureVals) + 1);
  FFeatureKeys[High(FFeatureKeys)] := LK;
  FFeatureVals[High(FFeatureVals)] := V;
end;

procedure TSMTPClient.AddFeatureAuth(const Params: string);
var
  Old: string;
begin
  if not FeatureGet('auth', Old) then
    Old := '';
  SetFeature('auth', Old + ' ' + Params);
end;

function TSMTPClient.FeatureGet(const Name: string;
  out Val: string): Boolean;
var
  I: Integer;
  LK: string;
begin
  LK := LowerAsciiS(Name);
  Result := False;
  Val := '';
  for I := 0 to High(FFeatureKeys) do
    if FFeatureKeys[I] = LK then
    begin
      Val := FFeatureVals[I];
      Exit(True);
    end;
end;

function TSMTPClient.FeatureValue(const Opt: string;
  out Val: string): Boolean;
begin
  Result := FeatureGet(Opt, Val);
end;

function TSMTPClient.FeaturesRepr: string;
var
  Keys: TStringArray;
  I, J: Integer;
  Tmp, V: string;
begin
  Keys := System.Copy(FFeatureKeys);
  for I := 1 to High(Keys) do
  begin
    Tmp := Keys[I];
    J := I - 1;
    while (J >= 0) and (Keys[J] > Tmp) do
    begin
      Keys[J + 1] := Keys[J];
      Dec(J);
    end;
    Keys[J + 1] := Tmp;
  end;
  Result := '[';
  for I := 0 to High(Keys) do
  begin
    FeatureGet(Keys[I], V);
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Keys[I]) +
      ', ' + PythonReprStr(V) + ')';
  end;
  Result := Result + ']';
end;

function TSMTPClient.HasExtn(const Opt: string): Boolean;
var
  V: string;
begin
  Result := FeatureGet(Opt, V);
end;


function TrimWsS2(const S: string): string; forward;
function SplitWsSmtp(const S: string): TStringArray; forward;
function SplitLinesSmtp(const S: string): TStringArray; forward;

function TSMTPClient.Ehlo(const Name: string = ''): TSmtpReply;
var
  N: string;
  Lines: TStringArray;
  I, J, P: Integer;
  Each, Feat, Params, Rest: string;
  IsAuthOld: Boolean;

  function SplitLines(const S: string): TStringArray;
  var
    K: Integer;
    Cur: string;
  begin
    Result := nil;
    Cur := '';
    for K := 1 to System.Length(S) + 1 do
    begin
      if (K > System.Length(S)) or (S[K] = #10) then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end
      else
        Cur := Cur + S[K];
    end;
  end;

begin
  FFeatureKeys := nil;
  FFeatureVals := nil;
  if Name <> '' then
    N := Name
  else
    N := FLocalHostname;
  PutCmd('ehlo', N);
  Result := GetReply;
  if (Result.Code = -1) and (Result.Msg = '') then
  begin
    Close;
    raise ESMTPServerDisconnected.Create(
      'Server not connected');
  end;
  FEhloResp := Result.Msg;
  FHasEhlo := True;
  if Result.Code <> 250 then
    Exit;
  FDoesEsmtp := True;
  Lines := SplitLines(Result.Msg);
  for I := 1 to High(Lines) do
  begin
    Each := Lines[I];
    { OLDSTYLE_AUTH = re.compile(r"auth=(.*)", re.I) matched
      at string start }
    IsAuthOld := False;
    if (System.Length(Each) >= 5) and
      (LowerAsciiS(Copy(Each, 1, 5)) = 'auth=') then
    begin
      AddFeatureAuth(Copy(Each, 6, System.Length(Each) - 5));
      IsAuthOld := True;
    end;
    if IsAuthOld then
      Continue;
    { feature = [A-Za-z0-9][A-Za-z0-9\-]* then optional space }
    J := 1;
    if (J > System.Length(Each)) or
      (not (((Each[J] >= 'A') and (Each[J] <= 'Z')) or
      ((Each[J] >= 'a') and (Each[J] <= 'z')) or
      ((Each[J] >= '0') and (Each[J] <= '9')))) then
      Continue;
    Feat := '';
    while (J <= System.Length(Each)) and
      (((Each[J] >= 'A') and (Each[J] <= 'Z')) or
      ((Each[J] >= 'a') and (Each[J] <= 'z')) or
      ((Each[J] >= '0') and (Each[J] <= '9')) or
      (Each[J] = '-')) do
    begin
      Feat := Feat + Each[J];
      Inc(J);
    end;
    if (J <= System.Length(Each)) and (Each[J] = ' ') then
      Inc(J);
    Rest := Copy(Each, J, System.Length(Each) - J + 1);
    Params := TrimWsS2(Rest);
    if LowerAsciiS(Feat) = 'auth' then
      AddFeatureAuth(Params)
    else
      SetFeature(Feat, Params);
  end;
end;

function TrimWsS2(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

procedure TSMTPClient.EhloOrHeloIfNeeded;
var
  R: TSmtpReply;
begin
  if (not FHasHelo) and (not FHasEhlo) then
  begin
    R := Ehlo;
    if (R.Code < 200) or (R.Code > 299) then
    begin
      R := Helo;
      if (R.Code < 200) or (R.Code > 299) then
        raise ESMTPHeloError.Create(R.Code, R.Msg);
    end;
  end;
end;

function TSMTPClient.Help(const Args: string = ''): string;
begin
  PutCmd('help', Args);
  Result := GetReply.Msg;
end;

function TSMTPClient.Rset: TSmtpReply;
begin
  FCommandEncoding := 'ascii';
  Result := Docmd('rset');
end;

procedure TSMTPClient.RsetQuiet;
begin
  try
    Rset;
  except
    on E: ESMTPServerDisconnected do
      ;
  end;
end;

function TSMTPClient.Noop: TSmtpReply;
begin
  Result := Docmd('noop');
end;

function JoinOptions(const Options: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Options) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + Options[I];
  end;
end;

function TSMTPClient.Mail(const Sender: string;
  const Options: TStringArray = nil): TSmtpReply;
var
  OptionList: string;
  I: Integer;
  IsUtf8: Boolean;
begin
  OptionList := '';
  if (System.Length(Options) > 0) and FDoesEsmtp then
  begin
    IsUtf8 := False;
    for I := 0 to High(Options) do
      if LowerAsciiS(Options[I]) = 'smtputf8' then
        IsUtf8 := True;
    if IsUtf8 then
    begin
      if HasExtn('smtputf8') then
        FCommandEncoding := 'utf-8'
      else
        raise ESMTPNotSupportedError.Create(
          'SMTPUTF8 not supported by server');
    end;
    OptionList := ' ' + JoinOptions(Options);
  end;
  PutCmd('mail', 'FROM:' + SmtpQuoteAddr(Sender) + OptionList);
  Result := GetReply;
end;

function TSMTPClient.Rcpt(const Recip: string;
  const Options: TStringArray = nil): TSmtpReply;
var
  OptionList: string;
begin
  OptionList := '';
  if (System.Length(Options) > 0) and FDoesEsmtp then
    OptionList := ' ' + JoinOptions(Options);
  PutCmd('rcpt', 'TO:' + SmtpQuoteAddr(Recip) + OptionList);
  Result := GetReply;
end;

function TSMTPClient.Data(const Msg: TByteArray): TSmtpReply;
var
  Q: TByteArray;
  QStr: string;
begin
  PutCmd('data');
  Result := GetReply;
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, 'data: ', Result.Code, ' ',
      BytesReprSmtp(Result.Msg));
    Flush(ErrOutput);
  end;
  if Result.Code <> 354 then
    raise ESMTPDataError.Create(Result.Code, Result.Msg);
  QStr := SmtpQuotePeriods(BytesToStrS(Msg));
  if (System.Length(QStr) < 2) or
    (Copy(QStr, System.Length(QStr) - 1, 2) <> #13#10) then
    QStr := QStr + #13#10;
  QStr := QStr + '.' + #13#10;
  Q := StrToBytesS(QStr);
  try
    if FDebug > 0 then
    begin
      WriteLn(ErrOutput, 'send: ', BytesReprSmtp(QStr));
      Flush(ErrOutput);
    end;
    WriteAll(Q);
  except
    on E: Exception do
    begin
      Close;
      raise ESMTPServerDisconnected.Create(
        'Server not connected');
    end;
  end;
  Result := GetReply;
  if FDebug > 0 then
  begin
    WriteLn(ErrOutput, 'data: ', Result.Code, ' ',
      BytesReprSmtp(Result.Msg));
    Flush(ErrOutput);
  end;
end;

function TSMTPClient.Verify(const Address: string): TSmtpReply;
begin
  PutCmd('vrfy', SmtpAddrOnly(Address));
  Result := GetReply;
end;

function TSMTPClient.Expn(const Address: string): TSmtpReply;
begin
  PutCmd('expn', SmtpAddrOnly(Address));
  Result := GetReply;
end;

function EncodeBase64NoEol(const Data: TByteArray): string;
var
  Enc: TByteArray;
  I: Integer;
begin
  Enc := CodecEncodeBytes(Data, 'base64');
  Result := '';
  for I := 0 to High(Enc) do
    if Enc[I] <> 10 then
      Result := Result + Chr(Enc[I]);
end;

function DecodeBase64LooseS(const S: string): TByteArray;
var
  Clean: string;
  I: Integer;
  C: Char;
begin
  Clean := '';
  for I := 1 to System.Length(S) do
  begin
    C := S[I];
    if ((C >= 'A') and (C <= 'Z')) or
      ((C >= 'a') and (C <= 'z')) or
      ((C >= '0') and (C <= '9')) or
      (C = '+') or (C = '/') or (C = '=') then
      Clean := Clean + C;
  end;
  try
    Result := CodecDecodeToBytes(StrToBytesS(Clean),
      'base64', 'strict');
  except
    Result := nil;
  end;
end;

function TSMTPClient.AuthPlain(const Challenge: TByteArray;
  HasChallenge: Boolean;
  out Resp: string): Boolean;
begin
  Resp := Chr(0) + FUser + Chr(0) + FPassword;
  Result := True;
end;

function TSMTPClient.AuthLogin(const Challenge: TByteArray;
  HasChallenge: Boolean;
  out Resp: string): Boolean;
begin
  if (not HasChallenge) or (FAuthCount < 2) then
    Resp := FUser
  else
    Resp := FPassword;
  Result := True;
end;

function TSMTPClient.AuthCramMd5(const Challenge: TByteArray;
  HasChallenge: Boolean;
  out Resp: string): Boolean;
var
  Mac: TByteArray;
  HexStr: string;
  I: Integer;
  H: string = '0123456789abcdef';
begin
  if not HasChallenge then
  begin
    Resp := '';
    Exit(False);
  end;
  Mac := HmacDigest(StrToBytesS(FPassword), Challenge, haMD5);
  HexStr := '';
  for I := 0 to High(Mac) do
    HexStr := HexStr + H[(Mac[I] shr 4) + 1] +
      H[(Mac[I] and 15) + 1];
  Resp := FUser + ' ' + HexStr;
  Result := True;
end;

function TSMTPClient.Auth(const Mechanism: string;
  AuthObj: TAuthObject;
  InitialResponseOk: Boolean = True): TSmtpReply;
var
  Mech: string;
  InitResp: string;
  HasInit: Boolean;
  Encoded: string;
  Challenge: TByteArray;
  RespStr: string;
  HasResp: Boolean;
begin
  Mech := UpperCase(Mechanism);
  HasInit := False;
  InitResp := '';
  if InitialResponseOk then
    HasInit := AuthObj(nil, False, InitResp);
  if HasInit then
  begin
    Encoded := EncodeBase64NoEol(
      StrToBytesS(InitResp));
    Result := Docmd('AUTH', Mech + ' ' + Encoded);
    FAuthCount := 1;
  end
  else
  begin
    Result := Docmd('AUTH', Mech);
    FAuthCount := 0;
  end;
  while Result.Code = 334 do
  begin
    Inc(FAuthCount);
    Challenge := DecodeBase64LooseS(Result.Msg);
    HasResp := AuthObj(Challenge, True, RespStr);
    if not HasResp then
      RespStr := '';
    Encoded := EncodeBase64NoEol(StrToBytesS(RespStr));
    Result := Docmd(Encoded);
    if FAuthCount > SmtpMaxChallenge then
      raise ESMTPException.Create(Format(
        'Server AUTH mechanism infinite loop. Last response: (%d, %s)',
        [Result.Code, BytesReprSmtp(Result.Msg)]));
  end;
  if (Result.Code = 235) or (Result.Code = 503) then
    Exit;
  raise ESMTPAuthenticationError.Create(
    Result.Code, Result.Msg);
end;

function TSMTPClient.Login(const User,
  Password: string;
  InitialResponseOk: Boolean = True): TSmtpReply;
var
  AuthVal: string;
  Advertised: TStringArray;
  I, J: Integer;
  AuthList: TStringArray;
  Preferred: array[0..2] of string = ('CRAM-MD5', 'PLAIN', 'LOGIN');
  Resp: TSmtpReply;
  LastErr: ESMTPAuthenticationError;
  MName: string;
begin
  EhloOrHeloIfNeeded;
  if not HasExtn('auth') then
    raise ESMTPNotSupportedError.Create(
      'SMTP AUTH extension not supported by server.');
  FeatureGet('auth', AuthVal);
  Advertised := SplitWsSmtp(AuthVal);
  AuthList := nil;
  for I := 0 to High(Preferred) do
    for J := 0 to High(Advertised) do
      if UpperCase(Advertised[J]) = Preferred[I] then
      begin
        SetLength(AuthList, System.Length(AuthList) + 1);
        AuthList[High(AuthList)] := Preferred[I];
      end;
  if System.Length(AuthList) = 0 then
    raise ESMTPException.Create(
      'No suitable authentication method found.');
  FUser := User;
  FPassword := Password;
  LastErr := nil;
  for I := 0 to High(AuthList) do
  begin
    MName := AuthList[I];
    try
      if MName = 'CRAM-MD5' then
        Resp := Auth(MName, @AuthCramMd5, InitialResponseOk)
      else if MName = 'PLAIN' then
        Resp := Auth(MName, @AuthPlain, InitialResponseOk)
      else
        Resp := Auth(MName, @AuthLogin, InitialResponseOk);
      if (Resp.Code = 235) or (Resp.Code = 503) then
        Exit(Resp);
    except
      on E: ESMTPAuthenticationError do
      begin
        if LastErr <> nil then
          LastErr.Free;
        LastErr := ESMTPAuthenticationError.Create(
          E.SmtpCode, E.SmtpError);
      end;
    end;
  end;
  if LastErr <> nil then
  begin
    Result.Code := LastErr.SmtpCode;
    Result.Msg := LastErr.SmtpError;
    LastErr.Free;
    raise ESMTPAuthenticationError.Create(
      Result.Code, Result.Msg);
  end;
  Result.Code := 235;
  Result.Msg := '';
end;

function SplitWsSmtp(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] in [' ', #9]) then
    begin
      if Cur <> '' then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else
      Cur := Cur + S[I];
  end;
end;

function TSMTPClient.StartTls: TSmtpReply;
begin
  EhloOrHeloIfNeeded;
  if not HasExtn('starttls') then
    raise ESMTPNotSupportedError.Create(
      'STARTTLS extension not supported by server.');
  Result := Docmd('STARTTLS');
  if Result.Code = 220 then
    raise ESMTPNotSupportedError.Create(
      'starttls requires TLS backend (not ported)');
  raise ESMTPResponseException.Create(
    Result.Code, Result.Msg);
end;


function TSMTPClient.SendMail(const FromAddr: string;
  const ToAddrs: TStringArray;
  const Msg: string;
  const MailOptions: TStringArray = nil;
  const RcptOptions: TStringArray = nil): TSmtpRefused;
var
  MsgBytes: TByteArray;
  EsmtpOpts: TStringArray;
  R: TSmtpReply;
  I: Integer;
  Refused: TSmtpRefused;
  RefKeys: TStringArray;
  RefCodes: array of Integer;
  RefMsgs: TStringArray;
begin
  EhloOrHeloIfNeeded;
  MsgBytes := CodecEncodeText(SmtpFixEols(Msg), 'ascii');
  EsmtpOpts := nil;
  if FDoesEsmtp then
  begin
    if HasExtn('size') then
    begin
      SetLength(EsmtpOpts, System.Length(EsmtpOpts) + 1);
      EsmtpOpts[High(EsmtpOpts)] :=
        Format('size=%d', [System.Length(MsgBytes)]);
    end;
    for I := 0 to High(MailOptions) do
    begin
      SetLength(EsmtpOpts, System.Length(EsmtpOpts) + 1);
      EsmtpOpts[High(EsmtpOpts)] := MailOptions[I];
    end;
  end;
  R := Mail(FromAddr, EsmtpOpts);
  if R.Code <> 250 then
  begin
    if R.Code = 421 then
      Close
    else
      RsetQuiet;
    raise ESMTPSenderRefused.Create(
      R.Code, R.Msg, FromAddr);
  end;
  RefKeys := nil;
  RefCodes := nil;
  RefMsgs := nil;
  for I := 0 to High(ToAddrs) do
  begin
    R := Rcpt(ToAddrs[I], RcptOptions);
    if (R.Code <> 250) and (R.Code <> 251) then
    begin
      SetLength(RefKeys, System.Length(RefKeys) + 1);
      SetLength(RefCodes, System.Length(RefCodes) + 1);
      SetLength(RefMsgs, System.Length(RefMsgs) + 1);
      RefKeys[High(RefKeys)] := ToAddrs[I];
      RefCodes[High(RefCodes)] := R.Code;
      RefMsgs[High(RefMsgs)] := R.Msg;
    end;
    if R.Code = 421 then
    begin
      Close;
      raise ESMTPRecipientsRefused.Create(
        RefKeys, RefMsgs, RefCodes);
    end;
  end;
  if System.Length(RefKeys) = System.Length(ToAddrs) then
  begin
    RsetQuiet;
    raise ESMTPRecipientsRefused.Create(
      RefKeys, RefMsgs, RefCodes);
  end;
  R := Data(MsgBytes);
  if R.Code <> 250 then
  begin
    if R.Code = 421 then
      Close
    else
      RsetQuiet;
    raise ESMTPDataError.Create(R.Code, R.Msg);
  end;
  Refused.Keys := RefKeys;
  Refused.Codes := RefCodes;
  Refused.Msgs := RefMsgs;
  Result := Refused;
end;

function StripBccHeaders(const Raw: string): string;
var
  Lines: TStringArray;
  I: Integer;
  Line, Name: string;
  Skip: Boolean;
  P: Integer;
begin
  Lines := SplitLinesSmtp(Raw);
  Result := '';
  Skip := False;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    if (System.Length(Line) > 0) and
      ((Line[1] = ' ') or (Line[1] = #9)) then
    begin
      if not Skip then
        Result := Result + Line + #10;
      Continue;
    end;
    P := Pos(':', Line);
    if P > 0 then
    begin
      Name := LowerAsciiS(TrimWsS2(Copy(Line, 1, P - 1)));
      Skip := (Name = 'bcc') or (Name = 'resent-bcc');
    end
    else
      Skip := False;
    if not Skip then
      Result := Result + Line + #10;
  end;
end;

function SplitLinesSmtp(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] = #10) then
    begin
      if I <= System.Length(S) then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else if S[I] = #13 then
    begin
      { skip CR of CRLF, handled at LF }
    end
    else
      Cur := Cur + S[I];
  end;
end;

function HeaderValues(const Raw: string;
  const Name: string): TStringArray;
var
  Lines: TStringArray;
  I, P: Integer;
  Line, HName, Val: string;
  Wanted: string;
begin
  Result := nil;
  Lines := SplitLinesSmtp(Raw);
  Wanted := LowerAsciiS(Name);
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    if Line = '' then
      Break;
    if (System.Length(Line) > 0) and
      ((Line[1] = ' ') or (Line[1] = #9)) then
    begin
      if System.Length(Result) > 0 then
        Result[High(Result)] :=
          Result[High(Result)] + ' ' + TrimWsS2(Line);
      Continue;
    end;
    P := Pos(':', Line);
    if P < 1 then
      Continue;
    HName := LowerAsciiS(TrimWsS2(Copy(Line, 1, P - 1)));
    Val := TrimWsS2(Copy(Line, P + 1,
      System.Length(Line) - P));
    if HName = Wanted then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Val;
    end;
  end;
end;

function SplitAddrListSmtp(const S: string): TStringArray; forward;

function AddrsFromHeaders(const Raw: string;
  const Names: TStringArray): TStringArray;
var
  I, J, K: Integer;
  Vals, Addrs: TStringArray;
  Disp, Addr: string;
begin
  Result := nil;
  for I := 0 to High(Names) do
  begin
    Vals := HeaderValues(Raw, Names[I]);
    for J := 0 to High(Vals) do
    begin
      Addrs := SplitAddrListSmtp(Vals[J]);
      for K := 0 to High(Addrs) do
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Addrs[K];
      end;
    end;
  end;
end;

function SplitAddrListSmtp(const S: string): TStringArray;
var
  Parts: TStringArray;
  I: Integer;
  Cur: string;
  InQ, InAngle: Boolean;
begin
  Result := nil;
  Cur := '';
  InQ := False;
  InAngle := False;
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or
      ((S[I] = ',') and (not InQ) and (not InAngle)) then
    begin
      if TrimWsS2(Cur) <> '' then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := TrimWsS2(Cur);
      end;
      Cur := '';
      Continue;
    end;
    if S[I] = '"' then
      InQ := not InQ
    else if (S[I] = '<') and (not InQ) then
      InAngle := True
    else if (S[I] = '>') and (not InQ) then
      InAngle := False;
    Cur := Cur + S[I];
  end;
end;

function TSMTPClient.SendMessage(const RawMsg: string;
  const FromAddr: string = '';
  const ToAddrs: TStringArray = nil;
  const MailOptions: TStringArray = nil;
  const RcptOptions: TStringArray = nil): TSmtpRefused;
var
  Resent: TStringArray;
  Prefix: string;
  FromA: string;
  ToA: TStringArray;
  SenderVals, FromVals: TStringArray;
  Disp, Addr: string;
  Fields: TStringArray;
  Flat: string;
  MOpts: TStringArray;
  Combined, I: Integer;
  NonAscii: Boolean;
  MsgBytes: TByteArray;
begin
  EhloOrHeloIfNeeded;
  Resent := HeaderValues(RawMsg, 'Resent-Date');
  if System.Length(Resent) = 0 then
    Prefix := ''
  else if System.Length(Resent) = 1 then
    Prefix := 'Resent-'
  else
    raise ESMTPValueError.Create(
      'message has more than one ''Resent-'' header block');
  if FromAddr <> '' then
    FromA := FromAddr
  else
  begin
    SenderVals := HeaderValues(RawMsg, Prefix + 'Sender');
    if System.Length(SenderVals) > 0 then
      FromVals := SenderVals
    else
      FromVals := HeaderValues(RawMsg, Prefix + 'From');
    if System.Length(FromVals) = 0 then
      FromA := ''
    else
    begin
      if ParseAddrSmtp(FromVals[0], Disp, Addr) then
        FromA := Addr
      else
        FromA := FromVals[0];
    end;
  end;
  if System.Length(ToAddrs) > 0 then
    ToA := System.Copy(ToAddrs)
  else
  begin
    SetLength(Fields, 3);
    Fields[0] := Prefix + 'To';
    Fields[1] := Prefix + 'Bcc';
    Fields[2] := Prefix + 'Cc';
    ToA := AddrsFromHeaders(RawMsg, Fields);
    { extract addr-spec from each address string }
    for I := 0 to High(ToA) do
      if ParseAddrSmtp(ToA[I], Disp, Addr) then
        ToA[I] := Addr;
  end;
  Flat := StripBccHeaders(RawMsg);
  NonAscii := False;
  for I := 1 to System.Length(FromA) do
    if Byte(FromA[I]) >= 128 then
      NonAscii := True;
  for I := 0 to High(ToA) do
    for Combined := 1 to System.Length(ToA[I]) do
      if Byte(ToA[I][Combined]) >= 128 then
        NonAscii := True;
  MOpts := System.Copy(MailOptions);
  if NonAscii then
  begin
    if not HasExtn('smtputf8') then
      raise ESMTPNotSupportedError.Create(
        'One or more source or delivery addresses require ' +
        'internationalized email support, but the server ' +
        'does not advertise the required SMTPUTF8 capability');
    SetLength(MOpts, System.Length(MOpts) + 2);
    MOpts[System.Length(MOpts) - 2] := 'SMTPUTF8';
    MOpts[System.Length(MOpts) - 1] := 'BODY=8BITMIME';
  end;
  MsgBytes := StrToBytesS(Flat);
  Result := SendMail(FromA, ToA, BytesToStrS(MsgBytes),
    MOpts, RcptOptions);
end;

function TSMTPClient.Quit: TSmtpReply;
begin
  Result := Docmd('quit');
  FHasEhlo := False;
  FHasHelo := False;
  FEhloResp := '';
  FHeloResp := '';
  FFeatureKeys := nil;
  FFeatureVals := nil;
  FDoesEsmtp := False;
  Close;
end;

procedure TSMTPClient.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FStream <> nil then
  begin
    FStream.Free;
    FStream := nil;
  end;
  FBuf := nil;
  FHead := 0;
end;

procedure TSMTPClient.CloseWithQuit;
var
  R: TSmtpReply;
begin
  try
    R := Docmd('QUIT');
    if R.Code <> 221 then
      raise ESMTPResponseException.Create(R.Code, R.Msg);
  except
    on E: ESMTPServerDisconnected do
      ;
  end;
  Close;
end;

end.
