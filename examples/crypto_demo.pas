program crypto_demo;

{ Encryption as in Python's cryptography package: a message sealed with
  Fernet, with AES-GCM and with a password, a signature, and two sides that
  agree on a key. Needs OpenSSL's libcrypto. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Cryptography, Fernet;

const
  MESSAGE_TEXT = 'Meet me at noon.';

procedure ShowFernet;
var
  F: TFernet;
  Token, Verdict: string;
begin
  F := TFernet.Create(Fernet.GenerateKey);
  try
    Token := F.Encrypt(MESSAGE_TEXT);
    WriteLn('Fernet token of ', Length(Token), ' characters, opened: ',
      F.Decrypt(Token));
    Token[30] := Chr(Ord(Token[30]) xor 1);
    Verdict := 'accepted';
    try
      F.Decrypt(Token);
    except
      on E: EInvalidToken do
        Verdict := 'refused';
    end;
    WriteLn('The same token with one bit changed: ', Verdict);
  finally
    F.Free;
  end;
end;

{ numbers used once and salts are random in a real program; they are fixed
  here so that the output is the same each time }
procedure ShowAead;
var
  Key, Nonce, Sealed: string;
begin
  Key := Cryptography.Pbkdf2('correct horse', 'a salt', 100000, 32);
  Nonce := 'twelve bytes';
  Sealed := Cryptography.AeadEncrypt(aaAESGCM, Key, Nonce, MESSAGE_TEXT,
    'header');
  WriteLn('AES-256-GCM: ', Cryptography.ToHex(Sealed));
  WriteLn('Opened: ', Cryptography.AeadDecrypt(aaAESGCM, Key, Nonce, Sealed,
    'header'));
end;

procedure ShowSignature;
var
  Mine: TPrivateKey;
  Theirs: TPublicKey;
  Signature, Verdict: string;
begin
  Mine := Cryptography.GenerateEd25519Key;
  Theirs := Mine.PublicKey;
  try
    Signature := Mine.Sign(MESSAGE_TEXT);
    Theirs.Verify(Signature, MESSAGE_TEXT);
    WriteLn('Ed25519 signature of ', Length(Signature), ' bytes: good');
    Verdict := 'good';
    try
      Theirs.Verify(Signature, 'Meet me at one.');
    except
      on E: EInvalidSignature do
        Verdict := 'bad';
    end;
    WriteLn('The same signature under another text: ', Verdict);
  finally
    Theirs.Free;
    Mine.Free;
  end;
end;

procedure ShowExchange;
var
  Alice, Bob: TPrivateKey;
  AlicePublic, BobPublic: TPublicKey;
  KeyA, KeyB: string;
begin
  Alice := Cryptography.GenerateX25519Key;
  Bob := Cryptography.GenerateX25519Key;
  AlicePublic := Alice.PublicKey;
  BobPublic := Bob.PublicKey;
  try
    KeyA := Cryptography.Hkdf(Alice.Exchange(BobPublic), '', 'demo');
    KeyB := Cryptography.Hkdf(Bob.Exchange(AlicePublic), '', 'demo');
    WriteLn('Alice and Bob have the same key: ',
      Cryptography.BytesEqual(KeyA, KeyB));
  finally
    AlicePublic.Free;
    BobPublic.Free;
    Alice.Free;
    Bob.Free;
  end;
end;

begin
  ShowFernet;
  ShowAead;
  ShowSignature;
  ShowExchange;
end.
