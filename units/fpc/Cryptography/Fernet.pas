unit Fernet;

{ Fernet - encrypted messages that cannot be read or changed without the key,
  as cryptography.fernet makes them (original code, from the Fernet
  specification of github.com/fernet/spec).

  A token is the URL-safe base64 of: the byte 0x80, the time in seconds, an
  initialization vector, the message under AES-128-CBC with PKCS7, and an
  HMAC-SHA256 of all that. Tokens and keys go both ways between this unit and
  Python. TMultiFernet reads tokens of several keys and writes with the
  first, to change keys (MultiFernet).

  Not here: decrypt_at_time and encrypt_at_time as methods; the Now argument
  does the same. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateUtils, PyTypes, PyErrors, Base64X, Cryptography;

const
  { no limit to the age of a token }
  FERNET_NO_TTL = -1;
  { the clock of the system }
  FERNET_NOW = -1;

type
  { the token is malformed, too old, or of another key }
  EInvalidToken = class(Exception);

  TFernetBase = class
  public
    { Now: seconds since 1970 }
    function Encrypt(const Data: string; Now: Int64 = FERNET_NOW): string;
      virtual; abstract;
    { Ttl: the greatest age in seconds. With one, a token from more than a
      minute ahead is refused too }
    function Decrypt(const Token: string; Ttl: Int64 = FERNET_NO_TTL;
      Now: Int64 = FERNET_NOW): string; virtual; abstract;
  end;

  TFernet = class(TFernetBase)
  private
    FSigningKey, FEncryptionKey: string;
    function Open(const Token: string; out Stamp: Int64; out Body: string):
      Boolean;
  public
    { Key: 32 bytes in URL-safe base64, as GenerateKey returns }
    constructor Create(const Key: string);
    function Encrypt(const Data: string; Now: Int64 = FERNET_NOW): string;
      override;
    { with a chosen initialization vector; only to reproduce a token }
    function EncryptWith(const Data: string; Now: Int64; const Iv: string):
      string;
    function Decrypt(const Token: string; Ttl: Int64 = FERNET_NO_TTL;
      Now: Int64 = FERNET_NOW): string; override;
    { when the token was made, in seconds since 1970 }
    function ExtractTimestamp(const Token: string): Int64;
  end;

  TMultiFernet = class(TFernetBase)
  private
    FFernets: array of TFernet;
  public
    { the first key encrypts, all decrypt }
    constructor Create(const Keys: array of string);
    destructor Destroy; override;
    function Encrypt(const Data: string; Now: Int64 = FERNET_NOW): string;
      override;
    function Decrypt(const Token: string; Ttl: Int64 = FERNET_NO_TTL;
      Now: Int64 = FERNET_NOW): string; override;
    { the same message and time under the first key }
    function Rotate(const Token: string): string;
  end;

{ Fernet.generate_key }
function GenerateKey: string;
{ a key from a password, as the book's PBKDF2HMAC example: keep the salt }
function KeyFromPassword(const Password, Salt: string;
  Iterations: Integer = 100000): string;

implementation

const
  { seconds that the clocks of two computers may differ }
  MAX_CLOCK_SKEW = 60;

{ 32 random bytes: the first half signs, the second half encrypts }
function GenerateKey: string;
begin
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(
    Cryptography.RandomBytes(32)));
end;

{ the salt must be stored, as the same password with another one gives another
  key }
function KeyFromPassword(const Password, Salt: string; Iterations: Integer):
  string;
begin
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(
    Cryptography.Pbkdf2(Password, Salt, Iterations, 32, hnSHA256)));
end;

function CurrentTime(Now: Int64): Int64;
begin
  { a negative Now stands for the clock; tests give a fixed time }
  if Now >= 0 then
    Exit(Now);
  { False: Now is local time and is turned into UTC }
  Result := DateUtils.DateTimeToUnix(SysUtils.Now, False);
end;

{ ---- One key ---- }

constructor TFernet.Create(const Key: string);
var
  Raw: string;
begin
  inherited Create;
  try
    Raw := Cryptography.StrOf(Base64X.UrlsafeB64Decode(Key));
  except
    on E: Exception do
      raise EPyValueError.Create(
        'Fernet key must be 32 url-safe base64-encoded bytes.');
  end;
  if Length(Raw) <> 32 then
    raise EPyValueError.Create(
      'Fernet key must be 32 url-safe base64-encoded bytes.');
  FSigningKey := Copy(Raw, 1, 16);
  FEncryptionKey := Copy(Raw, 17, 16);
end;

{ a new random start for every token, so that the same text never gives the
  same token }
function TFernet.Encrypt(const Data: string; Now: Int64): string;
begin
  Result := EncryptWith(Data, Now, Cryptography.RandomBytes(16));
end;

{ with a start that is given, only for tests }
function TFernet.EncryptWith(const Data: string; Now: Int64;
  const Iv: string): string;
var
  Cipher: TCipher;
  Stamp: Int64;
  Text: string;
  I: Integer;
