unit Cryptography;

{ Cryptography - encryption, signatures and keys over OpenSSL, in the shape
  of Python's cryptography package (original code; none of the package's is
  translated).

  - TCipher: AES, Triple DES, DES and ChaCha20 in the modes ECB, CBC, CTR,
    CFB, CFB8, OFB and GCM (Cipher, algorithms and modes of hazmat).
  - AeadEncrypt and AeadDecrypt: AES-GCM, AES-CCM and ChaCha20-Poly1305 in
    one call (AESGCM, AESCCM, ChaCha20Poly1305).
  - Padding to whole blocks: PKCS7 and ANSI X9.23.
  - TPrivateKey and TPublicKey: RSA (OAEP, PSS, PKCS #1 v1.5), the NIST
    curves (ECDSA, ECDH), Ed25519, X25519; reading and writing PEM and DER.
  - PBKDF2, scrypt, HKDF, HMAC and random bytes.
  Fernet is the unit of the same folder.

  Nothing here is hand-written cryptography: all of it calls the libcrypto
  that the Ssl unit loads, OpenSSL 1.1.1 or later. Without one the calls
  raise EPyImportError.

  Adaptations:
  - Bytes are strings (AnsiString), in and out. BytesOf and StrOf convert
    from and to TByteArray.
  - Errors are the classes below; a wrong argument raises EPyValueError with
    the message of cryptography 51.
  - Objects belong to the caller. Key material is not wiped from memory.
  - DES (single) is here because pycryptodome has it; cryptography has only
    Triple DES. Use neither, nor ECB, for anything new.

  Not here: X.509 (the Ssl unit decodes certificates), DSA, the other
  curves, key wrapping, CMAC, two-factor codes, and ciphers that OpenSSL 3
  keeps in its legacy provider (Blowfish, CAST5, RC4, ...). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Ssl, Asn1;

type
  { an error of OpenSSL with no better class }
  ECryptoError = class(Exception);
  { InvalidTag: the data or the tag of an authenticated cipher is wrong }
  EInvalidTag = class(ECryptoError);
  EInvalidSignature = class(ECryptoError);
  { InvalidKey: PbkdfVerify and ScryptVerify found another password }
  EInvalidKey = class(ECryptoError);
  EUnsupportedAlgorithm = class(ECryptoError);
  { AlreadyFinalized, NotYetFinalized }
  ECipherState = class(ECryptoError);

  TCipherAlgorithm = (caAES, caTripleDES, caDES, caChaCha20);
  TCipherMode = (cmNone, cmECB, cmCBC, cmCTR, cmCFB, cmCFB8, cmOFB, cmGCM);
  TAeadAlgorithm = (aaAESGCM, aaAESCCM, aaChaCha20Poly1305);
  THashName = (hnMD5, hnSHA1, hnSHA224, hnSHA256, hnSHA384, hnSHA512);

  { One pass over a message: what encryptor() and decryptor() return }
  TCipherContext = class
  private
    FCtx: Pointer;
    FEncrypt, FAead, FDone: Boolean;
    FBlockSize: Integer;          { 1 for the stream modes }
    FTotal: Int64;
    FTag: string;
    FStarted: Boolean;
    FMinTag: Integer;
    procedure Finish(const Tag: string; HasTag: Boolean; out Rest: string);
  public
    destructor Destroy; override;
    { data that is authenticated and not encrypted, before any Update; GCM }
    procedure AuthenticateAdditionalData(const Data: string);
    function Update(const Data: string): string;
    { the end of the message; decrypting with GCM needs the tag given to the
      cipher }
    function Finalize: string;
    { the same with a tag that came after the message }
    function FinalizeWithTag(const Tag: string): string;
    { the tag of 16 bytes, after Finalize of an encryption with GCM }
    function Tag: string;
  end;

  { Cipher(algorithm(key), mode(iv)) }
  TCipher = class
  private
    FAlgorithm: TCipherAlgorithm;
    FMode: TCipherMode;
    FKey, FIv, FTag: string;
    function Start(Encrypt: Boolean): TCipherContext;
  public
    { Iv: the initialization vector, nonce or first counter; '' for ECB. For
      ChaCha20 the 16 bytes of counter and nonce. ATag: for decrypting with
      GCM, or later to FinalizeWithTag }
    constructor Create(Algorithm: TCipherAlgorithm; const Key: string;
      Mode: TCipherMode; const Iv: string = ''; const ATag: string = '');
    function Encryptor: TCipherContext;
    function Decryptor: TCipherContext;
    { a whole message in one call }
    function Encrypt(const Data: string): string;
    function Decrypt(const Data: string): string;
    property Algorithm: TCipherAlgorithm read FAlgorithm;
    property Mode: TCipherMode read FMode;
  end;

  TKeyKind = (kkRSA, kkEC, kkEd25519, kkX25519);
  TCurve = (cvP256, cvP384, cvP521);
  { how RSA signs and encrypts }
  TRsaPadding = (rpPKCS1v15, rpPSS, rpOAEP);

  { The parts of an RSA key, big-endian without leading zeros. D, P, Q and
    what follows from them are '' in a public key }
  TRsaNumbers = record
    N, E, D, P, Q, DP, DQ, QInv: string;
  end;

  { What private and public keys share }
  TKeyBase = class
  private
    FKey: Pointer;                { EVP_PKEY }
    FKind: TKeyKind;
    FCurve: TCurve;
    procedure FindKind;
  public
    { AKey: an EVP_PKEY, which the object takes over }
    constructor CreateFrom(AKey: Pointer);
    destructor Destroy; override;
    { 2048 for RSA of that size, 256 for P-256, 253 or 256 for 25519 }
    function KeySize: Integer;
    property Kind: TKeyKind read FKind;
    property Curve: TCurve read FCurve;
  end;

  TPublicKey = class(TKeyBase)
  public
    { SubjectPublicKeyInfo }
    function ToPem: string;
    function ToDer: string;
    { raises EInvalidSignature if it does not fit. Hash and Padding count
      for RSA, Hash for EC; Ed25519 has neither. A PSS salt may have any
      length }
    procedure Verify(const Signature, Data: string;
      Hash: THashName = hnSHA256; Padding: TRsaPadding = rpPSS);
    { RSA; Hash is for OAEP and its MGF1 }
    function Encrypt(const Data: string; Padding: TRsaPadding = rpOAEP;
      Hash: THashName = hnSHA256): string;
    { EC: 04, x and y. 25519: the 32 bytes of the key }
    function RawBytes: string;
    { N and E }
    function RsaNumbers: TRsaNumbers;
    function SameAs(Other: TPublicKey): Boolean;
  end;

  TPrivateKey = class(TKeyBase)
  public
    { PKCS #8, encrypted with AES-256-CBC if there is a password }
    function ToPem(const Password: string = ''): string;
    { the older form 'BEGIN RSA PRIVATE KEY' or 'BEGIN EC PRIVATE KEY' }
    function ToTraditionalPem: string;
    function ToDer: string;
    { a new object }
    function PublicKey: TPublicKey;
    { PSS takes the longest salt, as PSS.MAX_LENGTH, unless SaltAsHash is
      True, which makes it as long as the hash. ECDSA signatures are
      DER }
    function Sign(const Data: string; Hash: THashName = hnSHA256;
      Padding: TRsaPadding = rpPSS;
      SaltAsHash: Boolean = False): string;
    function Decrypt(const Data: string; Padding: TRsaPadding = rpOAEP;
      Hash: THashName = hnSHA256): string;
    { ECDH or X25519: the secret shared with the owner of the other key }
    function Exchange(Peer: TPublicKey): string;
    { the 32 bytes of a 25519 key, the number of an EC key }
    function RawBytes: string;
    function RsaNumbers: TRsaNumbers;
  end;

{ ---- Keys ---- }

function GenerateRsaKey(KeySize: Integer = 2048;
  PublicExponent: Integer = 65537): TPrivateKey;
function GenerateEcKey(Curve: TCurve = cvP256): TPrivateKey;
function GenerateEd25519Key: TPrivateKey;
function GenerateX25519Key: TPrivateKey;
{ PEM of any kind: PKCS #8, PKCS #1, SEC1. EPyTypeError for a password that
  is missing or not wanted, EPyValueError for a wrong one }
function LoadPemPrivateKey(const Pem: string;
  const Password: string = ''): TPrivateKey;
function LoadDerPrivateKey(const Der: string): TPrivateKey;
function LoadPemPublicKey(const Pem: string): TPublicKey;
function LoadDerPublicKey(const Der: string): TPublicKey;
{ from the parts of a key }
function RsaPublicKey(const N, E: string): TPublicKey;
function RsaPrivateKey(const Numbers: TRsaNumbers): TPrivateKey;
function EcPublicKey(Curve: TCurve; const Point: string): TPublicKey;
function EcPrivateKey(Curve: TCurve; const Number, Point: string):
  TPrivateKey;
function Ed25519PublicKey(const Raw: string): TPublicKey;
function Ed25519PrivateKey(const Raw: string): TPrivateKey;
function X25519PublicKey(const Raw: string): TPublicKey;
function X25519PrivateKey(const Raw: string): TPrivateKey;

{ ---- One-call ciphers ---- }

{ the encrypted data with the tag after it. A nonce must never be used twice
  with the same key }
function AeadEncrypt(Algorithm: TAeadAlgorithm; const Key, Nonce, Data: string;
  const AssociatedData: string = ''; TagLength: Integer = 16): string;
{ raises EInvalidTag if anything was changed }
function AeadDecrypt(Algorithm: TAeadAlgorithm; const Key, Nonce, Data: string;
  const AssociatedData: string = ''; TagLength: Integer = 16): string;

{ ---- Padding ---- }

{ BlockBits is 128 for AES, 64 for DES }
function Pkcs7Pad(const Data: string; BlockBits: Integer = 128): string;
function Pkcs7Unpad(const Data: string; BlockBits: Integer = 128): string;
function AnsiX923Pad(const Data: string; BlockBits: Integer = 128): string;
function AnsiX923Unpad(const Data: string; BlockBits: Integer = 128): string;

{ ---- Key derivation, HMAC, hashes, random bytes ---- }

function Pbkdf2(const Password, Salt: string; Iterations: Integer;
  Length: Integer = 32; Hash: THashName = hnSHA256): string;
{ raises EInvalidKey if Password does not give Key }
procedure Pbkdf2Verify(const Password, Key, Salt: string;
  Iterations: Integer; Hash: THashName = hnSHA256);
function Scrypt(const Password, Salt: string; Length: Integer = 32;
  N: Int64 = 16384; R: Int64 = 8; P: Int64 = 1): string;
procedure ScryptVerify(const Password, Key, Salt: string; N: Int64 = 16384;
  R: Int64 = 8; P: Int64 = 1);
function Hkdf(const KeyMaterial, Salt, Info: string; Length: Integer = 32;
  Hash: THashName = hnSHA256): string;
function Hmac(const Key, Data: string; Hash: THashName = hnSHA256): string;
function Digest(const Data: string; Hash: THashName = hnSHA256): string;
function DigestSize(Hash: THashName): Integer;
{ from the generator of OpenSSL, for keys, nonces and salts }
function RandomBytes(Count: Integer): string;
{ in a time that does not depend on where the strings differ }
function BytesEqual(const A, B: string): Boolean;

{ Base ** Exponent mod Modulus, in constant time; for Diffie-Hellman }
function ModExp(const Base, Exponent, Modulus: string): string;

{ ---- Bytes ---- }

function BytesOf(const S: string): TByteArray;
function StrOf(const B: TByteArray): string;
function ToHex(const S: string): string;
function FromHex(const S: string): string;

implementation

const
  { numbers from the headers of OpenSSL 1.1 and 3 }
  EVP_CTRL_AEAD_SET_IVLEN = $9;
  EVP_CTRL_AEAD_GET_TAG = $10;
  EVP_CTRL_AEAD_SET_TAG = $11;
  EVP_PKEY_RSA = 6;
  EVP_PKEY_EC = 408;
  EVP_PKEY_X25519 = 1034;
  EVP_PKEY_ED25519 = 1087;

  { the names that OpenSSL has for the hashes, the ciphers and the curves }
  HASH_NAMES: array[THashName] of string = ('md5', 'sha1', 'sha224',
    'sha256', 'sha384', 'sha512');
  HASH_SIZES: array[THashName] of Integer = (16, 20, 28, 32, 48, 64);
  ALGORITHM_NAMES: array[TCipherAlgorithm] of string = ('AES', '3DES', 'DES',
    'ChaCha20');
  MODE_NAMES: array[TCipherMode] of string = ('', 'ecb', 'cbc', 'ctr', 'cfb',
    'cfb8', 'ofb', 'gcm');
  MODE_LABELS: array[TCipherMode] of string = ('', 'ECB', 'CBC', 'CTR',
    'CFB', 'CFB8', 'OFB', 'GCM');
  { P-256, P-384 and P-521 under the names of OpenSSL }
  CURVE_NAMES: array[TCurve] of string = ('prime256v1', 'secp384r1',
    'secp521r1');
  CURVE_OIDS: array[TCurve] of string = ('1.2.840.10045.3.1.7',
    '1.3.132.0.34', '1.3.132.0.35');
  { the bytes of one coordinate; 521 bits need 66 bytes }
  CURVE_BYTES: array[TCurve] of Integer = (32, 48, 66);
  { what stands for each kind of key in ASN.1 }
  OID_RSA = '1.2.840.113549.1.1.1';
  OID_EC = '1.2.840.10045.2.1';
  OID_X25519 = '1.3.101.110';
  OID_ED25519 = '1.3.101.112';

type
  { called by OpenSSL when a PEM file needs a password }
  TPasswordCallback = function(Buf: PAnsiChar; Size, RwFlag: LongInt;
    UserData: Pointer): LongInt; cdecl;

  { the password for a PEM file, and whether it was asked for }
  TPasswordData = record
    Password: string;
    Asked: Boolean;
  end;
  PPasswordData = ^TPasswordData;

var
  { the library is loaded at the first use, and by one thread only }
  LoadLock: TRTLCriticalSection;
  Loaded: Boolean;

  { the functions are found by name at run time, so that a program with this
    unit starts also without OpenSSL }
  EVP_CIPHER_CTX_new: function: Pointer; cdecl;
  EVP_CIPHER_CTX_free: procedure(Ctx: Pointer); cdecl;
  EVP_CIPHER_CTX_ctrl: function(Ctx: Pointer; Kind, Arg: LongInt;
    Ptr: Pointer): LongInt; cdecl;
  EVP_CIPHER_CTX_set_padding: function(Ctx: Pointer; Pad: LongInt): LongInt;
    cdecl;
  EVP_get_cipherbyname: function(Name: PAnsiChar): Pointer; cdecl;
  EVP_CipherInit_ex: function(Ctx, Cipher, Engine: Pointer;
    Key, Iv: PAnsiChar; Enc: LongInt): LongInt; cdecl;
  EVP_CipherUpdate: function(Ctx: Pointer; Dest: PAnsiChar;
    var DestLen: LongInt; Src: PAnsiChar; SrcLen: LongInt): LongInt; cdecl;
  EVP_CipherFinal_ex: function(Ctx: Pointer; Dest: PAnsiChar;
    var DestLen: LongInt): LongInt; cdecl;
  EVP_get_digestbyname: function(Name: PAnsiChar): Pointer; cdecl;
  EVP_MD_CTX_new: function: Pointer; cdecl;
  EVP_MD_CTX_free: procedure(Ctx: Pointer); cdecl;
  EVP_Digest: function(Data: PAnsiChar; Count: PtrUInt; Md: PAnsiChar;
    Size: PLongWord; Kind, Engine: Pointer): LongInt; cdecl;
  EVP_DigestSignInit: function(Ctx: Pointer; PCtx: PPointer;
    Kind, Engine, Key: Pointer): LongInt; cdecl;
  EVP_DigestSign: function(Ctx: Pointer; Sig: PAnsiChar; var SigLen: PtrUInt;
    Data: PAnsiChar; Len: PtrUInt): LongInt; cdecl;
  EVP_DigestVerifyInit: function(Ctx: Pointer; PCtx: PPointer;
    Kind, Engine, Key: Pointer): LongInt; cdecl;
  EVP_DigestVerify: function(Ctx: Pointer; Sig: PAnsiChar; SigLen: PtrUInt;
    Data: PAnsiChar; Len: PtrUInt): LongInt; cdecl;
  HMAC_: function(Kind: Pointer; Key: PAnsiChar; KeyLen: LongInt;
    Data: PAnsiChar; Len: PtrUInt; Md: PAnsiChar; MdLen: PLongWord): Pointer;
    cdecl;
  EVP_PKEY_free: procedure(Key: Pointer); cdecl;
  EVP_PKEY_id: function(Key: Pointer): LongInt; cdecl;
  EVP_PKEY_bits: function(Key: Pointer): LongInt; cdecl;
  EVP_PKEY_CTX_new: function(Key, Engine: Pointer): Pointer; cdecl;
  EVP_PKEY_CTX_new_id: function(Id: LongInt; Engine: Pointer): Pointer;
    cdecl;
  EVP_PKEY_CTX_free: procedure(Ctx: Pointer); cdecl;
  EVP_PKEY_CTX_ctrl_str: function(Ctx: Pointer; Name, Value: PAnsiChar):
    LongInt; cdecl;
  EVP_PKEY_keygen_init: function(Ctx: Pointer): LongInt; cdecl;
  EVP_PKEY_keygen: function(Ctx: Pointer; var Key: Pointer): LongInt; cdecl;
  EVP_PKEY_encrypt_init: function(Ctx: Pointer): LongInt; cdecl;
  EVP_PKEY_encrypt: function(Ctx: Pointer; Dest: PAnsiChar;
    var DestLen: PtrUInt; Src: PAnsiChar; SrcLen: PtrUInt): LongInt; cdecl;
  EVP_PKEY_decrypt_init: function(Ctx: Pointer): LongInt; cdecl;
  EVP_PKEY_decrypt: function(Ctx: Pointer; Dest: PAnsiChar;
    var DestLen: PtrUInt; Src: PAnsiChar; SrcLen: PtrUInt): LongInt; cdecl;
  EVP_PKEY_derive_init: function(Ctx: Pointer): LongInt; cdecl;
  EVP_PKEY_derive_set_peer: function(Ctx, Peer: Pointer): LongInt; cdecl;
  EVP_PKEY_derive: function(Ctx: Pointer; Dest: PAnsiChar;
    var DestLen: PtrUInt): LongInt; cdecl;
  PKCS5_PBKDF2_HMAC: function(Pass: PAnsiChar; PassLen: LongInt;
    Salt: PAnsiChar; SaltLen, Iter: LongInt; Kind: Pointer; KeyLen: LongInt;
    Dest: PAnsiChar): LongInt; cdecl;
  EVP_PBE_scrypt: function(Pass: PAnsiChar; PassLen: PtrUInt;
    Salt: PAnsiChar; SaltLen: PtrUInt; N, R, P, MaxMem: QWord;
    Key: PAnsiChar; KeyLen: PtrUInt): LongInt; cdecl;
  BIO_new_mem_buf: function(Buf: Pointer; Len: LongInt): Pointer; cdecl;
  BIO_new: function(Method: Pointer): Pointer; cdecl;
  BIO_s_mem: function: Pointer; cdecl;
  BIO_read: function(Bio: Pointer; Buf: Pointer; Len: LongInt): LongInt;
    cdecl;
  BIO_free: function(Bio: Pointer): LongInt; cdecl;
  PEM_read_bio_PrivateKey: function(Bio, X: Pointer; Cb: TPasswordCallback;
    UserData: Pointer): Pointer; cdecl;
  PEM_read_bio_PUBKEY: function(Bio, X: Pointer; Cb: TPasswordCallback;
    UserData: Pointer): Pointer; cdecl;
  PEM_write_bio_PKCS8PrivateKey: function(Bio, Key, Cipher: Pointer;
    Pass: PAnsiChar; PassLen: LongInt; Cb: TPasswordCallback;
    UserData: Pointer): LongInt; cdecl;
  PEM_write_bio_PUBKEY: function(Bio, Key: Pointer): LongInt; cdecl;
  d2i_AutoPrivateKey: function(Key: PPointer; var Data: PAnsiChar;
    Len: PtrInt): Pointer; cdecl;
  d2i_PUBKEY: function(Key: PPointer; var Data: PAnsiChar; Len: PtrInt):
    Pointer; cdecl;
  i2d_PrivateKey: function(Key: Pointer; Data: PPAnsiChar): LongInt; cdecl;
  i2d_PUBKEY: function(Key: Pointer; Data: PPAnsiChar): LongInt; cdecl;
  ERR_get_error: function: PtrUInt; cdecl;
  ERR_clear_error: procedure; cdecl;
  ERR_reason_error_string: function(Code: PtrUInt): PAnsiChar; cdecl;
  CRYPTO_memcmp: function(A, B: Pointer; Len: PtrUInt): LongInt; cdecl;
  BN_new: function: Pointer; cdecl;
  BN_free: procedure(N: Pointer); cdecl;
  BN_CTX_new: function: Pointer; cdecl;
  BN_CTX_free: procedure(Ctx: Pointer); cdecl;
  BN_bin2bn: function(Data: PAnsiChar; Len: LongInt; Dest: Pointer): Pointer;
    cdecl;
  BN_bn2bin: function(N: Pointer; Dest: PAnsiChar): LongInt; cdecl;
  BN_num_bits: function(N: Pointer): LongInt; cdecl;
  BN_mod_exp_mont_consttime: function(R, A, P, M, Ctx, Mont: Pointer):
    LongInt; cdecl;

{ ---- Loading ---- }

{ looks for a function; Older is its name in versions before 3.0 }
procedure Bind(var Entry; const Name: string; const Older: string = '');
var
  P: Pointer;
begin
  P := Ssl.CryptoEntryPoint(Name);
  { only if the new name is not there }
  if (P = nil) and (Older <> '') then
    P := Ssl.CryptoEntryPoint(Older);
  if P = nil then
    raise EPyImportError.CreateFmt('libcrypto has no function %s', [Name]);
  { a variable of a procedural type is filled as a plain pointer }
  Pointer(Entry) := P;
end;

procedure LoadAll;
begin
  Bind(EVP_CIPHER_CTX_new, 'EVP_CIPHER_CTX_new');
  Bind(EVP_CIPHER_CTX_free, 'EVP_CIPHER_CTX_free');
  Bind(EVP_CIPHER_CTX_ctrl, 'EVP_CIPHER_CTX_ctrl');
  Bind(EVP_CIPHER_CTX_set_padding, 'EVP_CIPHER_CTX_set_padding');
  Bind(EVP_get_cipherbyname, 'EVP_get_cipherbyname');
  Bind(EVP_CipherInit_ex, 'EVP_CipherInit_ex');
  Bind(EVP_CipherUpdate, 'EVP_CipherUpdate');
  Bind(EVP_CipherFinal_ex, 'EVP_CipherFinal_ex');
  Bind(EVP_get_digestbyname, 'EVP_get_digestbyname');
  Bind(EVP_MD_CTX_new, 'EVP_MD_CTX_new');
  Bind(EVP_MD_CTX_free, 'EVP_MD_CTX_free');
  Bind(EVP_Digest, 'EVP_Digest');
  Bind(EVP_DigestSignInit, 'EVP_DigestSignInit');
  Bind(EVP_DigestSign, 'EVP_DigestSign');
  Bind(EVP_DigestVerifyInit, 'EVP_DigestVerifyInit');
  Bind(EVP_DigestVerify, 'EVP_DigestVerify');
  Bind(HMAC_, 'HMAC');
  Bind(EVP_PKEY_free, 'EVP_PKEY_free');
  Bind(EVP_PKEY_id, 'EVP_PKEY_get_id', 'EVP_PKEY_id');
  Bind(EVP_PKEY_bits, 'EVP_PKEY_get_bits', 'EVP_PKEY_bits');
  Bind(EVP_PKEY_CTX_new, 'EVP_PKEY_CTX_new');
  Bind(EVP_PKEY_CTX_new_id, 'EVP_PKEY_CTX_new_id');
  Bind(EVP_PKEY_CTX_free, 'EVP_PKEY_CTX_free');
  Bind(EVP_PKEY_CTX_ctrl_str, 'EVP_PKEY_CTX_ctrl_str');
  Bind(EVP_PKEY_keygen_init, 'EVP_PKEY_keygen_init');
  Bind(EVP_PKEY_keygen, 'EVP_PKEY_keygen');
  Bind(EVP_PKEY_encrypt_init, 'EVP_PKEY_encrypt_init');
  Bind(EVP_PKEY_encrypt, 'EVP_PKEY_encrypt');
  Bind(EVP_PKEY_decrypt_init, 'EVP_PKEY_decrypt_init');
  Bind(EVP_PKEY_decrypt, 'EVP_PKEY_decrypt');
  Bind(EVP_PKEY_derive_init, 'EVP_PKEY_derive_init');
  Bind(EVP_PKEY_derive_set_peer, 'EVP_PKEY_derive_set_peer');
  Bind(EVP_PKEY_derive, 'EVP_PKEY_derive');
  Bind(PKCS5_PBKDF2_HMAC, 'PKCS5_PBKDF2_HMAC');
  Bind(EVP_PBE_scrypt, 'EVP_PBE_scrypt');
  Bind(BIO_new_mem_buf, 'BIO_new_mem_buf');
  Bind(BIO_new, 'BIO_new');
  Bind(BIO_s_mem, 'BIO_s_mem');
  Bind(BIO_read, 'BIO_read');
  Bind(BIO_free, 'BIO_free');
  Bind(PEM_read_bio_PrivateKey, 'PEM_read_bio_PrivateKey');
  Bind(PEM_read_bio_PUBKEY, 'PEM_read_bio_PUBKEY');
  Bind(PEM_write_bio_PKCS8PrivateKey, 'PEM_write_bio_PKCS8PrivateKey');
  Bind(PEM_write_bio_PUBKEY, 'PEM_write_bio_PUBKEY');
  Bind(d2i_AutoPrivateKey, 'd2i_AutoPrivateKey');
  Bind(d2i_PUBKEY, 'd2i_PUBKEY');
  Bind(i2d_PrivateKey, 'i2d_PrivateKey');
  Bind(i2d_PUBKEY, 'i2d_PUBKEY');
  Bind(ERR_get_error, 'ERR_get_error');
  Bind(ERR_clear_error, 'ERR_clear_error');
  Bind(ERR_reason_error_string, 'ERR_reason_error_string');
  Bind(CRYPTO_memcmp, 'CRYPTO_memcmp');
  Bind(BN_new, 'BN_new');
  { the variant that wipes the number before it frees it, as these numbers can
    be secret }
  Bind(BN_free, 'BN_clear_free');
  Bind(BN_CTX_new, 'BN_CTX_new');
  Bind(BN_CTX_free, 'BN_CTX_free');
  Bind(BN_bin2bn, 'BN_bin2bn');
  Bind(BN_bn2bin, 'BN_bn2bin');
  Bind(BN_num_bits, 'BN_num_bits');
  Bind(BN_mod_exp_mont_consttime, 'BN_mod_exp_mont_consttime');
end;

procedure NeedCrypto;
begin
  { the lock is taken every time, as reading Loaded without it would not be
    safe on all processors }
  EnterCriticalSection(LoadLock);
  try
    if not Loaded then
    begin
      LoadAll;
      Loaded := True;
    end;
  finally
    LeaveCriticalSection(LoadLock);
  end;
end;

{ The first error OpenSSL noted, and an empty queue }
function OpenSslReason: string;
var
  Code: PtrUInt;
  P: PAnsiChar;
begin
  Result := 'unknown error';
  Code := ERR_get_error();
  { each thread has its own queue, and the oldest error says most }
  if Code <> 0 then
  begin
    P := ERR_reason_error_string(Code);
    if P <> nil then
      Result := P;
  end;
  { or the next failure would report an old one }
  ERR_clear_error();
end;

{ for calls of OpenSSL that should not fail }
procedure Need(Ok: Boolean; const What: string);
begin
  if not Ok then
    raise ECryptoError.CreateFmt('%s: %s', [What, OpenSslReason]);
end;

function HashOf(Hash: THashName): Pointer;
begin
  { nil for a hash that this build of OpenSSL leaves out, such as MD5 in FIPS
    mode }
  Result := EVP_get_digestbyname(PAnsiChar(HASH_NAMES[Hash]));
  if Result = nil then
    raise EUnsupportedAlgorithm.CreateFmt(
      '%s is not supported by this version of OpenSSL', [HASH_NAMES[Hash]]);
end;

{ ---- Bytes ---- }

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function StrOf(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function ToHex(const S: string): string;
const
  DIGITS: array[0..15] of Char = '0123456789abcdef';
var
  I: SizeInt;
begin
  Result := '';
  SetLength(Result, 2 * Length(S));
  for I := 1 to Length(S) do
  begin
    Result[2 * I - 1] := DIGITS[Ord(S[I]) shr 4];
    Result[2 * I] := DIGITS[Ord(S[I]) and 15];
  end;
end;

function HexDigit(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    raise EPyValueError.Create('non-hexadecimal digit found');
  end;
end;

{ the other way round, with small or capital letters }
function FromHex(const S: string): string;
var
  I: SizeInt;
begin
  if Odd(Length(S)) then
    raise EPyValueError.Create('Odd-length string');
  Result := '';
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(HexDigit(S[2 * I - 1]) shl 4 or HexDigit(S[2 * I]));
end;

function BytesEqual(const A, B: string): Boolean;
begin
  { the length is no secret }
  if Length(A) <> Length(B) then
    Exit(False);
  if A = '' then
    { an empty string has nothing to point at }
    Exit(True);
  NeedCrypto;
  { the time does not depend on where the first difference is, as it would
    with = }
  Result := CRYPTO_memcmp(PAnsiChar(A), PAnsiChar(B), Length(A)) = 0;
end;

function RandomBytes(Count: Integer): string;
begin
  if Count = 0 then
    Exit('');
  { from OpenSSL, good enough for keys }
  Result := StrOf(Ssl.RandBytes(Count));
end;

{ ---- Ciphers ---- }

{ the name for EVP_get_cipherbyname, such as aes-256-cbc or des-ede3-cbc }
function CipherName(Algorithm: TCipherAlgorithm; KeyBits: Integer;
  Mode: TCipherMode): string;
begin
  case Algorithm of
    caAES: Result := Format('aes-%d-%s', [KeyBits, MODE_NAMES[Mode]]);
    caChaCha20: Result := 'chacha20';
  { DES runs as 3DES with the same key three times, since OpenSSL 3 has plain
    DES only in an extra module }
  else
    if Mode = cmECB then
      { without a mode in its name it is ECB }
      Result := 'des-ede3'
    else
      Result := 'des-ede3-' + MODE_NAMES[Mode];
  end;
end;

{ checks everything here, so that Encryptor and Decryptor cannot fail because
  of wrong sizes }
constructor TCipher.Create(Algorithm: TCipherAlgorithm; const Key: string;
  Mode: TCipherMode; const Iv: string; const ATag: string);
var
  Bits, Block: Integer;
  Good: Boolean;
begin
  inherited Create;
  Bits := Length(Key) * 8;
  Good := False;
  case Algorithm of
    caAES: Good := (Bits = 128) or (Bits = 192) or (Bits = 256);
    caTripleDES: Good := (Bits = 64) or (Bits = 128) or (Bits = 192);
    caDES: Good := Bits = 64;
    caChaCha20: Good := Bits = 256;
  end;
  if not Good then
    raise EPyValueError.CreateFmt('Invalid key size (%d) for %s.',
      [Bits, ALGORITHM_NAMES[Algorithm]]);
  { ChaCha20 is a stream cipher and has no mode; all others need one }
  if (Algorithm = caChaCha20) <> (Mode = cmNone) then
    raise EUnsupportedAlgorithm.CreateFmt(
      'cipher %s in %s mode is not supported',
      [ALGORITHM_NAMES[Algorithm], MODE_LABELS[Mode]]);
  if (Algorithm in [caTripleDES, caDES]) and (Mode in [cmCTR, cmGCM]) then
    raise EUnsupportedAlgorithm.CreateFmt(
      'cipher %s in %s mode is not supported',
      [ALGORITHM_NAMES[Algorithm], MODE_LABELS[Mode]]);
  Block := 16;
  if Algorithm in [caTripleDES, caDES] then
    Block := 8;
  case Mode of
    cmNone:
      { for OpenSSL these are 4 bytes of counter and 12 of nonce }
      if Length(Iv) <> 16 then
        raise EPyValueError.Create('nonce must be 128-bits (16 bytes)');
    cmECB:
      { every block is on its own, so there is nothing to start with }
      if Iv <> '' then
        raise EPyValueError.Create('ECB has no initialization vector');
    cmGCM:
      begin
        if (Length(Iv) < 8) or (Length(Iv) > 128) then
          raise EPyValueError.Create('initialization_vector must be between' +
            ' 8 and 128 bytes (64 and 1024 bits).');
        { a short tag is easy to guess; the lower limit is that of the Python
          library }
        if (ATag <> '') and ((Length(ATag) < 12) or (Length(ATag) > 16)) then
          raise EPyValueError.Create(
            'Authentication tag must be 12 bytes or longer.');
      end;
    cmCTR:
      if Length(Iv) <> Block then
        raise EPyValueError.CreateFmt('Invalid nonce size (%d) for CTR.',
          [Length(Iv)]);
  else
    { CBC, CFB and OFB start with one block }
    if Length(Iv) <> Block then
      raise EPyValueError.CreateFmt('Invalid IV size (%d) for %s.',
        [Length(Iv), MODE_LABELS[Mode]]);
  end;
  if (ATag <> '') and (Mode <> cmGCM) then
    raise EPyValueError.Create('only GCM has a tag');
  FAlgorithm := Algorithm;
  FMode := Mode;
  FIv := Iv;
  FTag := ATag;
  FKey := Key;
  { one key for all three passes is single DES }
  if (Algorithm in [caTripleDES, caDES]) and (Bits = 64) then
    FKey := Key + Key + Key
  { two keys: the first one is used again as the third }
  else if (Algorithm = caTripleDES) and (Bits = 128) then
    FKey := Key + System.Copy(Key, 1, 8);
end;

{ a context for one message. The same cipher can start any number of them }
function TCipher.Start(Encrypt: Boolean): TCipherContext;
var
  Kind: Pointer;
  Name: string;
  Iv: PAnsiChar;
begin
  NeedCrypto;
  Name := CipherName(FAlgorithm, Length(FKey) * 8, FMode);
  Kind := EVP_get_cipherbyname(PAnsiChar(Name));
  if Kind = nil then
    raise EUnsupportedAlgorithm.CreateFmt(
      'cipher %s is not supported by this version of OpenSSL', [Name]);
  Result := TCipherContext.Create;
  try
    Result.FEncrypt := Encrypt;
    Result.FAead := FMode = cmGCM;
    Result.FTag := '';
    Result.FMinTag := 12;
    Result.FBlockSize := 1;
    { only these two work on whole blocks; the others take any length }
    if FMode in [cmECB, cmCBC] then
    begin
      Result.FBlockSize := 16;
      if FAlgorithm in [caTripleDES, caDES] then
        Result.FBlockSize := 8;
    end;
    Result.FCtx := EVP_CIPHER_CTX_new();
    Need(Result.FCtx <> nil, 'EVP_CIPHER_CTX_new');
    { two steps, because the length of the nonce must be set between the
      choice of the cipher and the key }
    Need(EVP_CipherInit_ex(Result.FCtx, Kind, nil, nil, nil, Ord(Encrypt)) =
      1, 'cipher ' + Name);
    if FMode = cmGCM then
      Need(EVP_CIPHER_CTX_ctrl(Result.FCtx, EVP_CTRL_AEAD_SET_IVLEN,
        Length(FIv), nil) = 1, 'nonce length');
    Iv := nil;
    if FIv <> '' then
      Iv := PAnsiChar(FIv);
    { now the key and the nonce }
    Need(EVP_CipherInit_ex(Result.FCtx, nil, nil, PAnsiChar(FKey), Iv,
      Ord(Encrypt)) = 1, 'cipher ' + Name);
    { OpenSSL would add a padding of its own; as in Python this is left to the
      caller }
    EVP_CIPHER_CTX_set_padding(Result.FCtx, 0);
    { needed only at the end of a decryption }
    if (not Encrypt) and (FTag <> '') then
      Result.FTag := FTag;
  except
    Result.Free;
    raise;
  end;
end;

{ the tag comes out of an encryption, it does not go in }
function TCipher.Encryptor: TCipherContext;
begin
  if FTag <> '' then
    raise EPyValueError.Create(
      'Authentication tag must be None when encrypting.');
  Result := Start(True);
end;

function TCipher.Decryptor: TCipherContext;
begin
  Result := Start(False);
end;

{ all of a message in one call }
function TCipher.Encrypt(const Data: string): string;
var
  Ctx: TCipherContext;
begin
  { the tag would be lost }
  if FMode = cmGCM then
    raise EPyValueError.Create('use AeadEncrypt, which returns the tag');
  Ctx := Encryptor;
  try
    Result := Ctx.Update(Data);
    Result := Result + Ctx.Finalize;
  finally
    Ctx.Free;
  end;
end;

function TCipher.Decrypt(const Data: string): string;
var
  Ctx: TCipherContext;
begin
  Ctx := Decryptor;
  try
    Result := Ctx.Update(Data);
    Result := Result + Ctx.Finalize;
  finally
    Ctx.Free;
  end;
end;

destructor TCipherContext.Destroy;
begin
  if FCtx <> nil then
    EVP_CIPHER_CTX_free(FCtx);
  inherited Destroy;
end;

{ data that are protected by the tag but not encrypted, such as a header }
procedure TCipherContext.AuthenticateAdditionalData(const Data: string);
var
  N: LongInt;
begin
  if not FAead then
    raise EPyAttributeError.Create('only GCM has additional data');
  if FDone then
    raise ECipherState.Create('Context was already finalized.');
  { GCM wants them before the message }
  if FStarted then
    raise ECipherState.Create('Update has been called on this context');
  if Data = '' then
    Exit;
  N := 0;
  { without a place for output the bytes count as additional data }
  Need(EVP_CipherUpdate(FCtx, nil, N, PAnsiChar(Data), Length(Data)) = 1,
    'additional data');
end;

function TCipherContext.Update(const Data: string): string;
const
  { the length is passed as 32 bits, so longer data go in pieces }
  CHUNK = 1 shl 30;
var
  N: LongInt;
  Offset, Count, Written: SizeInt;
begin
  if FDone then
    raise ECipherState.Create('Context was already finalized.');
  FStarted := True;
  Result := '';
  if Data = '' then
    Exit;
  { some room more than the data, as a block may still be waiting inside }
  SetLength(Result, Length(Data) + 32);
  Offset := 0;
  Written := 0;
  while Offset < Length(Data) do
  begin
    Count := Length(Data) - Offset;
    if Count > CHUNK then
      Count := CHUNK;
    N := 0;
    Need(EVP_CipherUpdate(FCtx, PAnsiChar(Result) + Written, N,
      PAnsiChar(Data) + Offset, Count) = 1, 'cipher');
    Inc(Written, N);
    Inc(Offset, Count);
  end;
  { counted for the check in Finish }
  Inc(FTotal, Length(Data));
  SetLength(Result, Written);
end;

procedure TCipherContext.Finish(const Tag: string; HasTag: Boolean;
  out Rest: string);
var
  N: LongInt;
  Buf: array[0..63] of AnsiChar;
  Copied: string;
begin
  Rest := '';
  if FDone then
    raise ECipherState.Create('Context was already finalized.');
  { a rest that does not fill a block can only be a mistake, as there is no
    padding }
  if FTotal mod FBlockSize <> 0 then
    raise EPyValueError.Create('The length of the provided data is not a' +
      ' multiple of the block length.');
  { the tag must be known before the last step }
  if FAead and not FEncrypt then
  begin
    if not HasTag then
      raise EPyValueError.Create('Authentication tag must be provided when' +
        ' decrypting.');
    Copied := Tag;
    { OpenSSL takes a pointer that is not constant, so the string must not be
      shared }
    UniqueString(Copied);
    Need(EVP_CIPHER_CTX_ctrl(FCtx, EVP_CTRL_AEAD_SET_TAG, Length(Copied),
      PAnsiChar(Copied)) = 1, 'tag');
  end;
  FDone := True;
  N := 0;
  FillChar(Buf, SizeOf(Buf), 0);
  if EVP_CipherFinal_ex(FCtx, @Buf[0], N) <> 1 then
  begin
    { the reason would not say more than that it failed }
    ERR_clear_error();
    if FAead then
      { the text decrypted so far must not be used: this is why a caller
        should wait for Finalize }
      raise EInvalidTag.Create('the data or its tag was changed');
    raise ECryptoError.Create('the cipher could not be finished');
  end;
  SetString(Rest, PAnsiChar(@Buf[0]), N);
  if FAead and FEncrypt then
  begin
    { always the full 16 bytes; the caller may cut them }
    SetLength(FTag, 16);
    Need(EVP_CIPHER_CTX_ctrl(FCtx, EVP_CTRL_AEAD_GET_TAG, 16,
      PAnsiChar(FTag)) = 1, 'tag');
  end;
end;

{ with the tag that was given to the cipher, if there is one }
function TCipherContext.Finalize: string;
begin
  Finish(FTag, FTag <> '', Result);
end;

{ for a tag that stands behind the data and is known only at the end }
function TCipherContext.FinalizeWithTag(const Tag: string): string;
begin
  if (not FAead) or FEncrypt then
    raise EPyAttributeError.Create('only a decryption with GCM takes a tag');
  if FTag <> '' then
    raise EPyValueError.Create('tag provided both in mode and in call with' +
      ' finalize_with_tag: tag should only be provided once');
  if (Length(Tag) < FMinTag) or (Length(Tag) > 16) then
    raise EPyValueError.CreateFmt(
      'Authentication tag must be %d bytes or longer.', [FMinTag]);
  Finish(Tag, True, Result);
end;

{ only after the end, for it covers all of the message }
function TCipherContext.Tag: string;
begin
  if not (FAead and FEncrypt) then
    raise EPyAttributeError.Create('only an encryption with GCM has a tag');
  if not FDone then
    raise ECipherState.Create(
      'You must finalize encryption before getting the tag.');
  Result := FTag;
end;

{ ---- One-call ciphers ---- }

{ the common start of both directions: checks the sizes, sets nonce, tag and
  key in the order that OpenSSL demands }
function AeadStart(Algorithm: TAeadAlgorithm; const Key, Nonce: string;
  TagLength: Integer; Encrypt: Boolean; Tag: PAnsiChar): Pointer;
var
  Kind: Pointer;
  Name: string;
begin
  if (Length(Key) <> 32) and ((Algorithm = aaChaCha20Poly1305) or
    not (Length(Key) in [16, 24])) then
    case Algorithm of
      aaAESGCM: raise EPyValueError.Create(
        'AESGCM key must be 128, 192, or 256 bits.');
      aaAESCCM: raise EPyValueError.Create(
        'AESCCM key must be 128, 192, or 256 bits.');
      aaChaCha20Poly1305: raise EPyValueError.Create(
        'ChaCha20Poly1305 key must be 32 bytes.');
    end;
  case Algorithm of
    aaAESGCM:
      if (Length(Nonce) < 8) or (Length(Nonce) > 128) then
        raise EPyValueError.Create('Nonce must be between 8 and 128 bytes');
    { CCM shares 15 bytes between the nonce and the length of the message }
    aaAESCCM:
      begin
        if (Length(Nonce) < 7) or (Length(Nonce) > 13) then
          raise EPyValueError.Create('Nonce must be between 7 and 13 bytes');
        if not (TagLength in [4, 6, 8, 10, 12, 14, 16]) then
          raise EPyValueError.Create('Invalid tag_length');
      end;
    aaChaCha20Poly1305:
      if Length(Nonce) <> 12 then
        raise EPyValueError.Create('Nonce must be 12 bytes');
  end;
  { only CCM lets the caller choose }
  if (Algorithm <> aaAESCCM) and (TagLength <> 16) then
    raise EPyValueError.Create('Invalid tag_length');
  NeedCrypto;
  case Algorithm of
    aaAESGCM: Name := Format('aes-%d-gcm', [Length(Key) * 8]);
    aaAESCCM: Name := Format('aes-%d-ccm', [Length(Key) * 8]);
  else
    Name := 'chacha20-poly1305';
  end;
  Kind := EVP_get_cipherbyname(PAnsiChar(Name));
  if Kind = nil then
    raise EUnsupportedAlgorithm.CreateFmt(
      'cipher %s is not supported by this version of OpenSSL', [Name]);
  Result := EVP_CIPHER_CTX_new();
  Need(Result <> nil, 'EVP_CIPHER_CTX_new');
  try
    Need(EVP_CipherInit_ex(Result, Kind, nil, nil, nil, Ord(Encrypt)) = 1,
      Name);
    Need(EVP_CIPHER_CTX_ctrl(Result, EVP_CTRL_AEAD_SET_IVLEN, Length(Nonce),
      nil) = 1, 'nonce length');
    { CCM wants the length of the tag first in both directions }
    if (Tag <> nil) or (Algorithm = aaAESCCM) then
      Need(EVP_CIPHER_CTX_ctrl(Result, EVP_CTRL_AEAD_SET_TAG, TagLength,
        Tag) = 1, 'tag');
    Need(EVP_CipherInit_ex(Result, nil, nil, PAnsiChar(Key),
      PAnsiChar(Nonce), Ord(Encrypt)) = 1, Name);
  except
    EVP_CIPHER_CTX_free(Result);
    raise;
  end;
end;

{ returns the encrypted data with the tag behind them }
function AeadEncrypt(Algorithm: TAeadAlgorithm; const Key, Nonce, Data: string;
  const AssociatedData: string; TagLength: Integer): string;
var
  Ctx: Pointer;
  N, Total: LongInt;
  Rest: array[0..31] of AnsiChar;
begin
  { a nonce of 12 bytes leaves 3 bytes for the length, one of 13 leaves 2 }
  if (Algorithm = aaAESCCM) and (Length(Nonce) in [7..13]) and
    (Length(Nonce) > 11) and
    (Int64(Length(Data)) >= Int64(1) shl (8 * (15 - Length(Nonce)))) then
    raise EPyValueError.Create('Data too long for nonce');
  if (Length(Data) > MaxInt - 64) or (Length(AssociatedData) > MaxInt) then
    raise EPyOverflowError.Create('Data or associated data too long. Max' +
      ' 2**31 - 1 bytes');
  Ctx := AeadStart(Algorithm, Key, Nonce, TagLength, True, nil);
  try
    N := 0;
    { CCM has to know the length of the message before it starts }
    if Algorithm = aaAESCCM then
      Need(EVP_CipherUpdate(Ctx, nil, N, nil, Length(Data)) = 1, 'length');
    if AssociatedData <> '' then
      Need(EVP_CipherUpdate(Ctx, nil, N, PAnsiChar(AssociatedData),
        Length(AssociatedData)) = 1, 'associated data');
    Result := '';
    SetLength(Result, Length(Data) + 32);
    N := 0;
    { CCM needs this call for an empty message too }
    Need(EVP_CipherUpdate(Ctx, PAnsiChar(Result), N, PAnsiChar(Data),
      Length(Data)) = 1, 'cipher');
    Total := N;
    N := 0;
    FillChar(Rest, SizeOf(Rest), 0);
    Need(EVP_CipherFinal_ex(Ctx, @Rest[0], N) = 1, 'cipher');
    { the tag goes right behind the text }
    Need(EVP_CIPHER_CTX_ctrl(Ctx, EVP_CTRL_AEAD_GET_TAG, TagLength,
      PAnsiChar(Result) + Total) = 1, 'tag');
    SetLength(Result, Total + TagLength);
  finally
    EVP_CIPHER_CTX_free(Ctx);
  end;
end;

{ Data has its tag at the end. Nothing is returned if the tag is wrong }
function AeadDecrypt(Algorithm: TAeadAlgorithm; const Key, Nonce, Data: string;
  const AssociatedData: string; TagLength: Integer): string;
var
  Ctx: Pointer;
  N, Count: LongInt;
  Tag: string;
  Rest: array[0..31] of AnsiChar;
  Ok: Boolean;
begin
  if (Length(Data) > MaxInt - 64) or (Length(AssociatedData) > MaxInt) then
    raise EPyOverflowError.Create('Data or associated data too long. Max' +
      ' 2**31 - 1 bytes');
  { not a wrong use but data that were cut, hence the same exception }
  if Length(Data) < TagLength then
    raise EInvalidTag.Create('the data is shorter than its tag');
  Count := Length(Data) - TagLength;
  Tag := System.Copy(Data, Count + 1, TagLength);
  UniqueString(Tag);
  Ctx := AeadStart(Algorithm, Key, Nonce, TagLength, False, PAnsiChar(Tag));
  try
    N := 0;
    if Algorithm = aaAESCCM then
      Need(EVP_CipherUpdate(Ctx, nil, N, nil, Count) = 1, 'length');
    if AssociatedData <> '' then
      Need(EVP_CipherUpdate(Ctx, nil, N, PAnsiChar(AssociatedData),
        Length(AssociatedData)) = 1, 'associated data');
    Result := '';
    SetLength(Result, Count + 32);
    N := 0;
    { CCM checks the tag here, the others at the end }
    Ok := EVP_CipherUpdate(Ctx, PAnsiChar(Result), N, PAnsiChar(Data),
      Count) = 1;
    if Ok and (Algorithm <> aaAESCCM) then
    begin
      N := 0;
      FillChar(Rest, SizeOf(Rest), 0);
      Ok := EVP_CipherFinal_ex(Ctx, @Rest[0], N) = 1;
    end;
    if not Ok then
    begin
      ERR_clear_error();
      { the text that failed the check is wiped, so that it does not stay in
        memory }
      FillChar(Result[1], Length(Result), 0);
      Result := '';
      raise EInvalidTag.Create('the data or its tag was changed');
    end;
    SetLength(Result, Count);
  finally
    EVP_CIPHER_CTX_free(Ctx);
  end;
end;

{ ---- Padding ---- }

{ how many bytes a padding needs: 1 up to a whole block. Full data get one
  block more, or the padding could not be told from data }
function PadCount(const Data: string; BlockBits: Integer): Integer;
begin
  if (BlockBits < 0) or (BlockBits > 2040) then
    raise EPyValueError.Create('block_size must be in range(0, 2041).');
  if (BlockBits mod 8 <> 0) or (BlockBits = 0) then
    raise EPyValueError.Create('block_size must be a multiple of 8.');
  { the block size is given in bits, as in Python }
  Result := BlockBits div 8 - Length(Data) mod (BlockBits div 8);
end;

function Pkcs7Pad(const Data: string; BlockBits: Integer): string;
var
  N: Integer;
begin
  N := PadCount(Data, BlockBits);
  { N bytes with the value N }
  Result := Data + StringOfChar(Chr(N), N);
end;

function AnsiX923Pad(const Data: string; BlockBits: Integer): string;
var
  N: Integer;
begin
  N := PadCount(Data, BlockBits);
  { zeros, and N as the last byte }
  Result := Data + StringOfChar(#0, N - 1) + Chr(N);
end;

{ Looks at every byte of the last block, whatever it finds }
function Unpad(const Data: string; BlockBits: Integer; Zeros: Boolean):
  string;
var
  Block, N, I, Bad, Want, Inside: Integer;
begin
  { only for its check of the block size }
  PadCount(Data, BlockBits);
  Block := BlockBits div 8;
  if (Data = '') or (Length(Data) mod Block <> 0) then
    raise EPyValueError.Create('Invalid padding bytes.');
  { the last byte says how many there are }
  N := Ord(Data[Length(Data)]);
  { collected with or and not left at once: how long the check takes must not
    tell where the padding is wrong }
  Bad := Ord(N = 0) or Ord(N > Block);
  for I := 1 to Block - 1 do
  begin
    { all ones while I < N, else 0 }
    Inside := SarLongint(I - N, 31);
    Want := N;
    if Zeros then
      Want := 0;
    Bad := Bad or (Inside and (Ord(Data[Length(Data) - I]) xor Want));
  end;
  { one message for all mistakes }
  if Bad <> 0 then
    raise EPyValueError.Create('Invalid padding bytes.');
  Result := System.Copy(Data, 1, Length(Data) - N);
end;

function Pkcs7Unpad(const Data: string; BlockBits: Integer): string;
begin
  Result := Unpad(Data, BlockBits, False);
end;

function AnsiX923Unpad(const Data: string; BlockBits: Integer): string;
begin
  Result := Unpad(Data, BlockBits, True);
end;

{ ---- Key derivation, HMAC, hashes ---- }

function DigestSize(Hash: THashName): Integer;
begin
  Result := HASH_SIZES[Hash];
end;

{ the hash of a string as raw bytes }
function Digest(const Data: string; Hash: THashName): string;
begin
  NeedCrypto;
  Result := '';
  SetLength(Result, HASH_SIZES[Hash]);
  Need(EVP_Digest(PAnsiChar(Data), Length(Data), PAnsiChar(Result), nil,
    HashOf(Hash), nil) = 1, 'digest');
end;

function Hmac(const Key, Data: string; Hash: THashName): string;
begin
  NeedCrypto;
  Result := '';
  SetLength(Result, HASH_SIZES[Hash]);
  Need(HMAC_(HashOf(Hash), PAnsiChar(Key), Length(Key), PAnsiChar(Data),
    Length(Data), PAnsiChar(Result), nil) <> nil, 'HMAC');
end;

{ many rounds of HMAC make guessing passwords slow. The parameter Length hides
  the function of the same name, hence System.Length }
function Pbkdf2(const Password, Salt: string; Iterations: Integer;
  Length: Integer; Hash: THashName): string;
begin
  if Iterations < 1 then
    raise EPyValueError.Create('iterations must be positive');
  if Length < 1 then
    raise EPyValueError.Create('length must be positive');
  NeedCrypto;
  Result := '';
  SetLength(Result, Length);
  Need(PKCS5_PBKDF2_HMAC(PAnsiChar(Password), System.Length(Password),
    PAnsiChar(Salt), System.Length(Salt), Iterations, HashOf(Hash), Length,
    PAnsiChar(Result)) = 1, 'PBKDF2');
end;

{ the key is computed again and compared }
procedure Pbkdf2Verify(const Password, Key, Salt: string;
  Iterations: Integer; Hash: THashName);
begin
  if (Key = '') or not BytesEqual(Pbkdf2(Password, Salt, Iterations,
    Length(Key), Hash), Key) then
    raise EInvalidKey.Create('Keys do not match.');
end;

{ needs much memory too, about 128 * N * R bytes, which makes it dear to guess
  on special hardware }
function Scrypt(const Password, Salt: string; Length: Integer; N: Int64;
  R: Int64; P: Int64): string;
begin
  { a power of 2 has just one bit set }
  if (N < 2) or (N and (N - 1) <> 0) then
    raise EPyValueError.Create('n must be greater than 1 and be a power of' +
      ' 2.');
  if R < 1 then
    raise EPyValueError.Create('r must be greater than or equal to 1.');
  if P < 1 then
    raise EPyValueError.Create('p must be greater than or equal to 1.');
  if Length < 1 then
    raise EPyValueError.Create('length must be positive');
  NeedCrypto;
  Result := '';
  SetLength(Result, Length);
  if EVP_PBE_scrypt(PAnsiChar(Password), System.Length(Password),
    { the limit for the memory of OpenSSL, which is only 32 MB otherwise }
    PAnsiChar(Salt), System.Length(Salt), N, R, P, High(Int64) div 2,
    PAnsiChar(Result), Length) <> 1 then
    raise EPyMemoryError.CreateFmt('Not enough memory to derive key (%s).',
      [OpenSslReason]);
end;

procedure ScryptVerify(const Password, Key, Salt: string; N: Int64; R: Int64;
  P: Int64);
begin
  if (Key = '') or not BytesEqual(Scrypt(Password, Salt, Length(Key), N, R,
    P), Key) then
    raise EInvalidKey.Create('Keys do not match.');
end;

{ RFC 5869: first one strong key from the material, then as many bytes as
  wanted from that key }
function Hkdf(const KeyMaterial, Salt, Info: string; Length: Integer;
  Hash: THashName): string;
var
  Key, Part, UseSalt: string;
  I: Integer;
begin
  if Length > 255 * HASH_SIZES[Hash] then
    raise EPyValueError.CreateFmt(
      'Cannot derive keys larger than %d octets.', [255 * HASH_SIZES[Hash]]);
  if Length < 1 then
    raise EPyValueError.Create('length must be positive');
  { without a salt it is zeros, as the RFC says }
  UseSalt := Salt;
  if UseSalt = '' then
    UseSalt := StringOfChar(#0, HASH_SIZES[Hash]);
  { the step Extract }
  Key := Hmac(UseSalt, KeyMaterial, Hash);
  Result := '';
  Part := '';
  I := 1;
  while System.Length(Result) < Length do
  begin
    { the step Expand: T(i) = HMAC(key, T(i-1) + info + i) }
    Part := Hmac(Key, Part + Info + Chr(I), Hash);
    Result := Result + Part;
    Inc(I);
  end;
  SetLength(Result, Length);
end;

{ Base ^ Exponent mod Modulus over big-endian bytes, in a time that does not
  depend on the exponent }
function ModExp(const Base, Exponent, Modulus: string): string;
var
  A, E, M, R, Ctx: Pointer;
begin
  { the Montgomery method works only for odd numbers }
  if (Modulus = '') or not Odd(Ord(Modulus[Length(Modulus)])) then
    raise EPyValueError.Create('the modulus must be odd');
  NeedCrypto;
  Ctx := BN_CTX_new();
  A := BN_bin2bn(PAnsiChar(Base), Length(Base), nil);
  E := BN_bin2bn(PAnsiChar(Exponent), Length(Exponent), nil);
  M := BN_bin2bn(PAnsiChar(Modulus), Length(Modulus), nil);
  R := BN_new();
  try
    Need(BN_mod_exp_mont_consttime(R, A, E, M, Ctx, nil) = 1, 'ModExp');
    Result := '';
    { as many bytes as the result needs, without zeros in front }
    SetLength(Result, (BN_num_bits(R) + 7) div 8);
    if Result <> '' then
      BN_bn2bin(R, PAnsiChar(Result));
  finally
    BN_free(A);
    BN_free(E);
    BN_free(M);
    BN_free(R);
    BN_CTX_free(Ctx);
  end;
end;

{ ---- Keys: reading and writing ---- }

{ without a password it answers 0, which makes the reading fail, instead of
  asking at the terminal as OpenSSL would }
function GivePassword(Buf: PAnsiChar; Size, RwFlag: LongInt;
  UserData: Pointer): LongInt; cdecl;
var
  P: PPasswordData;
begin
  P := PPasswordData(UserData);
  if P = nil then
    Exit(0);
  { so the caller can tell a wrong password from a damaged file }
  P^.Asked := True;
  Result := Length(P^.Password);
  if (Result = 0) or (Result > Size) then
    Exit(0);
  Move(P^.Password[1], Buf^, Result);
end;

{ all bytes out of a memory BIO }
function BioText(Bio: Pointer): string;
var
  Buf: array[0..4095] of AnsiChar;
  N: LongInt;
  Part: string;
begin
  Result := '';
  repeat
    N := BIO_read(Bio, @Buf[0], SizeOf(Buf));
    if N > 0 then
    begin
      SetString(Part, PAnsiChar(@Buf[0]), N);
      Result := Result + Part;
    end;
  until N <= 0;
end;

{ takes over the key, which is freed with the object }
constructor TKeyBase.CreateFrom(AKey: Pointer);
begin
  inherited Create;
  FKey := AKey;
  FindKind;
end;

destructor TKeyBase.Destroy;
begin
  if FKey <> nil then
    EVP_PKEY_free(FKey);
  inherited Destroy;
end;

{ the key as DER. The first call without a buffer gives the length }
function DerOf(Key: Pointer; Secret: Boolean): string;
var
  N: LongInt;
  P: PAnsiChar;
begin
  if Secret then
    N := i2d_PrivateKey(Key, nil)
  else
    N := i2d_PUBKEY(Key, nil);
  Need(N > 0, 'key');
  Result := '';
  SetLength(Result, N);
  { the call moves the pointer on, so it gets a copy }
  P := PAnsiChar(Result);
  if Secret then
    i2d_PrivateKey(Key, @P)
  else
    i2d_PUBKEY(Key, @P);
end;

{ the kind of a key, and for EC the curve }
procedure TKeyBase.FindKind;
var
  Id: LongInt;
  R, Alg: TAsn1Reader;
  Oid: string;
  C: TCurve;
begin
  Id := EVP_PKEY_id(FKey);
  case Id of
    EVP_PKEY_RSA: FKind := kkRSA;
    EVP_PKEY_ED25519: FKind := kkEd25519;
    EVP_PKEY_X25519: FKind := kkX25519;
    EVP_PKEY_EC:
      begin
        FKind := kkEC;
        { the curve is read out of the DER form, as the functions for it
          differ between the versions of OpenSSL }
        R := Asn1.NewReader(DerOf(FKey, False));
        R := R.Enter;
        Alg := R.Enter;
        { the first name says EC, the second one which curve }
        Alg.ReadOid;
        Oid := '';
        if Alg.PeekTag = ASN1_OID then
          Oid := Alg.ReadOid;
        for C := Low(TCurve) to High(TCurve) do
          if CURVE_OIDS[C] = Oid then
          begin
            FCurve := C;
            Exit;
          end;
        raise EUnsupportedAlgorithm.CreateFmt('Curve %s is not supported',
          [Oid]);
      end;
  { such as DSA or Ed448 }
  else
    raise EUnsupportedAlgorithm.CreateFmt('Unsupported key type (%d)', [Id]);
  end;
end;

{ in bits }
function TKeyBase.KeySize: Integer;
begin
  Result := EVP_PKEY_bits(FKey);
end;

{ a key file in any of the PEM forms, encrypted or not }
function LoadPemPrivateKey(const Pem: string; const Password: string):
  TPrivateKey;
var
  Bio, Key: Pointer;
  Data: TPasswordData;
  Reason: string;
begin
  NeedCrypto;
  Data.Password := Password;
  Data.Asked := False;
  ERR_clear_error();
  Bio := BIO_new_mem_buf(PAnsiChar(Pem), Length(Pem));
  Need(Bio <> nil, 'BIO_new_mem_buf');
  Key := PEM_read_bio_PrivateKey(Bio, nil, @GivePassword, @Data);
  BIO_free(Bio);
  if Key = nil then
  begin
    Reason := OpenSslReason;
    { the same exceptions as in Python, where a missing password is a
      TypeError }
    if Data.Asked and (Password = '') then
      raise EPyTypeError.Create('Password was not given but private key is' +
        ' encrypted');
    if Data.Asked then
      raise EPyValueError.Create('Incorrect password, could not decrypt key');
    raise EPyValueError.CreateFmt('Could not deserialize key data (%s)',
      [Reason]);
  end;
  { in Python this is an error as well: the caller believes that the file is
    protected }
  if (Password <> '') and not Data.Asked then
  begin
    EVP_PKEY_free(Key);
    raise EPyTypeError.Create('Password was given but private key is not' +
      ' encrypted.');
  end;
  Result := TPrivateKey.CreateFrom(Key);
end;

{ finds out by itself if it is PKCS #1, SEC1 or PKCS #8 }
function LoadDerPrivateKey(const Der: string): TPrivateKey;
var
  P: PAnsiChar;
  Key: Pointer;
begin
  NeedCrypto;
  P := PAnsiChar(Der);
  Key := d2i_AutoPrivateKey(nil, P, Length(Der));
  if Key = nil then
    raise EPyValueError.CreateFmt('Could not deserialize key data (%s)',
      [OpenSslReason]);
  Result := TPrivateKey.CreateFrom(Key);
end;

{ a public key has no password }
function LoadPemPublicKey(const Pem: string): TPublicKey;
var
  Bio, Key: Pointer;
begin
  NeedCrypto;
  Bio := BIO_new_mem_buf(PAnsiChar(Pem), Length(Pem));
  Need(Bio <> nil, 'BIO_new_mem_buf');
  Key := PEM_read_bio_PUBKEY(Bio, nil, @GivePassword, nil);
  BIO_free(Bio);
  if Key = nil then
    raise EPyValueError.CreateFmt('Unable to load PEM file (%s)',
      [OpenSslReason]);
  Result := TPublicKey.CreateFrom(Key);
end;

function LoadDerPublicKey(const Der: string): TPublicKey;
var
  P: PAnsiChar;
  Key: Pointer;
begin
  NeedCrypto;
  P := PAnsiChar(Der);
  Key := d2i_PUBKEY(nil, P, Length(Der));
  if Key = nil then
    raise EPyValueError.CreateFmt('Could not deserialize key data (%s)',
      [OpenSslReason]);
  Result := TPublicKey.CreateFrom(Key);
end;

{ SubjectPublicKeyInfo of an algorithm, its parameters and the key bits }
function PublicInfo(const Oid, Parameters, Bits: string): string;
begin
  Result := Asn1.EncodeSequence(
    Asn1.EncodeSequence(Asn1.EncodeOid(Oid) + Parameters) +
    Asn1.EncodeBitString(Bits));
end;

{ PrivateKeyInfo, PKCS #8 }
function PrivateInfo(const Oid, Parameters, Key: string): string;
begin
  Result := Asn1.EncodeSequence(Asn1.EncodeInteger(0) +
    Asn1.EncodeSequence(Asn1.EncodeOid(Oid) + Parameters) +
    Asn1.EncodeOctets(Key));
end;

{ keys are made from numbers by writing them as DER and reading that back;
  this works with every version of OpenSSL }
function RsaPublicKey(const N, E: string): TPublicKey;
begin
  Result := LoadDerPublicKey(PublicInfo(OID_RSA, Asn1.EncodeNull,
    { first N, then E }
    Asn1.EncodeSequence(Asn1.EncodeUnsigned(N) + Asn1.EncodeUnsigned(E))));
end;

function RsaPrivateKey(const Numbers: TRsaNumbers): TPrivateKey;
begin
  { the version 0 and the eight numbers of PKCS #1 }
  Result := LoadDerPrivateKey(PrivateInfo(OID_RSA, Asn1.EncodeNull,
    Asn1.EncodeSequence(Asn1.EncodeInteger(0) +
    Asn1.EncodeUnsigned(Numbers.N) + Asn1.EncodeUnsigned(Numbers.E) +
    Asn1.EncodeUnsigned(Numbers.D) + Asn1.EncodeUnsigned(Numbers.P) +
    Asn1.EncodeUnsigned(Numbers.Q) + Asn1.EncodeUnsigned(Numbers.DP) +
    Asn1.EncodeUnsigned(Numbers.DQ) + Asn1.EncodeUnsigned(Numbers.QInv))));
end;

function EcPublicKey(Curve: TCurve; const Point: string): TPublicKey;
begin
  { 4 means that both coordinates follow; the short form with one of them is
    not taken }
  if (Length(Point) <> 2 * CURVE_BYTES[Curve] + 1) or (Point[1] <> #4) then
    raise EPyValueError.Create('Unsupported elliptic curve point type');
  try
    Result := LoadDerPublicKey(PublicInfo(OID_EC,
      Asn1.EncodeOid(CURVE_OIDS[Curve]), Point));
  { OpenSSL checks that the point is on the curve }
  except
    on E: EPyValueError do
      raise EPyValueError.Create('Invalid EC key. Key is not on the curve' +
        ' specified.');
  end;
end;

{ Number with zeros in front up to Size bytes }
function FixedSize(const Number: string; Size: Integer): string;
begin
  Result := Number;
  while (Result <> '') and (Result[1] = #0) and (Length(Result) > Size) do
    System.Delete(Result, 1, 1);
  if Length(Result) > Size then
    raise EPyValueError.Create('the number is too large for the curve');
  Result := StringOfChar(#0, Size - Length(Result)) + Result;
end;

function EcPrivateKey(Curve: TCurve; const Number, Point: string):
  TPrivateKey;
begin
  Result := LoadDerPrivateKey(PrivateInfo(OID_EC,
    Asn1.EncodeOid(CURVE_OIDS[Curve]),
    { SEC1: version 1, the number, and in the field [1] the public point }
    Asn1.EncodeSequence(Asn1.EncodeInteger(1) +
    Asn1.EncodeOctets(FixedSize(Number, CURVE_BYTES[Curve])) +
    Asn1.EncodeTlv(ASN1_CONTEXT or ASN1_CONSTRUCTED or 1,
    Asn1.EncodeBitString(Point)))));
end;

procedure Need32(const Raw, What: string);
begin
  if Length(Raw) <> 32 then
    raise EPyValueError.CreateFmt('An %s key is 32 bytes long', [What]);
end;

{ the public key is 32 bytes and has no parameters }
function Ed25519PublicKey(const Raw: string): TPublicKey;
begin
  Need32(Raw, 'Ed25519 public');
  Result := LoadDerPublicKey(PublicInfo(OID_ED25519, '', Raw));
end;

function Ed25519PrivateKey(const Raw: string): TPrivateKey;
begin
  Need32(Raw, 'Ed25519 private');
  { PKCS #8 wraps the 32 bytes in an octet string twice }
  Result := LoadDerPrivateKey(PrivateInfo(OID_ED25519, '',
    Asn1.EncodeOctets(Raw)));
end;

function X25519PublicKey(const Raw: string): TPublicKey;
begin
  Need32(Raw, 'X25519 public');
  Result := LoadDerPublicKey(PublicInfo(OID_X25519, '', Raw));
end;

function X25519PrivateKey(const Raw: string): TPrivateKey;
begin
  Need32(Raw, 'X25519 private');
  Result := LoadDerPrivateKey(PrivateInfo(OID_X25519, '',
    Asn1.EncodeOctets(Raw)));
end;

{ makes a key of any kind; the two options are given as text }
function Generate(Id: LongInt; const Name, Value, Name2, Value2: string):
  TPrivateKey;
var
  Ctx, Key: Pointer;
begin
  NeedCrypto;
  Ctx := EVP_PKEY_CTX_new_id(Id, nil);
  Need(Ctx <> nil, 'key type');
  Key := nil;
  try
    Need(EVP_PKEY_keygen_init(Ctx) = 1, 'key generation');
    if Name <> '' then
      Need(EVP_PKEY_CTX_ctrl_str(Ctx, PAnsiChar(Name), PAnsiChar(Value)) > 0,
        Name);
    if Name2 <> '' then
      Need(EVP_PKEY_CTX_ctrl_str(Ctx, PAnsiChar(Name2), PAnsiChar(Value2)) >
        0, Name2);
    Need(EVP_PKEY_keygen(Ctx, Key) = 1, 'key generation');
  finally
    EVP_PKEY_CTX_free(Ctx);
  end;
  Result := TPrivateKey.CreateFrom(Key);
end;

{ 3 is allowed for old programs only }
function GenerateRsaKey(KeySize: Integer; PublicExponent: Integer):
  TPrivateKey;
begin
  if (PublicExponent <> 65537) and (PublicExponent <> 3) then
    raise EPyValueError.Create('public_exponent must be either 3 (for' +
      ' legacy compatibility) or 65537. Almost everyone should choose 65537' +
      ' here!');
  if KeySize < 1024 then
    raise EPyValueError.Create('key_size must be at least 1024-bits.');
  Result := Generate(EVP_PKEY_RSA, 'rsa_keygen_bits', IntToStr(KeySize),
    'rsa_keygen_pubexp', IntToStr(PublicExponent));
end;

function GenerateEcKey(Curve: TCurve): TPrivateKey;
begin
  { the curve is stored by its name, not by its numbers, as many programs read
    nothing else }
  Result := Generate(EVP_PKEY_EC, 'ec_paramgen_curve', CURVE_NAMES[Curve],
    'ec_param_enc', 'named_curve');
end;

function GenerateEd25519Key: TPrivateKey;
begin
  Result := Generate(EVP_PKEY_ED25519, '', '', '', '');
end;

function GenerateX25519Key: TPrivateKey;
begin
  Result := Generate(EVP_PKEY_X25519, '', '', '', '');
end;

{ ---- Keys: signatures ---- }

{ the options for a signature or an encryption. Salt is a word of OpenSSL:
  digest, max or auto }
procedure SetRsaPadding(Ctx: Pointer; Padding: TRsaPadding; Hash: THashName;
  const Salt: string);
begin
  case Padding of
    rpPKCS1v15:
      Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_padding_mode', 'pkcs1') > 0,
        'padding');
    rpPSS:
      begin
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_padding_mode', 'pss') > 0,
          'padding');
        { the mask uses the same hash as the message }
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_mgf1_md',
          PAnsiChar(HASH_NAMES[Hash])) > 0, 'MGF1');
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_pss_saltlen',
          PAnsiChar(Salt)) > 0, 'salt length');
      end;
    rpOAEP:
      begin
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_padding_mode', 'oaep') > 0,
          'padding');
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_oaep_md',
          PAnsiChar(HASH_NAMES[Hash])) > 0, 'OAEP');
        Need(EVP_PKEY_CTX_ctrl_str(Ctx, 'rsa_mgf1_md',
          PAnsiChar(HASH_NAMES[Hash])) > 0, 'MGF1');
      end;
  end;
end;

procedure CheckSigning(Key: TKeyBase; Padding: TRsaPadding);
begin
  if Key.Kind = kkX25519 then
    raise EUnsupportedAlgorithm.Create('X25519 keys do not sign');
  if (Key.Kind = kkRSA) and (Padding = rpOAEP) then
    raise EUnsupportedAlgorithm.Create('OAEP is not a padding for' +
      ' signatures');
end;

{ hashes the data and signs the hash; Ed25519 has its hash built in and must
  not be given one }
function TPrivateKey.Sign(const Data: string; Hash: THashName;
  Padding: TRsaPadding; SaltAsHash: Boolean): string;
var
  Ctx, PCtx, Md: Pointer;
  N: PtrUInt;
begin
  CheckSigning(Self, Padding);
  Ctx := EVP_MD_CTX_new();
  Need(Ctx <> nil, 'EVP_MD_CTX_new');
  try
    Md := nil;
    if FKind <> kkEd25519 then
      Md := HashOf(Hash);
    PCtx := nil;
    Need(EVP_DigestSignInit(Ctx, @PCtx, Md, nil, FKey) = 1, 'signature');
    { the length of the salt: as long as the hash is what JWT and TLS demand,
      the longest possible is the usual choice in Python }
    if (FKind = kkRSA) and SaltAsHash then
      SetRsaPadding(PCtx, Padding, Hash, 'digest')
    else if FKind = kkRSA then
      SetRsaPadding(PCtx, Padding, Hash, 'max');
    N := 0;
    { the first call gives the largest length }
    Need(EVP_DigestSign(Ctx, nil, N, PAnsiChar(Data), Length(Data)) = 1,
      'signature');
    Result := '';
    SetLength(Result, N);
    Need(EVP_DigestSign(Ctx, PAnsiChar(Result), N, PAnsiChar(Data),
      Length(Data)) = 1, 'signature');
    { an ECDSA signature may be shorter }
    SetLength(Result, N);
  finally
    EVP_MD_CTX_free(Ctx);
  end;
end;

{ raises if the signature is wrong and returns otherwise, as in Python }
procedure TPublicKey.Verify(const Signature, Data: string; Hash: THashName;
  Padding: TRsaPadding);
var
  Ctx, PCtx, Md: Pointer;
  Ok: Boolean;
begin
  CheckSigning(Self, Padding);
  Ctx := EVP_MD_CTX_new();
  Need(Ctx <> nil, 'EVP_MD_CTX_new');
  try
    Md := nil;
    if FKind <> kkEd25519 then
      Md := HashOf(Hash);
    PCtx := nil;
    Need(EVP_DigestVerifyInit(Ctx, @PCtx, Md, nil, FKey) = 1, 'signature');
    if FKind = kkRSA then
      { any length of the salt will do }
      SetRsaPadding(PCtx, Padding, Hash, 'auto');
    Ok := EVP_DigestVerify(Ctx, PAnsiChar(Signature), Length(Signature),
      PAnsiChar(Data), Length(Data)) = 1;
    { a wrong signature leaves an error behind }
    ERR_clear_error();
  finally
    EVP_MD_CTX_free(Ctx);
  end;
  if not Ok then
    raise EInvalidSignature.Create('the signature does not fit the data and' +
      ' the key');
end;

{ ---- Keys: encryption and exchange ---- }

{ RSA takes only a little: the size of the key less the padding. For more one
  encrypts a random key with it }
function TPublicKey.Encrypt(const Data: string; Padding: TRsaPadding;
  Hash: THashName): string;
var
  Ctx: Pointer;
  N: PtrUInt;
begin
  if FKind <> kkRSA then
    raise EUnsupportedAlgorithm.Create('only RSA keys encrypt');
  if Padding = rpPSS then
    raise EUnsupportedAlgorithm.Create('PSS is a padding for signatures');
  Ctx := EVP_PKEY_CTX_new(FKey, nil);
  Need(Ctx <> nil, 'EVP_PKEY_CTX_new');
  try
    Need(EVP_PKEY_encrypt_init(Ctx) = 1, 'encryption');
    SetRsaPadding(Ctx, Padding, Hash, '');
    N := 0;
    Need(EVP_PKEY_encrypt(Ctx, nil, N, PAnsiChar(Data), Length(Data)) = 1,
      'encryption');
    Result := '';
    SetLength(Result, N);
    if EVP_PKEY_encrypt(Ctx, PAnsiChar(Result), N, PAnsiChar(Data),
      { the data are too long }
      Length(Data)) <> 1 then
    begin
      ERR_clear_error();
      raise EPyValueError.Create('Encryption failed');
    end;
    SetLength(Result, N);
  finally
    EVP_PKEY_CTX_free(Ctx);
  end;
end;

function TPrivateKey.Decrypt(const Data: string; Padding: TRsaPadding;
  Hash: THashName): string;
var
  Ctx: Pointer;
  N: PtrUInt;
begin
  if FKind <> kkRSA then
    raise EUnsupportedAlgorithm.Create('only RSA keys decrypt');
  if Padding = rpPSS then
    raise EUnsupportedAlgorithm.Create('PSS is a padding for signatures');
  { no other length can be right }
  if Length(Data) <> (KeySize + 7) div 8 then
    raise EPyValueError.Create('Ciphertext length must be equal to key size.');
  Ctx := EVP_PKEY_CTX_new(FKey, nil);
  Need(Ctx <> nil, 'EVP_PKEY_CTX_new');
  try
    Need(EVP_PKEY_decrypt_init(Ctx) = 1, 'decryption');
    SetRsaPadding(Ctx, Padding, Hash, '');
    N := (KeySize + 7) div 8;
    Result := '';
    SetLength(Result, N);
    { one message for every cause, or the difference helps an attacker }
    if EVP_PKEY_decrypt(Ctx, PAnsiChar(Result), N, PAnsiChar(Data),
      Length(Data)) <> 1 then
    begin
      ERR_clear_error();
      raise EPyValueError.Create('Decryption failed');
    end;
    SetLength(Result, N);
  finally
    EVP_PKEY_CTX_free(Ctx);
  end;
end;

{ the same secret from our private key and the public key of the other side }
function TPrivateKey.Exchange(Peer: TPublicKey): string;
var
  Ctx: Pointer;
  N: PtrUInt;
begin
  if not (FKind in [kkEC, kkX25519]) then
    raise EUnsupportedAlgorithm.Create('only EC and X25519 keys exchange');
  { different curves have nothing in common }
  if (Peer.Kind <> FKind) or ((FKind = kkEC) and (Peer.Curve <> FCurve)) then
    raise EPyValueError.Create('peer_public_key and self are not on the same' +
      ' curve');
  Ctx := EVP_PKEY_CTX_new(FKey, nil);
  Need(Ctx <> nil, 'EVP_PKEY_CTX_new');
  try
    Need(EVP_PKEY_derive_init(Ctx) = 1, 'key exchange');
    Need(EVP_PKEY_derive_set_peer(Ctx, Peer.FKey) = 1, 'key exchange');
    N := 0;
    Need(EVP_PKEY_derive(Ctx, nil, N) = 1, 'key exchange');
    Result := '';
    SetLength(Result, N);
    { fails for a point that leads to a secret of zeros }
    if EVP_PKEY_derive(Ctx, PAnsiChar(Result), N) <> 1 then
    begin
      ERR_clear_error();
      raise EPyValueError.Create('Error computing shared key.');
    end;
    SetLength(Result, N);
  finally
    EVP_PKEY_CTX_free(Ctx);
  end;
end;

{ ---- Keys: their parts ---- }

function TPublicKey.ToPem: string;
var
  Bio: Pointer;
begin
  { OpenSSL writes into memory and not into a file }
  Bio := BIO_new(BIO_s_mem());
  Need(Bio <> nil, 'BIO_new');
  try
    Need(PEM_write_bio_PUBKEY(Bio, FKey) = 1, 'PEM');
    Result := BioText(Bio);
  finally
    BIO_free(Bio);
  end;
end;

function TPublicKey.ToDer: string;
begin
  Result := DerOf(FKey, False);
end;

{ the key itself, without the names around it }
function PublicBits(Key: Pointer): string;
var
  R: TAsn1Reader;
begin
  R := Asn1.NewReader(DerOf(Key, False));
  R := R.Enter;
  { skips the algorithm }
  R.Enter;
  Result := R.ReadBitString;
end;

{ 32 bytes for 25519; for EC a 4 and both coordinates }
function TPublicKey.RawBytes: string;
begin
  if FKind = kkRSA then
    raise EUnsupportedAlgorithm.Create('an RSA key has no raw form');
  Result := PublicBits(FKey);
end;

{ a public key has only N and E, and the rest is '' }
procedure ClearNumbers(out Numbers: TRsaNumbers);
begin
  Numbers.N := '';
  Numbers.E := '';
  Numbers.D := '';
  Numbers.P := '';
  Numbers.Q := '';
  Numbers.DP := '';
  Numbers.DQ := '';
  Numbers.QInv := '';
end;

function TPublicKey.RsaNumbers: TRsaNumbers;
var
  R: TAsn1Reader;
begin
  if FKind <> kkRSA then
    raise EUnsupportedAlgorithm.Create('not an RSA key');
  ClearNumbers(Result);
  R := Asn1.NewReader(PublicBits(FKey));
  R := R.Enter;
  Result.N := R.ReadUnsigned;
  Result.E := R.ReadUnsigned;
end;

{ the DER form of a key is unique }
function TPublicKey.SameAs(Other: TPublicKey): Boolean;
begin
  Result := ToDer = Other.ToDer;
end;

{ base64 in lines of 64 characters between the two marks }
function PemBlock(const Name, Der: string): string;
const
  ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' +
    '0123456789+/';
var
  I, V, Column: Integer;
  Body: string;

  procedure Put(C: Char);
  begin
    Body := Body + C;
    Inc(Column);
    if Column = 64 then
    begin
      Body := Body + #10;
      Column := 0;
    end;
  end;

begin
  Body := '';
  Column := 0;
  I := 1;
  while I <= Length(Der) do
  begin
    { three bytes become four characters of 6 bits }
    V := Ord(Der[I]) shl 16;
    if I + 1 <= Length(Der) then
      V := V or Ord(Der[I + 1]) shl 8;
    if I + 2 <= Length(Der) then
      V := V or Ord(Der[I + 2]);
    Put(ALPHABET[V shr 18 + 1]);
    Put(ALPHABET[(V shr 12) and 63 + 1]);
    if I + 1 <= Length(Der) then
      Put(ALPHABET[(V shr 6) and 63 + 1])
    else
      { the = stand for bytes that are missing }
      Put('=');
    if I + 2 <= Length(Der) then
      Put(ALPHABET[V and 63 + 1])
    else
      Put('=');
    Inc(I, 3);
  end;
  if Column > 0 then
    Body := Body + #10;
  Result := '-----BEGIN ' + Name + '-----'#10 + Body + '-----END ' + Name +
    '-----'#10;
end;

function TPrivateKey.ToPem(const Password: string): string;
var
  Bio, Cipher: Pointer;
  Pass: PAnsiChar;
begin
  Cipher := nil;
  Pass := nil;
  if Password <> '' then
  begin
    { the password is turned into a key by PBKDF2, which PKCS #8 describes }
    Cipher := EVP_get_cipherbyname('aes-256-cbc');
    Pass := PAnsiChar(Password);
  end;
  Bio := BIO_new(BIO_s_mem());
  Need(Bio <> nil, 'BIO_new');
  try
    Need(PEM_write_bio_PKCS8PrivateKey(Bio, FKey, Cipher, Pass,
      Length(Password), nil, nil) = 1, 'PEM');
    Result := BioText(Bio);
  finally
    BIO_free(Bio);
  end;
end;

{ the old forms that some programs still want; these are never encrypted here
  }
function TPrivateKey.ToTraditionalPem: string;
begin
  case FKind of
    kkRSA: Result := PemBlock('RSA PRIVATE KEY', ToDer);
    kkEC: Result := PemBlock('EC PRIVATE KEY', ToDer);
  else
    raise EUnsupportedAlgorithm.Create('25519 keys have no traditional form');
  end;
end;

function TPrivateKey.ToDer: string;
begin
  { PKCS #1 for RSA, SEC1 for EC, PKCS #8 for the others }
  Result := DerOf(FKey, True);
end;

function TPrivateKey.PublicKey: TPublicKey;
begin
  { written and read again, so that the new object owns a key of its own }
  Result := LoadDerPublicKey(DerOf(FKey, False));
end;

{ the secret number of an EC key, or the 32 bytes of 25519 }
function TPrivateKey.RawBytes: string;
var
  R: TAsn1Reader;
begin
  if FKind = kkRSA then
    raise EUnsupportedAlgorithm.Create('an RSA key has no raw form');
  R := Asn1.NewReader(ToDer);
  R := R.Enter;
  { the version }
  R.ReadInteger;
  if FKind = kkEC then
    { SEC1 has the number right after it }
    Exit(R.Expect(ASN1_OCTET_STRING));
  R.Enter;
  { PKCS #8: an octet string within an octet string }
  R := Asn1.NewReader(R.Expect(ASN1_OCTET_STRING));
  Result := R.Expect(ASN1_OCTET_STRING);
end;

function TPrivateKey.RsaNumbers: TRsaNumbers;
var
  R: TAsn1Reader;
begin
  if FKind <> kkRSA then
    raise EUnsupportedAlgorithm.Create('not an RSA key');
  R := Asn1.NewReader(ToDer);
  R := R.Enter;
  { the version, then the eight numbers in the order of PKCS #1 }
  R.ReadInteger;
  ClearNumbers(Result);
  Result.N := R.ReadUnsigned;
  Result.E := R.ReadUnsigned;
  Result.D := R.ReadUnsigned;
  Result.P := R.ReadUnsigned;
  Result.Q := R.ReadUnsigned;
  Result.DP := R.ReadUnsigned;
  Result.DQ := R.ReadUnsigned;
  Result.QInv := R.ReadUnsigned;
end;

initialization
  InitCriticalSection(LoadLock);

finalization
  DoneCriticalSection(LoadLock);

end.
