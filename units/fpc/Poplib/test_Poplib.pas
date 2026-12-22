program test_Poplib;

{ Console test runner for Poplib. The steps in poplib_goldens.inc talk to
  the scripted server of ServerKit, as src/poplib_goldens.py did in real
  CPython 3.12. The cases over a TStream, further down, are from
  CPython 3.12 too, probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  StringX, Ssl, TestKit, ServerKit, Poplib;

{$I poplib_goldens.inc}

var Acc: string;
var Cli: TPOP3Client;
var Ctrl: TStringStream;
var SentStream: TStringStream;
var LR: TPop3LongResult;
var Caps: TPop3Caps;
var NM: Integer;
var SM: Int64;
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
    else Result := Result + '\x' + LowerCase(IntToHex(V, 2));
  end;
  Result := Result + Q;
end;
function ErrCat(E: Exception): string;
begin
  if E is EPop3ErrorProto then
    Result := 'error_proto ' + E.Message
  else
    Result := 'Other ' + E.ClassName + ' ' + E.Message;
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
function ReprBytesList(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + BytesReprOf(A[J]);
  end;
  Result := Result + ']';
end;
function LongRepr(const R: TPop3LongResult): string;
begin
  Result := '(' + BytesReprOf(R.Resp) + ', ' +
    ReprBytesList(R.Lines) + ', ' + IntToStr(R.Octets) + ')';
end;
function CapsRepr(const C: TPop3Caps): string;
var J, K: Integer;
begin
  Result := '{';
  for J := 0 to High(C.Keys) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(C.Keys[J]) + ': [';
    for K := 0 to High(C.Values[J]) do
    begin
      if K > 0 then Result := Result + ', ';
      Result := Result + PythonReprStr(C.Values[J][K]);
    end;
    Result := Result + ']';
  end;
  Result := Result + '}';
end;

type
  TPrinter = class
    procedure Print(const Line: string);
  end;

var
  Pop: TPOP3Client;
  Printer: TPrinter;
  Checking, Strict: TSSLContext;

procedure TPrinter.Print(const Line: string);
begin
  KitPrint(Line);
end;

function LongText(const R: TPop3LongResult): string;
begin
  Result := Format('(%s, %d, %s, %s, %d)', [PythonReprBytes(R.Resp),
    Length(R.Lines), PythonReprBytes(R.Lines[0]),
    PythonReprBytes(R.Lines[High(R.Lines)]), R.Octets]);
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

{ the numbers go through the Integer overloads }
function Handle(const Verb: string; const A: TStringArray): string;
var
  Host: string;
  Timeout: Double;
  Count: Integer;
  Size: Int64;
  Was: TPOP3Client;
begin
  Result := '';
  case Verb of
    '':
      begin
        Was := Pop;
        Pop := nil;
        try
          if Was <> nil then
            Was.Close;
        finally
          Was.Free;
        end;
      end;
    'connect', 'connectssl':
      begin
        Host := KitArg(A, 0, '127.0.0.1');
        Timeout := StrToFloat(KitArg(A, 1, '20'));
        if Verb = 'connect' then
          Pop := TPOP3Client.Create(Host, KitPort, Timeout)
        else
          Pop := TPOP3SSLClient.Create(Host, KitPort, Timeout,
            ContextOf(KitArg(A, 2)));
        Pop.OnDebug := @Printer.Print;
        Result := PythonReprBytes(Pop.GetWelcome);
      end;
    'debug':
      Pop.SetDebuglevel(StrToInt(A[0]));
    'encoding':
      Pop.EncodingName := A[0];
    'close':
      begin
        Pop.Close;
        if Pop.Sock = nil then
          Result := 'None';
      end;
    'getwelcome': Result := PythonReprBytes(Pop.GetWelcome);
    'user': Result := PythonReprBytes(Pop.User(A[0]));
    'pass_': Result := PythonReprBytes(Pop.Pass_(A[0]));
    'stat':
      begin
        Pop.Stat(Count, Size);
        Result := Format('(%d, %d)', [Count, Size]);
      end;
    'list':
      if A = nil then
        Result := LongRepr(Pop.ListAll)
      else
        Result := PythonReprBytes(Pop.ListOne(StrToInt(A[0])));
    'uidl':
      if A = nil then
        Result := LongRepr(Pop.UidlAll)
      else
        Result := PythonReprBytes(Pop.UidlOne(StrToInt(A[0])));
    'retr': Result := LongRepr(Pop.Retr(StrToInt(A[0])));
    'long': Result := LongText(Pop.Retr(A[1]));
    'top': Result := LongRepr(Pop.Top(StrToInt(A[0]), StrToInt(A[1])));
    'dele': Result := PythonReprBytes(Pop.Dele(StrToInt(A[0])));
    'noop': Result := PythonReprBytes(Pop.Noop);
    'rset': Result := PythonReprBytes(Pop.Rset);
    'quit': Result := PythonReprBytes(Pop.Quit);
    'rpop': Result := PythonReprBytes(Pop.Rpop(A[0]));
    'apop': Result := PythonReprBytes(Pop.Apop(A[0], A[1]));
    'utf8': Result := PythonReprBytes(Pop.Utf8);
    'capa': Result := CapsRepr(Pop.Capa);
    'stls': Result := PythonReprBytes(Pop.Stls(ContextOf(KitArg(A, 0))));
    'version':
      if Pop.Sock is TSSLSocket then
        Result := 'True ' + TSSLSocket(Pop.Sock).ServerHostname
      else
        raise EPyAttributeError.Create(
          '''socket'' object has no attribute ''server_hostname''');
  else
    Result := 'unknown verb';
  end;
end;

procedure RunGoldens;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Printer := TPrinter.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Strict := CreateDefaultContext;
  KitRun(STEPS, @Handle);
  Strict.Free;
  Checking.Free;
  Printer.Free;
end;

begin
  Acc := '';
  PassCount := 0;
  FailCount := 0;
  Ctrl := TStringStream.Create('+OK POP3 server ready' + Chr(13) + '' + Chr(10) + '+OK user accepted' + Chr(13) + '' + Chr(10) + '+OK 2 messages (320 octets)' + Chr(13) + '' + Chr(10) + '+OK 2 320' + Chr(13) + '' + Chr(10) + '+OK goodbye' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('user ' + BytesReprOf(Cli.User('bob')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('pass ' + BytesReprOf(Cli.Pass_('secret')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('quit ' + BytesReprOf(Cli.Quit));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK POP3 server ready''' + Chr(10) + 'user b''+OK user accepted''' + Chr(10) + 'pass b''+OK 2 messages (320 octets)''' + Chr(10) + 'stat (2, 320)' + Chr(10) + 'quit b''+OK goodbye''' + Chr(10) + 'sent 5553455220626f620d0a50415353207365637265740d0a535441540d0a515549540d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK 2 320' + Chr(13) + '' + Chr(10) + '+OK' + Chr(13) + '' + Chr(10) + '+OK x y' + Chr(13) + '' + Chr(10) + '+OK 1' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'stat (2, 320)' + Chr(10) + 'ERR error_proto Invalid STAT response format' + Chr(10) + 'ERR error_proto Invalid STAT response data: non-numeric values' + Chr(10) + 'ERR error_proto Invalid STAT response format' + Chr(10) + 'sent 535441540d0a535441540d0a535441540d0a535441540d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK 2 messages' + Chr(13) + '' + Chr(10) + '1 120' + Chr(13) + '' + Chr(10) + '2 200' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '+OK 1 120' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('listall ' + LongRepr(Cli.ListAll));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('listone ' + BytesReprOf(Cli.ListOne('1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'listall (b''+OK 2 messages'', [b''1 120'', b''2 200''], 14)' + Chr(10) + 'listone b''+OK 1 120''' + Chr(10) + 'sent 4c4953540d0a4c49535420310d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK message octets' + Chr(13) + '' + Chr(10) + 'Subject: hi' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '..dot line' + Chr(13) + '' + Chr(10) + 'normal' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('retr ' + LongRepr(Cli.Retr('1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'retr (b''+OK message octets'', [b''Subject: hi'', b'''', b''.dot line'', b''normal''], 34)' + Chr(10) + 'sent 5245545220310d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK top follows' + Chr(13) + '' + Chr(10) + 'From: a@b' + Chr(13) + '' + Chr(10) + 'Subject: x' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('top ' + LongRepr(Cli.Top('2', 0)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'top (b''+OK top follows'', [b''From: a@b'', b''Subject: x''], 23)' + Chr(10) + 'sent 544f50203220300d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK POP3 server <1896.697170952@dbc.mtview.ca.us> ready' + Chr(13) + '' + Chr(10) + '+OK logged in' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apop ' + BytesReprOf(Cli.Apop('mrose', 'tanstaaf')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK POP3 server <1896.697170952@dbc.mtview.ca.us> ready''' + Chr(10) + 'apop b''+OK logged in''' + Chr(10) + 'sent 41504f50206d726f73652063346339333334626163353630656363393739653538303031623365323266620d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready without timestamp' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('apop ' + BytesReprOf(Cli.Apop('mrose', 'tanstaaf')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready without timestamp''' + Chr(10) + 'ERR error_proto -ERR APOP not supported by server' + Chr(10) + 'sent ');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK Capability list follows' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION Cyrus POP3 server v2.2.12' + Chr(13) + '' + Chr(10) + 'TOP' + Chr(13) + '' + Chr(10) + 'LOGIN-DELAY 0' + Chr(13) + '' + Chr(10) + 'AUTH-RESP-CODE' + Chr(13) + '' + Chr(10) + 'EXPIRE NEVER' + Chr(13) + '' + Chr(10) + 'USER' + Chr(13) + '' + Chr(10) + 'STLS' + Chr(13) + '' + Chr(10) + 'PIPELINING' + Chr(13) + '' + Chr(10) + 'UIDL' + Chr(13) + '' + Chr(10) + 'RESP-CODES' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '+OK 1 123 unique-id-abc' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('capa ' + CapsRepr(Cli.Capa));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('uidlone ' + BytesReprOf(Cli.UidlOne('1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'capa {''IMPLEMENTATION'': [''Cyrus'', ''POP3'', ''server'', ''v2.2.12''], ''TOP'': [], ''LOGIN-DELAY'': [''0''], ''AUTH-RESP-CODE'': [], ''EXPIRE'': [''NEVER''], ''USER'': [], ''STLS'': [], ''PIPELINING'': [], ''UIDL'': [], ''RESP-CODES'': []}' + Chr(10) + 'uidlone b''+OK 1 123 unique-id-abc''' + Chr(10) + 'sent 434150410d0a5549444c20310d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '-ERR CAPA not supported' + Chr(13) + '' + Chr(10) + '+OK 1 uid1' + Chr(13) + '' + Chr(10) + '2 uid2' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('capa ' + CapsRepr(Cli.Capa));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('uidlall ' + LongRepr(Cli.UidlAll));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'ERR error_proto -ERR CAPA not supported by server' + Chr(10) + 'uidlall (b''+OK 1 uid1'', [b''2 uid2''], 8)' + Chr(10) + 'sent 434150410d0a5549444c0d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '-ERR unknown command' + Chr(13) + '' + Chr(10) + '+OK deleted' + Chr(13) + '' + Chr(10) + '+OK noop ok' + Chr(13) + '' + Chr(10) + '+OK reset ok' + Chr(13) + '' + Chr(10) + '+OK utf8 enabled' + Chr(13) + '' + Chr(10) + '+OK rpop ok' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('user ' + BytesReprOf(Cli.User('x')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dele ' + BytesReprOf(Cli.Dele('1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('noop ' + BytesReprOf(Cli.Noop));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('rset ' + BytesReprOf(Cli.Rset));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('utf8 ' + BytesReprOf(Cli.Utf8));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('rpop ' + BytesReprOf(Cli.Rpop('alice')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'ERR error_proto b''-ERR unknown command''' + Chr(10) + 'dele b''+OK deleted''' + Chr(10) + 'noop b''+OK noop ok''' + Chr(10) + 'rset b''+OK reset ok''' + Chr(10) + 'utf8 b''+OK utf8 enabled''' + Chr(10) + 'rpop b''+OK rpop ok''' + Chr(10) + 'sent 5553455220780d0a44454c4520310d0a4e4f4f500d0a525345540d0a555446380d0a52504f5020616c6963650d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK partial message' + Chr(13) + '' + Chr(10) + 'line one' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('retr ' + LongRepr(Cli.Retr('1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'ERR error_proto -ERR EOF' + Chr(10) + 'sent 5245545220310d0a');
  Acc := '';
  Ctrl := TStringStream.Create('+OK ready' + Chr(13) + '' + Chr(10) + '+OK xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  Cli := TPOP3Client.Create(TRecStream.Create(Ctrl, SentStream));
  try
    AddLog('welcome ' + BytesReprOf(Cli.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Cli.Stat(NM, SM);
    AddLog(Format('stat (%d, %d)', [NM, SM]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Cli.Close;
  Cli.Free;
  Ctrl.Free;
  SentStream.Free;
  Chk(Acc, 'welcome b''+OK ready''' + Chr(10) + 'ERR error_proto line too long' + Chr(10) + 'sent 535441540d0a');
  RunGoldens;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
