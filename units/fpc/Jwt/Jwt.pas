unit Jwt;

{ JSON Web Tokens: claims that are signed, and checked when they come back.

  Written from RFC 7515 (JWS), 7517 (JWK), 7518 (algorithms), 7519 (JWT)
  and 8037 (EdDSA) in the shape of PyJWT; no source of it was translated.
  The tests compare with PyJWT in both directions.

    Token := Jwt.Encode(Claims, 'a secret of 32 bytes or more ...');
    Claims := Jwt.Decode(Token, 'a secret of 32 bytes or more ...',
      ['HS256']);

  A key is the secret itself for HS256, HS384 and HS512, and PEM text for
  RS256, PS256, ES256 ... and EdDSA: the private key to sign, the public one
  (or the private one) to check. The arithmetic is that of OpenSSL, through
  Cryptography.

  Adaptations:
    - Decode always wants the algorithms that may have signed the token. The
      algorithm 'none' does not exist here, and a PEM text is refused as a
      secret, for with it anybody could sign who has the public key.
    - The options are in a record, see JwtOptions.
    - Exceptions: EJwtExpired, EJwtSignature ... for ExpiredSignatureError,
      InvalidSignatureError ...; all are EJwtError.
    - Times in claims are numbers of seconds; TimeClaim makes one.

  Not ported: encrypted tokens (PyJWT has none either), detached payloads,
  the client that fetches key sets, ES256K and Ed448. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, Base64X, Asn1, TimeX, Cryptography;

type
  EJwtError = class(Exception);
  { the token is damaged }
  EJwtDecode = class(EJwtError);
  EJwtSignature = class(EJwtDecode);
  EJwtAlgorithm = class(EJwtError);
  { a key that does not go with the algorithm }
  EJwtKey = class(EJwtError);
  { what the claims say }
  EJwtClaim = class(EJwtError);
  EJwtExpired = class(EJwtClaim);
  { nbf or iat lies in the future }
  EJwtImmature = class(EJwtClaim);
  EJwtAudience = class(EJwtClaim);
  EJwtIssuer = class(EJwtClaim);
  EJwtMissingClaim = class(EJwtClaim);

  TJwtOptions = record
    { one of them has to be in aud; a token with aud needs this }
    Audience: TStringArray;
    { '' does not look at iss }
    Issuer: string;
    { seconds that clocks may differ }
    Leeway: Double;
    { claims that have to be there }
    Require: TStringArray;
    { look at exp, nbf, iat and aud }
    CheckTimes, CheckAudience: Boolean;
    { the time now, or 0 for that of the computer }
    Now: Double;
  end;

{ nothing wanted, everything checked that is there }
function JwtOptions: TJwtOptions;
{ a signed token; Header is an object with more fields, such as kid }
function Encode(const Claims: TJsonValue; const Key: string;
  const Algorithm: string = 'HS256'): string; overload;
function Encode(const Claims: TJsonValue; const Key, Algorithm: string;
  const Header: TJsonValue): string; overload;
{ the claims of a token that is good; raises EJwtError otherwise }
function Decode(const Token, Key: string; const Algorithms: TStringArray):
  TJsonValue; overload;
function Decode(const Token, Key: string; const Algorithms: TStringArray;
  const Options: TJwtOptions): TJsonValue; overload;
{ what the token says of itself, which may be a lie: for finding the key }
function UnverifiedHeader(const Token: string): TJsonValue;
function UnverifiedClaims(const Token: string): TJsonValue;
{ the number for exp, nbf or iat that is so many seconds from now }
function TimeClaim(SecondsFromNow: Double = 0): TJsonValue;
{ the names of the algorithms }
function JwtAlgorithms: TStringArray;

{ the public key of a JWK (an object with kty) as PEM }
function JwkToPem(const Jwk: TJsonValue): string;
{ the key with this kid in a key set (an object with keys), as PEM }
function KeyFromSet(const KeySet: TJsonValue; const Kid: string): string;
{ a public or private key as JWK, always the public part of it }
function PemToJwk(const Pem: string; const Kid: string = ''): TJsonValue;

function Base64UrlEncode(const Data: string): string;
{ raises EJwtDecode }
function Base64UrlDecode(const Text: string): string;

implementation

type
  { how an algorithm works }
  TMethod = (jmHmac, jmRsa, jmPss, jmEc, jmEd);

const
  { in groups of three, one group for each method and in it the hashes 256,
    384 and 512; FindMethod counts on that order }
  NAMES: array[0..12] of string = ('HS256', 'HS384', 'HS512', 'RS256',
    'RS384', 'RS512', 'PS256', 'PS384', 'PS512', 'ES256', 'ES384', 'ES512',
    'EdDSA');
  { of P-256, P-384 and P-521 }
  EC_BYTES: array[TCurve] of Integer = (32, 48, 66);
  EC_NAMES: array[TCurve] of string = ('P-256', 'P-384', 'P-521');

function JwtAlgorithms: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(NAMES));
  for I := 0 to High(NAMES) do
    Result[I] := NAMES[I];
