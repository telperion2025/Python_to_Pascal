program test_HashLib;

{ Console test runner for HashLib. Expected values from real
  CPython 3.12 hashlib/hmac output on 2026-12-11 (boundary-length
  messages, update-split streaming properties, RFC 4231-style
  HMAC cases, RFC 6070 PBKDF2 vectors, RFC 7914 scrypt vectors).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, HashLib, StreamX;

var
  EMsg: string;
  Caught: Boolean;
  BA2: TByteArray;
  MillionA: TByteArray;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function PatternBytes(N: Integer): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := Byte((I * 31 + 7) and $FF);
end;

{$I blake2_goldens.inc}
{$I hashlib_goldens.inc}

{ Digests, updates in pieces and errors recorded from CPython by
  src/blake2_goldens.py }
procedure TestBlake2;
var
  G: TBlake2Golden;
  P: TBlake2Params;
  St, Other: THashState;
  Alg: THashAlgorithm;
  Got, Data: string;
  Cut: Integer;
  Mac: THmac;
begin
  for G in BLAKE2_GOLDENS do
  begin
    if G.Name = 'blake2b' then
      Alg := haBLAKE2b
    else
      Alg := haBLAKE2s;
    P := HashLib.Blake2Params(G.DigestSize);
    P.Key := HashLib.StrToBytes(G.Key);
    P.Salt := HashLib.StrToBytes(G.Salt);
    P.Person := HashLib.StrToBytes(G.Person);
    P.Fanout := G.Fanout;
    P.Depth := G.Depth;
    P.LeafSize := G.LeafSize;
    P.NodeOffset := G.NodeOffset;
    P.NodeDepth := G.NodeDepth;
    P.InnerSize := G.InnerSize;
    P.LastNode := G.LastNode;
    Data := BytesToHex(PatternBytes(G.Count div 2 + 1));
    SetLength(Data, G.Count);
    try
      St := THashState.CreateBlake2(Alg, P);
      Cut := G.Count div 3;
      St.Update(Copy(Data, 1, Cut));
      Other := St.Copy;
      St.HexDigest;
      St.Update(Copy(Data, Cut + 1, MaxInt));
      Got := St.HexDigest;
      Other.Update(Copy(Data, Cut + 1, MaxInt));
      CheckStr(Got, Other.HexDigest, 'the copy of a blake2 state');
      CheckInt(Length(Got) div 2, St.DigestSize, 'blake2 digest size');
      CheckStr(G.Name, St.AlgorithmName, 'blake2 name');
      Other.Free;
      St.Free;
    except
      on E: EHashLibError do
        Got := E.Message;
    end;
    CheckStr(G.Expected, Got, Format('%s of %d bytes', [G.Name, G.Count]));
  end;
  Data := BytesToHex(PatternBytes(500));
  CheckStr(BLAKE2_NEW, HashLib.HashNew('blake2b',
    HashLib.StrToBytes(Data)).HexDigest, 'new(blake2b)');
  Mac := THmac.Create(HashLib.StrToBytes('key'), haBLAKE2s);
  Mac.Update(Data);
  CheckStr(BLAKE2_HMAC, Mac.HexDigest, 'hmac with blake2s');
  Mac.Free;
end;

function BA(const V: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V));
  for I := 0 to High(V) do
    Result[I] := V[I];
end;

function HexOf(H: THashState): string;
begin
  Result := H.HexDigest;
  H.Free;
end;

function HexOfLength(H: THashState; Len: Integer): string;
begin
  Result := H.HexDigestOfLength(Len);
  H.Free;
end;

function THmacHex(const Key, Msg: TByteArray; Alg: THashAlgorithm): string;
var
  H: THmac;
begin
  H := THmac.Create(Key, Alg);
  H.Update(Msg);
  Result := H.HexDigest;
  H.Free;
end;

procedure CheckSplit(Alg: THashAlgorithm; const Data: TByteArray;
  const Label_: string);
var
  OneShot, Split: THashState;
  Cut, I: Integer;
  Head, Tail: TByteArray;
begin
  OneShot := THashState.Create(Alg);
  OneShot.Update(Data);
  Split := THashState.Create(Alg);
  for Cut := 0 to Length(Data) do
  begin
    SetLength(Head, Cut);
    SetLength(Tail, Length(Data) - Cut);
    for I := 0 to Cut - 1 do
      Head[I] := Data[I];
    for I := 0 to Length(Data) - Cut - 1 do
      Tail[I] := Data[Cut + I];
    Split.Free;
    Split := THashState.Create(Alg);
    Split.Update(Head);
    Split.Update(Tail);
    CheckStr(OneShot.HexDigest, Split.HexDigest,
      Label_ + ' split at ' + IntToStr(Cut) + ' golden');
  end;
  OneShot.Free;
  Split.Free;
end;

var
  St: THashState;
  FS: TByteStream;
  ShortData: TByteArray;
  CopyState: THashState;
  I2: Integer;

{ the bytes of hexadecimal digits }
function FromHex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function SplitBars(const S: string): TStringArray;
var
  Rest: string;
  P: Integer;
begin
  Result := nil;
  Rest := S + '|';
  while Rest <> '' do
  begin
    P := Pos('|', Rest);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(Rest, 1, P - 1);
    Delete(Rest, 1, P);
  end;
end;

{ the names in the order of their characters }
function Sorted(const Names: TStringArray): string;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  L.UseLocale := False;
  L.CaseSensitive := True;
  for I := 0 to High(Names) do
    L.Add(Names[I]);
  L.Sort;
  Result := '';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + L[I];
  end;
  L.Free;
end;

{ one case of CPython; F has the kind, the arguments and the result }
function Answer(const F: TStringArray): string;
var
  H: THashState;
  M: THmac;
begin
  H := nil;
  M := nil;
  Result := '';
  try
    try
      case F[0] of
        'name':
        begin
          H := HashLib.HashNew(F[1]);
          Result := Format('%s %d %d', [H.AlgorithmName, H.DigestSize,
            H.BlockSize]);
        end;
        'hash':
        begin
          H := HashLib.HashNew(F[1], FromHex(F[2]));
          Result := H.HexDigest;
        end;
        'hmac':
        begin
          M := HashLib.HmacNew(FromHex(F[2]), FromHex(F[3]), F[1]);
          Result := Format('%s %d %d %s', [M.Name, M.DigestSize, M.BlockSize,
            M.HexDigest]);
          CheckStr(M.HexDigest, HashLib.BytesToHex(HashLib.HmacDigest(
            FromHex(F[2]), FromHex(F[3]), F[1])), 'hmac.digest ' + F[1]);
        end;
        'pbkdf2':
          Result := HashLib.BytesToHex(HashLib.Pbkdf2Hmac(F[1],
            FromHex(F[2]), FromHex(F[3]), StrToInt(F[4]), StrToInt(F[5])));
        'scrypt':
          Result := HashLib.BytesToHex(HashLib.Scrypt(
            HashLib.StrToBytes('password'), HashLib.StrToBytes('NaCl'),
            StrToInt(F[1]), StrToInt(F[2]), StrToInt(F[3]), StrToInt(F[5]),
            StrToInt64(F[4])));
        'available':
          Result := Sorted(HashLib.AlgorithmsAvailable);
        'guaranteed':
          Result := Sorted(HashLib.AlgorithmsGuaranteed);
      end;
    except
      on E: EHashLibError do
        Result := '!' + E.Message;
    end;
  finally
    H.Free;
    M.Free;
  end;
end;

procedure TestCases;
var
  I: Integer;
  F: TStringArray;
begin
  for I := 0 to High(cHashCases) do
  begin
    F := SplitBars(cHashCases[I]);
    CheckStr(F[High(F)], Answer(F), Copy(cHashCases[I], 1, 60));
  end;
