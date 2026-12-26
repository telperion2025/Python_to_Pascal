unit HashLib;

{ HashLib - Free Pascal port of Python's hashlib and hmac modules (subset).

  Algorithm cores follow the public specifications (FIPS 180-4
  for SHA-1/SHA-2, RFC 1321 for MD5, FIPS 202 for SHA-3/SHAKE,
  RFC 7693 and the BLAKE2 paper for BLAKE2b and BLAKE2s with key,
  salt, person and the tree parameters):
  streaming Update/Digest objects like CPython's hash objects,
  HMAC (RFC 2104), PBKDF2 (RFC 2898), scrypt (RFC 7914, via
  PBKDF2-HMAC-SHA256 + Salsa20/8 ROMix), and compare_digest.

  Security note: this unit makes NO claims about resisting
  side-channel attacks. compare_digest accumulates differences
  over the full length of the longer input (lengths may still
  leak through timing, as in CPython), but nothing here is
  written or audited as constant-time machine code. MD5 and
  SHA-1 are included for compatibility, not security.

  Documented gaps/adaptations:
    - The digests that only OpenSSL adds are ripemd160, sm3 and
      md5-sha1, as in Python with OpenSSL 3.5. md4, mdc2 and
      whirlpool are unknown names there, and here too. HashNew
      takes the names of OpenSSL, such as SHA2-256 or RMD160, but
      not those of the digests that Python calls 'undefined'
      (sha256-192, keccak-256 and the like, null).
    - The keyword arguments of blake2b() and blake2s() are the fields
      of a TBlake2Params record; Blake2Params gives the defaults.
    - Bytes are TByteArray; string overloads take the string's
      bytes. usedforsecurity is accepted and ignored.
    - SHAKE Digest requires an explicit length
      (DigestOfLength); Digest on SHAKE raises EHashLibError
      carrying CPython's TypeError message.
    - scrypt() checks its arguments as CPython and OpenSSL do, also
      maxmem, with 32 megabytes as the default.
    - CompareDigest of two strings compares their bytes. Python
      raises a TypeError for text beyond ASCII.
    - hashlib_goldens.inc has the cases of CPython for all this,
      written by src/hashlib_goldens.py.
    - file_digest is offered over TStream (FileDigest) and over
      StreamX streams (FileDigestStream). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StreamX;

type
  EHashLibError = class(EArgumentException);

  THashAlgorithm = (
    haMD5, haSHA1, haSHA224, haSHA256, haSHA384, haSHA512,
    haSHA512_224, haSHA512_256,
    haSHA3_224, haSHA3_256, haSHA3_384, haSHA3_512,
    haShake128, haShake256, haBLAKE2b, haBLAKE2s,
    haRIPEMD160, haSM3, haMD5SHA1);

  { The keyword arguments of blake2b() and blake2s(). DigestSize 0 is the
    largest one, Depth 1 and Fanout 1 are sequential hashing. }
  TBlake2Params = record
    DigestSize: Integer;
    Key, Salt, Person: TByteArray;
    Fanout, Depth: Integer;
    LeafSize: Int64;
    NodeOffset: UInt64;
    NodeDepth, InnerSize: Integer;
    LastNode: Boolean;
  end;

  THashState = class
  private
    FAlg: THashAlgorithm;
    FBlockSize: Integer;
    FDigestSize: Integer;
    FBuffer: array[0..127] of Byte;
    FBufLen: Integer;
    FTotal: UInt64;
    FMD5: array[0..3] of UInt32;
    FSHA1: array[0..4] of UInt32;
    FSHA256: array[0..7] of UInt32;
    FSHA512: array[0..7] of UInt64;
    FKeccak: array[0..24] of UInt64;
    FKeccakPos: Integer;
    FSqueezing: Boolean;
    FRate: Integer;
    FBlake2LastNode, FFinal: Boolean;
    function GetAlgName: string;
    procedure InitState;
    procedure InitBlake2(const Params: TBlake2Params);
    procedure Blake2Block(Count: Integer);
    procedure FeedBlake2(const Data: TByteArray);
    procedure ProcessBlock;
    procedure ProcessRipemd160;
    procedure ProcessSm3;
    procedure FeedRaw(const Data: TByteArray);
    procedure FinalizeDigestInto(out OutDigest: TByteArray);
    procedure KeccakPermute;
    procedure Sha3Absorb(const Data: TByteArray);
    function Sha3Squeeze(Len: Integer): TByteArray;
  public
    constructor Create(Alg: THashAlgorithm);
    { Alg is haBLAKE2b or haBLAKE2s }
    constructor CreateBlake2(Alg: THashAlgorithm;
      const Params: TBlake2Params);
    function Copy: THashState;
    procedure Update(const Data: TByteArray); overload;
    procedure Update(const S: string); overload;
    function Digest: TByteArray;
    function DigestOfLength(Len: Integer): TByteArray;
    function HexDigest: string;
    function HexDigestOfLength(Len: Integer): string;
    property Algorithm: THashAlgorithm read FAlg;
    property AlgorithmName: string read GetAlgName;
    property BlockSize: Integer read FBlockSize;
    property DigestSize: Integer read FDigestSize;
  end;

  { a function that makes a hash object, such as Sha256 }
  THashFactory = function(const Data: TByteArray): THashState;

  THmac = class
  private
    FInner, FOuter: THashState;
    procedure SetKey(const Key: TByteArray);
    function GetAlg: THashAlgorithm;
    function GetBlockSize: Integer;
    function GetDigestSize: Integer;
    function GetName: string;
  public
    constructor Create(const Key: TByteArray; Alg: THashAlgorithm);
    { with the hash objects that Factory makes, for example a BLAKE2 with
      a shorter digest }
    constructor CreateWith(const Key: TByteArray; Factory: THashFactory);
    { a separate copy, as Copy gives it }
    constructor CreateCopy(const Source: THmac);
    destructor Destroy; override;
    function Copy: THmac;
    procedure Update(const Data: TByteArray); overload;
    procedure Update(const S: string); overload;
    function Digest: TByteArray;
    function HexDigest: string;
    property Algorithm: THashAlgorithm read GetAlg;
    property DigestSize: Integer read GetDigestSize;
    property BlockSize: Integer read GetBlockSize;
    { such as hmac-sha256 }
    property Name: string read GetName;
  end;

function HashAlgFromName(const Name: string): THashAlgorithm;
function HashNew(const Name: string): THashState; overload;
function HashNew(const Name: string; const Data: TByteArray): THashState; overload;
function Md5(const Data: TByteArray): THashState;
function Sha1(const Data: TByteArray): THashState;
function Sha224(const Data: TByteArray): THashState;
function Sha256(const Data: TByteArray): THashState;
function Sha384(const Data: TByteArray): THashState;
function Sha512(const Data: TByteArray): THashState;
function Sha512_224(const Data: TByteArray): THashState;
function Sha512_256(const Data: TByteArray): THashState;
function Sha3_224(const Data: TByteArray): THashState;
function Sha3_256(const Data: TByteArray): THashState;
function Sha3_384(const Data: TByteArray): THashState;
function Sha3_512(const Data: TByteArray): THashState;
function Shake128(const Data: TByteArray): THashState;
function Shake256(const Data: TByteArray): THashState;
{ The defaults of the keyword arguments }
function Blake2Params(DigestSize: Integer = 0): TBlake2Params;
function Blake2b(const Data: TByteArray): THashState; overload;
function Blake2b(const Data: TByteArray;
  const Params: TBlake2Params): THashState; overload;
function Blake2s(const Data: TByteArray): THashState; overload;
function Blake2s(const Data: TByteArray;
  const Params: TBlake2Params): THashState; overload;
function Ripemd160(const Data: TByteArray): THashState;
function Sm3(const Data: TByteArray): THashState;
function AlgorithmsGuaranteed: TStringArray;
{ the names of the guaranteed ones and those of OpenSSL }
function AlgorithmsAvailable: TStringArray;

{ hmac.new }
function HmacNew(const Key, Msg: TByteArray;
  const DigestMod: string): THmac; overload;
function HmacNew(const Key, Msg: TByteArray;
  DigestMod: THashFactory): THmac; overload;

function HmacDigest(const Key, Msg: TByteArray;
  Alg: THashAlgorithm): TByteArray; overload;
{ hmac.digest }
function HmacDigest(const Key, Msg: TByteArray;
  const DigestName: string): TByteArray; overload;
function CompareDigest(const A, B: TByteArray): Boolean; overload;
function CompareDigest(const A, B: string): Boolean; overload;

function Pbkdf2Hmac(const HashName: string; const Password, Salt: TByteArray;
  Iterations: Integer; DkLen: Integer = -1): TByteArray;
function Scrypt(const Password, Salt: TByteArray;
  N, R, P: Integer; DkLen: Integer = 64;
  MaxMem: Int64 = 0): TByteArray;
{ file_digest: the hash object after the rest of the stream }
function FileDigest(Stream: TStream; const Name: string): THashState;
function FileDigestStream(var S: TByteStream; Alg: THashAlgorithm): TByteArray;

function BytesToHex(const B: TByteArray): string;
function StrToBytes(const S: string): TByteArray;

implementation

const
  { for each step: the first 32 bits of the fraction of 2^32 times abs(sin(i))
    }
  MD5_K: array[0..63] of UInt32 = ($D76AA478, $E8C7B756, $242070DB, $C1BDCEEE, $F57C0FAF, $4787C62A, $A8304613, $FD469501, $698098D8, $8B44F7AF, $FFFF5BB1, $895CD7BE, $6B901122, $FD987193, $A679438E, $49B40821, $F61E2562, $C040B340, $265E5A51, $E9B6C7AA, $D62F105D, $02441453, $D8A1E681, $E7D3FBC8, $21E1CDE6, $C33707D6, $F4D50D87, $455A14ED, $A9E3E905, $FCEFA3F8, $676F02D9, $8D2A4C8A, $FFFA3942, $8771F681, $6D9D6122, $FDE5380C, $A4BEEA44, $4BDECFA9, $F6BB4B60, $BEBFBC70, $289B7EC6, $EAA127FA, $D4EF3085, $04881D05, $D9D4D039, $E6DB99E5, $1FA27CF8, $C4AC5665, $F4292244, $432AFF97, $AB9423A7, $FC93A039, $655B59C3, $8F0CCC92, $FFEFF47D, $85845DD1, $6FA87E4F, $FE2CE6E0, $A3014314, $4E0811A1, $F7537E82, $BD3AF235, $2AD7D2BB, $EB86D391);
  { the first 32 bits of the fractions of the cube roots of the first 64
    primes }
  SHA256_K: array[0..63] of UInt32 = ($428A2F98, $71374491, $B5C0FBCF, $E9B5DBA5, $3956C25B, $59F111F1, $923F82A4, $AB1C5ED5, $D807AA98, $12835B01, $243185BE, $550C7DC3, $72BE5D74, $80DEB1FE, $9BDC06A7, $C19BF174, $E49B69C1, $EFBE4786, $0FC19DC6, $240CA1CC, $2DE92C6F, $4A7484AA, $5CB0A9DC, $76F988DA, $983E5152, $A831C66D, $B00327C8, $BF597FC7, $C6E00BF3, $D5A79147, $06CA6351, $14292967, $27B70A85, $2E1B2138, $4D2C6DFC, $53380D13, $650A7354, $766A0ABB, $81C2C92E, $92722C85, $A2BFE8A1, $A81A664B, $C24B8B70, $C76C51A3, $D192E819, $D6990624, $F40E3585, $106AA070, $19A4C116, $1E376C08, $2748774C, $34B0BCB5, $391C0CB3, $4ED8AA4A, $5B9CCA4F, $682E6FF3, $748F82EE, $78A5636F, $84C87814, $8CC70208, $90BEFFFA, $A4506CEB, $BEF9A3F7, $C67178F2);
  { the same with 64 bits, for the first 80 primes }
  SHA512_K: array[0..79] of UInt64 = (UInt64($428A2F98D728AE22), UInt64($7137449123EF65CD), UInt64($B5C0FBCFEC4D3B2F), UInt64($E9B5DBA58189DBBC), UInt64($3956C25BF348B538), UInt64($59F111F1B605D019), UInt64($923F82A4AF194F9B), UInt64($AB1C5ED5DA6D8118), UInt64($D807AA98A3030242), UInt64($12835B0145706FBE), UInt64($243185BE4EE4B28C), UInt64($550C7DC3D5FFB4E2), UInt64($72BE5D74F27B896F), UInt64($80DEB1FE3B1696B1), UInt64($9BDC06A725C71235), UInt64($C19BF174CF692694), UInt64($E49B69C19EF14AD2), UInt64($EFBE4786384F25E3), UInt64($0FC19DC68B8CD5B5), UInt64($240CA1CC77AC9C65), UInt64($2DE92C6F592B0275), UInt64($4A7484AA6EA6E483), UInt64($5CB0A9DCBD41FBD4), UInt64($76F988DA831153B5), UInt64($983E5152EE66DFAB), UInt64($A831C66D2DB43210), UInt64($B00327C898FB213F), UInt64($BF597FC7BEEF0EE4), UInt64($C6E00BF33DA88FC2), UInt64($D5A79147930AA725), UInt64($06CA6351E003826F), UInt64($142929670A0E6E70), UInt64($27B70A8546D22FFC), UInt64($2E1B21385C26C926), UInt64($4D2C6DFC5AC42AED), UInt64($53380D139D95B3DF), UInt64($650A73548BAF63DE), UInt64($766A0ABB3C77B2A8), UInt64($81C2C92E47EDAEE6), UInt64($92722C851482353B), UInt64($A2BFE8A14CF10364), UInt64($A81A664BBC423001), UInt64($C24B8B70D0F89791), UInt64($C76C51A30654BE30), UInt64($D192E819D6EF5218), UInt64($D69906245565A910), UInt64($F40E35855771202A), UInt64($106AA07032BBD1B8), UInt64($19A4C116B8D2D0C8), UInt64($1E376C085141AB53), UInt64($2748774CDF8EEB99), UInt64($34B0BCB5E19B48A8), UInt64($391C0CB3C5C95A63), UInt64($4ED8AA4AE3418ACB), UInt64($5B9CCA4F7763E373), UInt64($682E6FF3D6B2B8A3), UInt64($748F82EE5DEFB2FC), UInt64($78A5636F43172F60), UInt64($84C87814A1F0AB72), UInt64($8CC702081A6439EC), UInt64($90BEFFFA23631E28), UInt64($A4506CEBDE82BDE9), UInt64($BEF9A3F7B2C67915), UInt64($C67178F2E372532B), UInt64($CA273ECEEA26619C), UInt64($D186B8C721C0C207), UInt64($EADA7DD6CDE0EB1E), UInt64($F57D4F7FEE6ED178), UInt64($06F067AA72176FBA), UInt64($0A637DC5A2C898A6), UInt64($113F9804BEF90DAE), UInt64($1B710B35131C471B), UInt64($28DB77F523047D84), UInt64($32CAAB7B40C72493), UInt64($3C9EBE0A15C9BEBC), UInt64($431D67C49C100D4C), UInt64($4CC5D4BECB3E42B6), UInt64($597F299CFC657E2A), UInt64($5FCB6FAB3AD6FAEC), UInt64($6C44198C4A475817));
  { the start values: the fractions of the square roots of the first 8 primes
    }
  SHA256_H0: array[0..7] of UInt32 = ($6A09E667, $BB67AE85, $3C6EF372, $A54FF53A, $510E527F, $9B05688C, $1F83D9AB, $5BE0CD19);
  { other start values, so that a SHA-224 is no cut SHA-256 }
  SHA224_H0: array[0..7] of UInt32 = ($C1059ED8, $367CD507, $3070DD17, $F70E5939, $FFC00B31, $68581511, $64F98FA7, $BEFA4FA4);
  SHA512_H0: array[0..7] of UInt64 = (UInt64($6A09E667F3BCC908), UInt64($BB67AE8584CAA73B), UInt64($3C6EF372FE94F82B), UInt64($A54FF53A5F1D36F1), UInt64($510E527FADE682D1), UInt64($9B05688C2B3E6C1F), UInt64($1F83D9ABFB41BD6B), UInt64($5BE0CD19137E2179));
  SHA384_H0: array[0..7] of UInt64 = (UInt64($CBBB9D5DC1059ED8), UInt64($629A292A367CD507), UInt64($9159015A3070DD17), UInt64($152FECD8F70E5939), UInt64($67332667FFC00B31), UInt64($8EB44A8768581511), UInt64($DB0C2E0D64F98FA7), UInt64($47B5481DBEFA4FA4));
  SHA512_224_H0: array[0..7] of UInt64 = (UInt64($8C3D37C819544DA2), UInt64($73E1996689DCD4D6), UInt64($1DFAB7AE32FF9C82), UInt64($679DD514582F9FCF), UInt64($0F6D2B697BD44DA8), UInt64($77E36F7304C48942), UInt64($3F9D85A86A1D36C8), UInt64($1112E6AD91D692A1));
  SHA512_256_H0: array[0..7] of UInt64 = (UInt64($22312194FC2BF72C), UInt64($9F555FA3C84C64C2), UInt64($2393B86B6F53B151), UInt64($963877195940EABD), UInt64($96283EE2A88EFFE3), UInt64($BE5E1E2553863992), UInt64($2B0199FC2C85B8AA), UInt64($0EB72DDC81C52CA2));
  { the round constants, which make each round different }
  KECCAK_RC: array[0..23] of UInt64 = (UInt64($0000000000000001), UInt64($0000000000008082), UInt64($800000000000808A), UInt64($8000000080008000), UInt64($000000000000808B), UInt64($0000000080000001), UInt64($8000000080008081), UInt64($8000000000008009), UInt64($000000000000008A), UInt64($0000000000000088), UInt64($0000000080008009), UInt64($000000008000000A), UInt64($000000008000808B), UInt64($800000000000008B), UInt64($8000000000008089), UInt64($8000000000008003), UInt64($8000000000008002), UInt64($8000000000000080), UInt64($000000000000800A), UInt64($800000008000000A), UInt64($8000000080008081), UInt64($8000000000008080), UInt64($0000000080000001), UInt64($8000000080008008));
  { how far each of the 25 lanes is turned }
  KECCAK_ROT: array[0..24] of Integer = (0, 1, 62, 28, 27, 36, 44, 6, 55, 20, 3, 10, 43, 25, 39, 41, 45, 15, 21, 8, 18, 2, 61, 56, 14);
  { the place that each lane moves to }
  KECCAK_PI: array[0..24] of Integer = (0, 10, 20, 5, 15, 16, 1, 11, 21, 6, 7, 17, 2, 12, 22, 23, 8, 18, 3, 13, 14, 24, 9, 19, 4);
  { the order in which a round of BLAKE2 takes the words of the message }
  BLAKE2_SIGMA: array[0..9, 0..15] of Byte = (
    (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15),
    (14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3),
    (11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4),
    (7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8),
    (9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13),
    (2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9),
    (12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11),
    (13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10),
    (6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5),
    (10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0));
  { The words that one G mixes: four columns, then four diagonals }
  BLAKE2_MIX: array[0..7, 0..3] of Byte = (
    (0, 4, 8, 12), (1, 5, 9, 13), (2, 6, 10, 14), (3, 7, 11, 15),
    (0, 5, 10, 15), (1, 6, 11, 12), (2, 7, 8, 13), (3, 4, 9, 14));
  SM3_H0: array[0..7] of UInt32 = ($7380166F, $4914B2B9, $172442D7,
    $DA8A0600, $A96F30BC, $163138AA, $E38DEE4D, $B0FB0E4E);
  { RIPEMD-160 hashes each block in two lines; these are the orders of the
    words in both of them }
  RMD_WORD: array[0..1, 0..79] of Byte = (
    (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
     7, 4, 13, 1, 10, 6, 15, 3, 12, 0, 9, 5, 2, 14, 11, 8,
     3, 10, 14, 4, 9, 15, 8, 1, 2, 7, 0, 6, 13, 11, 5, 12,
     1, 9, 11, 10, 0, 8, 12, 4, 13, 3, 7, 15, 14, 5, 6, 2,
     4, 0, 5, 9, 7, 12, 2, 10, 14, 1, 3, 8, 11, 6, 15, 13),
    (5, 14, 7, 0, 9, 2, 11, 4, 13, 6, 15, 8, 1, 10, 3, 12,
     6, 11, 3, 7, 0, 13, 5, 10, 14, 15, 8, 12, 4, 9, 1, 2,
     15, 5, 1, 3, 7, 14, 6, 9, 11, 8, 12, 2, 10, 0, 4, 13,
     8, 6, 4, 1, 3, 11, 15, 0, 5, 12, 2, 13, 9, 7, 10, 14,
     12, 15, 10, 4, 1, 5, 8, 7, 6, 2, 13, 14, 0, 3, 9, 11));
  { and how far it turns the sum in each step }
  RMD_SHIFT: array[0..1, 0..79] of Byte = (
    (11, 14, 15, 12, 5, 8, 7, 9, 11, 13, 14, 15, 6, 7, 9, 8,
     7, 6, 8, 13, 11, 9, 7, 15, 7, 12, 15, 9, 11, 7, 13, 12,
     11, 13, 6, 7, 14, 9, 13, 15, 14, 8, 13, 6, 5, 12, 7, 5,
     11, 12, 14, 15, 14, 15, 9, 8, 9, 14, 5, 6, 8, 6, 5, 12,
     9, 15, 5, 11, 6, 8, 13, 12, 5, 12, 13, 14, 11, 8, 5, 6),
    (8, 9, 9, 11, 13, 15, 15, 5, 7, 7, 8, 11, 14, 14, 12, 6,
     9, 13, 15, 7, 12, 8, 9, 11, 7, 7, 12, 7, 6, 15, 13, 11,
     9, 7, 15, 11, 8, 6, 6, 14, 12, 13, 5, 14, 13, 13, 7, 5,
     15, 5, 8, 11, 14, 14, 6, 14, 6, 9, 12, 9, 12, 5, 15, 8,
     8, 5, 12, 9, 12, 5, 14, 6, 8, 13, 6, 5, 15, 13, 11, 11));
  RMD_K: array[0..1, 0..4] of UInt32 = (
    ($00000000, $5A827999, $6ED9EBA1, $8F1BBCDC, $A953FD4E),
    ($50A28BE6, $5C4DD124, $6D703EF3, $7A6D76E9, $00000000));
  { how far MD5 turns the word in each of its 64 steps }
  MD5_S: array[0..63] of Integer = (
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21);

function StrToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesToHex(const B: TByteArray): string;
const
  HD: string = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    { the high half of the byte first }
    Result := Result + HD[(B[I] shr 4) + 1] + HD[(B[I] and 15) + 1];
end;

function RotL32(X: UInt32; N: Integer): UInt32;
begin
  Result := (X shl N) or (X shr (32 - N));
end;

function RotR32(X: UInt32; N: Integer): UInt32;
begin
  Result := (X shr N) or (X shl (32 - N));
end;

function RotR64(X: UInt64; N: Integer): UInt64;
begin
  Result := (X shr N) or (X shl (64 - N));
end;

function RotL64(X: UInt64; N: Integer): UInt64;
begin
  { a shift by all 64 bits is not defined, so leave out this case }
  if N = 0 then
    Exit(X);
  Result := (X shl N) or (X shr (64 - N));
end;

function LoadLE32(const Buf: array of Byte; Off: Integer): UInt32;
begin
  Result := UInt32(Buf[Off]) or (UInt32(Buf[Off + 1]) shl 8) or
    (UInt32(Buf[Off + 2]) shl 16) or (UInt32(Buf[Off + 3]) shl 24);
end;

function LoadBE32(const Buf: array of Byte; Off: Integer): UInt32;
begin
  Result := (UInt32(Buf[Off]) shl 24) or (UInt32(Buf[Off + 1]) shl 16) or
    (UInt32(Buf[Off + 2]) shl 8) or UInt32(Buf[Off + 3]);
end;

function LoadBE64(const Buf: array of Byte; Off: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 7 do
    Result := (Result shl 8) or UInt64(Buf[Off + I]);
end;

function LoadLE64From(const Data: TByteArray; Off: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 7 do
    Result := Result or (UInt64(Data[Off + I]) shl (8 * I));
end;

procedure StoreLE32(var Buf: array of Byte; Off: Integer; V: UInt32);
begin
  Buf[Off] := Byte(V);
  Buf[Off + 1] := Byte(V shr 8);
  Buf[Off + 2] := Byte(V shr 16);
  Buf[Off + 3] := Byte(V shr 24);
end;

procedure StoreBE32(var Buf: array of Byte; Off: Integer; V: UInt32);
begin
  Buf[Off] := Byte(V shr 24);
  Buf[Off + 1] := Byte(V shr 16);
  Buf[Off + 2] := Byte(V shr 8);
  Buf[Off + 3] := Byte(V);
end;

procedure StoreBE64(var Buf: array of Byte; Off: Integer; V: UInt64);
var
  I: Integer;
begin
  for I := 0 to 7 do
    Buf[Off + I] := Byte(V shr (56 - I * 8));
end;

procedure AlgInfo(Alg: THashAlgorithm; out BlockSize, DigestSize: Integer);
begin
  case Alg of
    haMD5: begin BlockSize := 64; DigestSize := 16; end;
    haSHA1: begin BlockSize := 64; DigestSize := 20; end;
    haSHA224: begin BlockSize := 64; DigestSize := 28; end;
    haSHA256: begin BlockSize := 64; DigestSize := 32; end;
    haSHA384: begin BlockSize := 128; DigestSize := 48; end;
    haSHA512: begin BlockSize := 128; DigestSize := 64; end;
    haSHA512_224: begin BlockSize := 128; DigestSize := 28; end;
    haSHA512_256: begin BlockSize := 128; DigestSize := 32; end;
    { for SHA-3 this is the rate: 200 bytes less twice the length of the
      digest }
    haSHA3_224: begin BlockSize := 144; DigestSize := 28; end;
    haSHA3_256: begin BlockSize := 136; DigestSize := 32; end;
    haSHA3_384: begin BlockSize := 104; DigestSize := 48; end;
    haSHA3_512: begin BlockSize := 72; DigestSize := 64; end;
    { the caller chooses the length, so there is none here }
    haShake128: begin BlockSize := 168; DigestSize := 0; end;
    haShake256: begin BlockSize := 136; DigestSize := 0; end;
    haBLAKE2b: begin BlockSize := 128; DigestSize := 64; end;
    haBLAKE2s: begin BlockSize := 64; DigestSize := 32; end;
    haRIPEMD160: begin BlockSize := 64; DigestSize := 20; end;
    haSM3: begin BlockSize := 64; DigestSize := 32; end;
    { both digests, one after the other }
    haMD5SHA1: begin BlockSize := 64; DigestSize := 36; end;
  end;
end;

function AlgNameOf(Alg: THashAlgorithm): string;
begin
  case Alg of
    haMD5: Result := 'md5';
    haSHA1: Result := 'sha1';
    haSHA224: Result := 'sha224';
    haSHA256: Result := 'sha256';
    haSHA384: Result := 'sha384';
    haSHA512: Result := 'sha512';
    haSHA512_224: Result := 'sha512_224';
    haSHA512_256: Result := 'sha512_256';
    haSHA3_224: Result := 'sha3_224';
    haSHA3_256: Result := 'sha3_256';
    haSHA3_384: Result := 'sha3_384';
    haSHA3_512: Result := 'sha3_512';
    haShake128: Result := 'shake_128';
    haShake256: Result := 'shake_256';
    haBLAKE2b: Result := 'blake2b';
    haBLAKE2s: Result := 'blake2s';
    haRIPEMD160: Result := 'ripemd160';
    haSM3: Result := 'sm3';
    haMD5SHA1: Result := 'md5-sha1';
  end;
end;

function IsShakeAlg(Alg: THashAlgorithm): Boolean;
begin
  Result := (Alg = haShake128) or (Alg = haShake256);
end;

function IsSha3Alg(Alg: THashAlgorithm): Boolean;
begin
  Result := (Alg >= haSHA3_224) and (Alg <= haShake256);
end;

function IsBlake2Alg(Alg: THashAlgorithm): Boolean;
begin
  Result := (Alg = haBLAKE2b) or (Alg = haBLAKE2s);
end;

{ ---- construction ---- }

constructor THashState.Create(Alg: THashAlgorithm);
begin
  inherited Create;
  FAlg := Alg;
  AlgInfo(Alg, FBlockSize, FDigestSize);
  if IsSha3Alg(Alg) then
    FRate := FBlockSize;
  InitState;
end;

{ py_blake2b_new_impl and py_blake2s_new_impl }
constructor THashState.CreateBlake2(Alg: THashAlgorithm;
  const Params: TBlake2Params);
var
  P: TBlake2Params;
  MaxOut, MaxSalt: Integer;
begin
  inherited Create;
  if not IsBlake2Alg(Alg) then
    raise EHashLibError.Create('no BLAKE2 algorithm: ' + AlgNameOf(Alg));
  FAlg := Alg;
  AlgInfo(Alg, FBlockSize, MaxOut);
  MaxSalt := MaxOut div 4;
  { a copy, as the size may be filled in }
  P := Params;
  { 0 stands for the full size }
  if P.DigestSize = 0 then
    P.DigestSize := MaxOut;
  if (P.DigestSize < 0) or (P.DigestSize > MaxOut) then
    raise EHashLibError.CreateFmt('digest_size must be between 1 and %d ' +
      'bytes', [MaxOut]);
  if Length(P.Salt) > MaxSalt then
    raise EHashLibError.CreateFmt('maximum salt length is %d bytes',
      [MaxSalt]);
  if Length(P.Person) > MaxSalt then
    raise EHashLibError.CreateFmt('maximum person length is %d bytes',
      [MaxSalt]);
  if (P.Fanout < 0) or (P.Fanout > 255) then
    raise EHashLibError.Create('fanout must be between 0 and 255');
  if (P.Depth <= 0) or (P.Depth > 255) then
    raise EHashLibError.Create('depth must be between 1 and 255');
  if P.LeafSize < 0 then
    raise EHashLibError.Create('value must be positive');
  if P.LeafSize > $FFFFFFFF then
    raise EHashLibError.Create('leaf_size is too large');
  { BLAKE2s has only 6 bytes for it }
  if (Alg = haBLAKE2s) and (P.NodeOffset > UInt64($FFFFFFFFFFFF)) then
    raise EHashLibError.Create('node_offset is too large');
  if (P.NodeDepth < 0) or (P.NodeDepth > 255) then
    raise EHashLibError.Create('node_depth must be between 0 and 255');
  if (P.InnerSize < 0) or (P.InnerSize > MaxOut) then
    raise EHashLibError.CreateFmt('inner_size must be between 0 and is %d',
      [MaxOut]);
  if Length(P.Key) > MaxOut then
    raise EHashLibError.CreateFmt('maximum key length is %d bytes',
      [MaxOut]);
  FDigestSize := P.DigestSize;
  InitBlake2(P);
end;

procedure THashState.InitState;
var
  I: Integer;
begin
  FBufLen := 0;
  FTotal := 0;
  FKeccakPos := 0;
  FSqueezing := False;
  { clear the whole buffer, so that no old data stays }
  for I := 0 to 127 do
    FBuffer[I] := 0;
  FFinal := False;
  if IsBlake2Alg(FAlg) then
  { the plain form: no key, no salt and a tree of one node }
  begin
    InitBlake2(Blake2Params(FDigestSize));
    Exit;
  end;
  case FAlg of
    haMD5:
      begin
        FMD5[0] := UInt32($67452301);
        FMD5[1] := UInt32($EFCDAB89);
        FMD5[2] := UInt32($98BADCFE);
        FMD5[3] := UInt32($10325476);
      end;
    { RIPEMD-160 starts with the same words }
    haSHA1, haRIPEMD160:
      begin
        FSHA1[0] := UInt32($67452301);
        FSHA1[1] := UInt32($EFCDAB89);
        FSHA1[2] := UInt32($98BADCFE);
        FSHA1[3] := UInt32($10325476);
        FSHA1[4] := UInt32($C3D2E1F0);
      end;
    haMD5SHA1:
      begin
        { each of the two sets its own part of the state }
        FAlg := haMD5;
        InitState;
        FAlg := haSHA1;
        InitState;
        FAlg := haMD5SHA1;
      end;
    haSM3:
      for I := 0 to 7 do
        FSHA256[I] := SM3_H0[I];
    haSHA224:
      for I := 0 to 7 do
        FSHA256[I] := SHA224_H0[I];
    haSHA256:
      for I := 0 to 7 do
        FSHA256[I] := SHA256_H0[I];
    haSHA384:
      for I := 0 to 7 do
        FSHA512[I] := SHA384_H0[I];
    haSHA512:
      for I := 0 to 7 do
        FSHA512[I] := SHA512_H0[I];
    haSHA512_224:
      for I := 0 to 7 do
        FSHA512[I] := SHA512_224_H0[I];
    haSHA512_256:
      for I := 0 to 7 do
        FSHA512[I] := SHA512_256_H0[I];
  { SHA-3 and SHAKE start with a state of zeros }
  else
    for I := 0 to 24 do
      FKeccak[I] := 0;
  end;
end;

function THashState.GetAlgName: string;
begin
  Result := AlgNameOf(FAlg);
end;

function THashState.Copy: THashState;
begin
  { all fields are copied, so both go on from the same place }
  Result := THashState.Create(FAlg);
  Result.FBufLen := FBufLen;
  Result.FTotal := FTotal;
  Result.FBuffer := FBuffer;
  Result.FMD5 := FMD5;
  Result.FSHA1 := FSHA1;
  Result.FSHA256 := FSHA256;
  Result.FSHA512 := FSHA512;
  Result.FKeccak := FKeccak;
  Result.FKeccakPos := FKeccakPos;
  Result.FSqueezing := FSqueezing;
  Result.FDigestSize := FDigestSize;
  Result.FBlake2LastNode := FBlake2LastNode;
  Result.FFinal := FFinal;
end;

{ ---- block compression ---- }

{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
{ the function of each group of 16 steps of RIPEMD-160 }
function RmdMix(Group: Integer; X, Y, Z: UInt32): UInt32;
begin
  case Group of
    0: Result := X xor Y xor Z;
    1: Result := (X and Y) or ((not X) and Z);
    2: Result := (X or (not Y)) xor Z;
    3: Result := (X and Z) or (Y and (not Z));
  else
    Result := X xor (Y or (not Z));
  end;
end;

procedure THashState.ProcessRipemd160;
var
  M: array[0..15] of UInt32;
  { A to E of both lines }
  V: array[0..1, 0..4] of UInt32;
  I, Line, Group: Integer;
  T: UInt32;
begin
  for I := 0 to 15 do
    M[I] := LoadLE32(FBuffer, I * 4);
  for Line := 0 to 1 do
  begin
    for I := 0 to 4 do
      V[Line, I] := FSHA1[I];
    for I := 0 to 79 do
    begin
      { the second line uses the functions from the last to the first }
      Group := I div 16;
      if Line = 1 then
        Group := 4 - Group;
      T := V[Line, 0] + RmdMix(Group, V[Line, 1], V[Line, 2], V[Line, 3]) +
        M[RMD_WORD[Line, I]] + RMD_K[Line, I div 16];
      T := RotL32(T, RMD_SHIFT[Line, I]) + V[Line, 4];
      V[Line, 0] := V[Line, 4];
      V[Line, 4] := V[Line, 3];
      V[Line, 3] := RotL32(V[Line, 2], 10);
      V[Line, 2] := V[Line, 1];
      V[Line, 1] := T;
    end;
  end;
  { both lines go into the state, each turned by one word more }
  T := FSHA1[1] + V[0, 2] + V[1, 3];
  FSHA1[1] := FSHA1[2] + V[0, 3] + V[1, 4];
  FSHA1[2] := FSHA1[3] + V[0, 4] + V[1, 0];
  FSHA1[3] := FSHA1[4] + V[0, 0] + V[1, 1];
  FSHA1[4] := FSHA1[0] + V[0, 1] + V[1, 2];
  FSHA1[0] := T;
end;

{ a turn by 0 to 31 bits }
function TurnL32(X: UInt32; N: Integer): UInt32;
begin
  { a shift by all 32 bits is not defined }
  if N = 0 then
    Exit(X);
  Result := RotL32(X, N);
end;

procedure THashState.ProcessSm3;
var
  W: array[0..67] of UInt32;
  { the state, from A to H }
  V: array[0..7] of UInt32;
  I: Integer;
  T, S1, S2, T1, T2: UInt32;
begin
  for I := 0 to 15 do
    W[I] := LoadBE32(FBuffer, I * 4);
  { stretch the 16 words of the block to 68 }
  for I := 16 to 67 do
  begin
    T := W[I - 16] xor W[I - 9] xor RotL32(W[I - 3], 15);
    W[I] := T xor RotL32(T, 15) xor RotL32(T, 23) xor
      RotL32(W[I - 13], 7) xor W[I - 6];
  end;
  for I := 0 to 7 do
    V[I] := FSHA256[I];
  for I := 0 to 63 do
  begin
    { the first 16 rounds have simpler functions and another constant }
    if I < 16 then
    begin
      T := TurnL32(UInt32($79CC4519), I);
      T1 := V[0] xor V[1] xor V[2];
      T2 := V[4] xor V[5] xor V[6];
    end
    else
    begin
      T := TurnL32(UInt32($7A879D8A), I mod 32);
      T1 := (V[0] and V[1]) or (V[0] and V[2]) or (V[1] and V[2]);
      T2 := (V[4] and V[5]) or ((not V[4]) and V[6]);
    end;
    S1 := RotL32(RotL32(V[0], 12) + V[4] + T, 7);
    S2 := S1 xor RotL32(V[0], 12);
    T1 := T1 + V[3] + S2 + (W[I] xor W[I + 4]);
    T2 := T2 + V[7] + S1 + W[I];
    V[3] := V[2];
    V[2] := RotL32(V[1], 9);
    V[1] := V[0];
    V[0] := T1;
    V[7] := V[6];
    V[6] := RotL32(V[5], 19);
    V[5] := V[4];
    V[4] := T2 xor RotL32(T2, 9) xor RotL32(T2, 17);
  end;
  for I := 0 to 7 do
    FSHA256[I] := FSHA256[I] xor V[I];
end;

procedure THashState.ProcessBlock;
var
  W32: array[0..79] of UInt32;
  W64: array[0..79] of UInt64;
  I, J: Integer;
  A, B, C, D, E, F, G, H, Temp1, Temp2: UInt32;
  S0, S1: UInt64;
  A64, B64, C64, D64, E64, F64, G64, H64, T64a, T64b, U0, U1: UInt64;
  M: array[0..15] of UInt32;
  FF, GG: UInt32;
begin
  case FAlg of
    haRIPEMD160:
      ProcessRipemd160;
    haSM3:
      ProcessSm3;
    haMD5SHA1:
      begin
        { the same block for both }
        FAlg := haMD5;
        ProcessBlock;
        FAlg := haSHA1;
        ProcessBlock;
        FAlg := haMD5SHA1;
      end;
    haMD5:
      begin
        { MD5 reads its words with the low byte first }
        for I := 0 to 15 do
          M[I] := LoadLE32(FBuffer, I * 4);
        A := FMD5[0];
        B := FMD5[1];
        C := FMD5[2];
        D := FMD5[3];
        for I := 0 to 63 do
        begin
          { each group of 16 steps has its own function and its own order of
            the words }
          case I div 16 of
            0: begin FF := (B and C) or ((not B) and D); J := I; end;
            1: begin FF := (D and B) or ((not D) and C); J := (5 * I + 1) mod 16; end;
            2: begin FF := B xor C xor D; J := (3 * I + 5) mod 16; end;
          else
            begin FF := C xor (B or (not D)); J := (7 * I) mod 16; end;
          end;
          { all sums drop what is over 32 bits, as the checks are off here }
          GG := A + FF + MD5_K[I] + M[J];
          A := D;
          D := C;
          C := B;
          B := B + RotL32(GG, MD5_S[I]);
        end;
        { add the result of the block to the state }
        FMD5[0] := FMD5[0] + A;
        FMD5[1] := FMD5[1] + B;
        FMD5[2] := FMD5[2] + C;
        FMD5[3] := FMD5[3] + D;
      end;
    haSHA1:
      begin
        { from here on the high byte comes first }
        for I := 0 to 15 do
          W32[I] := LoadBE32(FBuffer, I * 4);
        { stretch the 16 words of the block to 80 }
        for I := 16 to 79 do
          W32[I] := RotL32(W32[I - 3] xor W32[I - 8] xor W32[I - 14] xor
            W32[I - 16], 1);
        A := FSHA1[0];
        B := FSHA1[1];
        C := FSHA1[2];
        D := FSHA1[3];
        E := FSHA1[4];
        for I := 0 to 79 do
        begin
          { each group of 20 steps has its own function and constant }
          case I div 20 of
            0: begin FF := (B and C) or ((not B) and D); Temp2 := UInt32($5A827999); end;
            1: begin FF := B xor C xor D; Temp2 := UInt32($6ED9EBA1); end;
            2: begin FF := (B and C) or (B and D) or (C and D); Temp2 := UInt32($8F1BBCDC); end;
          else
            begin FF := B xor C xor D; Temp2 := UInt32($CA62C1D6); end;
          end;
          H := RotL32(A, 5) + FF + E + Temp2 + W32[I];
          E := D;
          D := C;
          C := RotL32(B, 30);
          B := A;
          A := H;
        end;
        FSHA1[0] := FSHA1[0] + A;
        FSHA1[1] := FSHA1[1] + B;
        FSHA1[2] := FSHA1[2] + C;
        FSHA1[3] := FSHA1[3] + D;
        FSHA1[4] := FSHA1[4] + E;
      end;
    haSHA224, haSHA256:
      begin
        for I := 0 to 15 do
          W32[I] := LoadBE32(FBuffer, I * 4);
        { stretch the 16 words of the block to 64 }
        for I := 16 to 63 do
        begin
          S0 := RotR32(W32[I - 15], 7) xor RotR32(W32[I - 15], 18) xor
            (W32[I - 15] shr 3);
          S1 := RotR32(W32[I - 2], 17) xor RotR32(W32[I - 2], 19) xor
            (W32[I - 2] shr 10);
          W32[I] := W32[I - 16] + S0 + W32[I - 7] + S1;
        end;
        A := FSHA256[0];
        B := FSHA256[1];
        C := FSHA256[2];
        D := FSHA256[3];
        E := FSHA256[4];
        F := FSHA256[5];
        G := FSHA256[6];
        H := FSHA256[7];
        for I := 0 to 63 do
        begin
          S1 := RotR32(E, 6) xor RotR32(E, 11) xor RotR32(E, 25);
          { choose bits of F or G, as E says }
          Temp1 := H + S1 + ((E and F) xor ((not E) and G)) + SHA256_K[I] + W32[I];
          S0 := RotR32(A, 2) xor RotR32(A, 13) xor RotR32(A, 22);
          { the majority of A, B and C }
          Temp2 := S0 + ((A and B) xor (A and C) xor (B and C));
          H := G;
          G := F;
          F := E;
          E := D + Temp1;
          D := C;
          C := B;
          B := A;
          A := Temp1 + Temp2;
        end;
        FSHA256[0] := FSHA256[0] + A;
        FSHA256[1] := FSHA256[1] + B;
        FSHA256[2] := FSHA256[2] + C;
        FSHA256[3] := FSHA256[3] + D;
        FSHA256[4] := FSHA256[4] + E;
        FSHA256[5] := FSHA256[5] + F;
        FSHA256[6] := FSHA256[6] + G;
        FSHA256[7] := FSHA256[7] + H;
      end;
    haSHA384, haSHA512, haSHA512_224, haSHA512_256:
      begin
        { the same as SHA-256, with words of 64 bits and 80 rounds }
        for I := 0 to 15 do
          W64[I] := LoadBE64(FBuffer, I * 8);
        for I := 16 to 79 do
        begin
          S0 := RotR64(W64[I - 15], 1) xor RotR64(W64[I - 15], 8) xor
            (W64[I - 15] shr 7);
          S1 := RotR64(W64[I - 2], 19) xor RotR64(W64[I - 2], 61) xor
            (W64[I - 2] shr 6);
          W64[I] := W64[I - 16] + S0 + W64[I - 7] + S1;
        end;
        A64 := FSHA512[0];
        B64 := FSHA512[1];
        C64 := FSHA512[2];
        D64 := FSHA512[3];
        E64 := FSHA512[4];
        F64 := FSHA512[5];
        G64 := FSHA512[6];
        H64 := FSHA512[7];
        for I := 0 to 79 do
        begin
          U1 := RotR64(E64, 14) xor RotR64(E64, 18) xor RotR64(E64, 41);
          T64a := H64 + U1 + ((E64 and F64) xor ((not E64) and G64)) +
            SHA512_K[I] + W64[I];
          U0 := RotR64(A64, 28) xor RotR64(A64, 34) xor RotR64(A64, 39);
          T64b := U0 + ((A64 and B64) xor (A64 and C64) xor (B64 and C64));
          H64 := G64;
          G64 := F64;
          F64 := E64;
          E64 := D64 + T64a;
          D64 := C64;
          C64 := B64;
          B64 := A64;
          A64 := T64a + T64b;
          J := I;
        end;
        FSHA512[0] := FSHA512[0] + A64;
        FSHA512[1] := FSHA512[1] + B64;
        FSHA512[2] := FSHA512[2] + C64;
        FSHA512[3] := FSHA512[3] + D64;
        FSHA512[4] := FSHA512[4] + E64;
        FSHA512[5] := FSHA512[5] + F64;
        FSHA512[6] := FSHA512[6] + G64;
        FSHA512[7] := FSHA512[7] + H64;
      end;
  end;
end;
{$OVERFLOWCHECKS ON}{$RANGECHECKS ON}

{ The parameter block, xored into the initial state, and the key block }
procedure THashState.InitBlake2(const Params: TBlake2Params);
var
  Block: array[0..63] of Byte;
  KeyBlock: TByteArray;
  I, SaltAt, SaltMax: Integer;
begin
  FillChar(Block, SizeOf(Block), 0);
  { the sizes, so that another size gives another digest }
  Block[0] := Params.DigestSize;
  Block[1] := Length(Params.Key);
  Block[2] := Params.Fanout;
  Block[3] := Params.Depth;
  StoreLE32(Block, 4, UInt32(Params.LeafSize));
  StoreLE32(Block, 8, UInt32(Params.NodeOffset and $FFFFFFFF));
  if FAlg = haBLAKE2b then
  begin
    { the 64 bits of the offset are in two parts }
    StoreLE32(Block, 12, UInt32(Params.NodeOffset shr 32));
    Block[16] := Params.NodeDepth;
    Block[17] := Params.InnerSize;
    SaltAt := 32;
    SaltMax := 16;
  end
  else
  begin
    { BLAKE2s has 48 bits for the offset, the last 16 of them here }
    Block[12] := (Params.NodeOffset shr 32) and $FF;
    Block[13] := (Params.NodeOffset shr 40) and $FF;
    Block[14] := Params.NodeDepth;
    Block[15] := Params.InnerSize;
    SaltAt := 16;
    SaltMax := 8;
  end;
  for I := 0 to High(Params.Salt) do
    Block[SaltAt + I] := Params.Salt[I];
  for I := 0 to High(Params.Person) do
    Block[SaltAt + SaltMax + I] := Params.Person[I];
  { the state starts as the one of SHA-2, changed by these parameters }
  for I := 0 to 7 do
    if FAlg = haBLAKE2b then
      FSHA512[I] := SHA512_H0[I] xor (UInt64(LoadLE32(Block, 8 * I)) or
        (UInt64(LoadLE32(Block, 8 * I + 4)) shl 32))
    else
      FSHA256[I] := SHA256_H0[I] xor LoadLE32(Block, 4 * I);
  FBlake2LastNode := Params.LastNode;
  if Params.Key <> nil then
  begin
    { the key fills a whole block, with zeros after it }
    KeyBlock := System.Copy(Params.Key);
    SetLength(KeyBlock, FBlockSize);
    FeedBlake2(KeyBlock);
  end;
end;

{ A block is compressed when more data follows it, as the last one needs
  the finalization flags }
procedure THashState.FeedBlake2(const Data: TByteArray);
var
  I, Take: Integer;
begin
  I := 0;
  while I < Length(Data) do
  begin
    { the block is full, and now it is known that more follows }
    if FBufLen = FBlockSize then
    begin
      Blake2Block(FBlockSize);
      FBufLen := 0;
    end;
    Take := FBlockSize - FBufLen;
    if Take > Length(Data) - I then
      Take := Length(Data) - I;
    Move(Data[I], FBuffer[FBufLen], Take);
    FBufLen := FBufLen + Take;
    I := I + Take;
  end;
end;

{$PUSH}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
{ The compression function over FBuffer; Count of its bytes are data.
  FTotal is the counter of bytes, with the key block. }
procedure THashState.Blake2Block(Count: Integer);
var
  M, V: array[0..15] of UInt64;
  M32, V32: array[0..15] of UInt32;
  Round, I, A, B, C, D: Integer;
begin
  { the counter must have the bytes of this block already }
  FTotal := FTotal + UInt64(Count);
  if FAlg = haBLAKE2b then
  begin
    { two halves of 32 bits make one word of 64 }
    for I := 0 to 15 do
      M[I] := UInt64(LoadLE32(FBuffer, 8 * I)) or
        (UInt64(LoadLE32(FBuffer, 8 * I + 4)) shl 32);
    { the first half is the state, the second half the constants }
    for I := 0 to 7 do
    begin
      V[I] := FSHA512[I];
      V[I + 8] := SHA512_H0[I];
    end;
    { the counter; its high 64 bits stay 0 }
    V[12] := V[12] xor FTotal;
    if FFinal then
    begin
      { this marks the last block }
      V[14] := not V[14];
      if FBlake2LastNode then
        V[15] := not V[15];
    end;
    { there are 12 rounds and 10 orders, so the first two come again }
    for Round := 0 to 11 do
      for I := 0 to 7 do
      begin
        A := BLAKE2_MIX[I, 0];
        B := BLAKE2_MIX[I, 1];
        C := BLAKE2_MIX[I, 2];
        D := BLAKE2_MIX[I, 3];
        V[A] := V[A] + V[B] + M[BLAKE2_SIGMA[Round mod 10, 2 * I]];
        V[D] := RotR64(V[D] xor V[A], 32);
        V[C] := V[C] + V[D];
        V[B] := RotR64(V[B] xor V[C], 24);
        V[A] := V[A] + V[B] + M[BLAKE2_SIGMA[Round mod 10, 2 * I + 1]];
        V[D] := RotR64(V[D] xor V[A], 16);
        V[C] := V[C] + V[D];
        V[B] := RotR64(V[B] xor V[C], 63);
      end;
    { both halves go into the new state }
    for I := 0 to 7 do
      FSHA512[I] := FSHA512[I] xor V[I] xor V[I + 8];
    Exit;
  end;
  { BLAKE2s: the same with words of 32 bits and 10 rounds }
  for I := 0 to 15 do
    M32[I] := LoadLE32(FBuffer, 4 * I);
  for I := 0 to 7 do
  begin
    V32[I] := FSHA256[I];
    V32[I + 8] := SHA256_H0[I];
  end;
  { here both halves of the counter are used }
  V32[12] := V32[12] xor UInt32(FTotal and $FFFFFFFF);
  V32[13] := V32[13] xor UInt32(FTotal shr 32);
  if FFinal then
  begin
    V32[14] := not V32[14];
    if FBlake2LastNode then
      V32[15] := not V32[15];
  end;
  for Round := 0 to 9 do
    for I := 0 to 7 do
    begin
      A := BLAKE2_MIX[I, 0];
      B := BLAKE2_MIX[I, 1];
      C := BLAKE2_MIX[I, 2];
      D := BLAKE2_MIX[I, 3];
      V32[A] := V32[A] + V32[B] + M32[BLAKE2_SIGMA[Round, 2 * I]];
      V32[D] := RotR32(V32[D] xor V32[A], 16);
      V32[C] := V32[C] + V32[D];
      V32[B] := RotR32(V32[B] xor V32[C], 12);
      V32[A] := V32[A] + V32[B] + M32[BLAKE2_SIGMA[Round, 2 * I + 1]];
      V32[D] := RotR32(V32[D] xor V32[A], 8);
      V32[C] := V32[C] + V32[D];
      V32[B] := RotR32(V32[B] xor V32[C], 7);
    end;
  for I := 0 to 7 do
    FSHA256[I] := FSHA256[I] xor V32[I] xor V32[I + 8];
end;
{$POP}

procedure THashState.KeccakPermute;
var
  Round, X, Y, I: Integer;
  C, D, B: array[0..24] of UInt64;
begin
  for Round := 0 to 23 do
  begin
    { theta: the parity of each column }
    for X := 0 to 4 do
      C[X] := FKeccak[X] xor FKeccak[X + 5] xor FKeccak[X + 10] xor
        FKeccak[X + 15] xor FKeccak[X + 20];
    for X := 0 to 4 do
      D[X] := C[(X + 4) mod 5] xor RotL64(C[(X + 1) mod 5], 1);
    for Y := 0 to 4 do
      for X := 0 to 4 do
        FKeccak[X + 5 * Y] := FKeccak[X + 5 * Y] xor D[X];
    { rho and pi: turn each lane and move it to its new place }
    for I := 0 to 24 do
      B[KECCAK_PI[I]] := RotL64(FKeccak[I], KECCAK_ROT[I]);
    { chi: mix each row, the only step that is not linear }
    for Y := 0 to 4 do
      for X := 0 to 4 do
        FKeccak[X + 5 * Y] := B[X + 5 * Y] xor
          ((not B[((X + 1) mod 5) + 5 * Y]) and B[((X + 2) mod 5) + 5 * Y]);
    { iota: the constant of the round goes into the first lane }
    FKeccak[0] := FKeccak[0] xor KECCAK_RC[Round];
  end;
end;

procedure THashState.FeedRaw(const Data: TByteArray);
var
  I, Take: Integer;
begin
  I := 0;
  while I < Length(Data) do
  begin
    Take := FBlockSize - FBufLen;
    if Take > Length(Data) - I then
      Take := Length(Data) - I;
    Move(Data[I], FBuffer[FBufLen], Take);
    FBufLen := FBufLen + Take;
    I := I + Take;
    { a full block is worked off at once }
    if FBufLen = FBlockSize then
    begin
      ProcessBlock;
      FBufLen := 0;
    end;
  end;
end;

procedure THashState.Sha3Absorb(const Data: TByteArray);
var
  I, Lane, Take: Integer;
begin
  I := 0;
  while I < Length(Data) do
  begin
    { a whole block can go in 8 bytes at a time }
    if (FKeccakPos = 0) and (Length(Data) - I >= FRate) then
    begin
      for Lane := 0 to (FRate div 8) - 1 do
        FKeccak[Lane] := FKeccak[Lane] xor LoadLE64From(Data, I + Lane * 8);
      KeccakPermute;
      I := I + FRate;
      Continue;
    end;
    Take := FRate - FKeccakPos;
    if Take > Length(Data) - I then
      Take := Length(Data) - I;
    while Take > 0 do
    begin
      { one byte, put into its place in the lane }
      FKeccak[FKeccakPos div 8] := FKeccak[FKeccakPos div 8] xor
        (UInt64(Data[I]) shl (8 * (FKeccakPos mod 8)));
      Inc(I);
      Inc(FKeccakPos);
      Dec(Take);
    end;
    if FKeccakPos = FRate then
    begin
      KeccakPermute;
      FKeccakPos := 0;
    end;
  end;
end;

function THashState.Sha3Squeeze(Len: Integer): TByteArray;
var
  I, Take, BytePos: Integer;
begin
  Result := nil;
  SetLength(Result, Len);
  I := 0;
  while I < Len do
  begin
    { all bytes of this state are given out, so make the next ones }
    if FKeccakPos >= FRate then
    begin
      KeccakPermute;
      FKeccakPos := 0;
    end;
    Take := FRate - FKeccakPos;
    if Take > Len - I then
      Take := Len - I;
    while Take > 0 do
    begin
      BytePos := FKeccakPos;
      Result[I] := Byte((FKeccak[BytePos div 8] shr (8 * (BytePos mod 8))) and $FF);
      Inc(I);
      Inc(FKeccakPos);
      Dec(Take);
    end;
  end;
end;

procedure THashState.Update(const Data: TByteArray);
begin
  if Length(Data) = 0 then
    Exit;
  if IsBlake2Alg(FAlg) then
  begin
    FeedBlake2(Data);
    Exit;
  end;
  { the total length is part of the padding }
  FTotal := FTotal + UInt64(Length(Data));
  if IsSha3Alg(FAlg) then
    Sha3Absorb(Data)
  else
    FeedRaw(Data);
end;

procedure THashState.Update(const S: string);
begin
  Update(StrToBytes(S));
end;

procedure THashState.FinalizeDigestInto(out OutDigest: TByteArray);
var
  Pad: TByteArray;
  LenBytes: array[0..15] of Byte;
  I, LenFieldSize, Target: Integer;
  BitLo, BitHi: UInt64;
  Suffix: Byte;
  Other: THashState;
begin
  OutDigest := nil;
  if FAlg = haMD5SHA1 then
  begin
    { they need their own padding, so take a copy for the first one }
    Other := Copy;
    Other.FAlg := haMD5;
    Other.FDigestSize := 16;
    Other.FinalizeDigestInto(OutDigest);
    Other.Free;
    FAlg := haSHA1;
    FDigestSize := 20;
    FinalizeDigestInto(Pad);
    SetLength(OutDigest, 36);
    Move(Pad[0], OutDigest[16], 20);
    Exit;
  end;
  if IsBlake2Alg(FAlg) then
  begin
    { no padding, only a mark on the last block and zeros up to its end }
    FFinal := True;
    for I := FBufLen to High(FBuffer) do
      FBuffer[I] := 0;
    Blake2Block(FBufLen);
    for I := 0 to 7 do
      if FAlg = haBLAKE2b then
      begin
        StoreLE32(FBuffer, 8 * I, UInt32(FSHA512[I] and $FFFFFFFF));
        StoreLE32(FBuffer, 8 * I + 4, UInt32(FSHA512[I] shr 32));
      end
      else
        StoreLE32(FBuffer, 4 * I, FSHA256[I]);
    SetLength(OutDigest, FDigestSize);
    Move(FBuffer[0], OutDigest[0], FDigestSize);
    Exit;
  end;
  if IsSha3Alg(FAlg) then
  begin
    { the bits after the message tell SHAKE and SHA-3 apart }
    if IsShakeAlg(FAlg) then
      Suffix := $1F
    else
      Suffix := $06;
    FKeccak[FKeccakPos div 8] := FKeccak[FKeccakPos div 8] xor
      (UInt64(Suffix) shl (8 * (FKeccakPos mod 8)));
    { the last bit of the padding stands at the end of the block }
    FKeccak[(FRate - 1) div 8] := FKeccak[(FRate - 1) div 8] xor
      (UInt64($80) shl (8 * ((FRate - 1) mod 8)));
    KeccakPermute;
    FKeccakPos := 0;
    FSqueezing := True;
    { SHAKE has no fixed length; the caller takes what it needs }
    if not IsShakeAlg(FAlg) then
      OutDigest := Sha3Squeeze(FDigestSize);
    Exit;
  end;
  { the 64-bit kinds keep the length in 16 bytes }
  if (FAlg = haSHA384) or (FAlg = haSHA512) or (FAlg = haSHA512_224) or
    (FAlg = haSHA512_256) then
    LenFieldSize := 16
  else
    LenFieldSize := 8;
  { the padding: a 1 bit, then zeros up to the place of the length }
  SetLength(Pad, 1);
  Pad[0] := $80;
  FeedRaw(Pad);
  Target := FBlockSize - LenFieldSize;
  while FBufLen <> Target do
  begin
    SetLength(Pad, 1);
    Pad[0] := 0;
    FeedRaw(Pad);
  end;
  { the length counts bits, not bytes }
  BitLo := FTotal shl 3;
  BitHi := FTotal shr 61;
  for I := 0 to 15 do
    LenBytes[I] := 0;
  if LenFieldSize = 8 then
  begin
    { these two store it with the low byte first }
    if (FAlg = haMD5) or (FAlg = haRIPEMD160) then
      for I := 0 to 7 do
        LenBytes[I] := Byte(BitLo shr (8 * I))
    else
      for I := 0 to 7 do
        LenBytes[I] := Byte(BitLo shr (56 - 8 * I));
    SetLength(Pad, 8);
    Move(LenBytes[0], Pad[0], 8);
  end
  else
  begin
    StoreBE64(LenBytes, 0, BitHi);
    StoreBE64(LenBytes, 8, BitLo);
    SetLength(Pad, 16);
    Move(LenBytes[0], Pad[0], 16);
  end;
  FeedRaw(Pad);
  { a shorter digest is the start of the full state }
  SetLength(OutDigest, FDigestSize);
  FillChar(FBuffer, SizeOf(FBuffer), 0);
  case FAlg of
    haMD5:
      for I := 0 to 3 do
        StoreLE32(FBuffer, I * 4, FMD5[I]);
    haSHA1:
      for I := 0 to 4 do
        StoreBE32(FBuffer, I * 4, FSHA1[I]);
    haRIPEMD160:
      for I := 0 to 4 do
        StoreLE32(FBuffer, I * 4, FSHA1[I]);
    haSHA224, haSHA256, haSM3:
      for I := 0 to 7 do
        StoreBE32(FBuffer, I * 4, FSHA256[I]);
  else
    for I := 0 to 7 do
      StoreBE64(FBuffer, I * 8, FSHA512[I]);
  end;
  Move(FBuffer[0], OutDigest[0], FDigestSize);
end;

function THashState.Digest: TByteArray;
var
  Snap: THashState;
begin
  if IsShakeAlg(FAlg) then
    raise EHashLibError.Create(
      'digest() missing required argument ''length'' (pos 1)');
  { work on a copy, so that more data can follow }
  Snap := Copy;
  Snap.FinalizeDigestInto(Result);
  Snap.Free;
end;

function THashState.DigestOfLength(Len: Integer): TByteArray;
var
  Snap: THashState;
begin
  if IsShakeAlg(FAlg) then
  begin
    if Len < 0 then
      raise EHashLibError.Create('length must be greater than 0');
    Snap := Copy;
    { no digest comes out of this for SHAKE; it only adds the padding }
    Snap.FinalizeDigestInto(Result);
    Result := Snap.Sha3Squeeze(Len);
    Snap.Free;
  end
  else
  begin
    if Len <> FDigestSize then
      raise EHashLibError.Create(
        'digest length must equal digest size (adaptation)');
    Result := Digest;
  end;
end;

function THashState.HexDigest: string;
begin
  Result := BytesToHex(Digest);
end;

function THashState.HexDigestOfLength(Len: Integer): string;
begin
  Result := BytesToHex(DigestOfLength(Len));
end;

function LowerAsciiName(const S: string): string;
var
  I: Integer;
  B: Byte;
begin
  Result := S;
  for I := 1 to Length(Result) do
  begin
    B := Byte(Ord(Result[I]));
    if (B >= Ord('A')) and (B <= Ord('Z')) then
      Result[I] := Chr(B + 32);
  end;
end;

{ the name as OpenSSL knows it: without regard to case, and with the
  numbers of the algorithms }
function OpensslAlg(const Name: string; out Alg: THashAlgorithm): Boolean;
begin
  Result := True;
  case LowerAsciiName(Name) of
    'md5', 'ssl3-md5', '1.2.840.113549.2.5': Alg := haMD5;
    'sha1', 'sha-1', 'ssl3-sha1', '1.3.14.3.2.26': Alg := haSHA1;
    'sha224', 'sha2-224', 'sha-224', '2.16.840.1.101.3.4.2.4':
      Alg := haSHA224;
    'sha256', 'sha2-256', 'sha-256', '2.16.840.1.101.3.4.2.1':
      Alg := haSHA256;
    'sha384', 'sha2-384', 'sha-384', '2.16.840.1.101.3.4.2.2':
      Alg := haSHA384;
    'sha512', 'sha2-512', 'sha-512', '2.16.840.1.101.3.4.2.3':
      Alg := haSHA512;
    'sha512-224', 'sha2-512/224', 'sha-512/224', '2.16.840.1.101.3.4.2.5':
      Alg := haSHA512_224;
    'sha512-256', 'sha2-512/256', 'sha-512/256', '2.16.840.1.101.3.4.2.6':
      Alg := haSHA512_256;
    'sha3-224', '2.16.840.1.101.3.4.2.7': Alg := haSHA3_224;
    'sha3-256', '2.16.840.1.101.3.4.2.8': Alg := haSHA3_256;
    'sha3-384', '2.16.840.1.101.3.4.2.9': Alg := haSHA3_384;
    'sha3-512', '2.16.840.1.101.3.4.2.10': Alg := haSHA3_512;
    'shake128', 'shake-128', '2.16.840.1.101.3.4.2.11': Alg := haShake128;
    'shake256', 'shake-256', '2.16.840.1.101.3.4.2.12': Alg := haShake256;
    'blake2b512', 'blake2b-512', '1.3.6.1.4.1.1722.12.2.1.16':
      Alg := haBLAKE2b;
    'blake2s256', 'blake2s-256', '1.3.6.1.4.1.1722.12.2.2.8':
      Alg := haBLAKE2s;
    'ripemd160', 'ripemd-160', 'ripemd', 'rmd160', '1.3.36.3.2.1':
      Alg := haRIPEMD160;
    'sm3', '1.2.156.10197.1.401': Alg := haSM3;
    'md5-sha1': Alg := haMD5SHA1;
  else
    Alg := haMD5;
    Result := False;
  end;
end;

function HashAlgFromName(const Name: string): THashAlgorithm;
begin
  { the names that only Python has are written exactly so }
  case Name of
    'sha512_224', 'SHA512_224': Result := haSHA512_224;
    'sha512_256', 'SHA512_256': Result := haSHA512_256;
    'sha3_224': Result := haSHA3_224;
    'sha3_256': Result := haSHA3_256;
    'sha3_384': Result := haSHA3_384;
    'sha3_512': Result := haSHA3_512;
    'shake_128': Result := haShake128;
    'shake_256': Result := haShake256;
    'blake2b': Result := haBLAKE2b;
    'blake2s': Result := haBLAKE2s;
  else
    if not OpensslAlg(Name, Result) then
      { DOWNPORT: raise -> error code }
      raise EHashLibError.Create('unsupported hash type ' + Name);
  end;
end;

function MakeHash(Alg: THashAlgorithm; const Data: TByteArray;
  HasData: Boolean): THashState;
begin
  Result := THashState.Create(Alg);
  if HasData then
    Result.Update(Data);
end;

function HashNew(const Name: string): THashState;
begin
  Result := THashState.Create(HashAlgFromName(Name));
end;

function HashNew(const Name: string; const Data: TByteArray): THashState;
begin
  Result := MakeHash(HashAlgFromName(Name), Data, True);
end;

function Md5(const Data: TByteArray): THashState;
begin Result := MakeHash(haMD5, Data, True); end;
function Sha1(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA1, Data, True); end;
function Sha224(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA224, Data, True); end;
function Sha256(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA256, Data, True); end;
function Sha384(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA384, Data, True); end;
function Sha512(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA512, Data, True); end;
function Sha512_224(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA512_224, Data, True); end;
function Sha512_256(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA512_256, Data, True); end;
function Sha3_224(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA3_224, Data, True); end;
function Sha3_256(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA3_256, Data, True); end;
function Sha3_384(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA3_384, Data, True); end;
function Sha3_512(const Data: TByteArray): THashState;
begin Result := MakeHash(haSHA3_512, Data, True); end;
function Shake128(const Data: TByteArray): THashState;
begin Result := MakeHash(haShake128, Data, True); end;
function Blake2Params(DigestSize: Integer): TBlake2Params;
begin
  Result := Default(TBlake2Params);
  Result.DigestSize := DigestSize;
  { 1 and 1: a digest without a tree }
  Result.Fanout := 1;
  Result.Depth := 1;
end;

function MakeBlake2(Alg: THashAlgorithm; const Data: TByteArray;
  const Params: TBlake2Params): THashState;
begin
  Result := THashState.CreateBlake2(Alg, Params);
  Result.Update(Data);
end;

function Blake2b(const Data: TByteArray): THashState;
begin Result := MakeHash(haBLAKE2b, Data, True); end;
function Blake2b(const Data: TByteArray;
  const Params: TBlake2Params): THashState;
begin Result := MakeBlake2(haBLAKE2b, Data, Params); end;
function Blake2s(const Data: TByteArray): THashState;
begin Result := MakeHash(haBLAKE2s, Data, True); end;
function Blake2s(const Data: TByteArray;
  const Params: TBlake2Params): THashState;
begin Result := MakeBlake2(haBLAKE2s, Data, Params); end;
function Shake256(const Data: TByteArray): THashState;
begin Result := MakeHash(haShake256, Data, True); end;

function Ripemd160(const Data: TByteArray): THashState;
begin
  Result := MakeHash(haRIPEMD160, Data, True);
end;

function Sm3(const Data: TByteArray): THashState;
begin
  Result := MakeHash(haSM3, Data, True);
end;

function AlgorithmsGuaranteed: TStringArray;
begin
  Result := TStringArray.Create('md5', 'sha1', 'sha224', 'sha256', 'sha384',
    'sha512', 'sha3_224', 'sha3_256', 'sha3_384', 'sha3_512', 'shake_128',
    'shake_256', 'blake2b', 'blake2s');
end;

function AlgorithmsAvailable: TStringArray;
var
  N: Integer;
begin
  Result := AlgorithmsGuaranteed;
  N := Length(Result);
  SetLength(Result, N + 5);
  Result[N] := 'sha512_224';
  Result[N + 1] := 'sha512_256';
  Result[N + 2] := 'ripemd160';
  Result[N + 3] := 'sm3';
  Result[N + 4] := 'md5-sha1';
end;

{ ---- hmac ---- }

constructor THmac.Create(const Key: TByteArray; Alg: THashAlgorithm);
begin
  inherited Create;
  if IsShakeAlg(Alg) then
    { OpenSSL refuses it, but does not say why }
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create('no reason supplied');
  FInner := THashState.Create(Alg);
  FOuter := THashState.Create(Alg);
  SetKey(Key);
end;

constructor THmac.CreateWith(const Key: TByteArray; Factory: THashFactory);
begin
  inherited Create;
  FInner := Factory(nil);
  FOuter := Factory(nil);
  if IsShakeAlg(FInner.Algorithm) then
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create('no reason supplied');
  SetKey(Key);
end;

{ both new hash objects get their form of the key }
procedure THmac.SetKey(const Key: TByteArray);
var
  K, Block: TByteArray;
  I: Integer;
  Tmp: THashState;
begin
  K := System.Copy(Key);
  { a key longer than a block is replaced by its digest }
  if Length(K) > FInner.BlockSize then
  begin
    Tmp := FInner.Copy;
    Tmp.Update(K);
    K := Tmp.Digest;
    Tmp.Free;
  end;
  { a shorter one is filled up with zeros }
  SetLength(K, FInner.BlockSize);
  Block := nil;
  SetLength(Block, Length(K));
  for I := 0 to High(K) do
    Block[I] := K[I] xor $36;
  FInner.Update(Block);
  for I := 0 to High(K) do
    Block[I] := K[I] xor $5C;
  FOuter.Update(Block);
end;

constructor THmac.CreateCopy(const Source: THmac);
begin
  inherited Create;
  FInner := Source.FInner.Copy;
  FOuter := Source.FOuter.Copy;
end;

destructor THmac.Destroy;
begin
  FInner.Free;
  FOuter.Free;
  inherited Destroy;
end;

function THmac.Copy: THmac;
begin
  Result := THmac.CreateCopy(Self);
end;

function THmac.GetAlg: THashAlgorithm;
begin
  Result := FInner.Algorithm;
end;

function THmac.GetBlockSize: Integer;
begin
  Result := FInner.BlockSize;
end;

function THmac.GetDigestSize: Integer;
begin
  Result := FInner.DigestSize;
end;

function THmac.GetName: string;
begin
  Result := 'hmac-' + FInner.AlgorithmName;
end;

procedure THmac.Update(const Data: TByteArray);
begin
  FInner.Update(Data);
end;

procedure THmac.Update(const S: string);
begin
  FInner.Update(S);
end;

function THmac.Digest: TByteArray;
var
  InnerDigest: TByteArray;
  Outer: THashState;
begin
  { the inner digest is hashed once more, after the outer key }
  InnerDigest := FInner.Digest;
  Outer := FOuter.Copy;
  Outer.Update(InnerDigest);
  Result := Outer.Digest;
  Outer.Free;
end;

function THmac.HexDigest: string;
begin
  Result := BytesToHex(Digest);
end;

function HmacNew(const Key, Msg: TByteArray;
  const DigestMod: string): THmac;
begin
  if DigestMod = '' then
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create(
      'Missing required argument ''digestmod''.');
  Result := THmac.Create(Key, HashAlgFromName(DigestMod));
  Result.Update(Msg);
end;

function HmacNew(const Key, Msg: TByteArray;
  DigestMod: THashFactory): THmac;
begin
  Result := THmac.CreateWith(Key, DigestMod);
  Result.Update(Msg);
end;

function HmacDigest(const Key, Msg: TByteArray;
  Alg: THashAlgorithm): TByteArray;
var
  H: THmac;
begin
  H := THmac.Create(Key, Alg);
  H.Update(Msg);
  Result := H.Digest;
  H.Free;
end;

function HmacDigest(const Key, Msg: TByteArray;
  const DigestName: string): TByteArray;
begin
  Result := HmacDigest(Key, Msg, HashAlgFromName(DigestName));
end;

function CompareDigest(const A, B: TByteArray): Boolean;
var
  I, MaxLen: Integer;
  Acc: Byte;
begin
  MaxLen := Length(A);
  if Length(B) > MaxLen then
    MaxLen := Length(B);
  { look at every byte and never stop early, so time tells nothing }
  Acc := 0;
  if Length(A) <> Length(B) then
    Acc := 1;
  for I := 0 to MaxLen - 1 do
  begin
    if (I < Length(A)) and (I < Length(B)) then
      Acc := Acc or (A[I] xor B[I])
    else
      { count bytes that only one of them has as different }
      Acc := Acc or 1;
  end;
  Result := Acc = 0;
end;

function CompareDigest(const A, B: string): Boolean;
begin
  Result := CompareDigest(StrToBytes(A), StrToBytes(B));
end;

{ ---- PBKDF2 / scrypt ---- }

function Pbkdf2Hmac(const HashName: string; const Password, Salt: TByteArray;
  Iterations: Integer; DkLen: Integer = -1): TByteArray;
var
  Alg: THashAlgorithm;
  HLen, BlockCount, BlockIndex, I, J, OutLen: Integer;
  U, T, IdxBytes: TByteArray;
  Start, H: THmac;
  Block: Integer;
begin
  Alg := HashAlgFromName(HashName);
  if Iterations < 1 then
    raise EHashLibError.Create('iteration value must be greater than 0.');
  AlgInfo(Alg, Block, HLen);
  if DkLen < 0 then
    DkLen := HLen;
  if DkLen = 0 then
    raise EHashLibError.Create('key length must be greater than 0.');
  if IsShakeAlg(Alg) then
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create('[Provider routines] xof digests not allowed');
  Result := nil;
  { every round starts with this key, so work it in only once }
  Start := THmac.Create(Password, Alg);
  { round up to whole blocks }
  BlockCount := (DkLen + HLen - 1) div HLen;
  for BlockIndex := 1 to BlockCount do
  begin
    { the number of the block, high byte first }
    SetLength(IdxBytes, 4);
    IdxBytes[0] := Byte((BlockIndex shr 24) and $FF);
    IdxBytes[1] := Byte((BlockIndex shr 16) and $FF);
    IdxBytes[2] := Byte((BlockIndex shr 8) and $FF);
    IdxBytes[3] := Byte(BlockIndex and $FF);
    { the first round hashes the salt and the number }
    H := Start.Copy;
    H.Update(Salt);
    H.Update(IdxBytes);
    U := H.Digest;
    T := System.Copy(U);
    H.Free;
    for J := 2 to Iterations do
    begin
      { the others hash the result of the one before }
      H := Start.Copy;
      H.Update(U);
      U := H.Digest;
      H.Free;
      for I := 0 to High(T) do
        T[I] := T[I] xor U[I];
    end;
    OutLen := Length(Result);
    SetLength(Result, OutLen + HLen);
    Move(T[0], Result[OutLen], HLen);
  end;
  Start.Free;
  { drop what is over }
  SetLength(Result, DkLen);
end;

type
  TSalsaBlock = array[0..15] of UInt32;

{ the sums must be able to go over 32 bits }
{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
procedure SalsaQuarter(var X: TSalsaBlock; A, B, C, D: Integer);
begin
  X[B] := X[B] xor RotL32(X[A] + X[D], 7);
  X[C] := X[C] xor RotL32(X[B] + X[A], 9);
  X[D] := X[D] xor RotL32(X[C] + X[B], 13);
  X[A] := X[A] xor RotL32(X[D] + X[C], 18);
end;

procedure Salsa20_8(var X: TSalsaBlock);
var
  Orig: TSalsaBlock;
  R, I: Integer;
begin
  Orig := X;
  { four double rounds, first the columns and then the rows }
  for R := 1 to 4 do
  begin
    SalsaQuarter(X, 0, 4, 8, 12);
    SalsaQuarter(X, 5, 9, 13, 1);
    SalsaQuarter(X, 10, 14, 2, 6);
    SalsaQuarter(X, 15, 3, 7, 11);
    SalsaQuarter(X, 0, 1, 2, 3);
    SalsaQuarter(X, 5, 6, 7, 4);
    SalsaQuarter(X, 10, 11, 8, 9);
    SalsaQuarter(X, 15, 12, 13, 14);
  end;
  { the input is added, so that it cannot be computed backwards }
  for I := 0 to 15 do
    X[I] := X[I] + Orig[I];
end;
{$OVERFLOWCHECKS ON}{$RANGECHECKS ON}

function LoadLE32At(const B: TByteArray; Off: Integer): UInt32;
begin
  Result := UInt32(B[Off]) or (UInt32(B[Off + 1]) shl 8) or
    (UInt32(B[Off + 2]) shl 16) or (UInt32(B[Off + 3]) shl 24);
end;

procedure StoreLE32At(var B: TByteArray; Off: Integer; V: UInt32);
begin
  B[Off] := Byte(V);
  B[Off + 1] := Byte(V shr 8);
  B[Off + 2] := Byte(V shr 16);
  B[Off + 3] := Byte(V shr 24);
end;

procedure ScryptBlockMix(const B: TByteArray; R: Integer;
  out OutB: TByteArray);
var
  X: TSalsaBlock;
  Y: TByteArray;
  I, J, K: Integer;
begin
  { start with the last block }
  for J := 0 to 15 do
    X[J] := LoadLE32At(B, (2 * R - 1) * 64 + J * 4);
  SetLength(Y, 128 * R);
  for I := 0 to 2 * R - 1 do
  begin
    for J := 0 to 15 do
      X[J] := X[J] xor LoadLE32At(B, I * 64 + J * 4);
    Salsa20_8(X);
    for J := 0 to 15 do
      StoreLE32At(Y, I * 64 + J * 4, X[J]);
  end;
  SetLength(OutB, 128 * R);
  { the even blocks go to the first half, the odd ones to the second }
  K := 0;
  for I := 0 to R - 1 do
  begin
    Move(Y[I * 128], OutB[K], 64);
    K := K + 64;
  end;
  for I := 0 to R - 1 do
  begin
    Move(Y[I * 128 + 64], OutB[K], 64);
    K := K + 64;
  end;
end;

function ScryptIntegerify(const B: TByteArray; R: Integer): UInt64;
var
  Off: Integer;
begin
  { the start of the last block tells the number }
  Off := (2 * R - 1) * 64;
  Result := UInt64(LoadLE32At(B, Off)) or
    (UInt64(LoadLE32At(B, Off + 4)) shl 32);
end;

procedure ScryptROMix(var B: TByteArray; N, R: Integer);
var
  V: array of TByteArray;
  X, Tmp: TByteArray;
  I, J, K: Integer;
begin
  { this table is what makes scrypt need so much memory }
  SetLength(V, N);
  X := B;
  for I := 0 to N - 1 do
  begin
    V[I] := System.Copy(X);
    ScryptBlockMix(X, R, Tmp);
    X := Tmp;
  end;
  { now read it in an order that depends on the data }
  for I := 0 to N - 1 do
  begin
    J := Integer(ScryptIntegerify(X, R) mod UInt64(N));
    for K := 0 to High(X) do
      X[K] := X[K] xor V[J][K];
    ScryptBlockMix(X, R, Tmp);
    X := Tmp;
  end;
  B := X;
end;

{ the checks of EVP_PBE_scrypt: False if this needs too much memory }
function ScryptFits(N, R, P: UInt64; MaxMem: UInt64): Boolean;
begin
  { OpenSSL: not more than 2^30 - 1 blocks }
  if P > ((UInt64(1) shl 30) - 1) div R then
    Exit(False);
  { N must be smaller than 2^(16 * R) }
  if (R < 4) and (N >= UInt64(1) shl (16 * R)) then
    Exit(False);
  { the lanes, the table and two blocks to work with }
  Result := P * 128 * R + 128 * R * (N + 2) <= MaxMem;
end;

function Scrypt(const Password, Salt: TByteArray;
  N, R, P: Integer; DkLen: Integer = 64;
  MaxMem: Int64 = 0): TByteArray;
var
  B, Chunk: TByteArray;
  I: Integer;

  procedure CheckUnsigned(Value: Integer; const Name: string);
  begin
    if Value < 0 then
      { DOWNPORT: raise -> error code }
      raise EHashLibError.Create(Name +
        ' is required and must be an unsigned int');
  end;

begin
  CheckUnsigned(N, 'n');
  { a power of 2 has only one bit set }
  if (N <= 1) or ((N and (N - 1)) <> 0) then
    raise EHashLibError.Create('n must be a power of 2.');
  CheckUnsigned(R, 'r');
  CheckUnsigned(P, 'p');
  if (MaxMem < 0) or (MaxMem > MaxInt) then
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create(
      'maxmem must be positive and smaller than 2147483647');
  if DkLen <= 0 then
    raise EHashLibError.Create(
      'dklen must be greater than 0 and smaller than 2147483647');
  if (R < 1) or (P < 1) then
    raise EHashLibError.Create(
      'Invalid parameter combination for n, r, p, maxmem.');
  { SCRYPT_MAX_MEM }
  if MaxMem = 0 then
    MaxMem := 1024 * 1024 * 32;
  if not ScryptFits(N, R, P, MaxMem) then
    { DOWNPORT: raise -> error code }
    raise EHashLibError.Create(
      '[digital envelope routines] memory limit exceeded');
  { one block for each of the P lanes }
  B := Pbkdf2Hmac('sha256', Password, Salt, 1, P * 128 * R);
  for I := 0 to P - 1 do
  begin
    SetLength(Chunk, 128 * R);
    Move(B[I * 128 * R], Chunk[0], 128 * R);
    ScryptROMix(Chunk, N, R);
    Move(Chunk[0], B[I * 128 * R], 128 * R);
  end;
  { the mixed blocks are the salt for the final key }
  Result := Pbkdf2Hmac('sha256', Password, B, 1, DkLen);
end;

function FileDigest(Stream: TStream; const Name: string): THashState;
var
  Chunk: TByteArray;
  N: LongInt;
begin
  Result := HashNew(Name);
  Chunk := nil;
  repeat
    { read in parts, so that a large file does not have to fit into memory }
    SetLength(Chunk, 262144);
    N := Stream.Read(Chunk[0], Length(Chunk));
    if N > 0 then
    begin
      SetLength(Chunk, N);
      Result.Update(Chunk);
    end;
  until N <= 0;
end;

function FileDigestStream(var S: TByteStream; Alg: THashAlgorithm): TByteArray;
var
  H: THashState;
  Chunk: TByteArray;
  N: Integer;
begin
  H := THashState.Create(Alg);
  repeat
    { read in parts, so that a large file does not have to fit into memory }
    N := StreamRead(S, 8192, Chunk);
    if N > 0 then
      H.Update(Chunk);
  until N = 0;
  Result := H.Digest;
  H.Free;
end;

end.