end;

procedure FindMethod(const Algorithm: string; out Method: TMethod;
  out Hash: THashName);
var
  I: Integer;
begin
  for I := 0 to High(NAMES) do
    if NAMES[I] = Algorithm then
    begin
      { thus the place in the list gives both }
      Method := TMethod(I div 3);
      Hash := THashName(Ord(hnSHA256) + I mod 3);
      Exit;
    end;
  { set only so that the compiler sees a value }
  Method := jmHmac;
  Hash := hnSHA256;
  raise EJwtAlgorithm.Create('Algorithm ''' + Algorithm +
    ''' could not be found');
end;

{ base64 for addresses: - and _ in place of + and /, without = at the end }
function Base64UrlEncode(const Data: string): string;
begin
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(Data));
  while Result.EndsWith('=') do
    SetLength(Result, Length(Result) - 1);
end;

function Base64UrlDecode(const Text: string): string;
var
  C: Char;
begin
  { checked here, as the decoder would skip what does not belong }
  for C in Text do
    if not (C in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
      raise EJwtDecode.Create('Invalid base64url text');
  { no number of bytes gives such a length }
  if Length(Text) mod 4 = 1 then
    raise EJwtDecode.Create('Invalid base64url text');
  Result := Cryptography.StrOf(Base64X.UrlsafeB64Decode(Text +
    { the = are put back }
    StringOfChar('=', (4 - Length(Text) mod 4) mod 4)));
end;

{ ---- Keys ---- }

{ a public key used as an HMAC secret is a known attack: everybody knows that
  text, so everybody could sign with it }
function LooksLikePem(const Key: string): Boolean;
begin
  Result := (Pos('-----BEGIN', Key) > 0) or (Copy(Key, 1, 4) = 'ssh-') or
    (Copy(Key, 1, 6) = 'ecdsa-');
end;

{ the key decides what is possible, not the header of the token }
procedure CheckKind(Key: TKeyBase; Method: TMethod; Hash: THashName);
const
  KINDS: array[TMethod] of TKeyKind = (kkRSA, kkRSA, kkRSA, kkEC, kkEd25519);
begin
  if Key.Kind <> KINDS[Method] then
    raise EJwtKey.Create('The key does not go with the algorithm');
  { ES256 is for P-256 alone, ES384 for P-384 and ES512 for P-521 }
  if (Method = jmEc) and (Ord(Key.Curve) <> Ord(Hash) - Ord(hnSHA256)) then
    raise EJwtKey.Create('The curve ' + EC_NAMES[Key.Curve] +
      ' does not go with the algorithm');
end;

{ all errors about keys become EJwtKey }
function LoadPrivate(const Pem: string): TPrivateKey;
begin
  try
    Result := Cryptography.LoadPemPrivateKey(Pem);
  except
    on E: Exception do
      raise EJwtKey.Create('This is no private key: ' + E.Message);
  end;
end;

{ a private key is taken as well, since its public half is in it }
function LoadPublic(const Pem: string): TPublicKey;
var
  Whole: TPrivateKey;
begin
  if Pos('PRIVATE KEY-----', Pem) > 0 then
  begin
    Whole := LoadPrivate(Pem);
    try
      Exit(Whole.PublicKey);
    finally
      Whole.Free;
    end;
  end;
  try
    Result := Cryptography.LoadPemPublicKey(Pem);
  except
    on E: Exception do
      raise EJwtKey.Create('This is no public key: ' + E.Message);
  end;
end;

{ the numbers of a JWT have a fixed length }
{ a number with zeros in front }
function Filled(const Number: string; Count: Integer): string;
begin
  Result := StringOfChar(#0, Count - Length(Number)) + Number;
end;

{ DER has a zero in front of numbers that would look negative }
function WithoutZeros(const Number: string): string;
begin
  Result := Number;
  while (Length(Result) > 1) and (Result[1] = #0) do
    Delete(Result, 1, 1);
end;

{ an ECDSA signature: r and s in DER, here one after the other }
function DerToRaw(const Der: string; Curve: TCurve): string;
var
  Outer, Inner: TAsn1Reader;
  R: string;
begin
  Outer := Asn1.NewReader(Der);
  Inner := Outer.Enter(ASN1_SEQUENCE);
  R := WithoutZeros(Inner.ReadUnsigned);
  { r and s have the same length each, that of the curve }
  Result := Filled(R, EC_BYTES[Curve]);
  R := WithoutZeros(Inner.ReadUnsigned);
  Result := Result + Filled(R, EC_BYTES[Curve]);
end;

function RawToDer(const Raw: string; Curve: TCurve): string;
var
  N: Integer;
begin
  N := EC_BYTES[Curve];
  { a signature of another length is just wrong }
  if Length(Raw) <> 2 * N then
    raise EJwtSignature.Create('Signature verification failed');
  Result := Asn1.EncodeSequence(Asn1.EncodeUnsigned(Copy(Raw, 1, N)) +
    Asn1.EncodeUnsigned(Copy(Raw, N + 1, N)));
end;

{ HMAC takes any bytes as a secret except those that are surely a mistake }
function SecretOf(const Key: string): string;
begin
  if LooksLikePem(Key) then
    raise EJwtKey.Create('The specified key is an asymmetric key and ' +
      'should not be used as an HMAC secret.');
  if Key = '' then
    raise EJwtKey.Create('The secret is empty');
  Result := Key;
end;

{ the raw signature; the part of the header that names the algorithm is not
  looked at here }
function Sign(const Data, Key, Algorithm: string): string;
var
  Method: TMethod;
  Hash: THashName;
  K: TPrivateKey;
begin
  FindMethod(Algorithm, Method, Hash);
  if Method = jmHmac then
    Exit(Cryptography.Hmac(SecretOf(Key), Data, Hash));
  K := LoadPrivate(Key);
  try
    CheckKind(K, Method, Hash);
    case Method of
      jmRsa: Result := K.Sign(Data, Hash, rpPKCS1v15);
      { True: a salt as long as the hash, as RFC 7518 demands }
      jmPss: Result := K.Sign(Data, Hash, rpPSS, True);
      jmEc: Result := DerToRaw(K.Sign(Data, Hash), K.Curve);
    else
      Result := K.Sign(Data);
    end;
  finally
    K.Free;
  end;
end;

{ raises for a wrong signature }
procedure Verify(const Data, Signature, Key, Algorithm: string);
var
  Method: TMethod;
  Hash: THashName;
  K: TPublicKey;
begin
  FindMethod(Algorithm, Method, Hash);
  if Method = jmHmac then
  begin
    if not Cryptography.BytesEqual(Cryptography.Hmac(SecretOf(Key), Data,
      Hash), Signature) then
      raise EJwtSignature.Create('Signature verification failed');
    Exit;
  end;
  K := LoadPublic(Key);
  try
    CheckKind(K, Method, Hash);
    try
      case Method of
        jmRsa: K.Verify(Signature, Data, Hash, rpPKCS1v15);
        jmPss: K.Verify(Signature, Data, Hash, rpPSS);
        jmEc: K.Verify(RawToDer(Signature, K.Curve), Data, Hash);
      else
        K.Verify(Signature, Data);
      end;
    except
      { the reason stays inside; the caller only learns that it does not fit }
      on ECryptoError do
        raise EJwtSignature.Create('Signature verification failed');
    end;
  finally
    K.Free;
  end;
end;

{ ---- Tokens ---- }

{ sets a member; one that exists keeps its place }
procedure Put(var V: TJsonValue; const Key: string;
  const Value: TJsonValue);
var
  I: Integer;
begin
  I := High(V.Keys);
  while (I >= 0) and (V.Keys[I] <> Key) do
    Dec(I);
  if I < 0 then
  begin
    I := Length(V.Keys);
    SetLength(V.Keys, I + 1);
    V.Keys[I] := Key;
  end;
  { this also parts V from other records with the same array }
  SetLength(V.Values, Length(V.Keys));
  V.Values[I] := Value;
end;

function Find(const V: TJsonValue; const Key: string; out Value: TJsonValue):
  Boolean;
var
  I: Integer;
begin
  Value := Json.JsonNull;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      Value := V.Values[I];
      Exit(True);
    end;
  Result := False;
end;

{ header, claims and signature, joined by dots }
function Encode(const Claims: TJsonValue; const Key, Algorithm: string;
  const Header: TJsonValue): string;
var
  Head: TJsonValue;
  I: Integer;
begin
  if Claims.Kind <> jkObject then
    raise EJwtError.Create('The claims have to be an object');
  Head := Json.JsonObject(nil, []);
  Put(Head, 'typ', Json.JsonString('JWT'));
  { the header of the caller can replace typ, but not alg }
  for I := 0 to High(Header.Keys) do
    Put(Head, Header.Keys[I], Header.Values[I]);
  Put(Head, 'alg', Json.JsonString(Algorithm));
  { sorted keys, as PyJWT writes them }
  Result := Base64UrlEncode(Json.JsonDump(Head, -1, True, True, True)) +
    '.' + Base64UrlEncode(Json.JsonDump(Claims, -1, True));
  { the signature is over the text with both parts as they are sent }
  Result := Result + '.' + Base64UrlEncode(Sign(Result, Key, Algorithm));
end;

function Encode(const Claims: TJsonValue; const Key, Algorithm: string):
  string;
begin
  Result := Encode(Claims, Key, Algorithm, Json.JsonNull);
end;

function SplitToken(const Token: string): TStringArray;
begin
  Result := Token.Split(['.']);
  if Length(Result) <> 3 then
    raise EJwtDecode.Create('Not enough segments');
end;

{ a part of a token, which has to be a JSON object }
function ObjectOf(const Segment, What: string): TJsonValue;
var
  Text: string;
begin
  Text := Base64UrlDecode(Segment);
  try
    Result := Json.JsonParse(Text);
  except
    on E: Exception do
      raise EJwtDecode.Create('Invalid ' + What + ' string: ' + E.Message);
  end;
  if Result.Kind <> jkObject then
    raise EJwtDecode.Create('Invalid ' + What + ' string: must be a json ' +
      'object');
end;

{ to find the key with kid before anything is checked; nothing in it may be
  trusted yet }
function UnverifiedHeader(const Token: string): TJsonValue;
begin
  Result := ObjectOf(SplitToken(Token)[0], 'header');
end;

function UnverifiedClaims(const Token: string): TJsonValue;
begin
  Result := ObjectOf(SplitToken(Token)[1], 'payload');
end;

{ what Decode checks if the caller says nothing else }
function JwtOptions: TJwtOptions;
begin
  Result.Audience := nil;
  Result.Issuer := '';
  Result.Leeway := 0;
  Result.Require := nil;
  Result.CheckTimes := True;
  Result.CheckAudience := True;
  { 0 stands for the clock }
  Result.Now := 0;
end;

{ whole seconds since 1970 }
function TimeClaim(SecondsFromNow: Double): TJsonValue;
begin
  Result := Json.JsonInt(Trunc(TimeX.PyTime + SecondsFromNow));
end;

{ the seconds of a claim, or False if it is not there }
function TimeOf(const Claims: TJsonValue; const Name: string;
  out Seconds: Double): Boolean;
var
  V: TJsonValue;
begin
  Seconds := 0;
  Result := Find(Claims, Name, V);
  if not Result then
    Exit;
  if V.Kind <> jkNumber then
    raise EJwtDecode.Create('The claim ' + Name + ' must be a number.');
  Seconds := V.NumberValue;
  if V.IsInt then
    Seconds := V.IntValue;
end;

{ aud can be one name or a list; one name that fits is enough }
procedure CheckAud(const Claims: TJsonValue; const Wanted: TStringArray);
var
  Aud, One: TJsonValue;
  Name: string;
begin
  if not Find(Claims, 'aud', Aud) then
  begin
    if Wanted <> nil then
      raise EJwtMissingClaim.Create('Token is missing the "aud" claim');
    Exit;
  end;
  { the token is for somebody, but the caller did not say who they are:
    refused, as in PyJWT }
  if Wanted = nil then
    raise EJwtAudience.Create('Invalid audience');
  for Name in Wanted do
    if Aud.Kind = jkString then
    begin
      if Aud.StringValue = Name then
        Exit;
    end
    else
      for One in Aud.Items do
        if (One.Kind = jkString) and (One.StringValue = Name) then
          Exit;
  raise EJwtAudience.Create('Audience doesn''t match');
end;

function Decode(const Token, Key: string; const Algorithms: TStringArray;
  const Options: TJwtOptions): TJsonValue;
var
  Parts: TStringArray;
  Header, V: TJsonValue;
  Name, Signature: string;
  Known: Boolean;
  Now, Seconds: Double;
begin
  Parts := SplitToken(Token);
  Header := ObjectOf(Parts[0], 'header');
  { the header is not trusted yet; it only says which algorithm to look up }
  if not Find(Header, 'alg', V) or (V.Kind <> jkString) then
    raise EJwtDecode.Create('The header names no algorithm');
  { the caller must name them, or a token could choose a weak one by itself }
  if Algorithms = nil then
    raise EJwtAlgorithm.Create('Decode needs the algorithms that are ' +
      'allowed');
  Known := False;
  for Name in Algorithms do
    Known := Known or (Name = V.StringValue);
  if not Known then
    raise EJwtAlgorithm.Create('The specified alg value is not allowed');
  { an extension that has to be understood }
  if Find(Header, 'crit', Result) then
    raise EJwtDecode.Create('The header has a critical extension that is ' +
      'not known here');
  Signature := Base64UrlDecode(Parts[2]);
  { only from here on the content can be trusted }
  Verify(Parts[0] + '.' + Parts[1], Signature, Key, V.StringValue);
  Result := ObjectOf(Parts[1], 'payload');

  { claims that must be there, whatever their value is }
  for Name in Options.Require do
    if not Find(Result, Name, V) then
      raise EJwtMissingClaim.Create('Token is missing the "' + Name +
        '" claim');
  Now := Options.Now;
  if Now = 0 then
    Now := TimeX.PyTime;
  if Options.CheckTimes then
  begin
    { Leeway forgives clocks that differ by some seconds }
    if TimeOf(Result, 'iat', Seconds) and (Seconds > Now + Options.Leeway)
    then
      raise EJwtImmature.Create('The token is not yet valid (iat)');
    if TimeOf(Result, 'nbf', Seconds) and (Seconds > Now + Options.Leeway)
    then
      raise EJwtImmature.Create('The token is not yet valid (nbf)');
    { the very second of exp is too late already }
    if TimeOf(Result, 'exp', Seconds) and (Seconds <= Now - Options.Leeway)
    then
      raise EJwtExpired.Create('Signature has expired');
  end;
  if Options.Issuer <> '' then
  begin
    if not Find(Result, 'iss', V) then
      raise EJwtMissingClaim.Create('Token is missing the "iss" claim');
    { exactly this issuer }
    if (V.Kind <> jkString) or (V.StringValue <> Options.Issuer) then
      raise EJwtIssuer.Create('Invalid issuer');
  end;
  if Options.CheckAudience then
    CheckAud(Result, Options.Audience);
end;

function Decode(const Token, Key: string; const Algorithms: TStringArray):
  TJsonValue;
begin
  Result := Decode(Token, Key, Algorithms, JwtOptions);
end;

{ ---- JWK ---- }

{ a public key as other programs publish it, turned into PEM }
function JwkToPem(const Jwk: TJsonValue): string;
var
  Key: TPublicKey;
  C, Curve: TCurve;
  Kind: string;

  function Text(const Name: string): string;
  var
    V: TJsonValue;
  begin
    if not Find(Jwk, Name, V) or (V.Kind <> jkString) then
      raise EJwtKey.Create('The key has no ' + Name);
    Result := V.StringValue;
  end;

  function Bytes(const Name: string): string;
  begin
    Result := Base64UrlDecode(Text(Name));
  end;

begin
  Kind := Text('kty');
  Key := nil;
  try
    case Kind of
      'RSA': Key := Cryptography.RsaPublicKey(Bytes('n'), Bytes('e'));
      'EC':
        begin
          Curve := cvP256;
          Kind := Text('crv');
          for C := Low(TCurve) to High(TCurve) do
            if EC_NAMES[C] = Kind then
              { stays P-256 if none fits, which the next line finds out }
              Curve := C;
          if EC_NAMES[Curve] <> Kind then
            raise EJwtKey.Create('The curve ' + Kind + ' is not known here');
          { 4 stands for a point with both coordinates }
          Key := Cryptography.EcPublicKey(Curve, #4 + Filled(Bytes('x'),
            EC_BYTES[Curve]) + Filled(Bytes('y'), EC_BYTES[Curve]));
        end;
      { the kind of key for Ed25519, RFC 8037 }
      'OKP':
        begin
          if Text('crv') <> 'Ed25519' then
            raise EJwtKey.Create('The curve is not known here');
          Key := Cryptography.Ed25519PublicKey(Bytes('x'));
        end;
    else
      raise EJwtKey.Create('A key of the type ' + Kind + ' has no PEM');
    end;
    Result := Key.ToPem;
  finally
    Key.Free;
  end;
end;

{ the key with this id out of a set, as login servers publish it }
function KeyFromSet(const KeySet: TJsonValue; const Kid: string): string;
var
  List, One, V: TJsonValue;
begin
  if Find(KeySet, 'keys', List) then
    for One in List.Items do
      if Find(One, 'kid', V) and (V.Kind = jkString) and
        (V.StringValue = Kid) then
        Exit(JwkToPem(One));
  raise EJwtKey.Create('There is no key ''' + Kid + ''' in the set');
end;

{ only the public half goes out, also for a private key }
function PemToJwk(const Pem, Kid: string): TJsonValue;
var
  Key: TPublicKey;
  Raw: string;
  N: Integer;
  Numbers: TRsaNumbers;
  Jwk: TJsonValue;

  procedure Text(const Name, Value: string);
  begin
    Put(Jwk, Name, Json.JsonString(Value));
  end;

begin
  Jwk := Json.JsonObject(nil, []);
  Key := LoadPublic(Pem);
  try
    case Key.Kind of
      kkRSA:
        begin
          Numbers := Key.RsaNumbers;
          Text('kty', 'RSA');
          Text('n', Base64UrlEncode(Numbers.N));
          Text('e', Base64UrlEncode(Numbers.E));
        end;
      kkEC:
        begin
          N := EC_BYTES[Key.Curve];
          Raw := Key.RawBytes;
          Text('kty', 'EC');
          Text('crv', EC_NAMES[Key.Curve]);
          { the first byte is the 4 }
          Text('x', Base64UrlEncode(Copy(Raw, 2, N)));
          Text('y', Base64UrlEncode(Copy(Raw, 2 + N, N)));
        end;
    else
      if Key.Kind <> kkEd25519 then
        raise EJwtKey.Create('This key cannot sign');
      Text('kty', 'OKP');
      Text('crv', 'Ed25519');
      Text('x', Base64UrlEncode(Key.RawBytes));
    end;
    if Kid <> '' then
      Text('kid', Kid);
    Result := Jwk;
  finally
    Key.Free;
  end;
end;

end.