end;

function ShortBlake2b(const Data: TByteArray): THashState;
begin
  Result := HashLib.Blake2b(Data, HashLib.Blake2Params(20));
end;

procedure TestNewDigests;
var
  Key: TByteArray;
  M, Other: THmac;
  H: THashState;
  S: TStringStream;
begin
  CheckSplit(haRIPEMD160, PatternBytes(200), 'ripemd160 stream');
  CheckSplit(haSM3, PatternBytes(200), 'sm3 stream');
  CheckSplit(haMD5SHA1, PatternBytes(200), 'md5-sha1 stream');
  Key := HashLib.StrToBytes(StringOfChar('k', 200));
  M := HashLib.HmacNew(Key, HashLib.StrToBytes('m'), @ShortBlake2b);
  CheckStr('hmac-blake2b', M.Name, 'name of an hmac');
  CheckStr('71314b3d5e694056fdaab761f2bb0a20b8b18ea3', M.HexDigest,
    'hmac with a hash of the program');
  { a copy goes on by itself }
  Other := M.Copy;
  Other.Update('x');
  Check(Other.HexDigest <> M.HexDigest, 'copy of an hmac');
  CheckStr('71314b3d5e694056fdaab761f2bb0a20b8b18ea3', M.HexDigest,
    'the first one is as before');
  Other.Free;
  M.Free;
  S := TStringStream.Create('abc');
  H := HashLib.FileDigest(S, 'rmd160');
  CheckStr('8eb208f7e05d987a9b044a8e98c6b087f15a0bfc', H.HexDigest,
    'file_digest');
  H.Free;
  S.Free;
end;

