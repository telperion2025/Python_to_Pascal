program test_WebAuth;

{ Console test runner for WebAuth. What the headers and addresses should be
  comes from requests, oauthlib and botocore (src/webauth_goldens.py) and
  from the examples of the RFCs.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Json, WebAuth;

{$I webauth_goldens.inc}

const
  RFC_NONCE = '7ypf/xlj9XXwfDPEoM4URrv/xwf94BcCAzFZH4GiTo0v';
  RFC_CNONCE = 'f2/wE4q74E6zIJEtWaHKaf5wv/H5QzzpXusqGemxURZJ';

function Empty: TFields;
begin
  Result.Names := nil;
  Result.Values := nil;
end;

procedure TestBasic;
var
  User, Password: string;
begin
  TestKit.CheckStr(BASIC, WebAuth.BasicAuth('Aladdin', 'open: sesame'),
    'Basic');
  TestKit.Check(WebAuth.ReadBasic(BASIC, User, Password), 'read Basic');
  TestKit.CheckStr('Aladdin/open: sesame', User + '/' + Password,
    'user and password');
  TestKit.Check(WebAuth.ReadBasic('basic  dTo=', User, Password),
    'small letters, no password');
  TestKit.Check(not WebAuth.ReadBasic('Basic !!!', User, Password),
    'no Base64');
  TestKit.Check(not WebAuth.ReadBasic('Basic dXNlcg==', User, Password),
    'no colon');
  TestKit.Check(not WebAuth.ReadBasic('', User, Password), 'no header');
  TestKit.CheckStr('t', WebAuth.ReadBearer(WebAuth.BearerAuth('t')),
    'Bearer');
  TestKit.CheckStr('', WebAuth.ReadBearer(BASIC), 'no Bearer');
  User := '';
  try
    WebAuth.BasicAuth('a:b', 'c');
  except
    on E: EWebAuth do
      User := 'refused';
  end;
  TestKit.CheckStr('refused', User, 'colon in the name');
end;

procedure TestChallenges;
var
  C: TChallenges;

  function Show(const Header: string): string;
  var
    One: TChallenge;
    I: Integer;
  begin
    Result := '';
    for One in WebAuth.ParseChallenges(Header) do
    begin
      Result := Result + '[' + One.Scheme + ' ' + One.Token;
      for I := 0 to One.Params.Count - 1 do
        Result := Result + '|' + One.Params.Names[I] + '=' +
          One.Params.Values[I];
      Result := Result + ']';
    end;
  end;

begin
  TestKit.CheckStr('[Basic |realm=a, "b"|charset=UTF-8]',
    Show('Basic realm="a, \"b\"", charset=UTF-8'), 'one');
  TestKit.CheckStr('[Newauth |realm=apps|type=1|title=Login to "apps"]' +
    '[Basic |realm=simple]', Show('Newauth realm="apps", type=1, title=' +
    '"Login to \"apps\"", Basic realm="simple"'), 'two, of RFC 9110');
  TestKit.CheckStr('[Negotiate ][Basic |realm=x]',
    Show('Negotiate, Basic realm = "x"'), 'one without parameters');
  TestKit.CheckStr('[Basic dXNlcg==]', Show('Basic dXNlcg=='), 'token');
  TestKit.CheckStr('[NTLM TlRM=][Digest |a=b]', Show('NTLM TlRM=, Digest a=b'),
    'token, then another');
  TestKit.CheckStr('', Show(' , '), 'nothing');
  C := WebAuth.ParseChallenges('Digest QOP="auth", nonce=abc');
  TestKit.CheckStr('auth', C[0].Params.Get('qop'), 'Get');
  TestKit.CheckStr('none', C[0].Params.Get('x', 'none'), 'Get, default');
end;

procedure TestDigest;
var
  I: Integer;
  A: TDigestAuth;
  C: TChallenges;
  Header: string;
begin
  for I := 0 to High(DIGESTS) do
  begin
    A := TDigestAuth.Create('Mufasa', 'Circle Of Life');
    TestKit.Check(not A.Ready, 'not ready');
    TestKit.Check(A.Learn(DIGESTS[I, 0]), 'learn ' + IntToStr(I));
    Header := A.Header(DIGESTS[I, 1], DIGESTS[I, 2], DIGESTS[I, 4]);
    C := WebAuth.ParseChallenges(Header);
    TestKit.CheckStr(DIGESTS[I, 3], C[0].Params.Get('response'),
      'response ' + IntToStr(I));
    TestKit.Check(WebAuth.CheckDigest(Header, DIGESTS[I, 1], 'Mufasa',
      'Circle Of Life'), 'server ' + IntToStr(I));
    TestKit.Check(not WebAuth.CheckDigest(Header, DIGESTS[I, 1], 'Mufasa',
      'Circle of Life'), 'other password ' + IntToStr(I));
    TestKit.Check(not WebAuth.CheckDigest(Header, 'DELETE', 'Mufasa',
      'Circle Of Life'), 'other method ' + IntToStr(I));
    { the second request counts on }
    Header := A.Header('GET', '/');
    TestKit.Check(WebAuth.CheckDigest(Header, 'GET', 'Mufasa',
      'Circle Of Life'), 'again ' + IntToStr(I));
    if Pos('nc=', Header) > 0 then
      TestKit.CheckStr('00000002', WebAuth.ParseChallenges(Header)[0]
        .Params.Get('nc'), 'count ' + IntToStr(I));
    A.Free;
  end;
  { RFC 7616, 3.9.1 }
  A := TDigestAuth.Create('Mufasa', 'Circle of Life');
  TestKit.Check(A.Learn('Digest realm="http-auth@example.org", qop="auth, ' +
    'auth-int", algorithm=SHA-512-256, nonce="x", Digest realm=' +
    '"http-auth@example.org", qop="auth, auth-int", algorithm=SHA-256, ' +
    'nonce="' + RFC_NONCE + '", opaque="FQhe"'), 'the second is known');
  Header := A.Header('GET', '/dir/index.html', RFC_CNONCE);
  TestKit.CheckStr('Digest username="Mufasa", realm="http-auth@example.org"' +
    ', nonce="' + RFC_NONCE + '", uri="/dir/index.html", response="' +
    '753927fa0e85d155564e2e272a28d1802ca10daf4496794697cf8db5856cb6c1", ' +
    'opaque="FQhe", algorithm=SHA-256, qop=auth, nc=00000001, cnonce="' +
    RFC_CNONCE + '"', Header, 'RFC 7616');
  TestKit.Check(A.Learn('Digest realm="r", algorithm=MD5-sess, qop=auth, ' +
    'nonce=n'), 'MD5-sess');
  TestKit.Check(WebAuth.CheckDigest(A.Header('GET', '/'), 'GET', 'Mufasa',
    'Circle of Life'), 'MD5-sess, both sides');
  TestKit.Check(not A.Learn('Basic realm="x"'), 'no Digest');
  TestKit.Check(not A.Learn('Digest realm="x", nonce=a, qop="auth-int"'),
    'auth-int only');
  A.Free;
  TestKit.Check(not WebAuth.CheckDigest('', 'GET', 'a', 'b'), 'empty');
  TestKit.Check(not WebAuth.CheckDigest('Digest username="a", ' +
    'algorithm=X, response=""', 'GET', 'a', 'b'), 'unknown algorithm');
end;

{ in the order of the names, as the goldens }
function InOrder(const Header: string): string;
var
  Parts: TStringArray;
  I, J: Integer;
  Item: string;
begin
  Parts := Copy(Header, 7, MaxInt).Split([', ']);
  for I := 0 to High(Parts) do
    for J := 0 to High(Parts) - 1 do
      if CompareStr(Parts[J], Parts[J + 1]) > 0 then
      begin
        Item := Parts[J];
        Parts[J] := Parts[J + 1];
        Parts[J + 1] := Item;
      end;
  Result := string.Join('&', Parts);
end;

procedure TestOAuth1;
var
  I: Integer;
  A: TOAuth1;
  Form: TFields;
begin
  for I := 0 to High(OAUTH1S) do
  begin
    if OAUTH1S[I, 3] = 'yes' then
    begin
      A := WebAuth.OAuth1('key&1', 'secret/2', 'tok', 's 3');
      A.Verifier := 'v';
    end
    else
    begin
      A := WebAuth.OAuth1('key&1', 'secret/2');
      A.Callback := 'https://me.org/back?x=1';
    end;
    A.Method := OAUTH1S[I, 4];
    TestKit.CheckStr(OAUTH1S[I, 5], InOrder(WebAuth.OAuth1Header(A,
      OAUTH1S[I, 0], OAUTH1S[I, 1], WebAuth.ReadForm(OAUTH1S[I, 2]),
      '4572616e48616d6d65724c61686176', NOW)), 'OAuth 1 ' + OAUTH1S[I, 1]);
  end;
  A.Realm := 'Photos';
  TestKit.Check(Pos('OAuth realm="Photos", oauth_nonce="',
    WebAuth.OAuth1Header(A, 'GET', 'https://x.org/', Empty)) = 1, 'realm');
  Form := WebAuth.ReadForm('oauth_token=a%20b&oauth_token_secret=&x=1');
  TestKit.CheckStr('a b', Form.Get('oauth_token'), 'token of the answer');
  TestKit.Check(Form.Has('oauth_token_secret'), 'empty value');
end;

procedure TestOAuth2;
const
  VERIFIER = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
var
  T: TOAuth2Token;

  procedure Same(Index: Integer; const Got: string);
  begin
    TestKit.CheckStr(OAUTH2S[Index, 1], Got, OAUTH2S[Index, 0]);
  end;

  procedure Refused(const Url, State, Code, What: string);
  var
    Got: string;
  begin
    try
      Got := WebAuth.CodeOfRedirect(Url, State);
    except
      on E: EOAuth2 do
        Got := E.Code;
    end;
    TestKit.CheckStr(Code, Got, What);
  end;

  procedure BadToken(const Text, Want, What: string);
  var
    Got: string;
  begin
    Got := '';
    try
      WebAuth.ReadToken(Text);
    except
      on E: EOAuth2 do
        Got := E.Code + '/' + E.Message;
    end;
    TestKit.CheckStr(Want, Got, What);
  end;

begin
  Same(0, WebAuth.AuthorizationUrl('https://a.org/auth', 'id 1', 's&t',
    TStringArray.Create('user', 'repo:read'), 'https://me.org/b?c=1'));
  Same(1, WebAuth.PkceChallenge(VERIFIER));
  Same(2, WebAuth.CodeForm('the/code', 'id 1', 'https://me.org/b').Encoded);
  Same(3, WebAuth.ClientCredentialsForm(TStringArray.Create('a', 'b'))
    .Encoded);
  Same(4, WebAuth.PasswordForm('u', 'p&w', TStringArray.Create('a'))
    .Encoded);
  Same(5, WebAuth.RefreshForm('r+t').Encoded);
  TestKit.CheckStr('https://a.org/x?y=1&response_type=code&client_id=i&' +
    'code_challenge=' + OAUTH2S[1, 1] + '&code_challenge_method=S256',
    WebAuth.AuthorizationUrl('https://a.org/x?y=1', 'i', '', nil, '',
    VERIFIER), 'with PKCE');
  TestKit.CheckStr('grant_type=authorization_code&code=c&code_verifier=v',
    WebAuth.CodeForm('c', '', '', 'v').Encoded, 'code with PKCE');
  Refused('https://me.org/b?code=a%2Fb&state=s', 's', 'a/b', 'code');
  Refused('https://me.org/b?code=a&state=x', 's', 'mismatching_state',
    'other state');
  Refused('https://me.org/b?code=a', 's', 'mismatching_state', 'no state');
  Refused('https://me.org/b?error=access_denied&state=s', 's',
    'access_denied', 'the user said no');
  Refused('https://me.org/b?state=s', 's', 'missing_code', 'no code');

  T := WebAuth.ReadToken('{"access_token": "2YoT", "token_type": "Bearer", ' +
    '"expires_in": 3600, "refresh_token": "tGz", "scope": "a b", "x": [1]}',
    1000);
  TestKit.CheckStr('2YoT tGz a+b Bearer 2YoT', T.AccessToken + ' ' +
    T.RefreshToken + ' ' + string.Join('+', T.Scope) + ' ' + T.Header,
    'token');
  TestKit.CheckNear(4600, T.ExpiresAt, 'ExpiresAt');
  TestKit.Check(T.Expired, 'long ago');
  TestKit.CheckStr('[1]', Json.JsonDump(Json.JsonGet(T.Data, 'x')), 'Data');
  T := WebAuth.ReadToken('access_token=gho_1&scope=repo%2Cgist&' +
    'token_type=bearer');
  TestKit.CheckStr('gho_1 repo+gist', T.AccessToken + ' ' + string.Join('+',
    T.Scope), 'a form, as GitHub');
  TestKit.Check(not T.Expired, 'does not end');
  T := WebAuth.ReadToken('{"access_token": "x", "expires_in": "60"}');
  TestKit.Check(not T.Expired and T.Expired(100), 'ends within a time');
  BadToken('{"error": "invalid_grant", "error_description": "old"}',
    'invalid_grant/(invalid_grant) old', 'error');
  BadToken('error=bad_code', 'bad_code/(bad_code)', 'error in a form');
  BadToken('{}', 'missing_token/(missing_token) Missing access token ' +
    'parameter.', 'no token');
  TestKit.Check((Length(WebAuth.NewPkceVerifier) >= 43) and
    (WebAuth.NewState <> WebAuth.NewState), 'made up texts');
end;

procedure TestAws;
var
  I, K: Integer;
  Heads: TJsonValue;
  Fields, Got: TFields;
  Keys: TAwsKeys;
  Url, What: string;
begin
  for I := 0 to High(AWS) do
  begin
    What := AWS[I, 0] + ' ' + AWS[I, 2];
    Heads := Json.JsonParse(AWS[I, 3]);
    Fields := Empty;
    for K := 0 to High(Heads.Keys) do
      Fields.Add(Heads.Keys[K], Heads.Values[K].StringValue);
    Keys := WebAuth.AwsKeys('AKIDEXAMPLE',
      'wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY', AWS[I, 5]);
    if AWS[I, 6] <> '0' then
    begin
      Url := WebAuth.AwsPresign(Keys, 'eu-west-1', AWS[I, 0], AWS[I, 1],
        AWS[I, 2], StrToInt(AWS[I, 6]), NOW);
      TestKit.CheckStr(AWS[I, 7], Copy(Url, Pos('X-Amz-Signature=', Url) +
        16, MaxInt), What);
      Continue;
    end;
    Got := WebAuth.AwsSign(Keys, 'eu-west-1', AWS[I, 0], AWS[I, 1],
      AWS[I, 2], Fields, AWS[I, 4], NOW);
    TestKit.CheckStr(AWS[I, 7], Got.Get('authorization'), What);
    TestKit.CheckStr('20150830T123600Z', Got.Get('X-Amz-Date'), 'date');
    TestKit.CheckStr(AWS[I, 5], Got.Get('X-Amz-Security-Token'), 'session');
  end;
end;

begin
  TestBasic;
  TestChallenges;
  TestDigest;
  TestOAuth1;
  TestOAuth2;
  TestAws;
  Halt(TestKit.TestFinish);
end.
