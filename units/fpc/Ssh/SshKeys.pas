unit SshKeys;

{ SshKeys - the keys of SSH: files, public key lines, fingerprints,
  signatures and known_hosts (original code, from RFC 4251, 4253, 5656,
  8332 and 8709 and PROTOCOL.key of OpenSSH).

  A TSshKey is an RSA, ECDSA (nistp256, 384, 521) or Ed25519 key, whole or
  only its public half, as the PKey classes of paramiko are. THostKeys is a
  known_hosts file: plain and hashed names, [host]:port, wildcards, and the
  marker @revoked.

  Private keys are read from the format of OpenSSH, PKCS #8, PKCS #1 and
  SEC1, and written as OpenSSH writes them, without a password. Not here:
  OpenSSH files encrypted with a password, whose bcrypt key derivation
  OpenSSL lacks (ssh-keygen -p -m PEM turns such a file into one that can be
  read), certificates, the @cert-authority marker, DSA, and keys in security
  devices.

  Bytes are strings. Objects belong to the caller. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Asn1, Base64X, Cryptography;

type
  { SSHException }
  ESshError = class(Exception);
  { a key file that needs a password }
  EPasswordRequired = class(ESshError);

  { ---- the encoding of RFC 4251, section 5 ---- }

  { Reads the fields of a message one after the other. A field past the end
    raises ESshError }
  TSshReader = record
  private
    FData: string;
    FPos: SizeInt;
    procedure Need(Count: SizeInt);
  public
    function ReadByte: Byte;
    function ReadBool: Boolean;
    function ReadUInt32: LongWord;
    function ReadUInt64: QWord;
    { a string: its length and its bytes }
    function ReadString: string;
    { a positive mpint, without leading zeros }
    function ReadMpint: string;
    function ReadNames: TStringArray;
    function ReadBytes(Count: SizeInt): string;
    function Rest: string;
    function AtEnd: Boolean;
  end;

  TSshKey = class
  private
    FPrivate: TPrivateKey;
    FPublic: TPublicKey;
    FComment: string;
  public
    { the key takes over the object }
    constructor CreatePrivate(AKey: TPrivateKey; const AComment: string = '');
    constructor CreatePublic(AKey: TPublicKey; const AComment: string = '');
    destructor Destroy; override;
    { 'ssh-rsa', 'ssh-ed25519', 'ecdsa-sha2-nistp256', ... }
    function KeyType: string;
    { the public key as it goes over the wire (asbytes) }
    function Blob: string;
    { the same in base64 (get_base64) }
    function Base64: string;
    { 'type base64 comment', a line for authorized_keys }
    function PublicLine: string;
    { 'SHA256:...' as ssh-keygen -l shows }
    function Fingerprint: string;
    { 16 bytes in hexadecimal with colons, as ssh-keygen -l -E md5 }
    function FingerprintMd5: string;
    function Bits: Integer;
    function CanSign: Boolean;
    { the algorithms a signature of this key may have, best first }
    function Algorithms: TStringArray;
    { a signature with its algorithm in front. For RSA the algorithm is
      rsa-sha2-256, rsa-sha2-512 or ssh-rsa (SHA-1) }
    function Sign(const Data, Algorithm: string): string;
    function Verify(const Data, Signature, Algorithm: string): Boolean;
    { an unencrypted file in the format of OpenSSH }
    function ToOpenSsh: string;
    function SameAs(Other: TSshKey): Boolean;
    property Comment: string read FComment write FComment;
    property PrivateKey: TPrivateKey read FPrivate;
    property PublicKey: TPublicKey read FPublic;
  end;

  THostKeyEntry = class
  public
    { a line that could not be used, or a comment: only Line counts }
    Marker: string;
    Names: string;
    Key: TSshKey;
    Line: string;
    destructor Destroy; override;
  end;

  THostKeyState = (hkUnknown, hkGood, hkChanged, hkRevoked);

  { known_hosts (paramiko.HostKeys) }
  THostKeys = class
  private
    FEntries: array of THostKeyEntry;
    FFileName: string;
    procedure Append(Entry: THostKeyEntry);
  public
    destructor Destroy; override;
    { adds the entries of a file; a missing file raises EPyFileNotFoundError }
    procedure Load(const FileName: string);
    procedure LoadText(const Text: string);
    { every line as it was read, and those added }
    function ToText: string;
    procedure Save(const FileName: string);
    procedure Add(const Host: string; Key: TSshKey);
    { hkUnknown if the host has no key of that type }
    function Check(const Host: string; Key: TSshKey): THostKeyState;
    { the types of the keys that are known for a host }
    function KeyTypes(const Host: string): TStringArray;
    function Count: Integer;
    procedure Clear;
    { the last file read, '' before }
    property FileName: string read FFileName;
  end;

{ ---- Keys ---- }

{ Kind: 'ed25519', 'rsa' or 'ecdsa'. Bits: 3072 for RSA and 256 for ECDSA if
  0 }
function GenerateSshKey(const Kind: string = 'ed25519'; Bits: Integer = 0;
  const Comment: string = ''): TSshKey;
{ a private key from the text of a file or from a file }
function ParsePrivateKey(const Text: string; const Password: string = ''):
  TSshKey;
function LoadPrivateKey(const FileName: string; const Password: string = ''):
  TSshKey;
{ a public key from its wire form, or from a line 'type base64 comment' }
function KeyFromBlob(const Blob: string): TSshKey;
function ParsePublicLine(const Line: string): TSshKey;

{ ---- known_hosts ---- }

{ the name as known_hosts has it: host for port 22, else [host]:port }
function HostKeyName(const Host: string; Port: Integer): string;
{ '|1|salt|hash', the hashed form of a name; a new salt if none is given }
function HashHost(const Host: string; const Salt: string = ''): string;
function DefaultKnownHosts: string;

{ ---- The encoding ---- }

function NewSshReader(const Data: string): TSshReader;
function PutUInt32(V: LongWord): string;
function PutUInt64(V: QWord): string;
function PutString(const S: string): string;
{ a positive number from big-endian bytes }
function PutMpint(const Magnitude: string): string;
function PutBool(V: Boolean): string;
function PutNames(const Names: array of string): string;

function ReadWholeFile(const FileName: string): string;

implementation

const
  { the first bytes of a private key file of OpenSSH, with the zero at the end
    }
  OPENSSH_MAGIC = 'openssh-key-v1'#0;
  { the names of the curves in SSH, and the hash that RFC 5656 has for each }
  CURVES: array[TCurve] of string = ('nistp256', 'nistp384', 'nistp521');
  CURVE_HASHES: array[TCurve] of THashName = (hnSHA256, hnSHA384, hnSHA512);

{ ---- The encoding ---- }

{ the types of RFC 4251, 5, read one after the other }
function NewSshReader(const Data: string): TSshReader;
begin
  Result.FData := Data;
  Result.FPos := 1;
end;

{ raises if fewer than Count bytes are left }
procedure TSshReader.Need(Count: SizeInt);
begin
  { written with a subtraction, so that a huge Count cannot overflow }
  if (Count < 0) or (Count > Length(FData) - FPos + 1) then
    raise ESshError.Create('a message ends too early');
end;

function TSshReader.ReadBytes(Count: SizeInt): string;
begin
  Need(Count);
  Result := System.Copy(FData, FPos, Count);
  Inc(FPos, Count);
end;

function TSshReader.ReadByte: Byte;
begin
  Need(1);
  Result := Ord(FData[FPos]);
  Inc(FPos);
end;

function TSshReader.ReadBool: Boolean;
begin
  Result := ReadByte <> 0;
end;

{ big-endian, like all numbers in SSH }
function TSshReader.ReadUInt32: LongWord;
begin
  Need(4);
  Result := LongWord(Ord(FData[FPos])) shl 24 or
    LongWord(Ord(FData[FPos + 1])) shl 16 or
    LongWord(Ord(FData[FPos + 2])) shl 8 or LongWord(Ord(FData[FPos + 3]));
  Inc(FPos, 4);
end;

function TSshReader.ReadUInt64: QWord;
begin
  Result := QWord(ReadUInt32) shl 32;
  Result := Result or ReadUInt32;
end;

function TSshReader.ReadString: string;
var
  N: LongWord;
begin
  N := ReadUInt32;
  { on a system of 32 bits a length above 2 GB would become negative }
  if N > LongWord(MaxInt) then
    raise ESshError.Create('a message ends too early');
  Result := ReadBytes(N);
end;

{ a number as a string of bytes without zeros in front }
function TSshReader.ReadMpint: string;
begin
  Result := ReadString;
  { the top bit is the sign; no number of a key or a key exchange is negative
    }
  if (Result <> '') and (Ord(Result[1]) >= $80) then
    raise ESshError.Create('a negative number where none can be');
  while (Result <> '') and (Result[1] = #0) do
    System.Delete(Result, 1, 1);
end;

{ names separated by commas; an empty string is an empty list and not one
  empty name }
function TSshReader.ReadNames: TStringArray;
var
  S: string;
begin
  S := ReadString;
  Result := nil;
  if S <> '' then
    Result := S.Split([',']);
end;

{ all that is left, which counts as read then }
function TSshReader.Rest: string;
begin
  Result := System.Copy(FData, FPos, Length(FData));
  FPos := Length(FData) + 1;
end;

function TSshReader.AtEnd: Boolean;
begin
  Result := FPos > Length(FData);
end;

function PutUInt32(V: LongWord): string;
begin
  Result := Chr(V shr 24) + Chr((V shr 16) and $FF) + Chr((V shr 8) and $FF) +
    Chr(V and $FF);
end;

function PutUInt64(V: QWord): string;
begin
  Result := PutUInt32(V shr 32) + PutUInt32(V and $FFFFFFFF);
end;

function PutString(const S: string): string;
begin
  Result := PutUInt32(Length(S)) + S;
end;

{ the reverse of ReadMpint }
function PutMpint(const Magnitude: string): string;
var
  S: string;
begin
  S := Magnitude;
  { the shortest form is demanded }
  while (S <> '') and (S[1] = #0) do
    System.Delete(S, 1, 1);
  { a zero in front, or it would be read as a negative number }
  if (S <> '') and (Ord(S[1]) >= $80) then
    S := #0 + S;
  Result := PutString(S);
end;

function PutBool(V: Boolean): string;
begin
  Result := Chr(Ord(V));
end;

function PutNames(const Names: array of string): string;
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      S := S + ',';
    S := S + Names[I];
  end;
  Result := PutString(S);
end;

{ ---- Files and base64 ---- }

function ReadWholeFile(const FileName: string): string;
var
  F: TFileStream;
begin
  if not FileExists(FileName) then
    raise EPyFileNotFoundError.CreateFmt(
      '[Errno 2] No such file or directory: ''%s''', [FileName]);
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ the base64 unit works on bytes, this one on strings }
function To64(const S: string): string;
begin
  Result := Base64X.B64Encode(Cryptography.BytesOf(S));
end;

function From64(const S: string): string;
begin
  try
    { strict: a character that does not belong there is an error, not skipped
      }
    Result := Cryptography.StrOf(Base64X.B64DecodeStrict(S));
  except
    on E: Exception do
      raise ESshError.Create('the key is not in base64');
  end;
end;

{ fingerprints are written without = at the end }
function Unpadded64(const S: string): string;
begin
  Result := To64(S);
  while (Result <> '') and (Result[Length(Result)] = '=') do
    SetLength(Result, Length(Result) - 1);
end;

function SplitLines(const Text: string): TStringArray;
begin
  { files from Windows end their lines with CR LF }
  Result := StringReplace(Text, #13#10, #10, [rfReplaceAll]).Split([#10]);
end;

{ the fields of a line between spaces and tabs }
function Fields(const Line: string): TStringArray;
var
  I, From, N: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(Line) do
  begin
    while (I <= Length(Line)) and (Line[I] in [' ', #9]) do
      Inc(I);
    From := I;
    while (I <= Length(Line)) and not (Line[I] in [' ', #9]) do
      Inc(I);
    if I > From then
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := Copy(Line, From, I - From);
    end;
  end;
end;

{ ---- Keys ---- }

{ the object owns the key it is given }
constructor TSshKey.CreatePrivate(AKey: TPrivateKey; const AComment: string);
begin
  inherited Create;
  FPrivate := AKey;
  FComment := AComment;
  { such keys are only for key exchanges }
  if AKey.Kind = kkX25519 then
    raise ESshError.Create('X25519 keys do not sign');
  { the public half is taken out once, as most methods need only that }
  FPublic := AKey.PublicKey;
end;

constructor TSshKey.CreatePublic(AKey: TPublicKey; const AComment: string);
begin
  inherited Create;
  FPublic := AKey;
  FComment := AComment;
  if AKey.Kind = kkX25519 then
    raise ESshError.Create('X25519 keys do not sign');
end;

destructor TSshKey.Destroy;
begin
  FPrivate.Free;
  FPublic.Free;
  inherited Destroy;
end;

{ the name of the type, as it stands in key files }
function TSshKey.KeyType: string;
begin
  case FPublic.Kind of
    kkRSA: Result := 'ssh-rsa';
    kkEC: Result := 'ecdsa-sha2-' + CURVES[FPublic.Curve];
  else
    Result := 'ssh-ed25519';
  end;
end;

{ the public key as it goes over the wire, and in base64 into files }
function TSshKey.Blob: string;
var
  X: TRsaNumbers;
begin
  Result := PutString(KeyType);
  case FPublic.Kind of
    kkRSA:
      begin
        X := FPublic.RsaNumbers;
        { first E, then N, unlike in most other formats }
        Result := Result + PutMpint(X.E) + PutMpint(X.N);
      end;
    { the curve is named a second time, then the point }
    kkEC: Result := Result + PutString(CURVES[FPublic.Curve]) +
      PutString(FPublic.RawBytes);
  else
    Result := Result + PutString(FPublic.RawBytes);
  end;
end;

function TSshKey.Base64: string;
begin
  Result := To64(Blob);
end;

function TSshKey.PublicLine: string;
begin
  Result := KeyType + ' ' + Base64;
  if FComment <> '' then
    Result := Result + ' ' + FComment;
end;

{ the form that ssh-keygen -l shows }
function TSshKey.Fingerprint: string;
begin
  Result := 'SHA256:' + Unpadded64(Cryptography.Digest(Blob, hnSHA256));
end;

{ the old form: 16 bytes in hex with colons }
function TSshKey.FingerprintMd5: string;
var
  Hex: string;
  I: Integer;
begin
  Hex := Cryptography.ToHex(Cryptography.Digest(Blob, hnMD5));
  Result := '';
  for I := 0 to 15 do
  begin
    if I > 0 then
      Result := Result + ':';
    Result := Result + Copy(Hex, 2 * I + 1, 2);
  end;
end;

function TSshKey.Bits: Integer;
begin
  { the size of N for RSA, that of the curve for ECDSA }
  Result := FPublic.KeySize;
  if FPublic.Kind = kkEd25519 then
    Result := 256;
end;

function TSshKey.CanSign: Boolean;
begin
  Result := FPrivate <> nil;
end;

{ what the key can sign with, best first. One RSA key has three algorithms,
  which differ only in the hash }
function TSshKey.Algorithms: TStringArray;
begin
  if FPublic.Kind = kkRSA then
    Result := TStringArray.Create('rsa-sha2-512', 'rsa-sha2-256', 'ssh-rsa')
  else
    Result := TStringArray.Create(KeyType);
end;

function RsaHash(const Algorithm: string): THashName;
begin
  case Algorithm of
    'rsa-sha2-256': Result := hnSHA256;
    'rsa-sha2-512': Result := hnSHA512;
    'ssh-rsa': Result := hnSHA1;
  else
    raise ESshError.CreateFmt('no RSA signature algorithm: %s', [Algorithm]);
  end;
end;

function TSshKey.Sign(const Data, Algorithm: string): string;
var
  R: TAsn1Reader;
begin
  { a blob: the name of the algorithm and the signature itself }
  if FPrivate = nil then
    raise ESshError.Create('a public key cannot sign');
  case FPublic.Kind of
    kkRSA: Result := PutString(Algorithm) + PutString(
      FPrivate.Sign(Data, RsaHash(Algorithm), rpPKCS1v15));
    { Cryptography gives an ECDSA signature as DER; SSH wants the two numbers
      r and s as mpints }
    kkEC:
      begin
        R := Asn1.NewReader(FPrivate.Sign(Data,
          CURVE_HASHES[FPublic.Curve]));
        R := R.Enter;
        Result := PutMpint(R.ReadUnsigned);
        Result := Result + PutMpint(R.ReadUnsigned);
        Result := PutString(KeyType) + PutString(Result);
      end;
  else
    Result := PutString(KeyType) + PutString(FPrivate.Sign(Data));
  end;
end;

{ False for a wrong signature and for one that is malformed }
function TSshKey.Verify(const Data, Signature, Algorithm: string): Boolean;
var
  R, Inner: TSshReader;
  Raw, S: string;
  Size: Integer;
begin
  Result := False;
  try
    R := NewSshReader(Signature);
    { the name in the signature must be the one that was agreed on, or a
      weaker hash could be slipped in }
    if R.ReadString <> Algorithm then
      Exit;
    Raw := R.ReadString;
    { nothing may follow }
    if not R.AtEnd then
      Exit;
    case FPublic.Kind of
      kkRSA:
        begin
          { some programs leave out the zeros in front }
          Size := (FPublic.KeySize + 7) div 8;
          if (Raw = '') or (Length(Raw) > Size) then
            Exit;
          { RSA needs exactly the size of N }
          Raw := StringOfChar(#0, Size - Length(Raw)) + Raw;
          FPublic.Verify(Raw, Data, RsaHash(Algorithm), rpPKCS1v15);
        end;
      kkEC:
        begin
          if Algorithm <> KeyType then
            Exit;
          { back from r and s to DER }
          Inner := NewSshReader(Raw);
          S := Asn1.EncodeUnsigned(Inner.ReadMpint);
          S := S + Asn1.EncodeUnsigned(Inner.ReadMpint);
          if not Inner.AtEnd then
            Exit;
          FPublic.Verify(Asn1.EncodeSequence(S), Data,
            CURVE_HASHES[FPublic.Curve]);
        end;
    else
      if Algorithm <> KeyType then
        Exit;
      FPublic.Verify(Raw, Data);
    end;
    Result := True;
  { Verify raises if the signature is wrong, so this is reached only by a
    right one }
  except
    on E: EInvalidSignature do
      Result := False;
    on E: ESshError do
      Result := False;
  end;
end;

function TSshKey.SameAs(Other: TSshKey): Boolean;
begin
  Result := (Other <> nil) and (Blob = Other.Blob);
end;

{ the fields of a public key after its type }
function KeyFromFields(var R: TSshReader; const Kind: string): TPublicKey;
var
  E, N, Name: string;
  C: TCurve;
begin
  Result := nil;
  case Kind of
    'ssh-rsa':
      begin
        { E comes first }
        E := R.ReadMpint;
        N := R.ReadMpint;
        Result := Cryptography.RsaPublicKey(N, E);
      end;
    'ssh-ed25519': Result := Cryptography.Ed25519PublicKey(R.ReadString);
  else
    for C := Low(TCurve) to High(TCurve) do
      if Kind = 'ecdsa-sha2-' + CURVES[C] then
      begin
        { the name of the curve again, which has to agree with the type }
        Name := R.ReadString;
        if Name <> CURVES[C] then
          raise ESshError.CreateFmt('curve %s in a key of type %s',
            [Name, Kind]);
        Exit(Cryptography.EcPublicKey(C, R.ReadString));
      end;
    raise ESshError.CreateFmt('unknown key type: %s', [Kind]);
  end;
end;

function KeyFromBlob(const Blob: string): TSshKey;
var
  R: TSshReader;
  Key: TPublicKey;
begin
  R := NewSshReader(Blob);
  try
    Key := KeyFromFields(R, R.ReadString);
  { numbers or points that make no key }
  except
    on E: EPyValueError do
      raise ESshError.CreateFmt('invalid key: %s', [E.Message]);
  end;
  Result := TSshKey.CreatePublic(Key);
  { the key would differ from its blob otherwise, and with it the fingerprint
    }
  if not R.AtEnd then
  begin
    Result.Free;
    raise ESshError.Create('invalid key: something follows it');
  end;
end;

{ a line of a .pub file or of authorized_keys without options: type, base64,
  comment }
function ParsePublicLine(const Line: string): TSshKey;
var
  F: TStringArray;
  I: Integer;
begin
  F := Fields(Trim(Line));
  if Length(F) < 2 then
    raise ESshError.Create('a public key is a type and a key in base64');
  Result := KeyFromBlob(From64(F[1]));
  { the type is written twice, in clear text and in the blob }
  if Result.KeyType <> F[0] then
  begin
    Result.Free;
    raise ESshError.CreateFmt('the key is not of the type %s', [F[0]]);
  end;
  { the comment is all the rest and may have blanks }
  for I := 2 to High(F) do
  begin
    if I > 2 then
      Result.Comment := Result.Comment + ' ';
    Result.Comment := Result.Comment + F[I];
  end;
end;

{ D mod (P - 1) for an odd P, over big-endian bytes: the two exponents that
  OpenSSH leaves out of an RSA key. One bit at a time, with the same steps
  for every number of a size }
function ModMinusOne(const D, P: string): string;
var
  M, R: array of Byte;
  I, J, N, Carry, Borrow, V: Integer;
  T: array of Byte;
  Mask: Integer;
begin
  { M := P - 1; P is odd }
  N := Length(P) + 1;
  M := nil;
  R := nil;
  T := nil;
  SetLength(M, N);
  SetLength(R, N);
  SetLength(T, N);
  for I := 1 to Length(P) do
    M[I] := Ord(P[I]);
  M[N - 1] := M[N - 1] and $FE;
  for I := 0 to 8 * Length(D) - 1 do
  begin
    { R := 2 R + next bit }
    Carry := (Ord(D[I div 8 + 1]) shr (7 - I mod 8)) and 1;
    for J := N - 1 downto 0 do
    begin
      V := R[J] shl 1 or Carry;
      R[J] := V and $FF;
      Carry := V shr 8;
    end;
    { T := R - M, taken over if it is not negative }
    Borrow := 0;
    for J := N - 1 downto 0 do
    begin
      V := 256 + R[J] - M[J] - Borrow;
      T[J] := V and $FF;
      Borrow := 1 - V shr 8;
    end;
    Mask := (Borrow - 1) and $FF;
    for J := 0 to N - 1 do
      R[J] := (T[J] and Mask) or (R[J] and not Mask and $FF);
  end;
  Result := '';
  for I := 0 to N - 1 do
    Result := Result + Chr(R[I]);
  while (Result <> '') and (Result[1] = #0) do
    System.Delete(Result, 1, 1);
end;

{ the format of ssh-keygen: a head, the public key, then a block with the
  secret numbers, which may be encrypted }
function ParseOpenSsh(const Data: string): TSshKey;
var
  R, S: TSshReader;
  Cipher, Kdf, Kind, Secret, Point, Comment, Pad: string;
  X: TRsaNumbers;
  C: TCurve;
  Key: TPrivateKey;
  I: Integer;
begin
  R := NewSshReader(Data);
  if R.ReadBytes(Length(OPENSSH_MAGIC)) <> OPENSSH_MAGIC then
    raise ESshError.Create('not a key file of OpenSSH');
  Cipher := R.ReadString;
  Kdf := R.ReadString;
  { the options of the key derivation, empty without a password }
  R.ReadString;
  if R.ReadUInt32 <> 1 then
    raise ESshError.Create('a key file with more than one key');
  { the public key, which is there again in the private part }
  R.ReadString;
  if (Cipher <> 'none') or (Kdf <> 'none') then
    raise ESshError.Create('OpenSSH key files with a password are not' +
      ' supported; "ssh-keygen -p -m PEM -f FILE" converts one');
  S := NewSshReader(R.ReadString);
  { twice the same random number: with a wrong password the two would differ }
  if S.ReadUInt32 <> S.ReadUInt32 then
    raise ESshError.Create('the key file is damaged');
  Kind := S.ReadString;
  Key := nil;
  case Kind of
    'ssh-rsa':
      begin
        { the file has N, E, D, 1/Q mod P, P and Q; two more numbers are
          worked out }
        X.N := S.ReadMpint;
        X.E := S.ReadMpint;
        X.D := S.ReadMpint;
        X.QInv := S.ReadMpint;
        X.P := S.ReadMpint;
        X.Q := S.ReadMpint;
        if (X.P = '') or (X.Q = '') or (X.D = '') then
          raise ESshError.Create('the key file is damaged');
        X.DP := ModMinusOne(X.D, X.P);
        X.DQ := ModMinusOne(X.D, X.Q);
        Key := Cryptography.RsaPrivateKey(X);
      end;
    'ssh-ed25519':
      begin
        { the public half }
        S.ReadString;
        { the seed of 32 bytes and once more the public half }
        Secret := S.ReadString;
        if Length(Secret) <> 64 then
          raise ESshError.Create('the key file is damaged');
        Key := Cryptography.Ed25519PrivateKey(Copy(Secret, 1, 32));
      end;
  else
    for C := Low(TCurve) to High(TCurve) do
      if Kind = 'ecdsa-sha2-' + CURVES[C] then
      begin
        { the name of the curve }
        S.ReadString;
        Point := S.ReadString;
        { the secret number comes after the point }
        Key := Cryptography.EcPrivateKey(C, S.ReadMpint, Point);
        Break;
      end;
    if Key = nil then
      raise ESshError.CreateFmt('unknown key type: %s', [Kind]);
  end;
  try
    Comment := S.ReadString;
    Pad := S.Rest;
    { the padding must be the bytes 1, 2, 3 and so on }
    for I := 1 to Length(Pad) do
      if Ord(Pad[I]) <> I and $FF then
        raise ESshError.Create('the key file is damaged');
  except
    Key.Free;
    raise;
  end;
  Result := TSshKey.CreatePrivate(Key, Comment);
end;

{ the same format without a password }
function TSshKey.ToOpenSsh: string;
var
  Inner, Check, Body, Text: string;
  X: TRsaNumbers;
  I: Integer;
begin
  if FPrivate = nil then
    raise ESshError.Create('a public key has no private file');
  { the check number, twice in a row }
  Check := Cryptography.RandomBytes(4);
  Inner := Check + Check;
  case FPublic.Kind of
    kkRSA:
      begin
        X := FPrivate.RsaNumbers;
        { here N comes before E, unlike in the blob }
        Inner := Inner + PutString(KeyType) + PutMpint(X.N) + PutMpint(X.E) +
          PutMpint(X.D) + PutMpint(X.QInv) + PutMpint(X.P) + PutMpint(X.Q);
      end;
    { for the others the public blob starts just as the private part does }
    kkEC: Inner := Inner + Blob + PutMpint(FPrivate.RawBytes);
  else
    Inner := Inner + Blob + PutString(FPrivate.RawBytes + FPublic.RawBytes);
  end;
  Inner := Inner + PutString(FComment);
  I := 1;
  { up to a multiple of 8, the block size without a cipher }
  while Length(Inner) mod 8 <> 0 do
  begin
    Inner := Inner + Chr(I);
    Inc(I);
  end;
  Body := To64(OPENSSH_MAGIC + PutString('none') + PutString('none') +
    PutString('') + PutUInt32(1) + PutString(Blob) + PutString(Inner));
  Text := '';
  I := 1;
  { lines of 70 characters, as ssh-keygen writes them }
  while I <= Length(Body) do
  begin
    Text := Text + Copy(Body, I, 70) + #10;
    Inc(I, 70);
  end;
  Result := '-----BEGIN OPENSSH PRIVATE KEY-----'#10 + Text +
    '-----END OPENSSH PRIVATE KEY-----'#10;
end;

{ reads the format of OpenSSH and the PEM formats PKCS#1, PKCS#8 and SEC 1 }
function ParsePrivateKey(const Text: string; const Password: string):
  TSshKey;
const
  FIRST = '-----BEGIN OPENSSH PRIVATE KEY-----';
  LAST = '-----END OPENSSH PRIVATE KEY-----';
var
  A, Z: Integer;
  Body, S: string;
  C: Char;
begin
  { the format is known by its first line }
  A := Pos(FIRST, Text);
  if A > 0 then
  begin
    Z := Pos(LAST, Text);
    if Z < A then
      raise ESshError.Create('the key file has no end');
    Body := Copy(Text, A + Length(FIRST), Z - A - Length(FIRST));
    S := '';
    { base64 without the ends of the lines }
    for C in Body do
      if not (C in [#9, #10, #13, ' ']) then
        S := S + C;
    Exit(ParseOpenSsh(From64(S)));
  end;
  try
    Result := TSshKey.CreatePrivate(
      Cryptography.LoadPemPrivateKey(Text, Password));
  except
    { Cryptography raises a TypeError if a password is missing, or if there is
      one that is not needed }
    on E: EPyTypeError do
      if Password = '' then
        raise EPasswordRequired.Create('Private key file is encrypted')
      else
        { a password for a key without one does no harm }
        Result := TSshKey.CreatePrivate(
          Cryptography.LoadPemPrivateKey(Text));
    on E: EPyValueError do
      raise ESshError.CreateFmt('not a valid private key: %s', [E.Message]);
    on E: EUnsupportedAlgorithm do
      raise ESshError.CreateFmt('not a valid private key: %s', [E.Message]);
  end;
end;

function LoadPrivateKey(const FileName: string; const Password: string):
  TSshKey;
begin
  Result := ParsePrivateKey(ReadWholeFile(FileName), Password);
end;

{ the kinds of ssh-keygen -t; Bits = 0 stands for the usual size }
function GenerateSshKey(const Kind: string; Bits: Integer;
  const Comment: string): TSshKey;
begin
  case Kind of
    'ed25519':
      Result := TSshKey.CreatePrivate(Cryptography.GenerateEd25519Key,
        Comment);
    'rsa':
      begin
        if Bits = 0 then
          Bits := 3072;
        Result := TSshKey.CreatePrivate(Cryptography.GenerateRsaKey(Bits),
          Comment);
      end;
    'ecdsa':
      case Bits of
        0, 256: Result := TSshKey.CreatePrivate(
          Cryptography.GenerateEcKey(cvP256), Comment);
        384: Result := TSshKey.CreatePrivate(
          Cryptography.GenerateEcKey(cvP384), Comment);
        521: Result := TSshKey.CreatePrivate(
          Cryptography.GenerateEcKey(cvP521), Comment);
      else
        raise EPyValueError.Create('ECDSA keys have 256, 384 or 521 bits');
      end;
  else
    raise EPyValueError.CreateFmt('unknown kind of key: %s', [Kind]);
  end;
end;

{ ---- known_hosts ---- }

{ the name of a host in known_hosts; the port is written only if it is not 22
  }
function HostKeyName(const Host: string; Port: Integer): string;
begin
  Result := LowerCase(Host);
  if Port <> 22 then
    Result := Format('[%s]:%d', [Result, Port]);
end;

{ the name as ssh-keygen -H writes it, so that the file does not tell which
  hosts the user knows: |1|salt|HMAC-SHA1(salt, name) }
function HashHost(const Host: string; const Salt: string): string;
var
  UseSalt: string;
begin
  UseSalt := Salt;
  { a new random salt if none is given }
  if UseSalt = '' then
    UseSalt := Cryptography.RandomBytes(20);
  Result := '|1|' + To64(UseSalt) + '|' +
    To64(Cryptography.Hmac(UseSalt, Host, hnSHA1));
end;

function DefaultKnownHosts: string;
begin
  Result := IncludeTrailingPathDelimiter(GetUserDir) + '.ssh' +
    DirectorySeparator + 'known_hosts';
end;

{ * and ? as in the file names of a shell }
function Matches(const Pattern, Name: string): Boolean;
var
  P, N, Star, Mark: Integer;
begin
  { P and N are the places in the pattern and the name. Star is the place of
    the last *, and Mark where the text that it swallows ends }
  P := 1;
  N := 1;
  Star := 0;
  Mark := 0;
  while N <= Length(Name) do
    { at first the star stands for nothing }
    if (P <= Length(Pattern)) and (Pattern[P] = '*') then
    begin
      Star := P;
      Mark := N;
      Inc(P);
    end
    { Name[N] in the set as well: the same character, or any one for ? }
    else if (P <= Length(Pattern)) and (Pattern[P] in [Name[N], '?']) then
    begin
      Inc(P);
      Inc(N);
    end
    { it does not fit: let the last star swallow one character more and try
      again from there }
    else if Star > 0 then
    begin
      Inc(Mark);
      N := Mark;
      P := Star + 1;
    end
    else
      Exit(False);
  { stars left over at the end stand for nothing }
  while (P <= Length(Pattern)) and (Pattern[P] = '*') do
    Inc(P);
  Result := P > Length(Pattern);
end;

{ whether a list of names from known_hosts fits the host }
function NamesMatch(const Names, Host: string): Boolean;
var
  Parts: TStringArray;
  Item: string;
begin
  Result := False;
  { a hashed name cannot be read; the host is hashed with the same salt and
    compared }
  if Copy(Names, 1, 3) = '|1|' then
  begin
    { '', '1', the salt and the hash }
    Parts := Names.Split(['|']);
    if Length(Parts) <> 4 then
      Exit;
    try
      Exit(HashHost(Host, From64(Parts[2])) = Names);
    except
      on E: ESshError do
        Exit(False);
    end;
  end;
  { names and patterns separated by commas }
  for Item in LowerCase(Names).Split([',']) do
    { a pattern with ! rules a host out, whatever else fits }
    if (Item <> '') and (Item[1] = '!') then
    begin
      if Matches(Copy(Item, 2, Length(Item)), Host) then
        Exit(False);
    end
    else if Matches(Item, Host) then
      Result := True;
end;

destructor THostKeyEntry.Destroy;
begin
  Key.Free;
  inherited Destroy;
end;

destructor THostKeys.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure THostKeys.Clear;
var
  I: Integer;
begin
  for I := 0 to High(FEntries) do
    FEntries[I].Free;
  FEntries := nil;
end;

procedure THostKeys.Append(Entry: THostKeyEntry);
begin
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := Entry;
end;

{ every line is kept as it is, so that Save writes comments and unknown lines
  back }
procedure THostKeys.LoadText(const Text: string);
var
  Lines, F: TStringArray;
  Line: string;
  Entry: THostKeyEntry;
  I, At: Integer;
begin
  Lines := SplitLines(Text);
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    { the text ends with a line feed: no line follows it }
    if (I = High(Lines)) and (Line = '') then
      Break;
    Entry := THostKeyEntry.Create;
    Entry.Line := Line;
    F := Fields(Line);
    { names, type and key at least; # starts a comment }
    if (Length(F) >= 3) and (F[0][1] <> '#') then
    begin
      At := 0;
      { @revoked or @cert-authority; At is where the names are then }
      if F[0][1] = '@' then
      begin
        Entry.Marker := F[0];
        At := 1;
      end;
      { certificates are not supported }
      if (Length(F) >= At + 3) and (Entry.Marker <> '@cert-authority') then
        try
          Entry.Key := ParsePublicLine(F[At + 1] + ' ' + F[At + 2]);
          Entry.Names := F[At];
        except
          { a type this unit does not know: the line is only kept }
          on E: ESshError do
            Entry.Key := nil;
        end;
    end;
    Append(Entry);
  end;
end;

procedure THostKeys.Load(const FileName: string);
begin
  LoadText(ReadWholeFile(FileName));
  FFileName := FileName;
end;

function THostKeys.ToText: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FEntries) do
    Result := Result + FEntries[I].Line + #10;
end;

procedure THostKeys.Save(const FileName: string);
var
  F: TFileStream;
  Text: string;
begin
  Text := ToText;
  F := TFileStream.Create(FileName, fmCreate);
  try
    if Text <> '' then
      F.WriteBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
end;

procedure THostKeys.Add(const Host: string; Key: TSshKey);
var
  Entry: THostKeyEntry;
begin
  Entry := THostKeyEntry.Create;
  Entry.Names := Host;
  Entry.Key := KeyFromBlob(Key.Blob);
  Entry.Line := Host + ' ' + Entry.Key.PublicLine;
  Append(Entry);
end;

{ what the lists know about this key of a host }
function THostKeys.Check(const Host: string; Key: TSshKey): THostKeyState;
var
  I: Integer;
  Name: string;
begin
  Result := hkUnknown;
  Name := LowerCase(Host);
  { all lines are looked at, as a host can have several keys and a later line
    can revoke one }
  for I := 0 to High(FEntries) do
  begin
    { lines without a key are comments or of a kind that is not known }
    if (FEntries[I].Key = nil) or not NamesMatch(FEntries[I].Names, Name) then
      Continue;
    { a revoked key is out, even if another line has it as good }
    if FEntries[I].Marker = '@revoked' then
    begin
      if FEntries[I].Key.SameAs(Key) then
        Exit(hkRevoked);
    end
    else if FEntries[I].Key.SameAs(Key) then
      Result := hkGood
    { a different key only matters if its type is the same; otherwise the host
      just has one more key }
    else if (Result = hkUnknown) and
      (FEntries[I].Key.KeyType = Key.KeyType) then
      Result := hkChanged;
  end;
end;

{ the types of the keys known for a host, for the client to ask for one of
  them }
function THostKeys.KeyTypes(const Host: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FEntries) do
    if (FEntries[I].Key <> nil) and (FEntries[I].Marker = '') and
      NamesMatch(FEntries[I].Names, LowerCase(Host)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FEntries[I].Key.KeyType;
    end;
end;

{ without comments and lines that could not be read }
function THostKeys.Count: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FEntries) do
    if FEntries[I].Key <> nil then
      Inc(Result);
end;

initialization
  { GetUserDir keeps its answer in a global string and fills that without a
    lock at the first call. Two threads that log in at once would free each
    other's string, so the first call is made here. }
  SysUtils.GetUserDir;

end.