begin
  SetLength(BA2, 1);
  BA2[0] := 112;
  MillionA := StrToBytes(StringOfChar('a', 1000000));

  CheckStr('d41d8cd98f00b204e9800998ecf8427e', HexOf(Md5(PatternBytes(0))), 'md5 len0 golden');
  CheckStr('89e74e640b8c46257a29de0616794d5d', HexOf(Md5(PatternBytes(1))), 'md5 len1 golden');
  CheckStr('c9e512626618c9980ef21a96597af94c', HexOf(Md5(PatternBytes(55))), 'md5 len55 golden');
  CheckStr('ecde7caa08e9f5657c863df107cac60a', HexOf(Md5(PatternBytes(56))), 'md5 len56 golden');
  CheckStr('2f0301069e1c40af7f6c8f843b1b13f2', HexOf(Md5(PatternBytes(63))), 'md5 len63 golden');
  CheckStr('b6bf87c24b1bc334e2541387a92b981b', HexOf(Md5(PatternBytes(64))), 'md5 len64 golden');
  CheckStr('f168246f08b6134d66bd2a10343fa9f1', HexOf(Md5(PatternBytes(65))), 'md5 len65 golden');
  CheckStr('e145219ba825c566b3905b008ac4c378', HexOf(Md5(PatternBytes(111))), 'md5 len111 golden');
  CheckStr('78e1458b5371b996a9d07fec4f8edd17', HexOf(Md5(PatternBytes(112))), 'md5 len112 golden');
  CheckStr('27670172396247fa5f68637f13f8933d', HexOf(Md5(PatternBytes(127))), 'md5 len127 golden');
  CheckStr('3e85b70ffc8df5c735ecf2a8f14f1bee', HexOf(Md5(PatternBytes(128))), 'md5 len128 golden');
  CheckStr('e45ecac9930fe93de302f98ba673ba36', HexOf(Md5(PatternBytes(129))), 'md5 len129 golden');
  CheckStr('2b1e78d5765de9e10495a01412a1cf22', HexOf(Md5(PatternBytes(1000))), 'md5 len1000 golden');
  CheckStr('da39a3ee5e6b4b0d3255bfef95601890afd80709', HexOf(Sha1(PatternBytes(0))), 'sha1 len0 golden');
  CheckStr('5d1be7e9dda1ee8896be5b7e34a85ee16452a7b4', HexOf(Sha1(PatternBytes(1))), 'sha1 len1 golden');
  CheckStr('749bbefb28edc4638b28b2b9a9e03ab9a4032b90', HexOf(Sha1(PatternBytes(55))), 'sha1 len55 golden');
  CheckStr('a5b6e9c29d201c774753ff8e7fb64931656f5e63', HexOf(Sha1(PatternBytes(56))), 'sha1 len56 golden');
  CheckStr('d1a454409359fc372b4d22b3cea6488d6ba1be00', HexOf(Sha1(PatternBytes(63))), 'sha1 len63 golden');
  CheckStr('39a0d8b645ad85f1f976731ed112ac9455e28b78', HexOf(Sha1(PatternBytes(64))), 'sha1 len64 golden');
  CheckStr('d0c96e18890114a14716e9686528d2e3fdba8d9e', HexOf(Sha1(PatternBytes(65))), 'sha1 len65 golden');
  CheckStr('b7b42d19ae6be209c36efe0c5dfe5bde4d306c43', HexOf(Sha1(PatternBytes(111))), 'sha1 len111 golden');
  CheckStr('11e920cd4ed45c60c05a916e48a942f9e39c770b', HexOf(Sha1(PatternBytes(112))), 'sha1 len112 golden');
  CheckStr('bebc42d2d3d1e5fb8ad8895c2dcef2d68a6c279a', HexOf(Sha1(PatternBytes(127))), 'sha1 len127 golden');
  CheckStr('0060f2a7e34b6e4d459f560197ef93243732a400', HexOf(Sha1(PatternBytes(128))), 'sha1 len128 golden');
  CheckStr('3a16082d1bf09b604907ec6908b9893ca3e937c0', HexOf(Sha1(PatternBytes(129))), 'sha1 len129 golden');
  CheckStr('414475341017ec91703435a6f290324818f983e9', HexOf(Sha1(PatternBytes(1000))), 'sha1 len1000 golden');
  CheckStr('d14a028c2a3a2bc9476102bb288234c415a2b01f828ea62ac5b3e42f', HexOf(Sha224(PatternBytes(0))), 'sha224 len0 golden');
  CheckStr('00ecd5f138422b8ad74c9799fd826c531bad2fcabc7450bee2aa8c2a', HexOf(Sha224(PatternBytes(1))), 'sha224 len1 golden');
  CheckStr('c0c292e161a463ae5b77f08438f45cc0b34c0fa8e2fe0c6a8ddce7f5', HexOf(Sha224(PatternBytes(55))), 'sha224 len55 golden');
  CheckStr('ad0e4dae43e8b3bbcb2755e9bb1ef283a363a8155ff2531ef38c83d7', HexOf(Sha224(PatternBytes(56))), 'sha224 len56 golden');
  CheckStr('c6ba0426bcdb6fc8de3db3147ae140e48c003ddae8898acc1af67e81', HexOf(Sha224(PatternBytes(63))), 'sha224 len63 golden');
  CheckStr('0d8dc940d62a2c2926eb2602fec283d0e12a9cf9fac0db61a466a550', HexOf(Sha224(PatternBytes(64))), 'sha224 len64 golden');
  CheckStr('136e6cc78e857fdd1fa55c9e2fd6dec806e80ee988cccf7d80631b1d', HexOf(Sha224(PatternBytes(65))), 'sha224 len65 golden');
  CheckStr('bd77a578b768a5cd8740e942c78d7f689a205b1bc769e7d94a0d4514', HexOf(Sha224(PatternBytes(111))), 'sha224 len111 golden');
  CheckStr('6a75a74219b35407c057465d08d57c222454878a34edd3dccd616578', HexOf(Sha224(PatternBytes(112))), 'sha224 len112 golden');
  CheckStr('99962c7ff8b4bd587556cd580ed2ed51549ed3300c9c36ab980682df', HexOf(Sha224(PatternBytes(127))), 'sha224 len127 golden');
  CheckStr('65d5a809d2ab2fde48a321060b4eb97d28fc6700df36dcf5c5db18b2', HexOf(Sha224(PatternBytes(128))), 'sha224 len128 golden');
  CheckStr('1d0a8cb4de859567156da4db3b70e16534409db9ab790899cdc26252', HexOf(Sha224(PatternBytes(129))), 'sha224 len129 golden');
  CheckStr('2dc7f66b50af36588ccf95cf6374a6c0722d9ea1b03cb637b1f40488', HexOf(Sha224(PatternBytes(1000))), 'sha224 len1000 golden');
  CheckStr('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', HexOf(Sha256(PatternBytes(0))), 'sha256 len0 golden');
  CheckStr('ca358758f6d27e6cf45272937977a748fd88391db679ceda7dc7bf1f005ee879', HexOf(Sha256(PatternBytes(1))), 'sha256 len1 golden');
  CheckStr('8aa994584139d128848eeebc4e815639ba5ab6e6e39574195a63ac4f14f7c43b', HexOf(Sha256(PatternBytes(55))), 'sha256 len55 golden');
  CheckStr('ad574708f75c044c9b85de64cb568ee7711ff4f36448c6242f053ba8f6cc2b63', HexOf(Sha256(PatternBytes(56))), 'sha256 len56 golden');
  CheckStr('280ed3e8ff1df845b2e7dfe6ac6cee817bef20e783cc65abc41b818b4d2fe076', HexOf(Sha256(PatternBytes(63))), 'sha256 len63 golden');
  CheckStr('c6ab9724ade5b6a7a1edfffb12f3aa9181351355af8fd08c919952ad211339dd', HexOf(Sha256(PatternBytes(64))), 'sha256 len64 golden');
  CheckStr('788367c73c7ddf4c53f65e68cc0d943e6227ab55b0e78ba63ace822b1c6301c0', HexOf(Sha256(PatternBytes(65))), 'sha256 len65 golden');
  CheckStr('dd1413178fb627f9abbc041ffe39c44aa7aaa0e2e6d2ca5c4528ac7073a2da45', HexOf(Sha256(PatternBytes(111))), 'sha256 len111 golden');
  CheckStr('a65c92dac124062d0ab951a42773cb04fc98d1d4bf8897b176f8cff3509d379e', HexOf(Sha256(PatternBytes(112))), 'sha256 len112 golden');
  CheckStr('192409cd280e14b743642ad1343fbd3e82d9305de72c078117745a679210cc3d', HexOf(Sha256(PatternBytes(127))), 'sha256 len127 golden');
  CheckStr('cc548ca2dec1f6fe4f58b2e27aa9c7521607df1130d140b55a4dad0665302356', HexOf(Sha256(PatternBytes(128))), 'sha256 len128 golden');
  CheckStr('81e89a7b2911aaa7795f9e3d4910cb47d6cd2b00d83b8399481527261a1a7519', HexOf(Sha256(PatternBytes(129))), 'sha256 len129 golden');
  CheckStr('5097e7d587352f5097062ae679f37bda5802d9f875aba14c8cb4d1a188ada179', HexOf(Sha256(PatternBytes(1000))), 'sha256 len1000 golden');
  CheckStr('38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da274edebfe76f65fbd51ad2f14898b95b', HexOf(Sha384(PatternBytes(0))), 'sha384 len0 golden');
  CheckStr('f12be95011fa37de81bf76bee4e73a992f431a7c69b60d2495c7383ae0545569842a0c019d89c208ae48f843562b56ff', HexOf(Sha384(PatternBytes(1))), 'sha384 len1 golden');
  CheckStr('c3fc2efb3f7f03957fed594638fc1a9e5b790844913e7fd43ad29a26bd5e5aaf494a137cc3f282d73e778d77d3c1c036', HexOf(Sha384(PatternBytes(55))), 'sha384 len55 golden');
  CheckStr('29d62ede666ed78653a8f02f92eb8a02b4b627d15f0e6d61291f63b0ec159586316fbe3f2450d01c82d86e52ae754483', HexOf(Sha384(PatternBytes(56))), 'sha384 len56 golden');
  CheckStr('cd8621421f3eca8f41d9d35b21009846018e276278195798fb84e46700baddd94dd0ae8e8230d1f3bac66997fb62a369', HexOf(Sha384(PatternBytes(63))), 'sha384 len63 golden');
  CheckStr('5a7c058de8f3c7e5eb66aca0f99b51860f936baca131c77d90de19fa1bbf7c208408b6dbe4354a9b279ef4eab09acd6e', HexOf(Sha384(PatternBytes(64))), 'sha384 len64 golden');
  CheckStr('d4209320edae695766368cc942300d25931a7695a9af8885e950e1757d66da8ae1eb51a4ffb13b49745204ca84a1b217', HexOf(Sha384(PatternBytes(65))), 'sha384 len65 golden');
  CheckStr('5922d169e553267e1846ae2128a026407faf487dab98dfb383e751d3846f82f6edbe70b48b6202327516159d340c56a9', HexOf(Sha384(PatternBytes(111))), 'sha384 len111 golden');
  CheckStr('b42aff1d6d298152801480cb2b5851c32afe5e5fbae583b0a9b52fe955440c3f276fd812c0f4439cf94c3f9e03068a21', HexOf(Sha384(PatternBytes(112))), 'sha384 len112 golden');
  CheckStr('e0cc0da38b3a32572851d199e9e485afe1e62f5c24ac1c7f0b6680a1ea9febbe49d02923617d02074dd2ad70b5671389', HexOf(Sha384(PatternBytes(127))), 'sha384 len127 golden');
  CheckStr('95ab88109cbf117548a8ad35909ffefa175d06a9c42614b9d359548cff5d550b30affb36ff638cd32aa5f5409066c68a', HexOf(Sha384(PatternBytes(128))), 'sha384 len128 golden');
  CheckStr('1d0599fa8c2d4e8d626778051da62b78a0ecc76cbfdc5687302048373d1f8a5e772f19aeaf7be25f68e0ccf4f0b7f8a8', HexOf(Sha384(PatternBytes(129))), 'sha384 len129 golden');
  CheckStr('4f33e6bdc22d2129245d832f3b149770b799aa9e63b4c79bd3073aca7e5afc8332c83cace1f5d81c22a256f09dcb3f98', HexOf(Sha384(PatternBytes(1000))), 'sha384 len1000 golden');
  CheckStr('cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e', HexOf(Sha512(PatternBytes(0))), 'sha512 len0 golden');
  CheckStr('365d11a1dfe610b60efa996136d37ab8afd2715b8c6bc2850dc5e6005b702bb9f59b0f306ecb2c43ee44c429967d45843524eb2f7c16aab9bde142ee268b51c6', HexOf(Sha512(PatternBytes(1))), 'sha512 len1 golden');
  CheckStr('330eb5e81b4d722cae1e0efbf883efb180c3e346d2b3b797dafc90409583ed35af65dc2d7974a353f0c21663e196b60d3ee5a2c70c50b7b3bccdb93a5dbce6bf', HexOf(Sha512(PatternBytes(55))), 'sha512 len55 golden');
  CheckStr('1b5b63bfd5420b2dc480abce3dbdb3e19e5f9d4fabffba7764883937eaae878a55362c938c141712c44c3076c3fabb2c60814c2994c311c33049a8d6de2a8898', HexOf(Sha512(PatternBytes(56))), 'sha512 len56 golden');
  CheckStr('b16f76c30db64b5ee1ef166d2d37e13ff6cee9fd88bae9ba283cd58e0a2133b220a76db56279406461f84ce2cffd1d116d38fd9f38fc5df18770a987ff695499', HexOf(Sha512(PatternBytes(63))), 'sha512 len63 golden');
  CheckStr('4c7aba3659929c4fd87604c532a3b5f174d0626b2d661dbbbfac76c97a49a5a7789d2c68324c754f66bf629fa72054f334feaad8b1cf4c885ae03a1e634afc18', HexOf(Sha512(PatternBytes(64))), 'sha512 len64 golden');
  CheckStr('31ad8ce60482e91ec7f83455c280f2dbb4940a400795ae90815bc86891210ebe07b51995eb2d123d6a55a79a998e20cc07716aea7848f6c955b4a4bf14ad0b0a', HexOf(Sha512(PatternBytes(65))), 'sha512 len65 golden');
  CheckStr('da780d8338a8a920ceb6892cb4ecbb0cc0c66956269aadd5dd0f48790a00857bd975890f3b2955a317738cc7a770820c29f922ffbc22020f1909d594cc987d1b', HexOf(Sha512(PatternBytes(111))), 'sha512 len111 golden');
  CheckStr('053182f7fa4e59f8636e415a77ed4fdc650f0a43834c9d35adf899599c3ab9c4153f02ff50bd01888060cd36a6fa12d9db242fc35164c80135613514186d5843', HexOf(Sha512(PatternBytes(112))), 'sha512 len112 golden');
  CheckStr('a7a75593826fd37d4e60f6101eabb9f8ab1cf4d5319ebc805266d5da8deb5097de1a235fc5d9d3d73c50ac100ffc75089fb454674ab61232091bd19cbdc67396', HexOf(Sha512(PatternBytes(127))), 'sha512 len127 golden');
  CheckStr('df007a08f3aaae47e0c92ef840ecd43645ae6098c819f2a4a66174ef1cd49e5c6dfccf0616895e570b7564af641de5863dff9f89c752913d30cf0ecf678e1635', HexOf(Sha512(PatternBytes(128))), 'sha512 len128 golden');
  CheckStr('a10ea769b79831bca33e9efb29fc501ded6e9c88885d079acb76eecaa8ac58d68bdc7e00103053e1519352c0d064c87accc3d553a6039decc2c4f1e7667eef79', HexOf(Sha512(PatternBytes(129))), 'sha512 len129 golden');
  CheckStr('b41d42e106eca6bf57123566b7ed1550c37d33af23afbfa8e302dfd44c988b3003a26b4140ef42f535e66ea424e7c4a31616307269e6d520a6508f726da23d0a', HexOf(Sha512(PatternBytes(1000))), 'sha512 len1000 golden');
  CheckStr('6ed0dd02806fa89e25de060c19d3ac86cabb87d6a0ddd05c333b84f4', HexOf(Sha512_224(PatternBytes(0))), 'sha512_224 len0 golden');
  CheckStr('a7bbe21f5a6f088c8f8de08b72ffc4c1333a29eedd8e26755bdd97c0', HexOf(Sha512_224(PatternBytes(1))), 'sha512_224 len1 golden');
  CheckStr('ae70158da32f922da106f3a75e470731052103c700ba147e2893aef0', HexOf(Sha512_224(PatternBytes(55))), 'sha512_224 len55 golden');
  CheckStr('4a15177f0d6fabf24b7a9e512dd9bfcd7c657c091c5094d9ba5ea7bf', HexOf(Sha512_224(PatternBytes(56))), 'sha512_224 len56 golden');
  CheckStr('dc59537cbe0ee0ba0e7339546f8af77957929e97d33853aed9162ab8', HexOf(Sha512_224(PatternBytes(63))), 'sha512_224 len63 golden');
  CheckStr('3c4f96d1bf74fa990ae2eef56b94022a70c349d1d8bd8ecde99c4d67', HexOf(Sha512_224(PatternBytes(64))), 'sha512_224 len64 golden');
  CheckStr('797e581955fc195a1cfacabf0a7c0a47dd722663f9e308098ecaf408', HexOf(Sha512_224(PatternBytes(65))), 'sha512_224 len65 golden');
  CheckStr('2dbbd77b0bcb19f56a497d6c0dc575c639d3d12150188952f6bd3574', HexOf(Sha512_224(PatternBytes(111))), 'sha512_224 len111 golden');
  CheckStr('650008d2751b453fe0750708f1f2714d37d8ce935389cec1ad21068d', HexOf(Sha512_224(PatternBytes(112))), 'sha512_224 len112 golden');
  CheckStr('dd1802e0a9fc8b5048902be2f7f94c1f6fd4a2907655326825ccea73', HexOf(Sha512_224(PatternBytes(127))), 'sha512_224 len127 golden');
  CheckStr('48c98b52459b796fced5d4db47c495fc9f4e1b769b25f572627371d4', HexOf(Sha512_224(PatternBytes(128))), 'sha512_224 len128 golden');
  CheckStr('4ab7f8bb24e2fc7f81e4c5f16b180b154c699f3826bd5fc31e3f5145', HexOf(Sha512_224(PatternBytes(129))), 'sha512_224 len129 golden');
  CheckStr('8a9faa2f94e1d2826c81fccbc6597acd7fe913abe6ee7459f15cf86e', HexOf(Sha512_224(PatternBytes(1000))), 'sha512_224 len1000 golden');
  CheckStr('c672b8d1ef56ed28ab87c3622c5114069bdd3ad7b8f9737498d0c01ecef0967a', HexOf(Sha512_256(PatternBytes(0))), 'sha512_256 len0 golden');
  CheckStr('5621a3af58461bf57da78828a3122a0b6c4be14d27b5a1e6388a56e19bcfaa67', HexOf(Sha512_256(PatternBytes(1))), 'sha512_256 len1 golden');
  CheckStr('155ab0ab456cc62fbd1e8713b531423425620bca215bd784c971deb76e26ffd4', HexOf(Sha512_256(PatternBytes(55))), 'sha512_256 len55 golden');
  CheckStr('f2bc14b5050df2bb5fd28b02fc115f8202396981cb7effb04b0d5cb8fd29f0fe', HexOf(Sha512_256(PatternBytes(56))), 'sha512_256 len56 golden');
  CheckStr('1b862ba7f559c4c643cf1666e2c70482d88137887d71b3a0e2dde2354254d5a0', HexOf(Sha512_256(PatternBytes(63))), 'sha512_256 len63 golden');
  CheckStr('5ea594d52ef1f7fe8a6f0de55388fdfc00d147755987a189684591649ef102c9', HexOf(Sha512_256(PatternBytes(64))), 'sha512_256 len64 golden');
  CheckStr('c4806d0cfd3010bec327aae6c4d896492d03310f5289c6346ac8f8d6de3d548c', HexOf(Sha512_256(PatternBytes(65))), 'sha512_256 len65 golden');
  CheckStr('b20757cfa399545cb49ca9116688d7aabe51f9a44fa0b09df3d33de670870263', HexOf(Sha512_256(PatternBytes(111))), 'sha512_256 len111 golden');
  CheckStr('e653d88aeafc8266e9fbce54f780ca7f76bd5518c39574a5a8d1f6c3d809fc5c', HexOf(Sha512_256(PatternBytes(112))), 'sha512_256 len112 golden');
  CheckStr('bd6f562d3eef90c1b3be29f5f56b28093c7209f19889ce6a9723034c97308fd6', HexOf(Sha512_256(PatternBytes(127))), 'sha512_256 len127 golden');
  CheckStr('c3c3dbce0b79728008912f8099d005062eb8a0c68baae67c8c0e244951fa4e5e', HexOf(Sha512_256(PatternBytes(128))), 'sha512_256 len128 golden');
  CheckStr('64d0ad4c1db2f314aa9c6de7a48eec2e87fc57315f3aa55aa99dde0b8a5d72bc', HexOf(Sha512_256(PatternBytes(129))), 'sha512_256 len129 golden');
  CheckStr('012a86c7b67a3e56043698228fb6dca1045dffde96d9feb63ddac4a1d6ca8dd1', HexOf(Sha512_256(PatternBytes(1000))), 'sha512_256 len1000 golden');
  CheckStr('6b4e03423667dbb73b6e15454f0eb1abd4597f9a1b078e3f5b5a6bc7', HexOf(Sha3_224(PatternBytes(0))), 'sha3_224 len0 golden');
  CheckStr('cede129be98611a262bb6aa1ca460aec32328141ef164038c3d39fb5', HexOf(Sha3_224(PatternBytes(1))), 'sha3_224 len1 golden');
  CheckStr('e72812a6b9ec7f4419fc95fc2cdbbab42289c02b28c7e3549639db90', HexOf(Sha3_224(PatternBytes(55))), 'sha3_224 len55 golden');
  CheckStr('532ef4b5a321179090d20d01d28449d2d8ed76c2112ec7942a788328', HexOf(Sha3_224(PatternBytes(56))), 'sha3_224 len56 golden');
  CheckStr('b2082f7083fe751cbcf5a34e75ba4a5f0fd41a679c8c3e3db06ed7ec', HexOf(Sha3_224(PatternBytes(63))), 'sha3_224 len63 golden');
  CheckStr('6e80471101efb045b91757aa9ae15827bda75ed7292103d7e890dfb5', HexOf(Sha3_224(PatternBytes(64))), 'sha3_224 len64 golden');
  CheckStr('9d6ac27743a2738bd5580f87096a4011f52dbde7767672eef5f354d7', HexOf(Sha3_224(PatternBytes(65))), 'sha3_224 len65 golden');
  CheckStr('975c3513baebccf4f98b0eb3ab44b8b23af67c98d405a24ac99cfd05', HexOf(Sha3_224(PatternBytes(111))), 'sha3_224 len111 golden');
  CheckStr('2b4e03cc47610a256910cc6128a75564a5133dc000703187d66d23e0', HexOf(Sha3_224(PatternBytes(112))), 'sha3_224 len112 golden');
  CheckStr('7f6df0961b4d549092c1d2cbd1d4e611b1ff2e955be633652f3c882c', HexOf(Sha3_224(PatternBytes(127))), 'sha3_224 len127 golden');
  CheckStr('893ad15a0b19dcbabfd9bfcf9ed8f684a1e162546e42afb4ec3f7409', HexOf(Sha3_224(PatternBytes(128))), 'sha3_224 len128 golden');
  CheckStr('250cf8cfcc3302e5fe0e890a7930d7f9e7c8c8f730359506cf1696c3', HexOf(Sha3_224(PatternBytes(129))), 'sha3_224 len129 golden');
  CheckStr('7989dfd171a962c2ddef4ca6034a480e33f92d9ec131d6e378309cee', HexOf(Sha3_224(PatternBytes(1000))), 'sha3_224 len1000 golden');
  CheckStr('a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a', HexOf(Sha3_256(PatternBytes(0))), 'sha3_256 len0 golden');
  CheckStr('5223f7670b3b9ba04f57d477478ae77a58190d89f21da0b0be774735e23f9c96', HexOf(Sha3_256(PatternBytes(1))), 'sha3_256 len1 golden');
  CheckStr('916e9565e8ea6b0e2d16fdb98146e036085123d9ad35fc56fa1f94b67f17e13b', HexOf(Sha3_256(PatternBytes(55))), 'sha3_256 len55 golden');
  CheckStr('e2e529b7576e7d6fc169ca348ad1500f98be7cdc265471165cd4bb7771ba94c9', HexOf(Sha3_256(PatternBytes(56))), 'sha3_256 len56 golden');
  CheckStr('3e786335b657a079a7e730379448af9c5e14671da4e13ef3dfc736147d642df5', HexOf(Sha3_256(PatternBytes(63))), 'sha3_256 len63 golden');
  CheckStr('b30a993739c6a79760c167106940937d1f5c3b8c3f0e09f9b3400a4dd1991374', HexOf(Sha3_256(PatternBytes(64))), 'sha3_256 len64 golden');
  CheckStr('6be301390ae0774ab8f7d59686dff6c7576505cb4a229fd6e6e369d1795108b6', HexOf(Sha3_256(PatternBytes(65))), 'sha3_256 len65 golden');
  CheckStr('8c1bb951f5eeff2a81df12980bb515e4233c4029a0f84068f5ed73ef32a3a33b', HexOf(Sha3_256(PatternBytes(111))), 'sha3_256 len111 golden');
  CheckStr('bc3ed31c9cbc6727c5930f7ee91322828bc7b1284ed3a5c2ebbd6d165339839a', HexOf(Sha3_256(PatternBytes(112))), 'sha3_256 len112 golden');
  CheckStr('ad7db1e12f5f8bdad0d465b6398310cb0114c386f8c3f39e0560c23c9b30ad62', HexOf(Sha3_256(PatternBytes(127))), 'sha3_256 len127 golden');
  CheckStr('9e916e6e7aab95dc0123604f9c2aed99190072c898aec94e806a0d94121fa190', HexOf(Sha3_256(PatternBytes(128))), 'sha3_256 len128 golden');
  CheckStr('03d10b6558814908ec9dfa856c1c70a118a91910db6a69d2e8c9bd3bee3d186e', HexOf(Sha3_256(PatternBytes(129))), 'sha3_256 len129 golden');
  CheckStr('e9612e6ecfc2fc3c9467302e2563d3155906eaf49e0bb663e460791ef2fec839', HexOf(Sha3_256(PatternBytes(1000))), 'sha3_256 len1000 golden');
  CheckStr('0c63a75b845e4f7d01107d852e4c2485c51a50aaaa94fc61995e71bbee983a2ac3713831264adb47fb6bd1e058d5f004', HexOf(Sha3_384(PatternBytes(0))), 'sha3_384 len0 golden');
  CheckStr('63f5763974f03d59b3305ba886d80e8872d9695ca21d3ecb1612e50ed45c3ea4b69c2a2004f5b19d57e455f6d276e0f8', HexOf(Sha3_384(PatternBytes(1))), 'sha3_384 len1 golden');
  CheckStr('03f94700116a9f3e27653fcc11149787e7d1e5d9efc5caee24f4f15a3443e3198e12411dee2d1de282d3552113c263f5', HexOf(Sha3_384(PatternBytes(55))), 'sha3_384 len55 golden');
  CheckStr('e35412c31acc45055a41e2ef705358fed4daf02ba91799e7d91745ac4877e7ce0b573a252abdd541329392be05859dff', HexOf(Sha3_384(PatternBytes(56))), 'sha3_384 len56 golden');
  CheckStr('3483fcc8fc4cccef09c0a05792bab20475ba768d1931afb25c820ff9ede2406aeec350a02d7a83ea06de54ade8bfea83', HexOf(Sha3_384(PatternBytes(63))), 'sha3_384 len63 golden');
  CheckStr('800060d19ad1bcc6f62a85d30923b03c8c3e6185e60d84ac6155c2844af77f529ed8e4c5e082a50dbe7b8188b4def8c5', HexOf(Sha3_384(PatternBytes(64))), 'sha3_384 len64 golden');
  CheckStr('7aa7c5dd6eb311cf841168edc785105e45c310066aec83cb0638c9466845ba9fc70e45f9bb7d818171176210d2bf3e90', HexOf(Sha3_384(PatternBytes(65))), 'sha3_384 len65 golden');
  CheckStr('afabbec0bd5f2c967338e92180bb2721ddee4c21ae67f686477eaf746211c63ded81dfa03ac3ad6c9f2ac8415f2a5aa9', HexOf(Sha3_384(PatternBytes(111))), 'sha3_384 len111 golden');
  CheckStr('2e0fc9b7e7bd72e615792e0eecfe6964a20080e6be5921b5d59aaa2c2af13dc6a5dcc9494e39355d987dfcd9ec7945e2', HexOf(Sha3_384(PatternBytes(112))), 'sha3_384 len112 golden');
  CheckStr('890781c6c232d7806bee748b94ec6e56fd83c6acae39a700b40fd22eac76eba5fb5c78b3040de74fba86800a4827f572', HexOf(Sha3_384(PatternBytes(127))), 'sha3_384 len127 golden');
  CheckStr('9d2e249ccb5e8084f18a82de1376cd2d025b21ee0deaaba5952d5cf22e5aa8295b5d5b2143f9b75d7075e2c37ee190b1', HexOf(Sha3_384(PatternBytes(128))), 'sha3_384 len128 golden');
  CheckStr('9c8d319c7c6d1c281cabb89ce231249ae831e9842feb054d033ebf331681cbfd25244e83e572ef4b518c793c3903be66', HexOf(Sha3_384(PatternBytes(129))), 'sha3_384 len129 golden');
  CheckStr('70f30a5988edf28989c9d1bce5b07762120fbf8c9f53a466db2a02aed8c0f08bd24f70a57da28269c565575524967823', HexOf(Sha3_384(PatternBytes(1000))), 'sha3_384 len1000 golden');
  CheckStr('a69f73cca23a9ac5c8b567dc185a756e97c982164fe25859e0d1dcc1475c80a615b2123af1f5f94c11e3e9402c3ac558f500199d95b6d3e301758586281dcd26', HexOf(Sha3_512(PatternBytes(0))), 'sha3_512 len0 golden');
  CheckStr('340d7ff9f80cab5032d68e7437a7aad37695f663934c54922f7f09b22be42c32e17e6ab08abf273f9f23121120fa1660e262f8625c97419bacd73310392f8b3f', HexOf(Sha3_512(PatternBytes(1))), 'sha3_512 len1 golden');
  CheckStr('0b4f88490d619fcbd1626379be8512ea4f9985d24886657026d88f113ca3adf7a32046306fe8c1a8627bb3593e0f1a1edf5a8e84b2e10e78c4e48f061c09c7ce', HexOf(Sha3_512(PatternBytes(55))), 'sha3_512 len55 golden');
  CheckStr('8db761b87b9d4f0313b69ecda1275ac9fdebd6c8667efa06776dccd9bef63e490fd658eb0a578b71f359479b1b3f304a1d1545643c2e3f411527d93071fae52a', HexOf(Sha3_512(PatternBytes(56))), 'sha3_512 len56 golden');
  CheckStr('c2b588cc99fcc084de01e454725526e4cde9d27fbe2a7fda3b10e088bbebe60f14da4facca3eb14d3d9c6a693bb74c20bfc7ed553633fa41b3445d6ef64eaf19', HexOf(Sha3_512(PatternBytes(63))), 'sha3_512 len63 golden');
  CheckStr('724541e66c432692939e06b97a1c670f5535a73cdde84655d4621df6769e86b0b610a031113f664820be9d4989477f0cc5ecb47745ccb2a8cd8875f6b3ebc856', HexOf(Sha3_512(PatternBytes(64))), 'sha3_512 len64 golden');
  CheckStr('5f1093c69aad95c9d91693083ae5cd69eb9c6b46509b1ec617fa522f83198ed43d3157a8edd1002e480540e30cf010fe7756c8fe31af0bb8e0a98c91cd441ca9', HexOf(Sha3_512(PatternBytes(65))), 'sha3_512 len65 golden');
  CheckStr('26b6b7c6706870f5b69478dd72949952ebec8dbdecba0a6bf8c9b1aee2f308d09e919ce71d34d548d6f332bdcd57b178fd84d6d66058a8bd282736930c1575a6', HexOf(Sha3_512(PatternBytes(111))), 'sha3_512 len111 golden');
  CheckStr('1e930b5a65ae9047f0e60049400ebdbc3071ff783b61f83fa0891485fda8be0cf20d86ba0471b0000ed5699bd02f8fbd3f597653038c2be233f8c1931d9cd9b3', HexOf(Sha3_512(PatternBytes(112))), 'sha3_512 len112 golden');
  CheckStr('c4c1ca7e67550e19e2a043fb232c17a443a5975277c3b65c39d3e30be58c5eec6f6276dc03400c7869fd5dcfbb71360e8b1c52e29efd2bf20bc3e3debce4bb93', HexOf(Sha3_512(PatternBytes(127))), 'sha3_512 len127 golden');
  CheckStr('3db3b4e6f1a545d00d7b38144abee8ade814bbd0843701d14d6a1a1bd03d07a5096507c971c03fa3904c2b0f358bfc640c325edf04fc53ef054933a2f95ae52c', HexOf(Sha3_512(PatternBytes(128))), 'sha3_512 len128 golden');
  CheckStr('ead279c3cbbf0948d54e86c44232c421db2e9ef4c960e126a3c2b05ffcb410bc706fa42a842b2d90e364633d0a135e4074e0052d4a23f1e01f96bcbebb85a2b2', HexOf(Sha3_512(PatternBytes(129))), 'sha3_512 len129 golden');
  CheckStr('842d060a3f1a6d6b80aaf57258f0edb7e1c0abcfa112479ac989b1527d0b0c5ef6da88b7f6c80cd05a7a1e08d46865bf02620044ded6ef5c21c8902a38d4f909', HexOf(Sha3_512(PatternBytes(1000))), 'sha3_512 len1000 golden');
  CheckStr('7707d6ae4e027c70eea2a935c2296f21', HexOf(Md5(MillionA)), 'md5 million-a golden');
  CheckStr('34aa973cd4c4daa4f61eeb2bdbad27316534016f', HexOf(Sha1(MillionA)), 'sha1 million-a golden');
  CheckStr('cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0', HexOf(Sha256(MillionA)), 'sha256 million-a golden');
  CheckStr('e718483d0ce769644e2e42c7bc15b4638e1f98b13b2044285632a803afa973ebde0ff244877ea60a4cb0432ce577c31beb009c5c2c49aa2e4eadb217ad8cc09b', HexOf(Sha512(MillionA)), 'sha512 million-a golden');
  CheckStr('5c8875ae474a3634ba4fd55ec85bffd661f32aca75c6d699d0cdcb6c115891c1', HexOf(Sha3_256(MillionA)), 'sha3_256 million-a golden');
  CheckStr('7f9c2ba4e88f827d616045507605853ed73b8093f6efbc88eb1a6eacfa66ef26', HexOfLength(Shake128(PatternBytes(0)), 32), 'shake_128 len0 out32 golden');
  CheckStr('60107a85e9ac63fababee9a33074b14f4ffe661e9fb4ba8bdd19e5b45b2403c5', HexOfLength(Shake128(PatternBytes(3)), 32), 'shake_128 len3 out32 golden');
  CheckStr('3ad0cfc587cfe5b8cf6004ada19420e494a3074cdad44987a68325de602bc909', HexOfLength(Shake128(PatternBytes(200)), 32), 'shake_128 len200 out32 golden');
  CheckStr('7f9c2ba4e88f827d616045507605853ed73b8093f6efbc88eb1a6eacfa66ef263cb1eea988004b93103cfb0aeefd2a686e01fa4a58e8a3639ca8a1e3f9ae57e235b8cc873c23dc62b8d260169afa2f75ab916a58d974918835d25e6a435085b2badfd6dfaac359a5efbb7bcc4b59d538df9a04302e10c8bc1cbf1a0b3a5120ea17cda7cfad765f5623474d368ccca8af0007cd9f5e4c849f167a580b14aabdefaee7eef47cb0fca9767be1fda69419dfb927e9df07348b196691abaeb580b32def58538b8d23f877', HexOfLength(Shake128(PatternBytes(0)), 200), 'shake_128 len0 out200 golden');
  CheckStr('60107a85e9ac63fababee9a33074b14f4ffe661e9fb4ba8bdd19e5b45b2403c55fa80f9b49a19f28a4099329175f11c51bfd300ed10759ed03904affcbf1fa94ebc48954f8c448ca8fe69ff4e14f2b726b45fd7bba4394c08c0b729e7d204f801f88534ec0b282a96c7a9ca03e649361fa96c122592e04748ba0ccc05f5568d31723f390cf644c69e108a36cfd9bec1cbbb52e73b43393cad9f12b359d552189f1e661aac6621b77aa6d650ed238df7a895a43d09c899c7188079751466b87761cb294b7b9ce1a83', HexOfLength(Shake128(PatternBytes(3)), 200), 'shake_128 len3 out200 golden');
  CheckStr('3ad0cfc587cfe5b8cf6004ada19420e494a3074cdad44987a68325de602bc909cf48b81cb08a8a8f66d051f43e8c31a2c4692bd3bdfd674f8aa87f7e2127ed1beba22ba1d4796cbbc3cffc9a9f5ae305f502ec2dfca8f5cbbdcfb384e8b82d089333461c56bb3bf1f6f7aad77c147ce5e2def397be7ba9f5dd9f0e18ebe3a1283557ce4c1cbcec488c1dd9ef281defae0b5b65114fb64a1ffa58807bab12ff42efb5b5b1f18e3a17489ed9452889e1fcc4cb2ae886f66b92b37e0e073c8b728324490d9ea9d5edca', HexOfLength(Shake128(PatternBytes(200)), 200), 'shake_128 len200 out200 golden');
  CheckStr('46b9dd2b0ba88d13233b3feb743eeb243fcd52ea62b81b82b50c27646ed5762fd75dc4ddd8c0f200cb05019d67b592f6fc821c49479ab48640292eacb3b7c4be', HexOfLength(Shake256(PatternBytes(0)), 64), 'shake_256 len0 out64 golden');
  CheckStr('e32d8a139ee33e7e4a40ca41f366ae746ff54d41a4fe278927d18e879226fcf9cd46b7b4ea2409d693958e5be7bc85b1f2faa93bf78d479db725e50a55ef33db', HexOfLength(Shake256(PatternBytes(3)), 64), 'shake_256 len3 out64 golden');
  CheckStr('6e9b3cc7ef99f523e99393c52430ee5ecd7731d738f1964eb790e13198a19e0e515353a07329971f634b1a995aef58ae1c476517c62608a5800f058970b15805', HexOfLength(Shake256(PatternBytes(200)), 64), 'shake_256 len200 out64 golden');
  CheckStr('46b9dd2b0ba88d13233b3feb743eeb243fcd52ea62b81b82b50c27646ed5762fd75dc4ddd8c0f200cb05019d67b592f6fc821c49479ab48640292eacb3b7c4be141e96616fb13957692cc7edd0b45ae3dc07223c8e92937bef84bc0eab862853349ec75546f58fb7c2775c38462c5010d846c185c15111e595522a6bcd16cf86f3d122109e3b1fdd943b6aec468a2d621a7c06c6a957c62b54dafc3be87567d677231395f6147293b68ceab7a9e0c58d864e8efde4e1b9a46cbe854713672f5caaae314ed9083dab', HexOfLength(Shake256(PatternBytes(0)), 200), 'shake_256 len0 out200 golden');
  CheckStr('e32d8a139ee33e7e4a40ca41f366ae746ff54d41a4fe278927d18e879226fcf9cd46b7b4ea2409d693958e5be7bc85b1f2faa93bf78d479db725e50a55ef33dbfe62eb0a6a7ccce39e93fbaab47037522fbda5842be1ff40f3dcd734216f70c0182339f97cca7c0a6a877605a5208f18da973550a7180ac187495536584b63ab7731925d39cf869900281002daf0d3aa28b20bfc9381620a694b490e2e3da825c01064cd7188c4aad2338271d47fdf181ee6cdcf53743f5e88427559928c90b40459d434e9c60a63', HexOfLength(Shake256(PatternBytes(3)), 200), 'shake_256 len3 out200 golden');
  CheckStr('6e9b3cc7ef99f523e99393c52430ee5ecd7731d738f1964eb790e13198a19e0e515353a07329971f634b1a995aef58ae1c476517c62608a5800f058970b158056be5f56d49db6b04ad81072884d6e3c90323016ee04067a4bd3896b4bc952f4e1d5f56ade1ef59e9d1be56a26fba6f74a4b5a98046a56420489420a2b7e126c889f0648d1b363a376c3ab570d669df9cf5660126f5d4b69b131efe210de2a665f10fdb77bb174bdde842cb9776c393cecea2b019fe1b74ab596a843ca24eb7f06d8d46fb84e73f9d', HexOfLength(Shake256(PatternBytes(200)), 200), 'shake_256 len200 out200 golden');
  CheckStr('b617318655057264e28bc0b6fb378c8ef146be00', BytesToHex(HmacDigest(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA1)), 'hmac case 0 golden');
  CheckStr('b617318655057264e28bc0b6fb378c8ef146be00', THmacHex(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA1), 'hmac stream case 0 golden');
  CheckStr('b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7', BytesToHex(HmacDigest(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA256)), 'hmac case 1 golden');
  CheckStr('b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7', THmacHex(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA256), 'hmac stream case 1 golden');
  CheckStr('87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854', BytesToHex(HmacDigest(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA512)), 'hmac case 2 golden');
  CheckStr('87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854', THmacHex(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haSHA512), 'hmac stream case 2 golden');
  CheckStr('9294727a3638bb1c13f48ef8158bfc9d', BytesToHex(HmacDigest(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haMD5)), 'hmac case 3 golden');
  CheckStr('9294727a3638bb1c13f48ef8158bfc9d', THmacHex(StrToBytes(Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11) + Chr(11)), StrToBytes('Hi There'), haMD5), 'hmac stream case 3 golden');
  CheckStr('5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843', BytesToHex(HmacDigest(StrToBytes('Jefe'), StrToBytes('what do ya want for nothing?'), haSHA256)), 'hmac case 4 golden');
  CheckStr('5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843', THmacHex(StrToBytes('Jefe'), StrToBytes('what do ya want for nothing?'), haSHA256), 'hmac stream case 4 golden');
  CheckStr('125d7342b9ac11cd91a39af48aa17b4f63f175d3', BytesToHex(HmacDigest(StrToBytes(Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170)), StrToBytes(Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221)), haSHA1)), 'hmac case 5 golden');
  CheckStr('125d7342b9ac11cd91a39af48aa17b4f63f175d3', THmacHex(StrToBytes(Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170)), StrToBytes(Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221) + Chr(221)), haSHA1), 'hmac stream case 5 golden');
  CheckStr('60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54', BytesToHex(HmacDigest(StrToBytes(Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170)), StrToBytes('Test Using Larger Than Block-Size Key - Hash Key First'), haSHA256)), 'hmac case 6 golden');
  CheckStr('60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54', THmacHex(StrToBytes(Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170) + Chr(170)), StrToBytes('Test Using Larger Than Block-Size Key - Hash Key First'), haSHA256), 'hmac stream case 6 golden');
  CheckStr('b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad', BytesToHex(HmacDigest(StrToBytes(''), StrToBytes(''), haSHA256)), 'hmac case 7 golden');
  CheckStr('b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad', THmacHex(StrToBytes(''), StrToBytes(''), haSHA256), 'hmac stream case 7 golden');
  CheckStr('8c6e0683409427f8931711b10ca92a506eb1fafa48fadd66d76126f47ac2c333', BytesToHex(HmacDigest(StrToBytes('key'), StrToBytes('The quick brown fox jumps over the lazy dog'), haSHA3_256)), 'hmac case 8 golden');
  CheckStr('8c6e0683409427f8931711b10ca92a506eb1fafa48fadd66d76126f47ac2c333', THmacHex(StrToBytes('key'), StrToBytes('The quick brown fox jumps over the lazy dog'), haSHA3_256), 'hmac stream case 8 golden');
  CheckStr('0c60c80f961f0e71f3a9b524af6012062fe037a6', BytesToHex(Pbkdf2Hmac('sha1', StrToBytes('password'), StrToBytes('salt'), 1, 20)), 'pbkdf2 case 0 golden');
  CheckStr('ea6c014dc72d6f8ccd1ed92ace1d41f0d8de8957', BytesToHex(Pbkdf2Hmac('sha1', StrToBytes('password'), StrToBytes('salt'), 2, 20)), 'pbkdf2 case 1 golden');
  CheckStr('4b007901b765489abead49d926f721d065a429c1', BytesToHex(Pbkdf2Hmac('sha1', StrToBytes('password'), StrToBytes('salt'), 4096, 20)), 'pbkdf2 case 2 golden');
  CheckStr('3d2eec4fe41c849b80c8d83662c0e44a8b291a964cf2f07038', BytesToHex(Pbkdf2Hmac('sha1', StrToBytes('passwordPASSWORDpassword'), StrToBytes('saltSALTsaltSALTsaltSALTsaltSALTsalt'), 4096, 25)), 'pbkdf2 case 3 golden');
  CheckStr('120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b', BytesToHex(Pbkdf2Hmac('sha256', StrToBytes('password'), StrToBytes('salt'), 1, 32)), 'pbkdf2 case 4 golden');
  CheckStr('c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a', BytesToHex(Pbkdf2Hmac('sha256', StrToBytes('password'), StrToBytes('salt'), 4096, 32)), 'pbkdf2 case 5 golden');
  CheckStr('afe6c5530785b6cc6b1c6453384731bd5ee432ee549fd42fb6695779ad8a1c5bf59de69c48f774efc4007d5298f9033c0241d5ab69305e7b64eceeb8d834cfec', BytesToHex(Pbkdf2Hmac('sha512', StrToBytes('password'), StrToBytes('salt'), 1000, 64)), 'pbkdf2 case 6 golden');
  CheckStr('97398411d6aea43a77acef92226ab827', BytesToHex(Pbkdf2Hmac('sha256', StrToBytes(''), StrToBytes(''), 2, 16)), 'pbkdf2 case 7 golden');
  ResetCatch;
  try Pbkdf2Hmac('sha256', BA2, BA2, 0); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'pbkdf2 iter0 raises golden');
  CheckStr('EHashLibError:iteration value must be greater than 0.', EMsg, 'pbkdf2 iter0 msg golden');
  ResetCatch;
  try Pbkdf2Hmac('sha256', BA2, BA2, 1, 0); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'pbkdf2 dklen0 raises golden');
  CheckStr('EHashLibError:key length must be greater than 0.', EMsg, 'pbkdf2 dklen0 msg golden');
  ResetCatch;
  try HashNew('foo'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'hashnew unknown raises golden');
  CheckStr('EHashLibError:unsupported hash type foo', EMsg, 'hashnew unknown msg golden');
  CheckStr('77d6576238657b203b19ca42c18a0497f16b4844e3074ae8dfdffa3fede21442fcd0069ded0948f8326a753a0fc81f17e8d3e0fb2e0d3628cf35e20c38d18906', BytesToHex(Scrypt(StrToBytes(''), StrToBytes(''), 16, 1, 1, 64)), 'scrypt case 0 golden');
  CheckStr('fdbabe1c9d3472007856e7190d01e9fe7c6ad7cbc8237830e77376634b3731622eaf30d92e22a3886ff109279d9830dac727afb94a83ee6d8360cbdfa2cc0640', BytesToHex(Scrypt(StrToBytes('password'), StrToBytes('NaCl'), 1024, 8, 16, 64)), 'scrypt case 1 golden');
  ResetCatch;
  try Scrypt(BA2, BA2, 15, 8, 1, 32); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'scrypt n15 raises golden');
  CheckStr('EHashLibError:n must be a power of 2.', EMsg, 'scrypt n15 msg golden');
  ResetCatch;
  try Scrypt(BA2, BA2, 1, 8, 1, 32); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'scrypt n1 raises golden');
  CheckStr('EHashLibError:n must be a power of 2.', EMsg, 'scrypt n1 msg golden');
  ResetCatch;
  try Scrypt(BA2, BA2, 16, 0, 1, 32); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'scrypt r0 raises golden');
  CheckStr('EHashLibError:Invalid parameter combination for n, r, p, maxmem.', EMsg, 'scrypt r0 msg golden');

  { streaming: every split point equals the one-shot digest }
  CheckSplit(haMD5, PatternBytes(200), 'md5 stream');
  CheckSplit(haSHA1, PatternBytes(200), 'sha1 stream');
  CheckSplit(haSHA256, PatternBytes(200), 'sha256 stream');
  CheckSplit(haSHA512, PatternBytes(300), 'sha512 stream');
  CheckSplit(haSHA3_256, PatternBytes(300), 'sha3_256 stream');

  { digest() is non-destructive; updates may continue afterwards }
  St := Sha256(StrToBytes('ab'));
  CheckStr('fb8e20fc2e4c3f248c60c39bd652f3c1347298bb977b8b4d5903b85055620603',
    St.HexDigest, 'mid-stream digest golden');
  St.Update('c');
  CheckStr('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    St.HexDigest, 'post-digest update golden');
  St.Free;

  { copy independence }
  St := Sha256(StrToBytes('ab'));
  CopyState := St.Copy;
  CopyState.Update('X');
  CheckStr('fb8e20fc2e4c3f248c60c39bd652f3c1347298bb977b8b4d5903b85055620603',
    St.HexDigest, 'copy original golden');
  St.Update('c');
  St.Free;
  CopyState.Free;

  { compare_digest }
  Check(CompareDigest(StrToBytes('abc'), StrToBytes('abc')), 'cd equal golden');
  Check(not CompareDigest(StrToBytes('abc'), StrToBytes('abd')), 'cd differ golden');
  Check(not CompareDigest(StrToBytes('abc'), StrToBytes('abcd')), 'cd len golden');
  Check(CompareDigest(StrToBytes(''), StrToBytes('')), 'cd empty golden');
  Check(CompareDigest('same', 'same'), 'cd str equal golden');
  Check(not CompareDigest('same', 'diff'), 'cd str differ golden');

  TestBlake2;

  { file digest over a stream }
  FS := StreamFromBytes(PatternBytes(1000));
  CheckStr('5097e7d587352f5097062ae679f37bda5802d9f875aba14c8cb4d1a188ada179', BytesToHex(FileDigestStream(FS, haSHA256)),
    'file digest golden');

  TestCases;
  TestNewDigests;

  if TestFinish <> 0 then
    Halt(1);
end.
