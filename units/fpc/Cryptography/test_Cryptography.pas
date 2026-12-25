program test_Cryptography;

{ Console test runner for Cryptography and Fernet.
  Goldens are recorded from cryptography, pycryptodome and others by
  src/cryptography_goldens.py. After them come the errors and what has no
  recorded result: new keys, random bytes, tokens and changed data.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, Ssl, Asn1, Cryptography, Fernet;

{$I cryptography_goldens.inc}

type
  TAction = procedure;

var
  F: TStringArray;       { the fields of the current golden }
  Row: string;

{ field I as bytes and as a number }
function B(I: Integer): string;
begin
  if (F[I] = '') or (F[I][1] <> 'x') then
    raise Exception.CreateFmt('field %d of %s is not bytes', [I, F[0]]);
  Result := Cryptography.FromHex(System.Copy(F[I], 2, Length(F[I])));
end;

function N(I: Integer): Integer;
begin
  Result := StrToInt(F[I]);
end;

procedure Same(const Expected, Actual, What: string);
begin
  TestKit.CheckStr(Cryptography.ToHex(Expected), Cryptography.ToHex(Actual),
    Row + ' ' + What);
end;

function ModeOf(const Name: string): TCipherMode;
const
  NAMES: array[TCipherMode] of string = ('', 'ECB', 'CBC', 'CTR', 'CFB',
    'CFB8', 'OFB', 'GCM');
begin
  for Result := Low(TCipherMode) to High(TCipherMode) do
    if NAMES[Result] = Name then
      Exit;
  raise Exception.Create('mode ' + Name);
end;

procedure DoCipher;
var
  C: TCipher;
  Ctx: TCipherContext;
  Part, Data: string;
  I: Integer;
begin
  C := TCipher.Create(TCipherAlgorithm(N(1)), B(3), ModeOf(B(2)), B(4));
  try
    Same(B(6), C.Encrypt(B(5)), 'encrypt');
    Same(B(5), C.Decrypt(B(6)), 'decrypt');
    { byte by byte }
    Data := B(5);
    Ctx := C.Encryptor;
    try
      Part := '';
      for I := 1 to Length(Data) do
        Part := Part + Ctx.Update(Data[I]);
      Part := Part + Ctx.Finalize;
    finally
      Ctx.Free;
    end;
    Same(B(6), Part, 'in parts');
  finally
    C.Free;
  end;
end;

procedure DoGcm;
var
  C: TCipher;
  Ctx: TCipherContext;
  Text: string;
begin
  C := TCipher.Create(caAES, B(1), cmGCM, B(2));
  try
    Ctx := C.Encryptor;
    Ctx.AuthenticateAdditionalData(B(3));
    Text := Ctx.Update(B(4));
    Text := Text + Ctx.Finalize;
    Same(B(5), Text, 'encrypt');
    Same(B(6), Ctx.Tag, 'tag');
    Ctx.Free;
    Ctx := C.Decryptor;
    Ctx.AuthenticateAdditionalData(B(3));
    Text := Ctx.Update(B(5));
    Text := Text + Ctx.FinalizeWithTag(B(6));
    Same(B(4), Text, 'decrypt');
    Ctx.Free;
  finally
    C.Free;
  end;
  C := TCipher.Create(caAES, B(1), cmGCM, B(2), B(6));
  try
    Ctx := C.Decryptor;
    Ctx.AuthenticateAdditionalData(B(3) + 'x');
    Ctx.Update(B(5));
    Text := 'accepted';
    try
      Ctx.Finalize;
    except
      on E: EInvalidTag do
        Text := 'refused';
    end;
    TestKit.CheckStr('refused', Text, Row + ' other additional data');
    Ctx.Free;
  finally
    C.Free;
  end;
end;

procedure DoAead;
var
  Kind: TAeadAlgorithm;
  Bad, Got: string;
  I: Integer;
begin
  Kind := TAeadAlgorithm(N(1));
  Same(B(7), Cryptography.AeadEncrypt(Kind, B(3), B(4), B(6), B(5), N(2)),
    'encrypt');
  Same(B(6), Cryptography.AeadDecrypt(Kind, B(3), B(4), B(7), B(5), N(2)),
    'decrypt');
  for I := 1 to 2 do
  begin
    Bad := B(7);
    if I = 1 then
      Bad[1] := Chr(Ord(Bad[1]) xor 1)
    else
      Bad[Length(Bad)] := Chr(Ord(Bad[Length(Bad)]) xor $80);
    Got := 'accepted';
    try
      Cryptography.AeadDecrypt(Kind, B(3), B(4), Bad, B(5), N(2));
    except
      on E: EInvalidTag do
        Got := 'refused';
    end;
    TestKit.CheckStr('refused', Got, Row + ' changed');
  end;
end;

procedure DoPad;
begin
  Same(B(3), Cryptography.Pkcs7Pad(B(2), N(1)), 'PKCS7');
  Same(B(4), Cryptography.AnsiX923Pad(B(2), N(1)), 'X9.23');
  Same(B(2), Cryptography.Pkcs7Unpad(B(3), N(1)), 'un-PKCS7');
  Same(B(2), Cryptography.AnsiX923Unpad(B(4), N(1)), 'un-X9.23');
end;

procedure DoUnpad;
var
  Got: string;
begin
  try
    Got := '+' + Cryptography.Pkcs7Unpad(B(2), N(1));
  except
    on E: EPyValueError do
      Got := '-' + E.Message;
  end;
  Same(B(3), Got, 'PKCS7');
  try
    Got := '+' + Cryptography.AnsiX923Unpad(B(2), N(1));
  except
    on E: EPyValueError do
      Got := '-' + E.Message;
  end;
  Same(B(4), Got, 'X9.23');
end;

procedure DoHash;
begin
  Same(B(4), Cryptography.Digest(B(3), THashName(N(1))), 'digest');
  Same(B(5), Cryptography.Hmac(B(2), B(3), THashName(N(1))), 'hmac');
end;

procedure DoFernet;
var
  X: TFernet;
begin
  X := TFernet.Create(B(1));
  try
    TestKit.CheckStr(B(5), X.EncryptWith(B(4), N(2), B(3)), Row + ' encrypt');
    Same(B(4), X.Decrypt(B(5)), 'decrypt');
    Same(B(4), X.Decrypt(B(5), 60, N(2) + 60), 'decrypt in time');
    TestKit.CheckInt64(N(2), X.ExtractTimestamp(B(5)), Row + ' time');
  finally
    X.Free;
  end;
end;

procedure CheckNumbers(const X: TRsaNumbers; Secret: Boolean);
begin
  Same(B(6), X.N, 'n');
  Same(B(7), X.E, 'e');
  if not Secret then
    Exit;
  Same(B(8), X.D, 'd');
  Same(B(9), X.P, 'p');
  Same(B(10), X.Q, 'q');
  Same(B(11), X.DP, 'dp');
  Same(B(12), X.DQ, 'dq');
  Same(B(13), X.QInv, 'qinv');
end;

procedure DoRsa;
var
  K, L: TPrivateKey;
  P, Q: TPublicKey;
  Got: string;
begin
  K := Cryptography.LoadPemPrivateKey(B(2));
  TestKit.CheckInt(N(1), K.KeySize, Row + ' size');
  TestKit.Check(K.Kind = kkRSA, Row + ' kind');
  TestKit.CheckStr(B(2), K.ToPem, Row + ' PKCS8');
  TestKit.CheckStr(B(3), K.ToTraditionalPem, Row + ' PKCS1');
  CheckNumbers(K.RsaNumbers, True);
  P := K.PublicKey;
  TestKit.CheckStr(B(5), P.ToPem, Row + ' public');
  CheckNumbers(P.RsaNumbers, False);
  Q := Cryptography.RsaPublicKey(B(6), B(7));
  TestKit.Check(Q.SameAs(P), Row + ' public from parts');
  Q.Free;
  Q := Cryptography.LoadPemPublicKey(B(5));
  TestKit.Check(Q.SameAs(P), Row + ' public from PEM');
  Q.Free;
  P.Free;
  L := Cryptography.LoadPemPrivateKey(B(3));
  TestKit.CheckStr(B(2), L.ToPem, Row + ' from PKCS1');
  L.Free;
  L := Cryptography.LoadPemPrivateKey(B(4), 'pa ss');
  TestKit.CheckStr(B(2), L.ToPem, Row + ' from encrypted');
  L.Free;
  L := Cryptography.RsaPrivateKey(K.RsaNumbers);
  TestKit.CheckStr(B(2), L.ToPem, Row + ' from parts');
  L.Free;
  L := Cryptography.LoadDerPrivateKey(K.ToDer);
  TestKit.CheckStr(B(2), L.ToPem, Row + ' from DER');
  L.Free;
  L := Cryptography.LoadPemPrivateKey(K.ToPem('other'), 'other');
  TestKit.CheckStr(B(2), L.ToPem, Row + ' own encryption');
  L.Free;
  K.Free;
  Got := '';
  try
    Cryptography.LoadPemPrivateKey(B(4), 'wrong');
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('Incorrect password, could not decrypt key', Got,
    Row + ' wrong password');
  Got := '';
  try
    Cryptography.LoadPemPrivateKey(B(4));
  except
    on E: EPyTypeError do
      Got := E.Message;
  end;
  TestKit.CheckStr('Password was not given but private key is encrypted',
    Got, Row + ' no password');
  Got := '';
  try
    Cryptography.LoadPemPrivateKey(B(2), 'x');
  except
    on E: EPyTypeError do
      Got := E.Message;
  end;
  TestKit.CheckStr('Password was given but private key is not encrypted.',
    Got, Row + ' needless password');
end;

function Verified(P: TPublicKey; const Signature, Data: string;
  Hash: THashName; Padding: TRsaPadding): Boolean;
begin
  Result := True;
  try
    P.Verify(Signature, Data, Hash, Padding);
  except
    on E: EInvalidSignature do
      Result := False;
  end;
end;

procedure DoRsaSign;
var
  K: TPrivateKey;
  P: TPublicKey;
  Mine: string;
begin
  K := Cryptography.LoadPemPrivateKey(B(3));
  P := K.PublicKey;
  try
    Mine := K.Sign(B(4), THashName(N(1)), TRsaPadding(N(2)));
    if N(2) = 0 then
      Same(B(5), Mine, 'signature');
    TestKit.Check(Verified(P, B(5), B(4), THashName(N(1)),
      TRsaPadding(N(2))), Row + ' verify');
    TestKit.Check(Verified(P, Mine, B(4), THashName(N(1)),
      TRsaPadding(N(2))), Row + ' verify own');
    TestKit.Check(not Verified(P, B(5), B(4) + '.', THashName(N(1)),
      TRsaPadding(N(2))), Row + ' other data');
    TestKit.Check(not Verified(P, B(5), B(4), THashName(N(1)),
      TRsaPadding(1 - N(2))), Row + ' other padding');
  finally
    P.Free;
    K.Free;
  end;
end;

procedure DoRsaCrypt;
var
  K: TPrivateKey;
  P: TPublicKey;
begin
  K := Cryptography.LoadPemPrivateKey(B(3));
  P := K.PublicKey;
  try
    Same(B(4), K.Decrypt(B(5), TRsaPadding(N(2)), THashName(N(1))),
      'decrypt');
    Same(B(4), K.Decrypt(P.Encrypt(B(4), TRsaPadding(N(2)),
      THashName(N(1))), TRsaPadding(N(2)), THashName(N(1))), 'both ways');
  finally
    P.Free;
    K.Free;
  end;
end;

procedure DoEc;
var
  K, L: TPrivateKey;
  P, Q: TPublicKey;
begin
  K := Cryptography.LoadPemPrivateKey(B(3));
  P := K.PublicKey;
  TestKit.CheckInt(N(2), K.KeySize, Row + ' size');
  TestKit.CheckInt(N(1), Ord(K.Curve), Row + ' curve');
  TestKit.CheckStr(B(3), K.ToPem, Row + ' PKCS8');
  TestKit.CheckStr(B(4), K.ToTraditionalPem, Row + ' SEC1');
  TestKit.CheckStr(B(5), P.ToPem, Row + ' public');
  Same(B(6), K.RawBytes, 'number');
  Same(B(7), P.RawBytes, 'point');
  Q := Cryptography.EcPublicKey(TCurve(N(1)), B(7));
  TestKit.Check(Q.SameAs(P), Row + ' from the point');
  Q.Free;
  L := Cryptography.EcPrivateKey(TCurve(N(1)), #0#0 + B(6), B(7));
  TestKit.CheckStr(B(3), L.ToPem, Row + ' from the number');
  L.Free;
  TestKit.Check(Verified(P, B(10), B(9), THashName(N(8)), rpPSS),
    Row + ' verify');
  TestKit.Check(Verified(P, K.Sign(B(9), THashName(N(8))), B(9),
    THashName(N(8)), rpPSS), Row + ' verify own');
  TestKit.Check(not Verified(P, B(10), 'other', THashName(N(8)), rpPSS),
    Row + ' other data');
  Q := Cryptography.LoadPemPublicKey(B(11));
  Same(B(12), K.Exchange(Q), 'exchange');
  Q.Free;
  P.Free;
  K.Free;
end;

procedure DoEd25519;
var
  K, L: TPrivateKey;
  P, Q: TPublicKey;
begin
  K := Cryptography.Ed25519PrivateKey(B(1));
  P := K.PublicKey;
  Same(B(1), K.RawBytes, 'private');
  Same(B(2), P.RawBytes, 'public');
  TestKit.CheckStr(B(3), K.ToPem, Row + ' PEM');
  TestKit.CheckStr(B(4), P.ToPem, Row + ' public PEM');
  Same(B(6), K.Sign(B(5)), 'signature');
  TestKit.Check(Verified(P, B(6), B(5), hnSHA256, rpPSS), Row + ' verify');
  TestKit.Check(not Verified(P, B(6), B(5) + 'x', hnSHA256, rpPSS),
    Row + ' other data');
  L := Cryptography.LoadPemPrivateKey(B(3));
  Same(B(1), L.RawBytes, 'from PEM');
  Q := Cryptography.Ed25519PublicKey(B(2));
  TestKit.Check(Q.SameAs(P), Row + ' from bytes');
  Q.Free;
  L.Free;
  P.Free;
  K.Free;
end;

procedure DoX25519;
var
  K: TPrivateKey;
  P: TPublicKey;
begin
  K := Cryptography.X25519PrivateKey(B(1));
  P := K.PublicKey;
  Same(B(2), P.RawBytes, 'public');
  P.Free;
  P := Cryptography.X25519PublicKey(B(3));
  Same(B(4), K.Exchange(P), 'exchange');
  P.Free;
  K.Free;
end;

procedure RunGoldens;
var
  I: Integer;
  R: TAsn1Reader;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    Row := Format('%d %s', [I, F[0]]);
    case F[0] of
      'cipher': DoCipher;
      'gcm': DoGcm;
      'aead': DoAead;
      'pad': DoPad;
      'unpad': DoUnpad;
      'hash': DoHash;
      'pbkdf2':
        begin
          Same(B(6), Cryptography.Pbkdf2(B(4), B(5), N(2), N(3),
            THashName(N(1))), '');
          Cryptography.Pbkdf2Verify(B(4), B(6), B(5), N(2),
            THashName(N(1)));
        end;
      'hkdf': Same(B(6), Cryptography.Hkdf(B(3), B(4), B(5), N(2),
        THashName(N(1))), '');
      'scrypt': Same(B(7), Cryptography.Scrypt(B(5), B(6), N(4), N(1), N(2),
        N(3)), '');
      'fernet': DoFernet;
      'rsa': DoRsa;
      'rsasign': DoRsaSign;
      'rsacrypt': DoRsaCrypt;
      'ec': DoEc;
      'ed25519': DoEd25519;
      'x25519': DoX25519;
      'modexp': Same(B(4), Cryptography.ModExp(B(1), B(2), B(3)), '');
      'asn1int':
        begin
          Same(B(2), Asn1.EncodeInteger(StrToInt64(B(1))), 'encode');
          R := Asn1.NewReader(B(2));
          TestKit.CheckInt64(StrToInt64(B(1)), R.ReadInteger,
            Row + ' decode');
        end;
      'asn1uint':
        begin
          Same(B(2), Asn1.EncodeUInt64(StrToQWord(B(1))), 'encode');
          R := Asn1.NewReader(B(2));
          TestKit.CheckStr(B(1), UIntToStr(Asn1.UnsignedValue(
            R.Expect(ASN1_INTEGER))), Row + ' decode');
        end;
      'asn1oid':
        begin
          Same(B(2), Asn1.EncodeOid(B(1)), 'encode');
          R := Asn1.NewReader(B(2));
          TestKit.CheckStr(B(1), R.ReadOid, Row + ' decode');
        end;
      'asn1octets':
        begin
          Same(B(2) + StringOfChar('z', N(1)),
            Asn1.EncodeOctets(StringOfChar('z', N(1))), 'encode');
          R := Asn1.NewReader(B(2) + StringOfChar('z', N(1)));
          TestKit.CheckInt(N(1), Length(R.Expect(ASN1_OCTET_STRING)),
            Row + ' decode');
        end;
    else
      TestKit.Check(False, 'unknown golden ' + F[0]);
    end;
  end;
end;

{ ---- Errors ---- }

procedure Raises(Action: TAction; Kind: ExceptClass; const Message,
  What: string);
var
  Got: string;
begin
  Got := 'no error';
  try
    Action();
  except
    on E: Exception do
      Got := E.ClassName + ': ' + E.Message;
  end;
  TestKit.CheckStr(Kind.ClassName + ': ' + Message, Got, What);
end;

procedure KeyOf15;
begin
  TCipher.Create(caAES, '123456789012345', cmECB).Free;
end;

procedure IvOf8;
begin
  TCipher.Create(caAES, '1234567890123456', cmCBC, '12345678').Free;
end;

procedure NonceOf8;
begin
  TCipher.Create(caAES, '1234567890123456', cmCTR, '12345678').Free;
end;

procedure DesGcm;
begin
  TCipher.Create(caTripleDES, '1234567890123456', cmGCM, '12345678').Free;
end;

procedure HalfBlock;
var
  C: TCipher;
begin
  C := TCipher.Create(caAES, '1234567890123456', cmCBC, '1234567890123456');
  try
    C.Encrypt('half');
  finally
    C.Free;
  end;
end;

procedure Twice;
var
  C: TCipher;
  X: TCipherContext;
begin
  C := TCipher.Create(caAES, '1234567890123456', cmECB);
  X := C.Encryptor;
  try
    X.Finalize;
    X.Update('');
  finally
    X.Free;
    C.Free;
  end;
end;

procedure ShortTag;
begin
  Cryptography.AeadDecrypt(aaAESGCM, '1234567890123456', '123456789012',
    'short');
end;

procedure BadFernetKey;
begin
  TFernet.Create('c2hvcnQ=').Free;
end;

procedure SmallRsa;
begin
  Cryptography.GenerateRsaKey(512).Free;
end;

procedure BadPem;
begin
  Cryptography.LoadPemPublicKey('nothing').Free;
end;

procedure WrongPassword;
begin
  Cryptography.Pbkdf2Verify('no', Cryptography.Pbkdf2('yes', 'salt', 10),
    'salt', 10);
end;

procedure ScryptOf3;
begin
  Cryptography.Scrypt('a', 'b', 32, 3);
end;

procedure OffCurve;
begin
  Cryptography.EcPublicKey(cvP256, #4 + StringOfChar(#1, 64)).Free;
end;

procedure EvenModulus;
begin
  Cryptography.ModExp(#2, #3, #4);
end;

procedure TestErrors;
begin
  Raises(@KeyOf15, EPyValueError, 'Invalid key size (120) for AES.',
    'key size');
  Raises(@IvOf8, EPyValueError, 'Invalid IV size (8) for CBC.', 'IV size');
  Raises(@NonceOf8, EPyValueError, 'Invalid nonce size (8) for CTR.',
    'nonce size');
  Raises(@DesGcm, EUnsupportedAlgorithm,
    'cipher 3DES in GCM mode is not supported', '3DES with GCM');
  Raises(@HalfBlock, EPyValueError, 'The length of the provided data is not' +
    ' a multiple of the block length.', 'half a block');
  Raises(@Twice, ECipherState, 'Context was already finalized.', 'twice');
  Raises(@ShortTag, EInvalidTag, 'the data is shorter than its tag',
    'shorter than a tag');
  Raises(@BadFernetKey, EPyValueError,
    'Fernet key must be 32 url-safe base64-encoded bytes.', 'Fernet key');
  Raises(@SmallRsa, EPyValueError, 'key_size must be at least 1024-bits.',
    'small RSA key');
  Raises(@WrongPassword, EInvalidKey, 'Keys do not match.',
    'Pbkdf2Verify');
  Raises(@ScryptOf3, EPyValueError,
    'n must be greater than 1 and be a power of 2.', 'scrypt with N = 3');
  Raises(@OffCurve, EPyValueError,
    'Invalid EC key. Key is not on the curve specified.', 'off the curve');
  Raises(@EvenModulus, EPyValueError, 'the modulus must be odd',
    'even modulus');
  try
    BadPem;
    TestKit.Check(False, 'bad PEM');
  except
    on E: EPyValueError do
      TestKit.Check(Pos('Unable to load PEM file', E.Message) = 1, 'bad PEM');
  end;
end;

{ ---- New keys and tokens ---- }

procedure TestNewKeys;
var
  K, L: TPrivateKey;
  P, Q: TPublicKey;
  C: TCurve;
begin
  K := Cryptography.GenerateRsaKey(2048);
  TestKit.CheckInt(2048, K.KeySize, 'new RSA key');
  P := K.PublicKey;
  TestKit.CheckStr('text2cipher', K.Decrypt(P.Encrypt('text2cipher')),
    'OAEP with a new key');
  TestKit.Check(Verified(P, K.Sign('x'), 'x', hnSHA256, rpPSS),
    'PSS with a new key');
  P.Free;
  K.Free;
  for C := Low(TCurve) to High(TCurve) do
  begin
    K := Cryptography.GenerateEcKey(C);
    L := Cryptography.GenerateEcKey(C);
    P := K.PublicKey;
    Q := L.PublicKey;
    TestKit.Check(K.Curve = C, 'curve of a new key');
    TestKit.CheckStr(Cryptography.ToHex(K.Exchange(Q)),
      Cryptography.ToHex(L.Exchange(P)), 'the same secret on both sides');
    P.Free;
    Q.Free;
    K.Free;
    L.Free;
  end;
  K := Cryptography.GenerateX25519Key;
  L := Cryptography.GenerateX25519Key;
  P := K.PublicKey;
  Q := L.PublicKey;
  TestKit.CheckStr(Cryptography.ToHex(K.Exchange(Q)),
    Cryptography.ToHex(L.Exchange(P)), 'X25519 on both sides');
  P.Free;
  Q.Free;
  L.Free;
  K.Free;
  K := Cryptography.GenerateEd25519Key;
  P := K.PublicKey;
  TestKit.Check(Verified(P, K.Sign(''), '', hnSHA256, rpPSS),
    'Ed25519 of nothing');
  P.Free;
  K.Free;
  TestKit.CheckInt(0, Length(Cryptography.RandomBytes(0)), 'no bytes');
  TestKit.CheckInt(33, Length(Cryptography.RandomBytes(33)), '33 bytes');
  TestKit.Check(Cryptography.RandomBytes(16) <> Cryptography.RandomBytes(16),
    'other bytes each time');
  TestKit.Check(Cryptography.BytesEqual('', '') and
    Cryptography.BytesEqual('ab', 'ab') and
    not Cryptography.BytesEqual('ab', 'ac') and
    not Cryptography.BytesEqual('ab', 'abc'), 'BytesEqual');
end;

function Opens(X: TFernetBase; const Token: string; Ttl, Now: Int64): string;
begin
  try
    Result := X.Decrypt(Token, Ttl, Now);
  except
    on E: EInvalidToken do
      Result := '! ' + E.Message;
  end;
end;

procedure TestTokens;
var
  K1, K2, Token, Changed: string;
  A, C: TFernet;
  M: TMultiFernet;
begin
  K1 := Fernet.GenerateKey;
  K2 := Fernet.GenerateKey;
  TestKit.CheckInt(44, Length(K1), 'length of a key');
  A := TFernet.Create(K1);
  C := TFernet.Create(K2);
  Token := A.Encrypt('Secret message');
  TestKit.CheckStr('Secret message', Opens(A, Token, 60, FERNET_NOW), 'now');
  Token := A.Encrypt('Secret message', 1000);
  TestKit.CheckStr('Secret message', Opens(A, Token, 10, 1010), 'last second');
  TestKit.CheckStr('! the token is too old', Opens(A, Token, 10, 1011),
    'too old');
  TestKit.CheckStr('! the token comes from the future',
    Opens(A, Token, 10, 939), 'future');
  TestKit.CheckStr('! the token is not valid for this key',
    Opens(C, Token, -1, -1), 'other key');
  Changed := Token;
  if Changed[30] = 'A' then
    Changed[30] := 'B'
  else
    Changed[30] := 'A';
  TestKit.CheckStr('! the token is not valid for this key',
    Opens(A, Changed, -1, -1), 'changed');
  TestKit.CheckStr('! the token is not valid for this key',
    Opens(A, 'gAAA', -1, -1), 'short');
  TestKit.CheckStr('! the token is not valid for this key',
    Opens(A, '', -1, -1), 'empty');
  M := TMultiFernet.Create([K2, K1]);
  TestKit.CheckStr('Secret message', Opens(M, Token, -1, -1), 'second key');
  Changed := M.Rotate(Token);
  TestKit.CheckStr('Secret message', Opens(C, Changed, -1, -1), 'rotated');
  TestKit.CheckInt64(1000, C.ExtractTimestamp(Changed), 'time kept');
  M.Free;
  C.Free;
  A.Free;
  A := TFernet.Create(Fernet.KeyFromPassword('password',
    '0123456789abcdef'));
  TestKit.CheckStr('', Opens(A, A.Encrypt(''), -1, -1), 'empty message');
  A.Free;
end;

begin
  if not Ssl.SslAvailable then
  begin
    WriteLn('no OpenSSL here');
    Halt(1);
  end;
  RunGoldens;
  TestErrors;
  TestNewKeys;
  TestTokens;
  Halt(TestKit.TestFinish);
end.
