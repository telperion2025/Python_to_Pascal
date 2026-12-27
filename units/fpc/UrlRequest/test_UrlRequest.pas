program test_UrlRequest;

{ Console test runner for UrlRequest. The steps in urlrequest_goldens.inc
  talk to the scripted server of ServerKit, as src/urlrequest_goldens.py
  did in real CPython 3.12; see there for the verbs. Steps with '(Unix)' in
  the title do not run on Windows. The last part has what the goldens can
  not show, such as who frees what. Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  PyIO, Shutil, StringX, Ssl, SocketX, TestKit, ServerKit, HttpClient, Os,
  Binascii, Tempfile, Warnings, UrlRequest;

{$I urlrequest_goldens.inc}

const
  FILE_DATE = 1700000000;

type
  { prints what the opener asks of it }
  TTrace = class(TBaseHandler)
  private
    FName: string;
    procedure Say(const S: string);
  protected
    procedure Declare; override;
  public
    constructor Create(const AName: string; Order: Integer);
    destructor Destroy; override;
    function HttpRequest(Req: TUrlRequest): TUrlRequest;
    function HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
      TUrlResponse;
    function DefaultOpen(Req: TUrlRequest): TUrlResponse;
    function HttpOpen(Req: TUrlRequest): TUrlResponse;
    function UnknownOpen(Req: TUrlRequest): TUrlResponse;
    function HttpError404(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
    function HttpErrorDefault(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
  end;

  { replaces the request }
  TNewRequest = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function HttpRequest(Req: TUrlRequest): TUrlRequest;
  end;

  { returns every response as it is }
  TKeeper = class(THTTPErrorProcessor)
  public
    function HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
      TUrlResponse; override;
  end;

  TNoRedirect = class(THTTPRedirectHandler)
  public
    function RedirectRequest(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage;
      const NewUrl: string): TUrlRequest; override;
  end;

  TDigest = class(THTTPDigestAuthHandler)
  public
    function GetCNonce(const Nonce: string): string; override;
  end;

  TProxyDigest = class(TProxyDigestAuthHandler)
  public
    function GetCNonce(const Nonce: string): string; override;
  end;

  TJar = class(TCookieJarBase)
  public
    procedure AddCookieHeader(Req: TUrlRequest); override;
    procedure ExtractCookies(Resp: TUrlResponse; Req: TUrlRequest);
      override;
  end;

  { answers the questions itself, and has methods of its own }
  TLogin = class(TFancyUrlOpener)
  private
    FAnswers: TStringArray;
    function OpenMyType(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse;
    function HttpError404(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse;
    function HttpError500(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse;
  protected
    function OpenMethod(const AType: string): TOpenerMethod; override;
    function ErrorMethod(ErrCode: Integer): TOpenerErrorMethod; override;
  public
    procedure PromptUserPasswd(const Host, Realm: string; out User,
      Passwd: string); override;
  end;

  TReporter = class
    { a warning of the unit Warnings }
    procedure Show(const Rec: TWarningRecord);
    procedure Report(BlockNum: Integer; BlockSize, TotalSize: Int64);
  end;

var
  Opener: TOpenerDirector;
  Old: TUrlOpener;
  Warned: string;
  PwMgr: TPasswordMgr;
  Req: TUrlRequest;
  Resp: TUrlResponse;
  Body1: TIOBase;
  Jar: TJar;
  Reporter: TReporter;
  Checking: TSSLContext;
  TmpDir, TmpUrl: string;
  TracesFreed: Integer;

{ host:port of the server becomes host:<port>, and the rest as in the
  generator }
function Hide(const S: string): string;
const
  HOSTS: array[0..1] of string = ('127.0.0.1:', 'localhost:');
var
  I, J, P: Integer;
  Key: string;
begin
  Result := StringReplace(S, TmpUrl, '<dir>', [rfReplaceAll]);
  P := Pos('(_ssl.c:', Result);
  if P > 0 then
    Delete(Result, P + 7, Pos(')', System.Copy(Result, P + 7, MaxInt)) - 1);
  if KitPort <= 0 then
    Exit;
  for I := 0 to High(HOSTS) do
  begin
    Key := HOSTS[I] + IntToStr(KitPort);
    J := 1;
    while True do
    begin
      P := Pos(Key, System.Copy(Result, J, MaxInt));
      if P = 0 then
        Break;
      P := P + J - 1;
      J := P + Length(Key);
      if (J <= Length(Result)) and (Result[J] in ['0'..'9']) then
        Continue;
      Result := System.Copy(Result, 1, P - 1) + HOSTS[I] + '<port>' +
        System.Copy(Result, J, MaxInt);
      J := P + Length(HOSTS[I]) + 6;
    end;
  end;
end;

procedure Say(const S: string);
begin
  KitPrint(Hide(S));
end;

function Arg(const S: string): string;
begin
  Result := StringReplace(S, '%P', IntToStr(KitPort), [rfReplaceAll]);
  Result := StringReplace(Result, '%D', TmpUrl, [rfReplaceAll]);
end;

{ ---- handlers ---- }

constructor TTrace.Create(const AName: string; Order: Integer);
begin
  inherited Create;
  FName := AName;
  HandlerOrder := Order;
end;

destructor TTrace.Destroy;
begin
  Inc(TracesFreed);
  inherited Destroy;
end;

procedure TTrace.Say(const S: string);
begin
  if FName <> '' then
    KitPrint(Hide(FName + ' ' + S));
end;

procedure TTrace.Declare;
begin
  inherited Declare;
  AddRequest('http', @HttpRequest);
  AddResponse('http', @HttpResponse);
  AddOpen('default', @DefaultOpen);
  AddOpen('http', @HttpOpen);
  AddOpen('unknown', @UnknownOpen);
  AddError(404, @HttpError404);
  AddError(ErrorDefault, @HttpErrorDefault);
end;

function TTrace.HttpRequest(Req: TUrlRequest): TUrlRequest;
begin
  Say('request ' + Req.FullUrl);
  Result := Req;
end;

function TTrace.HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
  TUrlResponse;
begin
  Say('response ' + IntToStr(Resp.Code));
  Result := Resp;
end;

function TTrace.DefaultOpen(Req: TUrlRequest): TUrlResponse;
begin
  Say('default_open ' + Req.Kind);
  Result := nil;
end;

function TTrace.HttpOpen(Req: TUrlRequest): TUrlResponse;
begin
  Say('open ' + Req.Host);
  Result := nil;
end;

function TTrace.UnknownOpen(Req: TUrlRequest): TUrlResponse;
begin
  Say('unknown_open ' + Req.Kind);
  Result := nil;
end;

function TTrace.HttpError404(Req: TUrlRequest; Resp: TUrlResponse;
  Code: Integer; const Msg: string; Headers: THTTPMessage): TUrlResponse;
begin
  Say('error 404 ' + Msg);
  Result := nil;
end;

function TTrace.HttpErrorDefault(Req: TUrlRequest; Resp: TUrlResponse;
  Code: Integer; const Msg: string; Headers: THTTPMessage): TUrlResponse;
begin
  Say('error default ' + IntToStr(Code) + ' ' + Msg);
  Result := nil;
end;

procedure TNewRequest.Declare;
begin
  inherited Declare;
  AddRequest('http', @HttpRequest);
end;

function TNewRequest.HttpRequest(Req: TUrlRequest): TUrlRequest;
begin
  Result := TUrlRequest.Create(Req.FullUrl + '?new');
  Result.Timeout := Req.Timeout;
end;

function TKeeper.HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
  TUrlResponse;
begin
  Result := Resp;
end;

function TNoRedirect.RedirectRequest(Req: TUrlRequest; Resp: TUrlResponse;
  Code: Integer; const Msg: string; Headers: THTTPMessage;
  const NewUrl: string): TUrlRequest;
begin
  Result := nil;
end;

function Reversed(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Length(S) downto 1 do
    Result := Result + S[I];
end;

function TDigest.GetCNonce(const Nonce: string): string;
begin
  Result := 'c' + Reversed(Nonce);
end;

function TProxyDigest.GetCNonce(const Nonce: string): string;
begin
  Result := 'p' + Reversed(Nonce);
end;

procedure TJar.AddCookieHeader(Req: TUrlRequest);
begin
  if not Req.HasHeader('Cookie') then
    Req.AddUnredirectedHeader('Cookie', 'a=b');
end;

procedure TJar.ExtractCookies(Resp: TUrlResponse; Req: TUrlRequest);
var
  Found: TStringArray;
  Text: string;
begin
  Found := Resp.Info.GetAll('Set-Cookie');
  Text := 'None';
  if Found <> nil then
    Text := KitStrList(Found);
  Say('cookies ' + Text + ' ' + Req.FullUrl);
end;

function TLogin.OpenMethod(const AType: string): TOpenerMethod;
begin
  if AType = 'my_type' then
    Result := @OpenMyType
  else
    Result := inherited OpenMethod(AType);
end;

function TLogin.ErrorMethod(ErrCode: Integer): TOpenerErrorMethod;
begin
  case ErrCode of
    404: Result := @HttpError404;
    500: Result := @HttpError500;
  else
    Result := inherited ErrorMethod(ErrCode);
  end;
end;

function TLogin.OpenMyType(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
var
  Changed: TOpenerUrl;
begin
  KitPrint('open_my_type ' + Url.Url);
  Changed := Url;
  Changed.Url := ',' + Url.Url;
  Result := OpenData(Changed, Data);
end;

procedure TLogin.PromptUserPasswd(const Host, Realm: string; out User,
  Passwd: string);
var
  P: Integer;
begin
  Say('prompt ' + Host + ' ' + Realm);
  User := '';
  Passwd := '';
  if FAnswers = nil then
    Exit;
  P := Pos(':', FAnswers[0]);
  User := System.Copy(FAnswers[0], 1, P - 1);
  Passwd := System.Copy(FAnswers[0], P + 1, MaxInt);
  System.Delete(FAnswers, 0, 1);
end;

procedure TReporter.Show(const Rec: TWarningRecord);
begin
  Warned := Rec.Message;
end;

procedure TReporter.Report(BlockNum: Integer; BlockSize, TotalSize: Int64);
begin
  KitPrint(Format('%d %d %d', [BlockNum, BlockSize, TotalSize]));
end;

{ ---- texts ---- }

function BytesText(const B: TByteArray): string;
begin
  Result := PythonReprBytes(BytesToRaw(B));
end;

function PairText(const A, B: string): string;
begin
  Result := '(' + PythonReprStr(A) + ', ' + PythonReprStr(B) + ')';
end;

function ItemsText(M: THTTPMessage): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to M.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PairText(M.NameAt(I), M.ValueAt(I));
  end;
  Result := '[' + Result + ']';
end;

function DictText(const D: TUrlDict): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to D.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PairText(D.KeyAt(I), D.ValueAt(I));
  end;
  Result := '[' + Result + ']';
end;

function TLogin.HttpError404(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
var
  S: string;
begin
  S := BytesText(Fp.ReadLine);
  S := S + ' ' + BytesText(Fp.Read(3));
  S := S + ' ' + BytesText(Fp.Read);
  Say('error 404 ' + Url + ' ' + ErrMsg + ' ' + ItemsText(Headers) + ' ' +
    S);
  Result := nil;
end;

function TLogin.HttpError500(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
begin
  Say('error 500 ' + Url + ' ' + ErrMsg);
  Result := HttpErrorDefault(Url, Fp, ErrCode, ErrMsg, Headers, Data);
end;

function OrNone(Has: Boolean; const S: string): string;
begin
  Result := 'None';
  if Has then
    Result := PythonReprStr(S);
end;

{ None in the scripts }
function RealmArg(const S: string): string;
begin
  Result := S;
  if S = 'None' then
    Result := RealmNone;
end;

function Summary(R: TUrlResponse): string;
var
  Code: string;
begin
  Code := 'None';
  if R.Code >= 0 then
    Code := IntToStr(R.Code);
  Result := Code + ' ' + PythonReprStr(R.Msg) + ' ' + R.GetUrl + ' ' +
    ItemsText(R.Info);
end;

function ReadAllOf(const Path: string): TByteArray;
var
  F: TBinaryIOBase;
begin
  F := TBinaryIOBase(IoOpen(Path, 'rb'));
  try
    Result := F.Read;
  finally
    F.Free;
  end;
end;

function ErrorText(E: Exception): string;
var
  H: EHTTPError;
  Content: string;
begin
  Result := '';
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else if E is EBinasciiError then
    Result := 'Error: ' + E.Message
  else
    Exit;
  if E is EHTTPError then
  begin
    H := EHTTPError(E);
    if H.Fp.Closed then
      Content := '''closed'''
    else
      Content := BytesText(H.Fp.Read);
    Result := Result + Format(' [%d %s %s %s] %s', [H.Code,
      PythonReprStr(H.Reason), H.Url, ItemsText(H.Headers), Content]);
  end
  else if E is EContentTooShortError then
    Result := Result + ' ' +
      BytesText(ReadAllOf(EContentTooShortError(E).SavedAs))
  else if (E is EURLError) and (EURLError(E).ReasonName <> '') then
    Result := Result + ' [' + EURLError(E).ReasonName + ']';
  Result := Hide(Result);
end;

function BoolsText(const B: array of Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + KitBool(B[I]);
  end;
  Result := '[' + Result + ']';
end;

function SplitAt(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

{ without the date of today }
function Undate(const S: string): string;
const
  KEYS: array[0..1] of string = ('Date: ', #39'Date'#39', '#39);
var
  I, P: Integer;
begin
  Result := S;
  for I := 0 to 1 do
  begin
    P := Pos(KEYS[I], Result);
    if P > 0 then
    begin
      P := P + Length(KEYS[I]);
      System.Delete(Result, P, 29);
      System.Insert('<now>', Result, P);
    end;
  end;
end;

{ ---- verbs ---- }

function BodyOf(const Spec: string): THTTPBody;
var
  Kind, Text: string;
begin
  if (Spec = '') or (Spec = '-') then
    Exit(NoBody);
  Kind := System.Copy(Spec, 1, 2);
  Text := System.Copy(Spec, 3, MaxInt);
  case Kind of
    'b:': Result := BytesBody(Text);
    's:': Result := TextBody(Text);
    'f:':
      begin
        Body1.Free;
        Body1 := TBytesIO.Create(BytesOf(Text));
        Result := FileBody(TBinaryIOBase(Body1));
      end;
    'l:': Result := ChunksBody(SplitAt(Text, ','));
  else
    raise Exception.Create('body ' + Spec);
  end;
end;

function DictOf(const S: string): TUrlDict;
var
  Parts: TStringArray;
  I, P: Integer;
begin
  Result := Default(TUrlDict);
  Parts := SplitAt(S, ' ');
  for I := 0 to High(Parts) do
  begin
    P := Pos('=', Parts[I]);
    if P > 0 then
      Result.SetItem(System.Copy(Parts[I], 1, P - 1),
        System.Copy(Parts[I], P + 1, MaxInt));
  end;
end;

function HandlerOf(const Token: string): TBaseHandler;
var
  P: Integer;
  Rest: string;
begin
  P := Pos(':', Token + ':');
  Rest := System.Copy(Token, P + 1, MaxInt);
  case System.Copy(Token, 1, P - 1) of
    'proxy': Result := TProxyHandler.Create(DictOf(Rest));
    'trace': Result := TTrace.Create(Rest[1],
      StrToInt(System.Copy(Rest, 2, MaxInt)));
    'check': Result := THTTPSHandler.Create(Checking);
    'basic': Result := THTTPBasicAuthHandler.Create(PwMgr);
    'pbasic': Result := TProxyBasicAuthHandler.Create(PwMgr);
    'digest': Result := TDigest.Create(PwMgr);
    'pdigest': Result := TProxyDigest.Create(PwMgr);
    'new': Result := TNewRequest.Create;
    'keep':
      begin
        Result := TKeeper.Create;
        Result.HandlerOrder := 1000;
      end;
    'noredirect': Result := TNoRedirect.Create;
    'cookies': Result := THTTPCookieProcessor.Create(Jar);
    'cacheftp': Result := TCacheFTPHandler.Create;
  else
    raise Exception.Create('handler ' + Token);
  end;
end;

procedure SetEnv(const A: TStringArray);
var
  Names: TStringArray;
  I, P: Integer;
  Name: string;
begin
  Names := OsEnviron.Keys;
  for I := 0 to High(Names) do
  begin
    Name := LowerCase(Names[I]);
    if (System.Copy(Name, Length(Name) - 5, 6) = '_proxy') or
      (Names[I] = 'REQUEST_METHOD') then
      OsEnviron.DelItem(Names[I]);
  end;
  for I := 0 to High(A) do
  begin
    P := Pos('=', A[I]);
    OsEnviron.SetItem(System.Copy(A[I], 1, P - 1),
      Arg(System.Copy(A[I], P + 1, MaxInt)));
  end;
end;

procedure WriteFile1(const Path, Text: string);
var
  F: TBinaryIOBase;
begin
  F := TBinaryIOBase(IoOpen(Path, 'wb'));
  try
    F.Write(BytesOf(Text));
  finally
    F.Free;
  end;
  OsUtime(Path, FILE_DATE, FILE_DATE);
end;

procedure CloseAll;
begin
  try
    FreeAndNil(Resp);
  finally
    FreeAndNil(Opener);
    if Old <> nil then
      Old.FtpCache.Clear;
    FreeAndNil(Old);
    FreeAndNil(Req);
    FreeAndNil(Body1);
    UrlCleanup;
  end;
end;

function Opened(R: TUrlResponse): string;
begin
  Resp.Free;
  Resp := R;
  if R = nil then
    Result := 'None'
  else
    Result := Summary(R);
end;

function Show: string;
begin
  Result := Req.FullUrl + #10 + Req.Kind + #10 + PythonReprStr(Req.Host) +
    #10 + Req.Selector + #10 + PythonReprStr(Req.Fragment) + #10 +
    Req.OriginReqHost + #10 + Req.GetMethod + #10 +
    PythonReprStr(Req.TunnelHost) + #10 + DictText(Req.Headers) + #10 +
    DictText(Req.UnredirectedHdrs) + #10 + KitBool(Req.HasProxy);
end;

function UserText(Found: Boolean; const User, Passwd: string): string;
begin
  if Found then
    Result := PairText(User, Passwd)
  else
    Result := '(None, None)';
end;

procedure AddPw(const A: TStringArray);
var
  Uris: TStringArray;
begin
  Uris := SplitAt(Arg(A[1]), ' ');
  if KitArg(A, 4) <> '' then
    TPasswordMgrWithPriorAuth(PwMgr).AddPassword(RealmArg(A[0]), Uris,
      A[2], A[3], True)
  else
    PwMgr.AddPassword(RealmArg(A[0]), Uris, A[2], A[3]);
end;

{ proxies() of the generator is sorted }
function SortedText(const D: TUrlDict): string;
var
  L: TStringList;
  I: Integer;
  R: TUrlDict;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := True;
    L.UseLocale := False;
    for I := 0 to D.Count - 1 do
      L.Add(D.KeyAt(I));
    L.Sort;
    R := Default(TUrlDict);
    for I := 0 to L.Count - 1 do
      R.SetItem(L[I], D.Get(L[I]));
  finally
    L.Free;
  end;
  Result := DictText(R);
end;

{ gives the warning of the constructor }
function NewOpener(const A: TStringArray): string;
var
  Proxies: TUrlDict;
begin
  FreeAndNil(Old);
  Proxies := DictOf(Arg(KitArg(A, 1)));
  Warned := '';
  case A[0] of
    'env': Old := TUrlOpener.Create;
    'plain': Old := TUrlOpener.Create(Proxies);
    'fancy': Old := TFancyUrlOpener.Create(Proxies);
    'login':
      begin
        Old := TLogin.Create(Proxies);
        TLogin(Old).FAnswers := System.Copy(A, 2, MaxInt);
        TLogin(Old).RetryAuth := True;
        Warned := '';
      end;
  end;
  Result := Warned;
end;

function RetrieveOld(const A: TStringArray): string;
var
  Name: string;
  M: THTTPMessage;
  B: TByteArray;
begin
  Name := KitArg(A, 1);
  if Name <> '' then
    Name := TmpDir + PathDelim + Name;
  Name := Old.Retrieve(Arg(A[0]), Name, @Reporter.Report,
    BodyOf(KitArg(A, 2, '-')), M);
  try
    B := ReadAllOf(Name);
    Result := PythonReprStr(ExtractFileExt(Name)) + ' ' + ItemsText(M) +
      ' ';
    if Length(B) < 100 then
      Result := Result + BytesText(B)
    else
      Result := Result + IntToStr(Length(B));
  finally
    M.Free;
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  I, P: Integer;
  Bools: array of Boolean;
  D: TUrlDict;
  U: TReducedUri;
  S, T, User, Passwd, HostPort: string;
  F, HasScheme, HasUser, HasPasswd: Boolean;
  Lines: TBytesList;
  L: TStringArray;
  M: THTTPMessage;
  B: TByteArray;
  Handlers: array of TBaseHandler;
begin
  Result := '';
  Bools := nil;
  SetLength(Bools, Length(A));
  case Verb of
    '':
      CloseAll;
    'env':
      SetEnv(A);
    'file':
      WriteFile1(TmpDir + PathDelim + A[0], KitArg(A, 1));
    'pw':
      begin
        PwMgr.Free;
        case A[0] of
          'realm': PwMgr := TPasswordMgr.Create;
          'default': PwMgr := TPasswordMgrWithDefaultRealm.Create;
        else
          PwMgr := TPasswordMgrWithPriorAuth.Create;
        end;
      end;
    'add':
      AddPw(A);
    'opener':
      begin
        Handlers := nil;
        SetLength(Handlers, Length(A));
        for I := 0 to High(A) do
          Handlers[I] := HandlerOf(Arg(A[I]));
        Opener.Free;
        Opener := BuildOpener(Handlers);
      end;
    'find':
      begin
        F := PwMgr.FindUserPassword(RealmArg(A[0]), Arg(A[1]), User,
          Passwd);
        Result := UserText(F, User, Passwd);
      end;
    'reduce':
      begin
        U := PwMgr.ReduceUri(A[0], KitArg(A, 1, '1') = '1');
        Result := PairText(U.Authority, U.Path);
      end;
    'suburi':
      Result := KitBool(PwMgr.IsSubUri(PwMgr.ReduceUri(A[0]),
        PwMgr.ReduceUri(A[1])));
    'isauth':
      Result := KitBool(TPasswordMgrWithPriorAuth(PwMgr).IsAuthenticated(
        A[0]));
    'req':
      begin
        FreeAndNil(Req);
        D := Default(TUrlDict);
        for I := 3 to High(A) do
        begin
          P := Pos(':', A[I]);
          D.SetItem(System.Copy(A[I], 1, P - 1),
            System.Copy(A[I], P + 1, MaxInt));
        end;
        Req := TUrlRequest.Create(Arg(KitArg(A, 0)),
          BodyOf(KitArg(A, 2, '-')), D, '', False, KitArg(A, 1));
      end;
    'show':
      Result := Show;
    'seturl':
      begin
        Req.FullUrl := A[0];
        Result := Show;
      end;
    'data':
      begin
        Req.Data := BodyOf(A[0]);
        Result := Req.GetMethod + ' ' + DictText(Req.Headers);
      end;
    'addheader':
      begin
        Req.AddHeader(A[0], A[1]);
        Result := DictText(Req.HeaderItems);
      end;
    'unredirected':
      begin
        Req.AddUnredirectedHeader(A[0], A[1]);
        Result := DictText(Req.HeaderItems);
      end;
    'rmheader':
      begin
        Req.RemoveHeader(A[0]);
        Result := DictText(Req.HeaderItems);
      end;
    'header':
      begin
        F := Req.TryGetHeader(A[0], S);
        if not F then
          S := Req.GetHeader(A[0], KitArg(A, 1));
        Result := KitBool(Req.HasHeader(A[0])) + ' ' +
          OrNone(F or (High(A) > 0), S);
      end;
    'setproxy':
      begin
        Req.SetProxy(A[0], A[1]);
        Result := Show;
      end;
    'requesthost':
      Result := PythonReprStr(RequestHost(Req));
    'open':
      Result := Opened(Opener.Open(Req));
    'get':
      Result := Opened(Opener.Open(Arg(A[0]), BodyOf(KitArg(A, 1, '-'))));
    'urlopen':
      if KitArg(A, 2) = 'check' then
        Result := Opened(UrlOpen(Arg(A[0]), BodyOf(KitArg(A, 1, '-')),
          TimeoutDefault, Checking))
      else if KitArg(A, 3) <> '' then
        Result := Opened(UrlOpen(Arg(A[0]), StrToFloat(A[3])))
      else
        Result := Opened(UrlOpen(Arg(A[0])));
    'read':
      if A = nil then
        Result := BytesText(Resp.Read)
      else
        Result := BytesText(Resp.Read(StrToInt64(A[0])));
    'readline':
      Result := BytesText(Resp.ReadLine);
    'lines':
      begin
        Lines := Resp.ReadLines;
        L := nil;
        SetLength(L, Length(Lines));
        for I := 0 to High(Lines) do
          L[I] := BytesToRaw(Lines[I]);
        Result := KitBytesList(L);
      end;
    'rclose':
      begin
        Resp.Close;
        Result := KitBool(Resp.Closed);
      end;
    'retrieve':
      begin
        S := KitArg(A, 1);
        if S <> '' then
          S := TmpDir + PathDelim + S;
        S := UrlRetrieve(Arg(A[0]), S, @Reporter.Report,
          BodyOf(KitArg(A, 2, '-')), M);
        try
          B := ReadAllOf(S);
          if Length(B) < 100 then
            Result := ItemsText(M) + ' ' + BytesText(B)
          else
            Result := ItemsText(M) + ' ' + IntToStr(Length(B));
        finally
          M.Free;
        end;
      end;
    'urlopener':
      Result := NewOpener(A);
    'uheader':
      Old.AddHeader(A[0], A[1]);
    'uset':
      if A[0] = 'tempcache' then
        Old.UseTempCache := True
      else
        TFancyUrlOpener(Old).MaxTries := StrToInt(A[1]);
    'uget':
      Result := Undate(Opened(Old.Open(Arg(A[0]),
        BodyOf(KitArg(A, 1, '-')))));
    'uread':
      Result := Undate(BytesText(Resp.Read));
    'uretrieve':
      Result := RetrieveOld(A);
    'ustate':
      Result := Old.Kind + ' ' + IntToStr(Old.FtpCache.Count);
    'uclean':
      Old.Cleanup;
    'cached':
      for I := 0 to High(Opener.Handlers) do
        if Opener.Handlers[I] is TCacheFTPHandler then
          Result := IntToStr(TCacheFTPHandler(Opener.Handlers[I]).Count);
    'httplist':
      Result := KitStrList(ParseHttpList(KitArg(A, 0)));
    'keqv':
      Result := DictText(ParseKeqvList(A));
    'parseproxy':
      begin
        ParseProxy(A[0], HasScheme, S, HasUser, User, HasPasswd, Passwd,
          HostPort);
        Result := '(' + OrNone(HasScheme, S) + ', ' +
          OrNone(HasUser, User) + ', ' + OrNone(HasPasswd, Passwd) + ', ' +
          PythonReprStr(HostPort) + ')';
      end;
    'proxies':
      Result := SortedText(GetProxiesEnvironment);
    'bypass':
      begin
        for I := 0 to High(A) do
          Bools[I] := ProxyBypassEnvironment(A[I]);
        Result := BoolsText(Bools);
      end;
    'mac':
      begin
        SetLength(Bools, Length(A) - 2);
        L := SplitAt(A[1], ' ');
        for I := 0 to High(Bools) do
          Bools[I] := ProxyBypassMacosxSysconf(A[I + 2], A[0] <> '', L);
        Result := BoolsText(Bools);
      end;
    'winreg':
      begin
        SetLength(Bools, Length(A) - 1);
        for I := 0 to High(Bools) do
          Bools[I] := ProxyBypassWinregOverride(A[I + 1], A[0]);
        Result := BoolsText(Bools);
      end;
    'topath':
      Result := Url2Pathname(KitArg(A, 0));
    'tourl':
      Result := Pathname2Url(KitArg(A, 0));
  else
    T := 'verb ' + Verb;
    raise Exception.Create(T);
  end;
  Result := Hide(Result);
end;

{ ---- what the goldens do not have ---- }

procedure TestOwners;
var
  D: TOpenerDirector;
  R: TUrlResponse;
  Q: TUrlRequest;
  E1: EHTTPError;
  E2: EURLError;
  A, B: TUrlDict;
  M: THTTPMessage;
begin
  { a value of its own in every assignment }
  A.SetItem('x', '1');
  B := A;
  B.SetItem('x', '2');
  B.SetItem('y', '3');
  A.Remove('none');
  CheckStr('[(''x'', ''1'')]', DictText(A), 'dict: first');
  CheckStr('[(''x'', ''2''), (''y'', ''3'')]', DictText(B), 'dict: second');
  A := B;
  A.Remove('x');
  CheckStr('[(''x'', ''2''), (''y'', ''3'')]', DictText(B), 'dict: removed');

  { an opener that nobody can use }
  D := TOpenerDirector.Create;
  Check(D.Open('http://h/') = nil, 'no handlers');
  TracesFreed := 0;
  D.AddHandler(TTrace.Create('', 1));
  Check(D.Open('data:,x') = nil, 'no result');
  D.AddHandler(TDataHandler.Create);
  { without proxies it has no methods }
  D.AddHandler(TProxyHandler.Create(Default(TUrlDict)));
  CheckInt(2, Length(D.Handlers), 'handlers that count');
  Check(D.Handlers[0].Parent = D, 'parent');
  InstallOpener(D);
  R := UrlOpen('data:text/plain;charset=latin-1,%E9');
  CheckStr('é', R.ReadText, 'the charset of the response');
  CheckInt(-1, R.Code, 'no code');
  Check(R.Http = nil, 'not http');
  R.Free;
  UrlCleanup;
  CheckInt(1, TracesFreed, 'freed with the opener');

  R := UrlOpen('data:;base64,w6k=');
  CheckStr('text/plain;charset=US-ASCII', R.GetHeader('content-TYPE', 'x'),
    'header');
  R.Free;
  R := UrlOpen('data:text/plain,%C3%A9');
  CheckStr('é', R.ReadText, 'UTF-8 without a charset');
  R.Free;

{$IFDEF WINDOWS}
  { urlretrieve names a local file by os.path.normpath of the URL's path,
    without url2pathname: ntpath.normpath('///C:/a') is '\\\C:\a' }
  WriteFile1(TmpDir + '\w.txt', 'x');
  CheckStr('\\\' + TmpDir + '\w.txt', UrlRetrieve('file:' +
    Pathname2Url(TmpDir + '\w.txt')), 'urlretrieve of a local file');
{$ENDIF}

  { errors }
  M := THTTPMessage.Create;
  M.SetRaw('A', 'b');
  E1 := EHTTPError.Create('http://h/', 404, 'It''s', M, nil);
  M.Free;
  CheckStr('HTTP Error 404: It''s', E1.Message, 'HTTPError');
  CheckStr('<HTTPError 404: "It''s">', E1.Repr, 'its repr');
  CheckStr('b', E1.Headers.Get('a'), 'its headers');
  CheckInt(0, Length(E1.Fp.Read), 'its file');
  Check(E1 is EURLError, 'its class');
  Check(E1 is EPyOSError, 'and the one above');
  E1.Free;
  E2 := EURLError.Create('why');
  CheckStr('<urlopen error why>', E2.Message, 'URLError');
  CheckStr('URLError(''why'')', E2.Repr, 'its repr');
  E2.Free;

  { a nonce of its own }
  with THTTPDigestAuthHandler.Create do
    try
      CheckInt(16, Length(GetCNonce('n')), 'length of cnonce');
      Check(GetCNonce('n') <> GetCNonce('n'), 'another cnonce');
    finally
      Free;
    end;

  Q := TUrlRequest.Create('http://h/');
  try
    Check(Q.Timeout = TimeoutDefault, 'timeout of a request');
    Check(not Q.Unverifiable, 'unverifiable');
  finally
    Q.Free;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  TmpDir := Mkdtemp;
  TmpUrl := Pathname2Url(TmpDir);
{$IFDEF WINDOWS}
  { '///C:/dir' becomes '/C:/dir': one '/' in front, as in the goldens }
  System.Delete(TmpUrl, 1, 2);
{$ENDIF}
  Jar := TJar.Create;
  Reporter := TReporter.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  SetEnv(nil);
  Warnings.DefaultWarnings.SimpleFilterStr('always');
  Warnings.DefaultWarnings.OnShowWarning := @Reporter.Show;
  KitRun(STEPS, @Step, @ErrorText);
  CloseAll;
  TestOwners;
  UrlCleanup;
  Warnings.DefaultWarnings.OnShowWarning := nil;
  PwMgr.Free;
  Checking.Free;
  Reporter.Free;
  Jar.Free;
  Shutil.RmTree(TmpDir, True);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