begin
  Stamp := CurrentTime(Now);
  Text := '';
  { the time in 8 bytes, the highest first }
  for I := 0 to 7 do
    Text := Chr((Stamp shr (8 * I)) and $FF) + Text;
  { the version, always 128 }
  Text := Chr($80) + Text + Iv;
  Cipher := TCipher.Create(caAES, FEncryptionKey, cmCBC, Iv);
  try
    Text := Text + Cipher.Encrypt(Cryptography.Pkcs7Pad(Data));
  finally
    Cipher.Free;
  end;
  { the signature is over all that stands before it }
  Text := Text + Cryptography.Hmac(FSigningKey, Text);
  Result := Base64X.UrlsafeB64Encode(Cryptography.BytesOf(Text));
end;

{ checks a token without decrypting it. False for every mistake, and without
  telling which one }
function TFernet.Open(const Token: string; out Stamp: Int64;
  out Body: string): Boolean;
var
  Raw: string;
  I: Integer;
begin
  Result := False;
  Stamp := 0;
  Body := '';
  try
    Raw := Cryptography.StrOf(Base64X.UrlsafeB64Decode(Token));
  except
    on E: Exception do
      Exit;
  end;
  { version, time, vector, HMAC }
  if (Length(Raw) < 1 + 8 + 16 + 32) or (Raw[1] <> Chr($80)) then
    Exit;
  { a time in the far future would come out negative }
  if Ord(Raw[2]) >= $80 then
    Exit;
  Body := Copy(Raw, 1, Length(Raw) - 32);
  { the signature before anything else is believed }
  if not Cryptography.BytesEqual(Cryptography.Hmac(FSigningKey, Body),
    Copy(Raw, Length(Raw) - 31, 32)) then
    Exit;
  for I := 2 to 9 do
    Stamp := (Stamp shl 8) or Ord(Raw[I]);
  Result := True;
end;

function TFernet.Decrypt(const Token: string; Ttl: Int64; Now: Int64):
  string;
var
  Stamp, Current: Int64;
  Body: string;
  Cipher: TCipher;
begin
  { no message says what was wrong }
  if not Open(Token, Stamp, Body) then
    raise EInvalidToken.Create('the token is not valid for this key');
  { without Ttl the age does not matter, and neither does a time in the future
    }
  if Ttl >= 0 then
  begin
    Current := CurrentTime(Now);
    if Current - Ttl > Stamp then
      raise EInvalidToken.Create('the token is too old');
    if Stamp > Current + MAX_CLOCK_SKEW then
      raise EInvalidToken.Create('the token comes from the future');
  end;
  { the start stands behind the version and the time }
  Cipher := TCipher.Create(caAES, FEncryptionKey, cmCBC, Copy(Body, 10, 16));
  try
    try
      Result := Cryptography.Pkcs7Unpad(Cipher.Decrypt(
        Copy(Body, 26, Length(Body))));
    except
      { cannot happen with a right signature, unless the key was used for
        something else }
      on E: EPyValueError do
        raise EInvalidToken.Create('the token is not valid for this key');
    end;
  finally
    Cipher.Free;
  end;
end;

{ the time is checked by the signature too, so it can be trusted }
function TFernet.ExtractTimestamp(const Token: string): Int64;
var
  Body: string;
begin
  if not Open(Token, Result, Body) then
    raise EInvalidToken.Create('the token is not valid for this key');
end;

{ ---- Several keys ---- }

{ to change keys: the first one encrypts, all of them decrypt }
constructor TMultiFernet.Create(const Keys: array of string);
var
  I: Integer;
begin
  inherited Create;
  if Length(Keys) = 0 then
    raise EPyValueError.Create('MultiFernet requires at least one Fernet' +
      ' instance');
  SetLength(FFernets, Length(Keys));
  for I := 0 to High(Keys) do
    FFernets[I] := TFernet.Create(Keys[I]);
end;

destructor TMultiFernet.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FFernets) do
    FFernets[I].Free;
  inherited Destroy;
end;

function TMultiFernet.Encrypt(const Data: string; Now: Int64): string;
begin
  Result := FFernets[0].Encrypt(Data, Now);
end;

function TMultiFernet.Decrypt(const Token: string; Ttl: Int64; Now: Int64):
  string;
var
  I: Integer;
begin
  for I := 0 to High(FFernets) do
    try
      Exit(FFernets[I].Decrypt(Token, Ttl, Now));
    except
      on E: EInvalidToken do
        { another key may fit; the exception of the last one goes out }
        if I = High(FFernets) then
          raise;
    end;
  Result := '';
end;

{ the same content under the first key; the time stays, so that a token does
  not get younger }
function TMultiFernet.Rotate(const Token: string): string;
var
  I: Integer;
  Stamp: Int64;
  Body: string;
begin
  for I := 0 to High(FFernets) do
    if FFernets[I].Open(Token, Stamp, Body) then
      Exit(FFernets[0].Encrypt(FFernets[I].Decrypt(Token), Stamp));
  raise EInvalidToken.Create('the token is not valid for any of the keys');
end;

end.
