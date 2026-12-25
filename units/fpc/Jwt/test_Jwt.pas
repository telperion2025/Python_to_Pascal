program test_Jwt;

{ Console test runner for Jwt. The keys and tokens come from PyJWT
  (src/jwt_goldens.py). "test_Jwt tokens" prints tokens of its own, which
  the same script then gives to PyJWT.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Json, Jwt;

{$I jwt_goldens.inc}

{ the class of the error, or the claims }
function Outcome(const Token, Key: string; const Algorithms: TStringArray;
  const Options: TJwtOptions): string;
begin
  try
    Result := Json.JsonDump(Jwt.Decode(Token, Key, Algorithms, Options));
  except
    on E: EJwtError do
      Result := E.ClassName;
  end;
end;

procedure TestTokens;
var
  I: Integer;
  Algorithm, Own, Want, Token: string;
  Header: TJsonValue;
begin
  Want := Json.JsonDump(Json.JsonParse(CLAIMS));
  Header := Json.JsonParse('{"kid": "k1"}');
  for I := 0 to High(TOKENS) do
  begin
    Algorithm := TOKENS[I, 0];
    Token := TOKENS[I, 3];
    TestKit.CheckStr(Want, Outcome(Token, TOKENS[I, 2],
      TStringArray.Create(Algorithm), Jwt.JwtOptions), Algorithm);
    Own := Jwt.Encode(Json.JsonParse(CLAIMS), TOKENS[I, 1], Algorithm,
      Header);
    { these are the same each time }
    if (Algorithm[1] in ['H', 'R']) or (Algorithm = 'EdDSA') then
      TestKit.CheckStr(Token, Own, Algorithm + ' own')
    else
      TestKit.CheckStr(Copy(Token, 1, LastDelimiter('.', Token)), Copy(Own,
        1, LastDelimiter('.', Own)), Algorithm + ' own');
    TestKit.CheckStr(Want, Outcome(Own, TOKENS[I, 2],
      TStringArray.Create('HS1', Algorithm), Jwt.JwtOptions),
      Algorithm + ' back');
    { the private key holds the public one }
    TestKit.CheckStr(Want, Outcome(Own, TOKENS[I, 1],
      TStringArray.Create(Algorithm), Jwt.JwtOptions),
      Algorithm + ' private');
    { one letter of the payload, one of the signature }
    Own := Token;
    Own[Pos('.', Own) + 9] := Chr(Ord(Own[Pos('.', Own) + 9]) xor 1);
    TestKit.CheckStr('EJwtSignature', Outcome(Own, TOKENS[I, 2],
      TStringArray.Create(Algorithm), Jwt.JwtOptions),
      Algorithm + ' payload');
    Own := Token;
    if Own[LastDelimiter('.', Own) + 5] = 'A' then
      Own[LastDelimiter('.', Own) + 5] := 'B'
    else
      Own[LastDelimiter('.', Own) + 5] := 'A';
    TestKit.CheckStr('EJwtSignature', Outcome(Own, TOKENS[I, 2],
      TStringArray.Create(Algorithm), Jwt.JwtOptions),
      Algorithm + ' signature');
    TestKit.CheckStr('EJwtSignature', Outcome(Copy(Token, 1,
      LastDelimiter('.', Token)), TOKENS[I, 2],
      TStringArray.Create(Algorithm), Jwt.JwtOptions),
      Algorithm + ' no signature');
    TestKit.CheckStr('EJwtAlgorithm', Outcome(Token, TOKENS[I, 2],
      TStringArray.Create('HS1'), Jwt.JwtOptions), Algorithm + ' refused');
  end;
end;

procedure TestAttacks;
var
  Token, Got: string;
  O: TJwtOptions;

  procedure Refuses(const Want, Token, Key, Algorithm, What: string);
  begin
    TestKit.CheckStr(Want, Outcome(Token, Key, TStringArray.Create(
      Algorithm), O), What);
  end;

  procedure Unsigned(const Key, Algorithm, What: string);
  begin
    Got := 'signed';
    try
      Jwt.Encode(Json.JsonParse('{}'), Key, Algorithm);
    except
      on E: EJwtError do
        Got := E.ClassName;
    end;
    TestKit.CheckStr('EJwtKey', Got, What);
  end;

begin
  O := Jwt.JwtOptions;
  { a token without a signature }
  Token := Jwt.Base64UrlEncode('{"alg":"none"}') + '.' +
    Jwt.Base64UrlEncode('{"sub":"admin"}') + '.';
  Refuses('EJwtAlgorithm', Token, SECRET, 'HS256', 'none');
  Refuses('EJwtAlgorithm', Token, '', 'none', 'none allowed');
  { the public key as a secret }
  Refuses('EJwtKey', TOKENS[0, 3], PUB_RSA, 'HS256', 'PEM as a secret');
  Refuses('EJwtKey', TOKENS[0, 3], '', 'HS256', 'empty secret');
  Refuses('EJwtKey', TOKENS[3, 3], PUB_P256, 'RS256', 'EC key for RS256');
  Refuses('EJwtKey', TOKENS[9, 3], PUB_P384, 'ES256', 'wrong curve');
  Refuses('EJwtKey', TOKENS[3, 3], 'nonsense', 'RS256', 'no key');
  TestKit.CheckStr('EJwtAlgorithm', Outcome(TOKENS[0, 3], SECRET, nil, O),
    'no algorithms');
  Unsigned(PUB_RSA, 'RS256', 'sign with a public key');
  Unsigned(KEY_P256, 'ES384', 'sign with another curve');
  Unsigned('', 'HS256', 'sign with nothing');
  Refuses('EJwtDecode', 'a.b', SECRET, 'HS256', 'two parts');
  Refuses('EJwtDecode', 'a.b.c.d', SECRET, 'HS256', 'four parts');
  Refuses('EJwtDecode', '', SECRET, 'HS256', 'nothing');
  Refuses('EJwtDecode', '!!!.b.c', SECRET, 'HS256', 'no base64');
  Refuses('EJwtDecode', Jwt.Base64UrlEncode('[1]') + '.e30.', SECRET,
    'HS256', 'no object');
  Refuses('EJwtDecode', Jwt.Base64UrlEncode('{"alg": 5}') + '.e30.', SECRET,
    'HS256', 'alg is no text');
  Token := Jwt.Encode(Json.JsonParse('{}'), SECRET, 'HS256',
    Json.JsonParse('{"crit": ["x"]}'));
  Refuses('EJwtDecode', Token, SECRET, 'HS256', 'critical extension');
end;

procedure TestClaims;
var
  O: TJwtOptions;

  procedure Claim(const Want, Claims, What: string);
  var
    Got: string;
  begin
    Got := Outcome(Jwt.Encode(Json.JsonParse(Claims), SECRET), SECRET,
      TStringArray.Create('HS256'), O);
    if Got[1] = '{' then
      Got := 'good';
    TestKit.CheckStr(Want, Got, What);
  end;

begin
  O := Jwt.JwtOptions;
  O.Now := 1000;
  Claim('good', '{"exp": 1001}', 'exp later');
  Claim('EJwtExpired', '{"exp": 1000}', 'exp now');
  Claim('EJwtImmature', '{"nbf": 1001}', 'nbf later');
  Claim('good', '{"nbf": 1000}', 'nbf now');
  Claim('EJwtImmature', '{"iat": 1001}', 'iat later');
  Claim('EJwtDecode', '{"exp": "x"}', 'exp is text');
  O.Leeway := 10;
  Claim('good', '{"exp": 991}', 'leeway');
  Claim('EJwtExpired', '{"exp": 990}', 'leeway is over');
  Claim('good', '{"nbf": 1010}', 'nbf leeway');
  O.CheckTimes := False;
  Claim('good', '{"exp": 1}', 'times not checked');
  O.CheckTimes := True;
  Claim('EJwtAudience', '{"aud": "a"}', 'aud not wanted');
  O.Audience := TStringArray.Create('a', 'b');
  Claim('good', '{"aud": "a"}', 'aud');
  Claim('good', '{"aud": ["x", "b"]}', 'aud list');
  Claim('EJwtAudience', '{"aud": ["x"]}', 'other aud');
  Claim('EJwtAudience', '{"aud": 5}', 'aud is a number');
  Claim('EJwtMissingClaim', '{}', 'no aud');
  O.CheckAudience := False;
  Claim('good', '{}', 'aud not checked');
  O.Issuer := 'me';
  Claim('good', '{"iss": "me"}', 'iss');
  Claim('EJwtIssuer', '{"iss": "you"}', 'other iss');
  Claim('EJwtMissingClaim', '{}', 'no iss');
  O.Issuer := '';
  O.Require := TStringArray.Create('sub', 'exp');
  Claim('EJwtMissingClaim', '{"sub": "a"}', 'required');
  Claim('good', '{"sub": "a", "exp": 5000}', 'required and there');
  TestKit.Check(Abs(Jwt.TimeClaim(60).IntValue - Jwt.TimeClaim.IntValue -
    60) <= 1, 'TimeClaim');
end;

procedure TestKeys;

  procedure One(const Jwk, Pub, Key, What: string);
  begin
    TestKit.CheckStr(Pub, Jwt.JwkToPem(Json.JsonParse(Jwk)), What +
      ' to PEM');
    TestKit.CheckStr(Json.JsonDump(Json.JsonParse(Jwk), -1, False, True,
      True), Json.JsonDump(Jwt.PemToJwk(Pub), -1, False, True, True), What +
      ' to JWK');
    TestKit.CheckStr(Json.JsonDump(Jwt.PemToJwk(Pub)), Json.JsonDump(
      Jwt.PemToJwk(Key)), What + ' of the private key');
  end;

var
  Keys, V: TJsonValue;
  Got: string;
begin
  One(JWK_RSA, PUB_RSA, KEY_RSA, 'RSA');
  One(JWK_P256, PUB_P256, KEY_P256, 'P-256');
  One(JWK_P384, PUB_P384, KEY_P384, 'P-384');
  One(JWK_P521, PUB_P521, KEY_P521, 'P-521');
  One(JWK_ED, PUB_ED, KEY_ED, 'Ed25519');
  Keys := Json.JsonParse('{"keys": [' + Json.JsonDump(Jwt.PemToJwk(PUB_ED,
    'k0')) + ',' + Json.JsonDump(Jwt.PemToJwk(PUB_RSA, 'k1')) + ']}');
  V := Jwt.UnverifiedHeader(TOKENS[3, 3]);
  TestKit.CheckStr(PUB_RSA, Jwt.KeyFromSet(Keys, Json.JsonGet(V, 'kid')
    .StringValue), 'key set');
  V := Jwt.UnverifiedClaims(TOKENS[3, 3]);
  TestKit.CheckInt(1, Json.JsonGet(V, 'n').IntValue, 'UnverifiedClaims');
  Got := '';
  try
    Jwt.KeyFromSet(Keys, 'k2');
  except
    on E: EJwtKey do
      Got := E.Message;
  end;
  TestKit.CheckStr('There is no key ''k2'' in the set', Got, 'no such key');
  TestKit.CheckInt(13, Length(Jwt.JwtAlgorithms), 'algorithms');
end;

procedure PrintTokens;
var
  I: Integer;
begin
  for I := 0 to High(TOKENS) do
    Write(TOKENS[I, 0], #9, StringReplace(TOKENS[I, 2], #10, '|',
      [rfReplaceAll]), #9, Jwt.Encode(Json.JsonParse(CLAIMS), TOKENS[I, 1],
      TOKENS[I, 0]), #10);
end;

begin
  if ParamStr(1) = 'tokens' then
  begin
    PrintTokens;
    Halt(0);
  end;
  TestTokens;
  TestAttacks;
  TestClaims;
  TestKeys;
  Halt(TestKit.TestFinish);
end.
