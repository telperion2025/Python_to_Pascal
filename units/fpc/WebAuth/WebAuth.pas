unit WebAuth;

{ Logging in to web services: what has to be in a request so that the server
  knows who asks. Basic and Digest, OAuth 1 and 2, and the signature of
  Amazon Web Services.

  Nothing is sent here: the functions make headers, addresses and bodies,
  or read those of the other side, for any HTTP client. ApiClient in
  does the sending.

  Written from RFC 7617 (Basic), 7616 (Digest), 6750 (Bearer), 9110
  (challenges), 5849 (OAuth 1), 6749 and 7636 (OAuth 2, PKCE) and from
  Amazon's description of Signature Version 4. The shape follows
  requests.auth, requests_oauthlib and botocore, whose results the tests
  compare; no source of them was translated.

  Adaptations:
    - Texts are UTF-8, also in Basic, where requests takes Latin-1.
    - TDigestAuth needs the challenge of the server before it can answer:
      send the request, give it the WWW-Authenticate of the 401, send again.
    - Nonce and time of a signature can be given, for tests.

  Not here: Digest with auth-int, OAuth 1 with RSA, OAuth 2 with
  client_assertion, Kerberos and NTLM, SigV4a and signing in chunks. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateUtils, PyTypes, Json, Base64X, UrlParser, TimeX,
  Cryptography;

type
  EWebAuth = class(Exception);

  { names and values: headers, or the fields of a form }
  TFields = record
    Names, Values: TStringArray;
    procedure Add(const Name, Value: string);
    { without regard to case; Default if there is none }
    function Get(const Name: string; const Default: string = ''): string;
    function Has(const Name: string): Boolean;
    function Count: Integer;
    { a=1&b=2, with + for blanks }
    function Encoded: string;
  end;

  { one of WWW-Authenticate, or Authorization }
  TChallenge = record
    Scheme: string;
    { 'Basic dXNlcjpwYXNz' has a token, others have parameters }
    Token: string;
    Params: TFields;
  end;
  TChallenges = array of TChallenge;

  { HTTPDigestAuth: one user at one server }
  TDigestAuth = class
  private
    FUser, FPassword: string;
    FChallenge: TChallenge;
    FCount: Integer;
    FNonce: string;
  public
    constructor Create(const User, Password: string);
    { takes the WWW-Authenticate of a 401; False if it asks for no Digest
      that is known here }
    function Learn(const WwwAuthenticate: string): Boolean;
    { True once there is a challenge }
    function Ready: Boolean;
    { the Authorization for a request; Uri is path and query. ClientNonce
      is made up if it is '' }
    function Header(const Method, Uri: string;
      const ClientNonce: string = ''): string;
  end;

  { ---- OAuth 1 ---- }

  TOAuth1 = record
    ClientKey, ClientSecret: string;
    { '' until there are some }
    Token, TokenSecret: string;
    { for the first step: where the user comes back to, or oob }
    Callback: string;
    { for the last step: what the user brings back }
    Verifier: string;
    Realm: string;
    { HMAC-SHA1, HMAC-SHA256, HMAC-SHA512 or PLAINTEXT }
    Method: string;
  end;

  { ---- OAuth 2 ---- }

  { the server said no; Code is error, such as invalid_grant }
  EOAuth2 = class(EWebAuth)
  public
    Code: string;
  end;

  TOAuth2Token = record
    AccessToken, TokenType, RefreshToken, IdToken: string;
    Scope: TStringArray;
    { seconds since 1970, or 0 if the server did not say }
    ExpiresAt: Double;
    { all that came }
    Data: TJsonValue;
    { it ends within so many seconds }
    function Expired(Within: Double = 0): Boolean;
    { the Authorization of a request }
    function Header: string;
  end;

  { ---- AWS ---- }

  TAwsKeys = record
    AccessKey, SecretKey: string;
    { of temporary keys, or '' }
    SessionToken: string;
  end;

{ ---- Basic, Bearer, Digest ---- }

{ the value of Authorization }
function BasicAuth(const User, Password: string): string;
{ for a server: False if this is no Basic }
function ReadBasic(const Authorization: string; out User, Password: string):
  Boolean;
function BearerAuth(const Token: string): string;
{ '' if this is no Bearer }
function ReadBearer(const Authorization: string): string;
{ the parts of WWW-Authenticate, which may name several ways }
function ParseChallenges(const Header: string): TChallenges;
{ for a server: is this the answer of one who knows the password? The nonce
  has to be compared by the caller, who gave it out }
function CheckDigest(const Authorization, Method, User, Password: string):
  Boolean;

{ ---- OAuth 1 ---- }

{ with HMAC-SHA1 }
function OAuth1(const ClientKey, ClientSecret: string;
  const Token: string = ''; const TokenSecret: string = ''): TOAuth1;
{ the Authorization for a request; Form holds the fields of the body if it
  is a form }
function OAuth1Header(const Auth: TOAuth1; const Method, Url: string;
  const Form: TFields; const Nonce: string = ''; Time: Int64 = 0): string;
{ the answer to the first and the last step: oauth_token=...&... }
function ReadForm(const Text: string): TFields;

{ ---- OAuth 2 ---- }

{ a text that cannot be guessed, for State }
function NewState: string;
{ PKCE: keep the verifier, send its challenge }
function NewPkceVerifier: string;
function PkceChallenge(const Verifier: string): string;
{ where to send the user. PkceVerifier: '' for none }
function AuthorizationUrl(const Url, ClientId, State: string;
  const Scope: TStringArray = nil; const RedirectUri: string = '';
  const PkceVerifier: string = ''): string;
{ the code in the address the user came back to; raises EOAuth2 if the
  state is another one or the user refused }
function CodeOfRedirect(const Url, State: string): string;
{ the forms for the token endpoint }
function CodeForm(const Code, ClientId: string;
  const RedirectUri: string = ''; const PkceVerifier: string = ''): TFields;
function ClientCredentialsForm(const Scope: TStringArray = nil): TFields;
function PasswordForm(const User, Password: string;
  const Scope: TStringArray = nil): TFields;
function RefreshForm(const RefreshToken: string): TFields;
{ the answer of the token endpoint, as JSON or as a form; Now: 0 for the
  time of the computer }
function ReadToken(const Text: string; Now: Double = 0): TOAuth2Token;

{ ---- AWS Signature Version 4 ---- }

function AwsKeys(const AccessKey, SecretKey: string;
  const SessionToken: string = ''): TAwsKeys;
{ the headers that have to be added to a request: X-Amz-Date,
  Authorization and, if needed, X-Amz-Security-Token and
  X-Amz-Content-SHA256 (for S3). Headers: others that are to be signed,
  such as Content-Type and X-Amz-Target }
function AwsSign(const Keys: TAwsKeys; const Region, Service, Method, Url:
  string; const Headers: TFields; const Body: string; Time: Int64 = 0):
  TFields;
{ an address that anybody can use for so many seconds }
function AwsPresign(const Keys: TAwsKeys; const Region, Service, Method,
  Url: string; Expires: Integer = 3600; Time: Int64 = 0): string;

implementation

{ ---- Fields ---- }

procedure Append(var List: TStringArray; const Item: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Item;
end;

{ names can come more than once, and the order is kept }
procedure TFields.Add(const Name, Value: string);
begin
  Append(Names, Name);
  Append(Values, Value);
end;

function TFields.Count: Integer;
begin
  Result := Length(Names);
end;

{ the first value; the names do not care about capitals, as with headers }
function TFields.Get(const Name, Default: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if SameText(Names[I], Name) then
      Exit(Values[I]);
  Result := Default;
end;

function TFields.Has(const Name: string): Boolean;
var
  Item: string;
begin
  Result := False;
  for Item in Names do
    Result := Result or SameText(Item, Name);
end;

{ as in a form or after the ? of an address }
function TFields.Encoded: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + '&';
    Result := Result + UrlParser.QuotePlus(Names[I]) + '=' +
      UrlParser.QuotePlus(Values[I]);
  end;
end;

{ the reverse; True keeps names without a value }
function ReadForm(const Text: string): TFields;
var
  Pair: TNameValuePair;
begin
  Result.Names := nil;
  Result.Values := nil;
  for Pair in UrlParser.ParseQsl(Text, True) do
    Result.Add(Pair.Name, Pair.Value);
end;

{ random text that can stand in an address: 4 characters for 3 bytes }
function NewText(Bytes: Integer): string;
begin
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(
    Cryptography.RandomBytes(Bytes)));
  while Result.EndsWith('=') do
    SetLength(Result, Length(Result) - 1);
end;

{ ---- Basic, Bearer ---- }

function BasicAuth(const User, Password: string): string;
begin
  { the first colon ends the name, so the server would take it for a part of
    the password }
  if Pos(':', User) > 0 then
    raise EWebAuth.Create('The name of a user cannot hold a colon');
  Result := 'Basic ' + Base64X.B64Encode(Cryptography.BytesOf(User + ':' +
    Password));
end;

{ what follows the scheme, or '' for another scheme }
function AfterScheme(const Header, Scheme: string): string;
begin
  Result := '';
  if SameText(Copy(Header, 1, Length(Scheme) + 1), Scheme + ' ') then
    Result := Trim(Copy(Header, Length(Scheme) + 2, MaxInt));
end;

{ for servers: False if there is no name and password in it }
function ReadBasic(const Authorization: string; out User, Password: string):
  Boolean;
var
  Text: string;
  P: Integer;
begin
  User := '';
  Password := '';
  Text := AfterScheme(Authorization, 'Basic');
  try
    Text := Cryptography.StrOf(Base64X.B64DecodeStrict(Text));
  except
    on Exception do
      Exit(False);
  end;
  P := Pos(':', Text);
  Result := P > 0;
  if not Result then
    Exit;
  { the password may have colons }
  User := Copy(Text, 1, P - 1);
  Password := Copy(Text, P + 1, MaxInt);
end;

function BearerAuth(const Token: string): string;
begin
  Result := 'Bearer ' + Token;
end;

function ReadBearer(const Authorization: string): string;
begin
  Result := AfterScheme(Authorization, 'Bearer');
end;

{ ---- Challenges ---- }

{ a server can offer several ways, in one header and separated by commas,
  which also separate the parameters. So each word must be looked at to tell
  what it is }
function ParseChallenges(const Header: string): TChallenges;
const
  { the characters of a token in RFC 9110 }
  TOKEN = ['a'..'z', 'A'..'Z', '0'..'9', '!', '#', '$', '%', '&', '''',
    '*', '+', '-', '.', '^', '_', '`', '|', '~'];
var
  P: Integer;
  Name, Value: string;

  procedure SkipBlanks;
  begin
    while (P <= Length(Header)) and (Header[P] in [' ', #9]) do
      Inc(P);
  end;

  { the longest run of these characters }
  function Word(const Chars: TSysCharSet): string;
  var
    Start: Integer;
  begin
    Start := P;
    while (P <= Length(Header)) and (Header[P] in Chars) do
      Inc(P);
    Result := Copy(Header, Start, P - Start);
  end;

  { a text in quotes, where a backslash takes the next character as it is }
  function Quoted: string;
  begin
    Result := '';
    Inc(P);
    while (P <= Length(Header)) and (Header[P] <> '"') do
    begin
      if (Header[P] = '\') and (P < Length(Header)) then
        Inc(P);
      Result := Result + Header[P];
      Inc(P);
    end;
    Inc(P);
  end;

  { is there a single = after the word, as in name=value }
  function IsParam: Boolean;
  var
    Q: Integer;
  begin
    Q := P;
    while (Q <= Length(Header)) and (Header[Q] in [' ', #9]) do
      Inc(Q);
    Result := Copy(Header, Q, 1) = '=';
    repeat
      Inc(Q);
    until (Q > Length(Header)) or not (Header[Q] in [' ', #9]);
    { == is the end of a base64 token, and = before a comma or the end is one
      too }
    Result := Result and (Q <= Length(Header)) and
      not (Header[Q] in ['=', ',']);
  end;

var
  Start: Integer;
begin
  Result := nil;
  P := 1;
  while P <= Length(Header) do
  begin
    while (P <= Length(Header)) and (Header[P] in [' ', #9, ',']) do
      Inc(P);
    if P > Length(Header) then
      Break;
    { either the name of a parameter or that of a scheme }
    Name := Word(TOKEN);
    if Name = '' then
      raise EWebAuth.Create('This is no challenge: ' + Header);
    { a parameter belongs to the scheme before it }
    if IsParam and (Result <> nil) then
    begin
      SkipBlanks;
      Inc(P);
      SkipBlanks;
      if Copy(Header, P, 1) = '"' then
        Value := Quoted
      else
        { some servers leave out the quotes around values that need them }
        Value := Word(TOKEN + ['/', '=', ':']);
      Result[High(Result)].Params.Add(LowerCase(Name), Value);
      Continue;
    end;
    { a new way; what follows may be a token in Base64 }
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Scheme := Name;
    if Copy(Header, P, 1) <> ' ' then
      { a scheme without anything, such as Negotiate }
      Continue;
    SkipBlanks;
    Start := P;
    Value := Word(TOKEN + ['/']);
    { not a parameter: then perhaps a token }
    if not IsParam then
    begin
      Value := Value + Word(['=']);
      SkipBlanks;
      if (Value <> '') and ((P > Length(Header)) or (Header[P] = ',')) then
      begin
        Result[High(Result)].Token := Value;
        Continue;
      end;
    end;
    { a parameter: go back and let the loop read it }
    P := Start;
  end;
end;

{ ---- Digest ---- }

{ False for an algorithm that is not known here }
{ the algorithms of RFC 7616 and the old ones that servers still use }
function DigestHash(const Algorithm: string; out Hash: THashName;
  out Session: Boolean): Boolean;
var
  Name: string;
begin
  Name := UpperCase(Algorithm);
  { -sess: the password is hashed once per session }
  Session := Name.EndsWith('-SESS');
  if Session then
    SetLength(Name, Length(Name) - 5);
  Hash := hnMD5;
  Result := True;
  case Name of
    '', 'MD5': ;
    'SHA': Hash := hnSHA1;
    'SHA-256': Hash := hnSHA256;
    'SHA-512': Hash := hnSHA512;
  else
    Result := False;
  end;
end;

{ the response field; Qop is '' or auth }
function DigestResponse(const Algorithm, User, Realm, Password, Method, Uri,
  Nonce, Count, ClientNonce, Qop: string): string;
var
  Hash: THashName;
  Session: Boolean;
  A1, A2: string;

  function H(const Text: string): string;
  begin
    Result := Cryptography.ToHex(Cryptography.Digest(Text, Hash));
  end;

begin
  { raises, as the caller has checked it before }
  if not DigestHash(Algorithm, Hash, Session) then
    raise EWebAuth.Create('Unknown algorithm: ' + Algorithm);
  { the password never goes over the line, only hashes with the nonce of the
    server in them }
  A1 := H(User + ':' + Realm + ':' + Password);
  if Session then
    A1 := H(A1 + ':' + Nonce + ':' + ClientNonce);
  { the request is in the hash, so an answer cannot be used for another
    address }
  A2 := H(Method + ':' + Uri);
  { without qop it is the old form of RFC 2069 }
  if Qop = '' then
    Result := H(A1 + ':' + Nonce + ':' + A2)
  else
    Result := H(A1 + ':' + Nonce + ':' + Count + ':' + ClientNonce + ':' +
      Qop + ':' + A2);
end;

{ remembers the password for later challenges }
constructor TDigestAuth.Create(const User, Password: string);
begin
  inherited Create;
  FUser := User;
  FPassword := Password;
end;

{ qop is a list; auth-int, which also covers the body, is not supported }
function HasAuth(const Qop: string): Boolean;
var
  Item: string;
begin
  Result := False;
  for Item in Qop.Split([',']) do
    Result := Result or SameText(Trim(Item), 'auth');
end;

{ takes the first challenge that it can answer; False if there is none }
function TDigestAuth.Learn(const WwwAuthenticate: string): Boolean;
var
  C: TChallenge;
  Hash: THashName;
  Session: Boolean;
begin
  Result := False;
  { the server names the one it likes best first }
  for C in ParseChallenges(WwwAuthenticate) do
    if SameText(C.Scheme, 'Digest') and DigestHash(C.Params.Get('algorithm'),
      Hash, Session) and ((C.Params.Get('qop') = '') or
      HasAuth(C.Params.Get('qop'))) then
    begin
      FChallenge := C;
      { the count belongs to the nonce }
      if FChallenge.Params.Get('nonce') <> FNonce then
        FCount := 0;
      FNonce := FChallenge.Params.Get('nonce');
      Exit(True);
    end;
end;

{ from the second request on the answer can go along at once }
function TDigestAuth.Ready: Boolean;
begin
  Result := FNonce <> '';
end;

{ a text in quotes, with a backslash before quotes and backslashes }
function QuotedText(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(S, '\', '\\',
    [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"';
end;

{ the header for one request. ClientNonce is only given by tests }
function TDigestAuth.Header(const Method, Uri, ClientNonce: string): string;
var
  Nonce, Qop, Count: string;
  P: TFields;
begin
  if not Ready then
    raise EWebAuth.Create('There is no challenge yet');
  P := FChallenge.Params;
  { the server refuses a count that it has seen, so nobody can send a request
    twice }
  Inc(FCount);
  Count := LowerCase(IntToHex(FCount, 8));
  Nonce := ClientNonce;
  if Nonce = '' then
    Nonce := NewText(12);
  Qop := '';
  if P.Get('qop') <> '' then
    Qop := 'auth';
  Result := 'Digest username=' + QuotedText(FUser) + ', realm=' +
    QuotedText(P.Get('realm')) + ', nonce=' + QuotedText(FNonce) + ', uri=' +
    QuotedText(Uri) + ', response="' + DigestResponse(P.Get('algorithm'),
    FUser, P.Get('realm'), FPassword, UpperCase(Method), Uri, FNonce, Count,
    Nonce, Qop) + '"';
  { what the server wants back unchanged }
  if P.Has('opaque') then
    Result := Result + ', opaque=' + QuotedText(P.Get('opaque'));
  if P.Has('algorithm') then
    Result := Result + ', algorithm=' + P.Get('algorithm');
  if Qop <> '' then
    Result := Result + ', qop=auth, nc=' + Count + ', cnonce="' + Nonce +
      '"';
end;

{ for servers: whether an answer is right. The nonce and the count have to be
  checked by the caller }
function CheckDigest(const Authorization, Method, User, Password: string):
  Boolean;
var
  List: TChallenges;
  P: TFields;
begin
  Result := False;
  try
    List := ParseChallenges(Authorization);
    { exactly one, and Digest }
    if (Length(List) <> 1) or not SameText(List[0].Scheme, 'Digest') then
      Exit;
    P := List[0].Params;
    if (P.Get('username') <> User) or ((P.Get('qop') <> '') and
      not SameText(P.Get('qop'), 'auth')) then
      Exit;
    { compared in a constant time }
    Result := Cryptography.BytesEqual(LowerCase(P.Get('response')),
      DigestResponse(P.Get('algorithm'), User, P.Get('realm'), Password,
      Method, P.Get('uri'), P.Get('nonce'), P.Get('nc'), P.Get('cnonce'),
      P.Get('qop')));
  except
    on EWebAuth do
      Result := False;
  end;
end;

{ every request gets a signature over its method, address and parameters }
{ ---- OAuth 1 ---- }

{ all but letters, digits and - . _ ~ }
{ RFC 5849 wants this and no other encoding; a blank is %20 and not a plus }
function Strict(const S: string): string;
begin
  Result := UrlParser.Quote(S, '~');
end;

function OAuth1(const ClientKey, ClientSecret, Token, TokenSecret: string):
  TOAuth1;
begin
  Result.ClientKey := ClientKey;
  Result.ClientSecret := ClientSecret;
  Result.Token := Token;
  Result.TokenSecret := TokenSecret;
  Result.Callback := '';
  Result.Verifier := '';
  Result.Realm := '';
  Result.Method := 'HMAC-SHA1';
end;

{ insertion sort: there are only a few fields }
procedure Sort(var List: TStringArray);
var
  I, J: Integer;
  Item: string;
begin
  for I := 1 to High(List) do
  begin
    Item := List[I];
    J := I - 1;
    { by the bytes, as the RFC demands, not by the rules of a language }
    while (J >= 0) and (CompareStr(List[J], Item) > 0) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := Item;
  end;
end;

{ name=value, encoded and in order }
{ sorted by name, then by value }
function Normalized(const Fields: TFields): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := nil;
  SetLength(Lines, Fields.Count);
  { #1 comes before all that can follow a name }
  for I := 0 to High(Lines) do
    Lines[I] := Strict(Fields.Names[I]) + #1 + Strict(Fields.Values[I]);
  Sort(Lines);
  Result := StringReplace(string.Join('&', Lines), #1, '=',
    [rfReplaceAll]);
end;

{ the host in small letters and without the port that goes without saying }
function HostOf(const Url: TSplitResult): string;
begin
  Result := LowerCase(Url.Netloc);
  { a name and password in front do not belong to the host }
  if Pos('@', Result) > 0 then
    Result := Copy(Result, LastDelimiter('@', Result) + 1, MaxInt);
  if (Url.Scheme = 'http') and Result.EndsWith(':80') then
    SetLength(Result, Length(Result) - 3)
  else if (Url.Scheme = 'https') and Result.EndsWith(':443') then
    SetLength(Result, Length(Result) - 4);
end;

{ the header Authorization for one request }
function OAuth1Header(const Auth: TOAuth1; const Method, Url: string;
  const Form: TFields; const Nonce: string; Time: Int64): string;
var
  Own, All: TFields;
  Parts: TSplitResult;
  I: Integer;
  Key, Base, Signature: string;
  Hash: THashName;

  { empty fields are left out }
  procedure Put(const Name, Value: string);
  begin
    if Value <> '' then
      Own.Add(Name, Value);
  end;

begin
  Own.Names := nil;
  Own.Values := nil;
  { a fresh one for each request, except in tests }
  if Nonce = '' then
    Put('oauth_nonce', NewText(16))
  else
    Put('oauth_nonce', Nonce);
  if Time = 0 then
    Time := Trunc(TimeX.PyTime);
  Put('oauth_timestamp', IntToStr(Time));
  Put('oauth_version', '1.0');
  Put('oauth_signature_method', Auth.Method);
  Put('oauth_consumer_key', Auth.ClientKey);
  Put('oauth_token', Auth.Token);
  Put('oauth_callback', Auth.Callback);
  Put('oauth_verifier', Auth.Verifier);

  { signed are the parameters of the address, those of the form and those of
    OAuth together }
  Parts := UrlParser.UrlSplit(Url);
  All := ReadForm(Parts.Query);
  for I := 0 to Form.Count - 1 do
    All.Add(Form.Names[I], Form.Values[I]);
  for I := 0 to Own.Count - 1 do
    All.Add(Own.Names[I], Own.Values[I]);
  { an address without a path means / }
  if Parts.Path = '' then
    Parts.Path := '/';
  { three parts, each encoded once more: method, address without its query,
    parameters }
  Base := UpperCase(Method) + '&' + Strict(Parts.Scheme + '://' +
    HostOf(Parts) + Parts.Path) + '&' + Strict(Normalized(All));
  { two secrets with an & between, which stays even if there is no token }
  Key := Strict(Auth.ClientSecret) + '&' + Strict(Auth.TokenSecret);
  Hash := hnSHA1;
  case Auth.Method of
    'HMAC-SHA1': ;
    'HMAC-SHA256': Hash := hnSHA256;
    'HMAC-SHA512': Hash := hnSHA512;
    'PLAINTEXT': ;
  else
    raise EWebAuth.Create('Unknown signature method: ' + Auth.Method);
  end;
  { only over https: the secrets themselves are sent }
  if Auth.Method = 'PLAINTEXT' then
    Signature := Key
  else
    Signature := Base64X.B64Encode(Cryptography.BytesOf(Cryptography.Hmac(
      Key, Base, Hash)));
  Own.Add('oauth_signature', Signature);

  Result := 'OAuth ';
  if Auth.Realm <> '' then
    { the realm is not a part of the signature }
    Result := Result + 'realm="' + Auth.Realm + '", ';
  for I := 0 to Own.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Own.Names[I] + '="' + Strict(Own.Values[I]) + '"';
  end;
end;

{ ---- OAuth 2 ---- }

{ comes back with the redirect, and shows that the answer belongs to our
  question }
function NewState: string;
begin
  Result := NewText(24);
end;

{ 64 characters; RFC 7636 wants 43 to 128 }
function NewPkceVerifier: string;
begin
  Result := NewText(48);
end;

{ only the hash goes through the browser. The verifier is shown later to the
  token server, so a stolen code is of no use }
function PkceChallenge(const Verifier: string): string;
begin
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(
    Cryptography.Digest(Verifier)));
  while Result.EndsWith('=') do
    SetLength(Result, Length(Result) - 1);
end;

{ where the browser of the user is sent }
function AuthorizationUrl(const Url, ClientId, State: string;
  const Scope: TStringArray; const RedirectUri, PkceVerifier: string):
  string;
var
  F: TFields;
begin
  F.Names := nil;
  F.Values := nil;
  F.Add('response_type', 'code');
  F.Add('client_id', ClientId);
  if RedirectUri <> '' then
    F.Add('redirect_uri', RedirectUri);
  if Scope <> nil then
    { scopes are separated by blanks }
    F.Add('scope', string.Join(' ', Scope));
  if State <> '' then
    F.Add('state', State);
  if PkceVerifier <> '' then
  begin
    F.Add('code_challenge', PkceChallenge(PkceVerifier));
    F.Add('code_challenge_method', 'S256');
  end;
  { the address may have parameters already }
  if Pos('?', Url) > 0 then
    Result := Url + '&' + F.Encoded
  else
    Result := Url + '?' + F.Encoded;
end;

{ raises with the code of the RFC in a field, for programs to look at }
procedure Refuse(const Code, Description: string);
var
  E: EOAuth2;
begin
  if Description = '' then
    E := EOAuth2.Create('(' + Code + ')')
  else
    E := EOAuth2.Create('(' + Code + ') ' + Description);
  E.Code := Code;
  raise E;
end;

{ takes the code out of the address to which the browser came back }
function CodeOfRedirect(const Url, State: string): string;
var
  F: TFields;
begin
  F := ReadForm(UrlParser.UrlSplit(Url).Query);
  { first of all: is this the answer to our question }
  if F.Get('state') <> State then
    Refuse('mismatching_state', 'CSRF Warning! State not equal in request ' +
      'and response.');
  if F.Get('error') <> '' then
    Refuse(F.Get('error'), F.Get('error_description'));
  Result := F.Get('code');
  if Result = '' then
    Refuse('missing_code', 'Missing code parameter in response.');
end;

{ the forms that are sent to the token server: this one changes the code into
  a token }
function CodeForm(const Code, ClientId, RedirectUri, PkceVerifier: string):
  TFields;
begin
  Result.Names := nil;
  Result.Values := nil;
  Result.Add('grant_type', 'authorization_code');
  if ClientId <> '' then
    Result.Add('client_id', ClientId);
  Result.Add('code', Code);
  { must be the same as in the first request, if there was one }
  if RedirectUri <> '' then
    Result.Add('redirect_uri', RedirectUri);
  if PkceVerifier <> '' then
    Result.Add('code_verifier', PkceVerifier);
end;

{ for programs that act for themselves, with no user }
function ClientCredentialsForm(const Scope: TStringArray): TFields;
begin
  Result.Names := nil;
  Result.Values := nil;
  Result.Add('grant_type', 'client_credentials');
  if Scope <> nil then
    Result.Add('scope', string.Join(' ', Scope));
end;

{ the password of the user goes to the program; RFC 9700 advises against it }
function PasswordForm(const User, Password: string;
  const Scope: TStringArray): TFields;
begin
  Result.Names := nil;
  Result.Values := nil;
  Result.Add('grant_type', 'password');
  Result.Add('username', User);
  Result.Add('password', Password);
  if Scope <> nil then
    Result.Add('scope', string.Join(' ', Scope));
end;

{ a new token without asking the user again }
function RefreshForm(const RefreshToken: string): TFields;
begin
  Result.Names := nil;
  Result.Values := nil;
  Result.Add('grant_type', 'refresh_token');
  Result.Add('refresh_token', RefreshToken);
end;

{ reads the answer of a token server }
function ReadToken(const Text: string; Now: Double): TOAuth2Token;
var
  F: TFields;
  I: Integer;
  V: TJsonValue;

  { some servers send numbers as text and the other way round, so all are read
    as text }
  function Field(const Name: string): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 0 to High(V.Keys) do
      if V.Keys[K] = Name then
        case V.Values[K].Kind of
          jkString: Result := V.Values[K].StringValue;
          jkNumber: Result := Json.JsonDump(V.Values[K]);
        end;
  end;

begin
  V := Json.JsonNull;
  try
    V := Json.JsonParse(Text);
  except
    on Exception do
    begin
      { GitHub answers with a form }
      F := ReadForm(Text);
      V := Json.JsonObject(nil, []);
      V.Keys := F.Names;
      SetLength(V.Values, F.Count);
      for I := 0 to F.Count - 1 do
        V.Values[I] := Json.JsonString(F.Values[I]);
    end;
  end;
  { the errors come as JSON too }
  if Field('error') <> '' then
    Refuse(Field('error'), Field('error_description'));
  Result.AccessToken := Field('access_token');
  if Result.AccessToken = '' then
    Refuse('missing_token', 'Missing access token parameter.');
  Result.TokenType := Field('token_type');
  Result.RefreshToken := Field('refresh_token');
  Result.IdToken := Field('id_token');
  { blanks or, at some servers, commas }
  Result.Scope := nil;
  if Field('scope') <> '' then
    Result.Scope := StringReplace(Field('scope'), ',', ' ', [rfReplaceAll])
      .Split([' '], TStringSplitOptions.ExcludeEmpty);
  Result.ExpiresAt := 0;
  if Now = 0 then
    Now := TimeX.PyTime;
  { without a time the token counts as valid without an end }
  if StrToIntDef(Field('expires_in'), 0) > 0 then
    Result.ExpiresAt := Now + StrToInt(Field('expires_in'));
  { all fields, for what is special about a server }
  Result.Data := V;
end;

{ Within: some seconds before the end, for the way to the server }
function TOAuth2Token.Expired(Within: Double): Boolean;
begin
  Result := (ExpiresAt > 0) and (ExpiresAt - Within <= TimeX.PyTime);
end;

{ the only type in use; others would need a signature }
function TOAuth2Token.Header: string;
begin
  if (TokenType <> '') and not SameText(TokenType, 'bearer') then
    raise EWebAuth.Create('Tokens of the type ' + TokenType +
      ' are not supported');
  Result := BearerAuth(AccessToken);
end;

{ ---- AWS ---- }

{ the token is only there for temporary keys }
function AwsKeys(const AccessKey, SecretKey, SessionToken: string): TAwsKeys;
begin
  Result.AccessKey := AccessKey;
  Result.SecretKey := SecretKey;
  Result.SessionToken := SessionToken;
end;

{ UTC, in the short form of ISO 8601 }
function AwsTime(Time: Int64): string;
begin
  if Time = 0 then
    Time := Trunc(TimeX.PyTime);
  Result := FormatDateTime('yyyymmdd"T"hhnnss"Z"', UnixToDateTime(Time));
end;

{ S3 takes the path as it is, all others encode it once more }
function AwsPath(const Path, Service: string): string;
var
  Part: string;
  Parts: TStringArray;
begin
  { no path at all is / }
  if Path = '' then
    Exit('/');
  if Service = 's3' then
    Exit(Path);
  Parts := nil;
  { parts with dots are resolved, and double slashes become one }
  for Part in Path.Split(['/']) do
    if Part = '..' then
    begin
      if Length(Parts) > 0 then
        SetLength(Parts, Length(Parts) - 1);
    end
    else if (Part <> '.') and (Part <> '') then
      Append(Parts, Part);
  Result := '/' + string.Join('/', Parts);
  if Path.EndsWith('/') and (Parts <> nil) then
    Result := Result + '/';
  { encoded, though it was already }
  Result := UrlParser.Quote(Result, '/~');
end;

{ runs of blanks count as one }
function OneLine(const S: string): string;
begin
  Result := string.Join(' ', S.Split([' ', #9, #10, #13],
    TStringSplitOptions.ExcludeEmpty));
end;

{ the key for the signature is good only for one day, region and service, so
  the secret key itself never leaves this program }
function AwsSignature(const Keys: TAwsKeys; const Region, Service, Date,
  Request: string): string;
var
  Key, Scope: string;
begin
  Scope := Copy(Date, 1, 8) + '/' + Region + '/' + Service +
    '/aws4_request';
  { HMAC with SHA-256, the default of Hmac, each result being the key of the
    next }
  Key := Cryptography.Hmac('AWS4' + Keys.SecretKey, Copy(Date, 1, 8));
  Key := Cryptography.Hmac(Key, Region);
  Key := Cryptography.Hmac(Key, Service);
  Key := Cryptography.Hmac(Key, 'aws4_request');
  { signed is the hash of the request, with the time and the scope }
  Result := Cryptography.ToHex(Cryptography.Hmac(Key, 'AWS4-HMAC-SHA256'#10 +
    Date + #10 + Scope + #10 + Cryptography.ToHex(Cryptography.Digest(
    Request))));
end;

{ returns the headers that have to be added to the request }
function AwsSign(const Keys: TAwsKeys; const Region, Service, Method, Url:
  string; const Headers: TFields; const Body: string; Time: Int64):
  TFields;
var
  Parts: TSplitResult;
  Date, BodyHash, Lines, Names: string;
  List: TStringArray;
  I, P: Integer;
begin
  Parts := UrlParser.UrlSplit(Url);
  Date := AwsTime(Time);
  { the body is covered by its hash, also if it is empty }
  BodyHash := Cryptography.ToHex(Cryptography.Digest(Body));
  Result.Names := nil;
  Result.Values := nil;
  Result.Add('X-Amz-Date', Date);
  if Keys.SessionToken <> '' then
    Result.Add('X-Amz-Security-Token', Keys.SessionToken);
  { S3 wants the hash in a header as well }
  if Service = 's3' then
    Result.Add('X-Amz-Content-SHA256', BodyHash);
  { host and all that was given are signed }
  List := TStringArray.Create('host'#1 + HostOf(Parts));
  { #1 between name and value sorts before any character of a name }
  for I := 0 to Result.Count - 1 do
    Append(List, LowerCase(Result.Names[I]) + #1 + Result.Values[I]);
  for I := 0 to Headers.Count - 1 do
    { the host comes from the address }
    if not SameText(Headers.Names[I], 'host') then
      Append(List, LowerCase(Trim(Headers.Names[I])) + #1 +
        OneLine(Headers.Values[I]));
  Sort(List);
  Lines := '';
  Names := '';
  for I := 0 to High(List) do
  begin
    P := Pos(#1, List[I]);
    Lines := Lines + Copy(List[I], 1, P - 1) + ':' + Copy(List[I], P + 1,
      MaxInt) + #10;
    if I > 0 then
      { the names that are signed, so that the server knows which to look at }
      Names := Names + ';';
    Names := Names + Copy(List[I], 1, P - 1);
  end;
  Result.Add('Authorization', 'AWS4-HMAC-SHA256 Credential=' +
    Keys.AccessKey + '/' + Copy(Date, 1, 8) + '/' + Region + '/' + Service +
    '/aws4_request, SignedHeaders=' + Names + ', Signature=' +
    { the canonical request: method, path, query, headers, their names, hash
      of the body }
    AwsSignature(Keys, Region, Service, Date, UpperCase(Method) + #10 +
    AwsPath(Parts.Path, Service) + #10 + Normalized(ReadForm(Parts.Query)) +
    #10 + Lines + #10 + Names + #10 + BodyHash));
end;

{ an address that is good for some time without any headers, for example to
  hand out a file }
function AwsPresign(const Keys: TAwsKeys; const Region, Service, Method,
  Url: string; Expires: Integer; Time: Int64): string;
var
  Parts: TSplitResult;
  Date, BodyHash, Query: string;
  F: TFields;
begin
  Parts := UrlParser.UrlSplit(Url);
  Date := AwsTime(Time);
  F := ReadForm(Parts.Query);
  { all goes into the query, and the query is signed }
  F.Add('X-Amz-Algorithm', 'AWS4-HMAC-SHA256');
  F.Add('X-Amz-Credential', Keys.AccessKey + '/' + Copy(Date, 1, 8) + '/' +
    Region + '/' + Service + '/aws4_request');
  F.Add('X-Amz-Date', Date);
  F.Add('X-Amz-Expires', IntToStr(Expires));
  F.Add('X-Amz-SignedHeaders', 'host');
  if Keys.SessionToken <> '' then
    F.Add('X-Amz-Security-Token', Keys.SessionToken);
  if Service = 's3' then
    { the body is not known yet }
    BodyHash := 'UNSIGNED-PAYLOAD'
  else
    BodyHash := Cryptography.ToHex(Cryptography.Digest(''));
  Query := Normalized(F);
  Result := Parts.Scheme + '://' + Parts.Netloc + Parts.Path + '?' + Query +
    '&X-Amz-Signature=' + AwsSignature(Keys, Region, Service, Date,
    UpperCase(Method) + #10 + AwsPath(Parts.Path, Service) + #10 + Query +
    #10'host:' + HostOf(Parts) + #10#10'host'#10 + BodyHash);
end;

end.
