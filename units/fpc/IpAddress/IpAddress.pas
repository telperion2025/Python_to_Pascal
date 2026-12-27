unit IpAddress;

{ IpAddress - Free Pascal port of Python's ipaddress module.

  Translated from CPython Lib/ipaddress.py (3.12 branch,
  SHA 40533a4): IPv4/IPv6 addresses (parsing with CPython's exact
  error messages, canonical compressed/exploded forms, packed
  bytes, special-registry properties), networks (prefix/netmask/
  hostmask forms, strict host-bits checking, contains/overlaps/
  subnet/supernet/subnets/address_exclude), and interfaces.

  Documented FPC adaptations:
    - Classes become records (TIpAddress/TIpNetwork/TIpInterface);
      equality/comparison are explicit functions (IpEqual/
      IpCompare/NetEqual/NetCompare). IPv6 integers are Hi/Lo
      UInt64 pairs (no UInt128 reliance); IPv6 int constructors
      take Hi/Lo instead of an arbitrary-precision int.
    - NetSubnets materializes subnets() into an array (capped at
      2^20 entries); since the 2026-12-17 depth pass NetIter,
      NetHosts and NetSubnetsIter are the lazy forms of __iter__,
      hosts() and subnets() (records stepped by IpIterNext /
      NetSubnetsNext, no cap). The same pass added network
      indexing (NetGetItem), address +/- int (IpAddInt/IpSubInt,
      Int64 operands), int() (IpToDecimal), v4/v6_int_to_packed,
      summarize_address_range and collapse_addresses (networks,
      or networks, addresses and interfaces as TIpMixedKey).
    - get_mixed_type_key gives a TIpMixedKey, for IpMixedCompare and
      IpMixedSort. An interface goes behind all addresses and
      networks, as its __lt__ and __gt__ in CPython have it.
    - A pair (address, mask) is NetFromMask and IfaceFromMask, and an
      int goes through IpFromDecimal, which takes the digits. hash()
      and pickling are left to the program.
    - num_addresses returns a decimal string (NetNumAddresses);
      NetNumAddresses64 raises EIpError past UInt64 range.
    - Strings are UTF-8 bytes; IPv6 scope ids are preserved on
      addresses (network masking drops the scope, as CPython's
      int-based masking does).
    - Version-mismatch TypeErrors raise EIpTypeError. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EIpError = class(EArgumentException);
  EAddressValueError = class(EIpError);
  ENetmaskValueError = class(EIpError);
  EIpTypeError = class(Exception);

  TIpAddress = record
    Version: Integer;
    Hi: UInt64;
    Lo: UInt64;
    ScopeId: string;
  end;

  TIpNetwork = record
    Addr: TIpAddress;
    PrefixLen: Integer;
  end;

  TIpInterface = record
    Addr: TIpAddress;
    PrefixLen: Integer;
  end;

  TIpNetworkArray = array of TIpNetwork;

  { get_mixed_type_key(): (version, address), or (version, network
    address, netmask). An interface is an address with a prefix }
  TIpMixedKey = record
    IsNetwork: Boolean;
    IsInterface: Boolean;
    Addr: TIpAddress;
    NetMask: TIpAddress;
    PrefixLen: Integer;
  end;

function ParseIpv4Address(const S: string): TIpAddress;
function ParseIpv6Address(const S: string): TIpAddress;
function ParseIpAddressStr(const S: string): TIpAddress;
function Ipv4FromUInt32(V: UInt32): TIpAddress;
function Ipv4FromInt64(V: Int64): TIpAddress;
function Ipv6FromHiLo(Hi, Lo: UInt64): TIpAddress;
function Ipv4FromPacked(const B: TByteArray): TIpAddress;
function Ipv6FromPacked(const B: TByteArray): TIpAddress;
function IpFromPacked(const B: TByteArray): TIpAddress;
function IpPacked(const A: TIpAddress): TByteArray;
function IpToString(const A: TIpAddress): string;
function IpExploded(const A: TIpAddress): string;
function IpReversePointer(const A: TIpAddress): string;
function IpEqual(const A, B: TIpAddress): Boolean;
function IpCompare(const A, B: TIpAddress): Integer;
function Ipv4Mapped(const A: TIpAddress; out V4: TIpAddress): Boolean;
function IpTeredo(const A: TIpAddress; out Server, Client: TIpAddress): Boolean;
function IpSixtoFour(const A: TIpAddress; out V4: TIpAddress): Boolean;
function IpIsPrivate(const A: TIpAddress): Boolean;
function IpIsGlobal(const A: TIpAddress): Boolean;
function IpIsLoopback(const A: TIpAddress): Boolean;
function IpIsLinkLocal(const A: TIpAddress): Boolean;
function IpIsMulticast(const A: TIpAddress): Boolean;
function IpIsReserved(const A: TIpAddress): Boolean;
function IpIsUnspecified(const A: TIpAddress): Boolean;
function IpV6IsSiteLocal(const A: TIpAddress): Boolean;

function ParseIpv4Network(const S: string; Strict: Boolean = True): TIpNetwork;
function ParseIpv6Network(const S: string; Strict: Boolean = True): TIpNetwork;
function ParseIpNetworkStr(const S: string; Strict: Boolean = True): TIpNetwork;
function MakeIpv4Network(const Addr: TIpAddress; PrefixLen: Integer;
  Strict: Boolean = True): TIpNetwork;
function MakeIpv6Network(const Addr: TIpAddress; PrefixLen: Integer;
  Strict: Boolean = True): TIpNetwork;
function IpNetworkToString(const N: TIpNetwork): string;
function NetEqual(const A, B: TIpNetwork): Boolean;
function NetCompare(const A, B: TIpNetwork): Integer;
function NetNetworkAddress(const N: TIpNetwork): TIpAddress;
function NetBroadcastAddress(const N: TIpNetwork): TIpAddress;
function NetNetmask(const N: TIpNetwork): TIpAddress;
function NetHostmask(const N: TIpNetwork): TIpAddress;
function NetNumAddresses(const N: TIpNetwork): string;
function NetNumAddresses64(const N: TIpNetwork): UInt64;
function NetWithPrefixlen(const N: TIpNetwork): string;
function NetWithNetmask(const N: TIpNetwork): string;
function NetWithHostmask(const N: TIpNetwork): string;
function NetContainsAddr(const N: TIpNetwork; const A: TIpAddress): Boolean;
function NetOverlaps(const A, B: TIpNetwork): Boolean;
function NetSubnetOf(const N, Other: TIpNetwork): Boolean;
function NetSupernetOf(const N, Other: TIpNetwork): Boolean;
function NetIsPrivate(const N: TIpNetwork): Boolean;
function NetIsGlobal(const N: TIpNetwork): Boolean;
function NetIsLoopback(const N: TIpNetwork): Boolean;
function NetIsLinkLocal(const N: TIpNetwork): Boolean;
function NetIsMulticast(const N: TIpNetwork): Boolean;
function NetIsReserved(const N: TIpNetwork): Boolean;
function NetIsUnspecified(const N: TIpNetwork): Boolean;
function NetV6IsSiteLocal(const N: TIpNetwork): Boolean;
function NetSubnets(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpNetworkArray;
function NetSupernet(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpNetwork;
function NetAddressExclude(const N, Other: TIpNetwork): TIpNetworkArray;

function ParseIpv4Interface(const S: string): TIpInterface;
function ParseIpv6Interface(const S: string): TIpInterface;
function ParseIpInterfaceStr(const S: string): TIpInterface;
function IfaceIp(const I: TIpInterface): TIpAddress;
function IfaceNetwork(const I: TIpInterface): TIpNetwork;
function IfaceToString(const I: TIpInterface): string;
function IfaceWithPrefixlen(const I: TIpInterface): string;
function IfaceWithNetmask(const I: TIpInterface): string;
function IfaceWithHostmask(const I: TIpInterface): string;

{ ==== Depth pass 2026-12-17 ====
  Lazy iteration (network __iter__, hosts(), subnets()), indexing,
  address arithmetic, int(), v4/v6_int_to_packed, collapse_addresses
  and summarize_address_range. }
type
  EIpIndexError = class(Exception);

  { A lazy address range: IpIterNext yields each address in turn. }
  TIpAddressIterator = record
    Version: Integer;
    CurHi, CurLo: UInt64;
    LastHi, LastLo: UInt64;   { inclusive }
    Done: Boolean;
  end;

  { A lazy subnets() generator. }
  TIpSubnetIterator = record
    Version: Integer;
    NewPrefixLen: Integer;
    CurHi, CurLo: UInt64;
    LastHi, LastLo: UInt64;   { start of the last subnet, inclusive }
    StepHi, StepLo: UInt64;
    Done: Boolean;
  end;

{ iter(network): every address from network to broadcast. }
function NetIter(const N: TIpNetwork): TIpAddressIterator;
{ network.hosts(): IPv4 skips network and broadcast, IPv6 skips the
  Subnet-Router anycast address; /31 and /127 give every address,
  /32 and /128 the one address. }
function NetHosts(const N: TIpNetwork): TIpAddressIterator;
function IpIterNext(var It: TIpAddressIterator; out A: TIpAddress): Boolean;
{ network[Index], negative indices counting from the broadcast
  address; EIpIndexError 'address out of range'. }
function NetGetItem(const N: TIpNetwork; Index: Int64): TIpAddress;
{ subnets() without materializing (no 2^20 cap); same errors as
  NetSubnets. }
function NetSubnetsIter(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpSubnetIterator;
function NetSubnetsNext(var It: TIpSubnetIterator;
  out Net: TIpNetwork): Boolean;

{ int(address) as a decimal string. }
function IpToDecimal(const A: TIpAddress): string;
{ ip_address(int), the int as its decimal digits: IPv4 if it fits. With
  Version 4 or 6 it is IPv4Address(int) or IPv6Address(int) }
function IpFromDecimal(const Digits: string;
  Version: Integer = 0): TIpAddress;
{ address + Delta and address - Delta, raising EAddressValueError
  '<n> (< 0) ...' or '<n> (>= 2**32) ...' as the address class
  constructor does; the scope id is dropped, as in CPython. }
function IpAddInt(const A: TIpAddress; Delta: Int64): TIpAddress;
function IpSubInt(const A: TIpAddress; Delta: Int64): TIpAddress;
{ v4_int_to_packed / v6_int_to_packed. }
function V4IntToPacked(V: Int64): TByteArray;
function V6IntToPacked(Hi, Lo: UInt64): TByteArray;

{ summarize_address_range(first, last). }
function SummarizeAddressRange(const First, Last: TIpAddress): TIpNetworkArray;
{ collapse_addresses over networks (pass an address as its /32 or
  /128 host network). }
function CollapseAddresses(const Nets: array of TIpNetwork): TIpNetworkArray;
  overload;
{ the same for networks, addresses and interfaces together }
function CollapseAddresses(const Items: array of TIpMixedKey):
  TIpNetworkArray; overload;

{ A key for sorting networks and addresses together: IPv4 before IPv6,
  then by the address, where the address itself goes before a network
  that begins with it, and then the larger network first. }
function GetMixedTypeKey(const A: TIpAddress): TIpMixedKey; overload;
function GetMixedTypeKey(const N: TIpNetwork): TIpMixedKey; overload;
function GetMixedTypeKey(const I: TIpInterface): TIpMixedKey; overload;
{ less than 0, 0 or more }
function IpMixedCompare(const A, B: TIpMixedKey): Integer;
{ sorted(..., key=get_mixed_type_key), which is stable }
procedure IpMixedSort(var Keys: array of TIpMixedKey);
{ the address or the network of the key }
function IpMixedToString(const Key: TIpMixedKey): string;

{ format(address, spec): b, x, X and n with # and _, or a spec for the
  text of the address }
function IpFormat(const A: TIpAddress; const Spec: string): string;
function IfaceFormat(const I: TIpInterface; const Spec: string): string;
{ repr() }
function IpRepr(const A: TIpAddress): string;
function NetRepr(const N: TIpNetwork): string;
function IfaceRepr(const I: TIpInterface): string;

{ network.exploded and network.reverse_pointer }
function NetExploded(const N: TIpNetwork): string;
function NetReversePointer(const N: TIpNetwork): string;
{ network.compare_networks(other): -1, 0 or 1 }
function NetCompareNetworks(const A, B: TIpNetwork): Integer;
{ ip_network((address, mask)), the mask as the text after a slash }
function NetFromMask(const Addr: TIpAddress; const Mask: string;
  Strict: Boolean = True): TIpNetwork;

{ ip_interface((address, mask)) }
function IfaceFromMask(const Addr: TIpAddress;
  const Mask: string): TIpInterface;
function IfaceNetmask(const I: TIpInterface): TIpAddress;
function IfaceHostmask(const I: TIpInterface): TIpAddress;
function IfaceExploded(const I: TIpInterface): string;
function IfaceReversePointer(const I: TIpInterface): string;
function IfaceEqual(const A, B: TIpInterface): Boolean;
{ first the networks, then the addresses }
function IfaceCompare(const A, B: TIpInterface): Integer;
{ for IPv6 the whole network has to be so; all other properties are those
  of the address }
function IfaceIsUnspecified(const I: TIpInterface): Boolean;
function IfaceIsLoopback(const I: TIpInterface): Boolean;

implementation

uses
  Json, BigNum, StringX;

{ ---- small helpers ---- }

function ReprStr(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    { the text is taken byte by byte }
    B := Byte(Ord(S[I]));
    case B of
      { a quote gets a backslash in front }
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      { other control characters as hex numbers }
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

function BytesRepr(const B: TByteArray): string;
var
  I, V: Integer;
begin
  Result := 'b''';
  for I := 0 to High(B) do
  begin
    V := B[I];
    if V = 39 then
      Result := Result + '\' + ''''
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Format('\x%.2x', [V]);
  end;
  Result := Result + '''';
end;

function SplitChar(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    { one step past the end closes the last part }
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function SplitMax(const S: string; Sep: Char; MaxSplit: Integer): TStringArray;
var
  I, Start, Count: Integer;
begin
  Result := nil;
  Start := 1;
  Count := 0;
  for I := 1 to Length(S) do
    { after so many cuts the rest stays in one piece }
    if (S[I] = Sep) and (Count < MaxSplit) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
      Inc(Count);
    end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
end;

function IsDigitCh(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsHexCh(C: Char): Boolean;
begin
  Result := IsDigitCh(C) or ((C >= 'a') and (C <= 'f')) or
    ((C >= 'A') and (C <= 'F'));
end;

function HexValCh(C: Char): Integer;
begin
  if IsDigitCh(C) then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - Ord('a') + 10
  else
    Result := Ord(C) - Ord('A') + 10;
end;

procedure Shl128(var Hi, Lo: UInt64; N: Integer);
begin
  if N = 0 then
    Exit;
  { the low half moves into the high half }
  if N >= 64 then
  begin
    Hi := Lo shl (N - 64);
    Lo := 0;
  end
  else
  begin
    { the bits that leave Lo come in at the bottom of Hi }
    Hi := (Hi shl N) or (Lo shr (64 - N));
    Lo := Lo shl N;
  end;
end;

procedure Shr128(var Hi, Lo: UInt64; N: Integer);
begin
  if N = 0 then
    Exit;
  if N >= 64 then
  begin
    Lo := Hi shr (N - 64);
    Hi := 0;
  end
  else
  begin
    Lo := (Lo shr N) or (Hi shl (64 - N));
    Hi := Hi shr N;
  end;
end;

function Cmp128(AHi, ALo, BHi, BLo: UInt64): Integer;
begin
  { the high half decides first }
  if AHi < BHi then
    Exit(-1);
  if AHi > BHi then
    Exit(1);
  if ALo < BLo then
    Exit(-1);
  if ALo > BLo then
    Exit(1);
  Result := 0;
end;

function ExtractBits(Hi, Lo: UInt64; Shift, Width: Integer): UInt64;
var
  Mask: UInt64;
begin
  { a shift by 64 would do nothing, so take all ones at once }
  if Width >= 64 then
    Mask := High(UInt64)
  else
    Mask := (UInt64(1) shl Width) - 1;
  { only bits from the high half }
  if Shift >= 64 then
    Result := (Hi shr (Shift - 64)) and Mask
  { only bits from the low half }
  else if Shift + Width <= 64 then
    Result := (Lo shr Shift) and Mask
  else
    { some of both }
    Result := ((Lo shr Shift) or (Hi shl (64 - Shift))) and Mask;
end;

function V4Mask(PrefixLen: Integer): UInt32;
begin
  { a shift by 32 would do nothing at all }
  if PrefixLen = 0 then
    Result := 0
  else if PrefixLen >= 32 then
    Result := UInt32($FFFFFFFF)
  else
    Result := UInt32($FFFFFFFF) shl (32 - PrefixLen);
end;

procedure Mask128For(Version, PrefixLen: Integer; out MHi, MLo: UInt64);
begin
  { an IPv4 address only uses the low half }
  if Version = 4 then
  begin
    MHi := 0;
    MLo := UInt64(V4Mask(PrefixLen));
  end
  { the same for shifts by 64 and more }
  else if PrefixLen = 0 then
  begin
    MHi := 0;
    MLo := 0;
  end
  else if PrefixLen >= 128 then
  begin
    MHi := High(UInt64);
    MLo := High(UInt64);
  end
  else if PrefixLen < 64 then
  begin
    MHi := High(UInt64) shl (64 - PrefixLen);
    MLo := 0;
  end
  else if PrefixLen = 64 then
  begin
    MHi := High(UInt64);
    MLo := 0;
  end
  else
  begin
    MHi := High(UInt64);
    MLo := High(UInt64) shl (128 - PrefixLen);
  end;
end;

function AddrEqual128(const A: TIpAddress; const B: TIpAddress): Boolean;
begin
  Result := (A.Hi = B.Hi) and (A.Lo = B.Lo);
end;

function MakeAddr(Version: Integer; Hi, Lo: UInt64): TIpAddress;
begin
  Result.Version := Version;
  Result.Hi := Hi;
  Result.Lo := Lo;
  Result.ScopeId := '';
end;

{ ---- IPv4 parsing ---- }

function ParseOctet(const OctetStr: string; out Msg: string): Integer;
var
  I, V: Integer;
begin
  { a negative result means an error, with the text in Msg }
  Result := -1;
  Msg := '';
  if OctetStr = '' then
  begin
    Msg := 'Empty octet not permitted';
    Exit;
  end;
  for I := 1 to Length(OctetStr) do
    if not IsDigitCh(OctetStr[I]) then
    begin
      Msg := Format('Only decimal digits permitted in %s', [ReprStr(OctetStr)]);
      Exit;
    end;
  if Length(OctetStr) > 3 then
  begin
    Msg := Format('At most 3 characters permitted in %s', [ReprStr(OctetStr)]);
    Exit;
  end;
  { some systems read a leading zero as octal, so it is not allowed }
  if (OctetStr <> '0') and (OctetStr[1] = '0') then
  begin
    Msg := Format('Leading zeros are not permitted in %s', [ReprStr(OctetStr)]);
    Exit;
  end;
  V := 0;
  for I := 1 to Length(OctetStr) do
    V := V * 10 + (Ord(OctetStr[I]) - Ord('0'));
  { three digits can still be too much }
  if V > 255 then
  begin
    Msg := Format('Octet %d (> 255) not permitted', [V]);
    Exit;
  end;
  Result := V;
end;

function Ipv4IntFromString(const IpStr: string): UInt32;
var
  Octets: TStringArray;
  I, V: Integer;
  Msg: string;
begin
  if IpStr = '' then
    raise EAddressValueError.Create('Address cannot be empty');
  Octets := SplitChar(IpStr, '.');
  if Length(Octets) <> 4 then
    raise EAddressValueError.Create(
      Format('Expected 4 octets in %s', [ReprStr(IpStr)]));
  Result := 0;
  for I := 0 to 3 do
  begin
    V := ParseOctet(Octets[I], Msg);
    if V < 0 then
      raise EAddressValueError.Create(
        Format('%s in %s', [Msg, ReprStr(IpStr)]));
    { the first number is the highest byte }
    Result := (Result shl 8) or UInt32(V);
  end;
end;

function Ipv4ToString(V: UInt32): string;
begin
  Result := Format('%d.%d.%d.%d', [Integer(V shr 24),
    Integer((V shr 16) and $FF), Integer((V shr 8) and $FF),
    Integer(V and $FF)]);
end;

function ParseIpv4Address(const S: string): TIpAddress;
begin
  if Pos('/', S) > 0 then
    raise EAddressValueError.Create(
      Format('Unexpected ''/'' in %s', [ReprStr(S)]));
  Result := MakeAddr(4, 0, UInt64(Ipv4IntFromString(S)));
end;

function Ipv4FromUInt32(V: UInt32): TIpAddress;
begin
  Result := MakeAddr(4, 0, UInt64(V));
end;

function CheckIntAddress(V: Int64; Version, MaxPrefixLen: Integer): UInt32;
begin
  if V < 0 then
    raise EAddressValueError.Create(Format(
      '%d (< 0) is not permitted as an IPv%d address', [V, Version]));
  if Version = 4 then
  begin
    { more than 32 bits }
    if UInt64(V) > UInt64($FFFFFFFF) then
      raise EAddressValueError.Create(Format(
        '%d (>= 2**%d) is not permitted as an IPv%d address',
        [V, MaxPrefixLen, Version]));
    Result := UInt32(V);
  end
  else
    Result := UInt32(V);
end;

function Ipv4FromInt64(V: Int64): TIpAddress;
begin
  Result := MakeAddr(4, 0, UInt64(CheckIntAddress(V, 4, 32)));
end;

{ ---- IPv6 parsing ---- }

function ParseHextet(const HS: string; out Msg: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  Msg := '';
  for I := 1 to Length(HS) do
    if not IsHexCh(HS[I]) then
    begin
      Msg := Format('Only hex digits permitted in %s', [ReprStr(HS)]);
      Exit;
    end;
  { one part has 16 bits }
  if Length(HS) > 4 then
  begin
    Msg := Format('At most 4 characters permitted in %s', [ReprStr(HS)]);
    Exit;
  end;
  if HS = '' then
  begin
    Msg := 'invalid literal for int() with base 16: ''''';
    Exit;
  end;
  Result := 0;
  for I := 1 to Length(HS) do
    Result := (Result shl 4) or HexValCh(HS[I]);
end;

procedure V6IntFromString(const IpStr: string; out Hi, Lo: UInt64);
var
  Parts: TStringArray;
  I, SkipIndex, PartsHi, PartsLo, PartsSkipped, V, V4Int: Integer;
  Msg: string;
  LastPart: string;
begin
  Hi := 0;
  Lo := 0;
  if IpStr = '' then
    raise EAddressValueError.Create('Address cannot be empty');
  { the longest valid form has 45 characters }
  if Length(IpStr) > 45 then
  begin
    { show only both ends of a very long text }
    if Length(IpStr) > 100 then
      raise EAddressValueError.Create(Format(
        'At most 45 characters expected in %s',
        [ReprStr(Copy(IpStr, 1, 45) +
          Format('(%d chars elided)', [Length(IpStr) - 90]) +
          Copy(IpStr, Length(IpStr) - 44, 45))]))
    else
      raise EAddressValueError.Create(Format(
        'At most 45 characters expected in %s', [ReprStr(IpStr)]));
  end;
  { one more than allowed, so that too many can be noticed }
  Parts := SplitMax(IpStr, ':', 9);
  if Length(Parts) < 3 then
    raise EAddressValueError.Create(Format(
      'At least 3 parts expected in %s', [ReprStr(IpStr)]));
  { the last part can be written like an IPv4 address }
  if Pos('.', Parts[High(Parts)]) > 0 then
  begin
    LastPart := Parts[High(Parts)];
    SetLength(Parts, Length(Parts) - 1);
    try
      V4Int := Integer(Ipv4IntFromString(LastPart));
    except
      on E: EAddressValueError do
        raise EAddressValueError.Create(
          Format('%s in %s', [E.Message, ReprStr(IpStr)]));
    end;
    { turn it into two normal parts }
    SetLength(Parts, Length(Parts) + 2);
    Parts[Length(Parts) - 2] := Format('%x', [(V4Int shr 16) and $FFFF]);
    Parts[Length(Parts) - 1] := Format('%x', [V4Int and $FFFF]);
  end;
  if Length(Parts) > 9 then
    raise EAddressValueError.Create(Format(
      'At most 8 colons permitted in %s', [ReprStr(IpStr)]));
  { an empty part inside stands for :: }
  SkipIndex := -1;
  for I := 1 to Length(Parts) - 2 do
    if Parts[I] = '' then
    begin
      if SkipIndex >= 0 then
        raise EAddressValueError.Create(Format(
          'At most one ''::'' permitted in %s', [ReprStr(IpStr)]));
      SkipIndex := I;
    end;
  if SkipIndex >= 0 then
  begin
    PartsHi := SkipIndex;
    PartsLo := Length(Parts) - SkipIndex - 1;
    { the text begins with :: }
    if Parts[0] = '' then
    begin
      Dec(PartsHi);
      if PartsHi <> 0 then
        raise EAddressValueError.Create(Format(
          'Leading '':'' only permitted as part of ''::'' in %s',
          [ReprStr(IpStr)]));
    end;
    { the text ends with :: }
    if Parts[High(Parts)] = '' then
    begin
      Dec(PartsLo);
      if PartsLo <> 0 then
        raise EAddressValueError.Create(Format(
          'Trailing '':'' only permitted as part of ''::'' in %s',
          [ReprStr(IpStr)]));
    end;
    { so many zeros does the sign stand for }
    PartsSkipped := 8 - (PartsHi + PartsLo);
    if PartsSkipped < 1 then
      raise EAddressValueError.Create(Format(
        'Expected at most 7 other parts with ''::'' in %s',
        [ReprStr(IpStr)]));
  end
  else
  begin
    if Length(Parts) <> 8 then
      raise EAddressValueError.Create(Format(
        'Exactly 8 parts expected without ''::'' in %s', [ReprStr(IpStr)]));
    if Parts[0] = '' then
      raise EAddressValueError.Create(Format(
        'Leading '':'' only permitted as part of ''::'' in %s',
        [ReprStr(IpStr)]));
    if Parts[High(Parts)] = '' then
      raise EAddressValueError.Create(Format(
        'Trailing '':'' only permitted as part of ''::'' in %s',
        [ReprStr(IpStr)]));
    PartsHi := Length(Parts);
    PartsLo := 0;
    PartsSkipped := 0;
  end;
  try
    { the parts before the :: }
    for I := 0 to PartsHi - 1 do
    begin
      V := ParseHextet(Parts[I], Msg);
      if V < 0 then
        raise EAddressValueError.Create(
          Format('%s in %s', [Msg, ReprStr(IpStr)]));
      Shl128(Hi, Lo, 16);
      Lo := Lo or UInt64(V);
    end;
    { the zeros between }
    Shl128(Hi, Lo, 16 * PartsSkipped);
    { the parts after the :: }
    for I := Length(Parts) - PartsLo to High(Parts) do
    begin
      V := ParseHextet(Parts[I], Msg);
      if V < 0 then
        raise EAddressValueError.Create(
          Format('%s in %s', [Msg, ReprStr(IpStr)]));
      Shl128(Hi, Lo, 16);
      Lo := Lo or UInt64(V);
    end;
  except
    on E: EAddressValueError do
      raise;
  end;
end;

function ParseIpv6Address(const S: string): TIpAddress;
var
  AddrStr, ScopeId: string;
  PctPos: Integer;
  Hi, Lo: UInt64;
begin
  if Pos('/', S) > 0 then
    raise EAddressValueError.Create(
      Format('Unexpected ''/'' in %s', [ReprStr(S)]));
  PctPos := Pos('%', S);
  AddrStr := S;
  ScopeId := '';
  { after the percent sign comes the name of a network card }
  if PctPos > 0 then
  begin
    AddrStr := Copy(S, 1, PctPos - 1);
    ScopeId := Copy(S, PctPos + 1, Length(S));
    { it must be there, and only once }
    if (ScopeId = '') or (Pos('%', ScopeId) > 0) then
      raise EAddressValueError.Create(Format(
        'Invalid IPv6 address: "%s"', [ReprStr(S)]));
  end;
  V6IntFromString(AddrStr, Hi, Lo);
  Result := MakeAddr(6, Hi, Lo);
  Result.ScopeId := ScopeId;
end;

function Ipv6FromHiLo(Hi, Lo: UInt64): TIpAddress;
begin
  Result := MakeAddr(6, Hi, Lo);
end;

{ ---- packed ---- }

function Ipv4FromPacked(const B: TByteArray): TIpAddress;
var
  I: Integer;
  V: UInt32;
begin
  if Length(B) <> 4 then
    raise EAddressValueError.Create(Format(
      '%s (len %d != %d) is not permitted as an IPv%d address',
      [BytesRepr(B), Length(B), 4, 4]));
  V := 0;
  { the first byte is the highest one }
  for I := 0 to 3 do
    V := (V shl 8) or UInt32(B[I]);
  Result := MakeAddr(4, 0, UInt64(V));
end;

function Ipv6FromPacked(const B: TByteArray): TIpAddress;
var
  I: Integer;
  Hi, Lo: UInt64;
begin
  if Length(B) <> 16 then
    raise EAddressValueError.Create(Format(
      '%s (len %d != %d) is not permitted as an IPv%d address',
      [BytesRepr(B), Length(B), 16, 6]));
  Hi := 0;
  Lo := 0;
  for I := 0 to 7 do
    Hi := (Hi shl 8) or UInt64(B[I]);
  for I := 8 to 15 do
    Lo := (Lo shl 8) or UInt64(B[I]);
  Result := MakeAddr(6, Hi, Lo);
end;

function IpFromPacked(const B: TByteArray): TIpAddress;
begin
  if Length(B) = 4 then
    Exit(Ipv4FromPacked(B));
  if Length(B) = 16 then
    Exit(Ipv6FromPacked(B));
  raise EIpError.Create(Format(
    '%s does not appear to be an IPv4 or IPv6 address', [BytesRepr(B)]));
end;

function IpPacked(const A: TIpAddress): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  if A.Version = 4 then
  begin
    SetLength(Result, 4);
    { the highest byte goes first }
    for I := 0 to 3 do
      Result[I] := Byte((A.Lo shr (24 - I * 8)) and $FF);
  end
  else
  begin
    SetLength(Result, 16);
    for I := 0 to 7 do
      Result[I] := Byte((A.Hi shr (56 - I * 8)) and $FF);
    for I := 0 to 7 do
      Result[8 + I] := Byte((A.Lo shr (56 - I * 8)) and $FF);
  end;
end;

{ ---- formatting ---- }

function HextetsOf(const A: TIpAddress): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 8);
  for I := 0 to 7 do
    Result[I] := Integer(ExtractBits(A.Hi, A.Lo, 112 - I * 16, 16));
end;

function CompressHextets(Hextets: TStringArray): TStringArray;
var
  BestStart, BestLen, CurStart, CurLen, I, BestEnd, J: Integer;
  Work, Rebuilt: TStringArray;
begin
  BestStart := -1;
  BestLen := 0;
  CurStart := -1;
  CurLen := 0;
  { look for the longest row of zeros }
  for I := 0 to High(Hextets) do
  begin
    if Hextets[I] = '0' then
    begin
      Inc(CurLen);
      if CurStart = -1 then
        CurStart := I;
      { a later row of the same length does not count }
      if CurLen > BestLen then
      begin
        BestLen := CurLen;
        BestStart := CurStart;
      end;
    end
    else
    { the row ends here }
    begin
      CurLen := 0;
      CurStart := -1;
    end;
  end;
  Result := Hextets;
  { a single zero is not made shorter }
  if BestLen > 1 then
  begin
    Work := Hextets;
    BestEnd := BestStart + BestLen;
    { at the end, one more colon is needed }
    if BestEnd = Length(Work) then
    begin
      SetLength(Work, Length(Work) + 1);
      Work[High(Work)] := '';
    end;
    Rebuilt := nil;
    for I := 0 to BestStart - 1 do
    begin
      SetLength(Rebuilt, Length(Rebuilt) + 1);
      Rebuilt[High(Rebuilt)] := Work[I];
    end;
    { an empty part gives the two colons }
    SetLength(Rebuilt, Length(Rebuilt) + 1);
    Rebuilt[High(Rebuilt)] := '';
    for I := BestEnd to High(Work) do
    begin
      SetLength(Rebuilt, Length(Rebuilt) + 1);
      Rebuilt[High(Rebuilt)] := Work[I];
    end;
    { the same at the start }
    if BestStart = 0 then
    begin
      SetLength(Rebuilt, Length(Rebuilt) + 1);
      for J := High(Rebuilt) downto 1 do
        Rebuilt[J] := Rebuilt[J - 1];
      Rebuilt[0] := '';
    end;
    Result := Rebuilt;
  end;
end;

function JoinColon(const Parts: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + ':';
    Result := Result + Parts[I];
  end;
end;

function HexLower(V: UInt64): string;
const
  DigitsHex: string = '0123456789abcdef';
var
  Tmp: array[1..16] of Char;
  N, I: Integer;
begin
  if V = 0 then
    Exit('0');
  N := 0;
  while V > 0 do
  { the lowest digit comes first, so turn them round later }
  begin
    Inc(N);
    Tmp[N] := DigitsHex[(V and 15) + 1];
    V := V shr 4;
  end;
  Result := '';
  for I := N downto 1 do
    Result := Result + Tmp[I];
end;

function HexLowerPad(V: UInt64; Width: Integer): string;
var
  I: Integer;
begin
  Result := HexLower(V);
  while Length(Result) < Width do
    Result := '0' + Result;
  I := Length(Result);
  if I > Width then
    Result := Copy(Result, I - Width + 1, Width);
end;

function V6StringFromHiLo(Hi, Lo: UInt64): string;
var
  Hextets: TStringArray;
  I: Integer;
  A: TIpAddress;
begin
  A := MakeAddr(6, Hi, Lo);
  SetLength(Hextets, 8);
  for I := 0 to 7 do
    Hextets[I] := HexLower(UInt64(HextetsOf(A)[I]));
  Result := JoinColon(CompressHextets(Hextets));
end;

function Ipv4MappedAddr(const A: TIpAddress; out V4: TIpAddress): Boolean;
begin
  { the form ::ffff:1.2.3.4 }
  Result := (A.Version = 6) and (A.Hi = 0) and
    ((A.Lo shr 32) = UInt64($FFFF));
  if Result then
    V4 := MakeAddr(4, 0, A.Lo and UInt64($FFFFFFFF));
end;

function Ipv4Mapped(const A: TIpAddress; out V4: TIpAddress): Boolean;
begin
  Result := Ipv4MappedAddr(A, V4);
end;

function IpToString(const A: TIpAddress): string;
var
  V4: TIpAddress;
  Hi96Hi, Hi96Lo: UInt64;
begin
  if A.Version = 4 then
    Exit(Ipv4ToString(UInt32(A.Lo)));
  if Ipv4MappedAddr(A, V4) then
  begin
    { the first 96 bits as usual, then the IPv4 form }
    Hi96Hi := A.Hi;
    Hi96Lo := A.Lo shr 32;
    Result := V6StringFromHiLo(Hi96Hi, Hi96Lo) + ':' + IpToString(V4);
  end
  else
    Result := V6StringFromHiLo(A.Hi, A.Lo);
  if A.ScopeId <> '' then
    Result := Result + '%' + A.ScopeId;
end;

function V6ExplodedPlain(const A: TIpAddress): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  SetLength(Parts, 8);
  for I := 0 to 7 do
    Parts[I] := HexLowerPad(UInt64(HextetsOf(A)[I]), 4);
  Result := JoinColon(Parts);
end;

function IpExploded(const A: TIpAddress): string;
var
  V4: TIpAddress;
  DummyHi, DummyLo: UInt64;
begin
  if A.Version = 4 then
    Exit(IpToString(A));
  if A.ScopeId <> '' then
    { CPython re-parses str(self) including the scope id and fails;
      replicate (the exception message comes from that parse). }
    V6IntFromString(IpToString(A), DummyHi, DummyLo);
  if Ipv4MappedAddr(A, V4) then
    { the first six parts with their colons are 30 characters }
    Result := Copy(V6ExplodedPlain(A), 1, 30) + IpToString(V4)
  else
    Result := V6ExplodedPlain(A);
end;

{ the characters from the last to the first, without the colons }
function ReverseDigits(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Length(S) downto 1 do
    if S[I] <> ':' then
      Result := Result + S[I] + '.';
  Result := Result + 'ip6.arpa';
end;

function IpReversePointer(const A: TIpAddress): string;
var
  V4: TIpAddress;
  S: string;
  Hi, Lo: UInt64;
begin
  { CPython reads the text with the scope id here, and fails }
  if A.ScopeId <> '' then
    V6IntFromString(IpToString(A), Hi, Lo);
  if A.Version = 4 then
    { the last number comes first in the DNS }
    Exit(Format('%d.%d.%d.%d.in-addr.arpa', [
      Integer(A.Lo and $FF), Integer((A.Lo shr 8) and $FF),
      Integer((A.Lo shr 16) and $FF), Integer((A.Lo shr 24) and $FF)]));
  if Ipv4MappedAddr(A, V4) then
  begin
    S := Copy(V6ExplodedPlain(A), 1, 30) + HexLowerPad(V4.Lo, 8);
  end
  else
    S := V6ExplodedPlain(A);
  Result := ReverseDigits(S);
end;

function IpEqual(const A, B: TIpAddress): Boolean;
begin
  Result := (A.Version = B.Version) and (A.Hi = B.Hi) and (A.Lo = B.Lo) and
    (A.ScopeId = B.ScopeId);
end;

function IpCompare(const A, B: TIpAddress): Integer;
begin
  { only the same version can be compared }
  if A.Version <> B.Version then
    raise EIpTypeError.Create(Format(
      '%s and %s are not of the same version',
      [IpToString(A), IpToString(B)]));
  Result := Cmp128(A.Hi, A.Lo, B.Hi, B.Lo);
end;

function IpTeredo(const A: TIpAddress; out Server, Client: TIpAddress): Boolean;
begin
  Result := (A.Version = 6) and
    { 2001:0::/32 }
    (ExtractBits(A.Hi, A.Lo, 96, 32) = UInt64($20010000));
  if Result then
  begin
    Server := MakeAddr(4, 0, ExtractBits(A.Hi, A.Lo, 64, 32));
    { the client is stored with all bits turned }
    Client := MakeAddr(4, 0, UInt64(UInt32(not A.Lo)));
  end;
end;

function IpSixtoFour(const A: TIpAddress; out V4: TIpAddress): Boolean;
begin
  Result := (A.Version = 6) and
    { 2002::/16, and then 32 bits of IPv4 }
    (ExtractBits(A.Hi, A.Lo, 112, 16) = UInt64($2002));
  if Result then
    V4 := MakeAddr(4, 0, ExtractBits(A.Hi, A.Lo, 80, 32));
end;

{ ---- special-registry properties ---- }

type
  { a network as constants of this unit }
  TIP4NetConst = record
    Net: UInt32;
    PrefixLen: Integer;
  end;
  TIP6NetConst = record
    Hi: UInt64;
    Lo: UInt64;
    PrefixLen: Integer;
  end;

{ the lists follow the registries of the IANA }
const
  V4_PRIVATE: array[0..13] of TIP4NetConst = (
    (Net: $00000000; PrefixLen: 8),
    (Net: $0A000000; PrefixLen: 8),
    (Net: $7F000000; PrefixLen: 8),
    (Net: $A9FE0000; PrefixLen: 16),
    (Net: $AC100000; PrefixLen: 12),
    (Net: $C0000000; PrefixLen: 24),
    (Net: $C00000AA; PrefixLen: 31),
    (Net: $C0000200; PrefixLen: 24),
    (Net: $C0A80000; PrefixLen: 16),
    (Net: $C6120000; PrefixLen: 15),
    (Net: $C6336400; PrefixLen: 24),
    (Net: $CB007100; PrefixLen: 24),
    (Net: $F0000000; PrefixLen: 4),
    (Net: $FFFFFFFF; PrefixLen: 32)
  );
  { parts of a private network that are public again }
  V4_PRIVATE_EXC: array[0..1] of TIP4NetConst = (
    (Net: $C0000009; PrefixLen: 32),
    (Net: $C000000A; PrefixLen: 32)
  );
  V6_PRIVATE: array[0..10] of TIP6NetConst = (
    (Hi: UInt64($0000000000000000); Lo: UInt64($0000000000000001); PrefixLen: 128),
    (Hi: UInt64($0000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 128),
    (Hi: UInt64($0000000000000000); Lo: UInt64($0000FFFF00000000); PrefixLen: 96),
    (Hi: UInt64($0064FF9B00010000); Lo: UInt64($0000000000000000); PrefixLen: 48),
    (Hi: UInt64($0100000000000000); Lo: UInt64($0000000000000000); PrefixLen: 64),
    (Hi: UInt64($2001000000000000); Lo: UInt64($0000000000000000); PrefixLen: 23),
    (Hi: UInt64($20010DB800000000); Lo: UInt64($0000000000000000); PrefixLen: 32),
    (Hi: UInt64($2002000000000000); Lo: UInt64($0000000000000000); PrefixLen: 16),
    (Hi: UInt64($3FFF000000000000); Lo: UInt64($0000000000000000); PrefixLen: 20),
    (Hi: UInt64($FC00000000000000); Lo: UInt64($0000000000000000); PrefixLen: 7),
    (Hi: UInt64($FE800000) shl 32; Lo: UInt64($0000000000000000); PrefixLen: 10)
  );
  V6_PRIVATE_EXC: array[0..5] of TIP6NetConst = (
    (Hi: UInt64($2001000100000000); Lo: UInt64($0000000000000001); PrefixLen: 128),
    (Hi: UInt64($2001000100000000); Lo: UInt64($0000000000000002); PrefixLen: 128),
    (Hi: UInt64($2001000300000000); Lo: UInt64($0000000000000000); PrefixLen: 32),
    (Hi: UInt64($2001000401120000); Lo: UInt64($0000000000000000); PrefixLen: 48),
    (Hi: UInt64($2001002000000000); Lo: UInt64($0000000000000000); PrefixLen: 28),
    (Hi: UInt64($2001003000000000); Lo: UInt64($0000000000000000); PrefixLen: 28)
  );
  V6_RESERVED: array[0..14] of TIP6NetConst = (
    (Hi: UInt64($0000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 8),
    (Hi: UInt64($0100000000000000); Lo: UInt64($0000000000000000); PrefixLen: 8),
    (Hi: UInt64($0200000000000000); Lo: UInt64($0000000000000000); PrefixLen: 7),
    (Hi: UInt64($0400000000000000); Lo: UInt64($0000000000000000); PrefixLen: 6),
    (Hi: UInt64($0800000000000000); Lo: UInt64($0000000000000000); PrefixLen: 5),
    (Hi: UInt64($1000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 4),
    (Hi: UInt64($4000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 3),
    (Hi: UInt64($6000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 3),
    (Hi: UInt64($8000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 3),
    (Hi: UInt64($A000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 3),
    (Hi: UInt64($C000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 3),
    (Hi: UInt64($E000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 4),
    (Hi: UInt64($F000000000000000); Lo: UInt64($0000000000000000); PrefixLen: 5),
    (Hi: UInt64($F800000000000000); Lo: UInt64($0000000000000000); PrefixLen: 6),
    (Hi: UInt64($FE00000000000000); Lo: UInt64($0000000000000000); PrefixLen: 9)
  );

function V4InNet(V: UInt32; Net: UInt32; PrefixLen: Integer): Boolean;
begin
  { the part under the mask must be the same }
  Result := (V and V4Mask(PrefixLen)) = (Net and V4Mask(PrefixLen));
end;

function V4InAny(V: UInt32; const Nets: array of TIP4NetConst): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Nets) do
    if V4InNet(V, Nets[I].Net, Nets[I].PrefixLen) then
      Exit(True);
end;

function V6InNet(Hi, Lo: UInt64; const Net: TIP6NetConst): Boolean;
var
  MHi, MLo: UInt64;
begin
  Mask128For(6, Net.PrefixLen, MHi, MLo);
  Result := ((Hi and MHi) = (Net.Hi and MHi)) and
    ((Lo and MLo) = (Net.Lo and MLo));
end;

function V6InAny(Hi, Lo: UInt64; const Nets: array of TIP6NetConst): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Nets) do
    if V6InNet(Hi, Lo, Nets[I]) then
      Exit(True);
end;

function V4IsPrivate(V: UInt32): Boolean;
begin
  Result := V4InAny(V, V4_PRIVATE) and not V4InAny(V, V4_PRIVATE_EXC);
end;

function V4IsGlobal(V: UInt32): Boolean;
begin
  { 100.64.0.0/10 is shared, so it is neither private nor global }
  Result := (not V4InNet(V, UInt32($64400000), 10)) and not V4IsPrivate(V);
end;

function IpIsPrivate(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
begin
  if A.Version = 4 then
    Exit(V4IsPrivate(UInt32(A.Lo)));
  { an IPv4 address inside: its own rules count }
  if Ipv4MappedAddr(A, V4) then
    Exit(V4IsPrivate(UInt32(V4.Lo)));
  Result := V6InAny(A.Hi, A.Lo, V6_PRIVATE) and
    not V6InAny(A.Hi, A.Lo, V6_PRIVATE_EXC);
end;

function IpIsGlobal(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
begin
  if A.Version = 4 then
    Exit(V4IsGlobal(UInt32(A.Lo)));
  if Ipv4MappedAddr(A, V4) then
    Exit(V4IsGlobal(UInt32(V4.Lo)));
  Result := not IpIsPrivate(A);
end;

function IpIsLoopback(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
begin
  if A.Version = 4 then
    { 127.0.0.0/8 }
    Exit(V4InNet(UInt32(A.Lo), UInt32($7F000000), 8));
  if Ipv4MappedAddr(A, V4) then
    Exit(V4InNet(UInt32(V4.Lo), UInt32($7F000000), 8));
  Result := (A.Hi = 0) and (A.Lo = 1);
end;

function IpIsLinkLocal(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
  N: TIP6NetConst;
begin
  if A.Version = 4 then
    { 169.254.0.0/16 }
    Exit(V4InNet(UInt32(A.Lo), UInt32($A9FE0000), 16));
  if Ipv4MappedAddr(A, V4) then
    Exit(V4InNet(UInt32(V4.Lo), UInt32($A9FE0000), 16));
  { fe80::/10 }
  N.PrefixLen := 10;
  N.Hi := UInt64($FE800000) shl 32;
  N.Lo := 0;
  Result := V6InNet(A.Hi, A.Lo, N);
end;

function IpIsMulticast(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
  N: TIP6NetConst;
begin
  if A.Version = 4 then
    { 224.0.0.0/4 }
    Exit(V4InNet(UInt32(A.Lo), UInt32($E0000000), 4));
  if Ipv4MappedAddr(A, V4) then
    Exit(V4InNet(UInt32(V4.Lo), UInt32($E0000000), 4));
  { ff00::/8 }
  N.PrefixLen := 8;
  N.Hi := UInt64($FF000000) shl 32;
  N.Lo := 0;
  Result := V6InNet(A.Hi, A.Lo, N);
end;

function IpIsReserved(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
begin
  if A.Version = 4 then
    { 240.0.0.0/4 }
    Exit(V4InNet(UInt32(A.Lo), UInt32($F0000000), 4));
  if Ipv4MappedAddr(A, V4) then
    Exit(V4InNet(UInt32(V4.Lo), UInt32($F0000000), 4));
  Result := V6InAny(A.Hi, A.Lo, V6_RESERVED);
end;

function IpIsUnspecified(const A: TIpAddress): Boolean;
var
  V4: TIpAddress;
begin
  if A.Version = 4 then
    Exit(A.Lo = 0);
  if Ipv4MappedAddr(A, V4) then
    Exit(V4.Lo = 0);
  Result := (A.Hi = 0) and (A.Lo = 0);
end;

function IpV6IsSiteLocal(const A: TIpAddress): Boolean;
var
  N: TIP6NetConst;
begin
  if A.Version <> 6 then
    Exit(False);
  { fec0::/10, no longer in use }
  N.PrefixLen := 10;
  N.Hi := UInt64($FEC00000) shl 32;
  N.Lo := 0;
  Result := V6InNet(A.Hi, A.Lo, N);
end;

{ ---- network helpers ---- }

function PrefixFromPrefixString(const S: string; MaxPrefixLen: Integer): Integer;
var
  I, V: Integer;
  Big: Boolean;
begin
  for I := 1 to Length(S) do
    if not IsDigitCh(S[I]) then
      raise ENetmaskValueError.Create(Format('%s is not a valid netmask',
        [ReprStr(S)]));
  if S = '' then
    raise ENetmaskValueError.Create(Format('%s is not a valid netmask',
      [ReprStr(S)]));
  V := 0;
  Big := False;
  for I := 1 to Length(S) do
  begin
    { stop counting once it is too big, so nothing overflows }
    if V <= MaxPrefixLen then
      V := V * 10 + (Ord(S[I]) - Ord('0'))
    else
      Big := True;
  end;
  if Big or (V > MaxPrefixLen) then
    raise ENetmaskValueError.Create(Format('%s is not a valid netmask',
      [ReprStr(S)]));
  Result := V;
end;

function PrefixLenFromIpInt128(Hi, Lo: UInt64; MaxBits: Integer;
  out PrefixLen: Integer): Boolean;
{ True if the value is a contiguous leading-ones netmask. }
var
  I, BitPos: Integer;
  SeenZero: Boolean;
  B: Integer;
begin
  Result := False;
  PrefixLen := 0;
  SeenZero := False;
  for I := 0 to MaxBits - 1 do
  begin
    { from the highest bit down }
    BitPos := MaxBits - 1 - I;
    if BitPos >= 64 then
      B := Integer((Hi shr (BitPos - 64)) and 1)
    else
      B := Integer((Lo shr BitPos) and 1);
    if B = 1 then
    begin
      { a one after a zero is no valid mask }
      if SeenZero then
        Exit;
      Inc(PrefixLen);
    end
    else
      SeenZero := True;
  end;
  Result := True;
end;

function PrefixFromIpStringV4(const S: string): Integer;
var
  V, Inv: UInt32;
  Plen: Integer;
begin
  try
    V := Ipv4IntFromString(S);
  except
    on E: EAddressValueError do
      raise ENetmaskValueError.Create(Format(
        '%s is not a valid netmask', [ReprStr(S)]));
  end;
  { a normal mask, such as 255.255.255.0 }
  if PrefixLenFromIpInt128(0, UInt64(V), 32, Plen) then
    Exit(Plen);
  Inv := not V;
  { or the opposite, such as 0.0.0.255 }
  if PrefixLenFromIpInt128(0, UInt64(Inv), 32, Plen) then
    Exit(Plen);
  raise ENetmaskValueError.Create(Format(
    '%s is not a valid netmask', [ReprStr(S)]));
end;

procedure SplitOptionalNetmask(const S: string;
  out AddrStr, MaskStr: string; out HasMask: Boolean);
var
  Parts: TStringArray;
begin
  Parts := SplitChar(S, '/');
  { one slash at most }
  if Length(Parts) > 2 then
    raise EAddressValueError.Create(Format(
      'Only one ''/'' permitted in %s', [ReprStr(S)]));
  AddrStr := Parts[0];
  if Length(Parts) = 2 then
  begin
    MaskStr := Parts[1];
    HasMask := True;
  end
  else
  begin
    MaskStr := '';
    HasMask := False;
  end;
end;

function NetMaskPrefixV4(const MaskStr: string; HasMask: Boolean): Integer;
begin
  { without a mask the network is a single address }
  if not HasMask then
    Exit(32);
  try
    { first try a plain number, then the form with dots }
    Exit(PrefixFromPrefixString(MaskStr, 32));
  except
    on E: ENetmaskValueError do
      Exit(PrefixFromIpStringV4(MaskStr));
  end;
end;

function NetMaskPrefixV6(const MaskStr: string; HasMask: Boolean): Integer;
begin
  if not HasMask then
    Exit(128);
  Result := PrefixFromPrefixString(MaskStr, 128);
end;

function MakeNetworkFromAddr(const Addr: TIpAddress; PrefixLen: Integer;
  Strict: Boolean): TIpNetwork;
var
  MHi, MLo: UInt64;
  MaskedHi, MaskedLo: UInt64;
begin
  Mask128For(Addr.Version, PrefixLen, MHi, MLo);
  MaskedHi := Addr.Hi and MHi;
  MaskedLo := Addr.Lo and MLo;
  { some bits after the prefix are set }
  if (MaskedHi <> Addr.Hi) or (MaskedLo <> Addr.Lo) then
  begin
    { only a mistake when the caller wants it to be one }
    if Strict then
      raise EIpError.Create(Format('%s/%d has host bits set',
        [IpToString(Addr), PrefixLen]));
    Result.Addr := MakeAddr(Addr.Version, MaskedHi, MaskedLo);
  end
  else
    Result.Addr := Addr;
  Result.PrefixLen := PrefixLen;
end;

function MakeIpv4Network(const Addr: TIpAddress; PrefixLen: Integer;
  Strict: Boolean = True): TIpNetwork;
var
  A: TIpAddress;
begin
  if Addr.Version <> 4 then
    A := ParseIpv4Address(IpToString(Addr))
  else
    A := Addr;
  if (PrefixLen < 0) or (PrefixLen > 32) then
    raise ENetmaskValueError.Create(Format('%d is not a valid netmask',
      [PrefixLen]));
  Result := MakeNetworkFromAddr(A, PrefixLen, Strict);
end;

function MakeIpv6Network(const Addr: TIpAddress; PrefixLen: Integer;
  Strict: Boolean = True): TIpNetwork;
begin
  if Addr.Version <> 6 then
    raise EIpTypeError.Create('IPv6 network requires IPv6 address');
  if (PrefixLen < 0) or (PrefixLen > 128) then
    raise ENetmaskValueError.Create(Format('%d is not a valid netmask',
      [PrefixLen]));
  Result := MakeNetworkFromAddr(Addr, PrefixLen, Strict);
end;

function ParseIpv4Network(const S: string; Strict: Boolean = True): TIpNetwork;
var
  AddrStr, MaskStr: string;
  HasMask: Boolean;
  Addr: TIpAddress;
  PrefixLen: Integer;
begin
  SplitOptionalNetmask(S, AddrStr, MaskStr, HasMask);
  Addr := ParseIpv4Address(AddrStr);
  PrefixLen := NetMaskPrefixV4(MaskStr, HasMask);
  Result := MakeNetworkFromAddr(Addr, PrefixLen, Strict);
end;

function ParseIpv6Network(const S: string; Strict: Boolean = True): TIpNetwork;
var
  AddrStr, MaskStr: string;
  HasMask: Boolean;
  Addr: TIpAddress;
  PrefixLen: Integer;
begin
  SplitOptionalNetmask(S, AddrStr, MaskStr, HasMask);
  Addr := ParseIpv6Address(AddrStr);
  PrefixLen := NetMaskPrefixV6(MaskStr, HasMask);
  Result := MakeNetworkFromAddr(Addr, PrefixLen, Strict);
end;

function ParseIpNetworkStr(const S: string; Strict: Boolean = True): TIpNetwork;
begin
  try
    Exit(ParseIpv4Network(S, Strict));
  except
    { not this version, so try the other one }
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  try
    Exit(ParseIpv6Network(S, Strict));
  except
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  raise EIpError.Create(Format(
    '%s does not appear to be an IPv4 or IPv6 network', [ReprStr(S)]));
end;

function ParseIpAddressStr(const S: string): TIpAddress;
begin
  try
    Exit(ParseIpv4Address(S));
  except
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  try
    Exit(ParseIpv6Address(S));
  except
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  raise EIpError.Create(Format(
    '%s does not appear to be an IPv4 or IPv6 address', [ReprStr(S)]));
end;

function IpNetworkToString(const N: TIpNetwork): string;
begin
  Result := Format('%s/%d', [IpToString(N.Addr), N.PrefixLen]);
end;

function NetEqual(const A, B: TIpNetwork): Boolean;
begin
  Result := (A.Addr.Version = B.Addr.Version) and
    IpEqual(A.Addr, B.Addr) and (A.PrefixLen = B.PrefixLen);
end;

function NetCompare(const A, B: TIpNetwork): Integer;
var
  MaskA, MaskB: TIpAddress;
begin
  if A.Addr.Version <> B.Addr.Version then
    raise EIpTypeError.Create(Format(
      '%s and %s are not of the same version',
      [IpNetworkToString(A), IpNetworkToString(B)]));
  Result := IpCompare(A.Addr, B.Addr);
  { the same start: the masks decide }
  if Result <> 0 then
    Exit;
  MaskA := NetNetmask(A);
  MaskB := NetNetmask(B);
  Result := IpCompare(MaskA, MaskB);
end;

function NetNetworkAddress(const N: TIpNetwork): TIpAddress;
begin
  Result := N.Addr;
end;

function NetNetmask(const N: TIpNetwork): TIpAddress;
var
  MHi, MLo: UInt64;
begin
  Mask128For(N.Addr.Version, N.PrefixLen, MHi, MLo);
  Result := MakeAddr(N.Addr.Version, MHi, MLo);
end;

function NetHostmask(const N: TIpNetwork): TIpAddress;
var
  MHi, MLo: UInt64;
begin
  Mask128For(N.Addr.Version, N.PrefixLen, MHi, MLo);
  { the opposite of the net mask }
  Result := MakeAddr(N.Addr.Version, not MHi, not MLo);
  { the upper half is not used here }
  if N.Addr.Version = 4 then
  begin
    Result.Hi := 0;
    Result.Lo := Result.Lo and UInt64($FFFFFFFF);
  end;
end;

function NetBroadcastAddress(const N: TIpNetwork): TIpAddress;
var
  H: TIpAddress;
begin
  H := NetHostmask(N);
  { all host bits set to one }
  Result := MakeAddr(N.Addr.Version, N.Addr.Hi or H.Hi, N.Addr.Lo or H.Lo);
end;

function DoubleDecimalStr(S: string): string;
var
  I, Carry, D: Integer;
begin
  Carry := 0;
  { from the last digit, as on paper }
  for I := Length(S) downto 1 do
  begin
    D := (Ord(S[I]) - Ord('0')) * 2 + Carry;
    S[I] := Chr(Ord('0') + (D mod 10));
    Carry := D div 10;
  end;
  if Carry > 0 then
    Result := Chr(Ord('0') + Carry) + S
  else
    Result := S;
end;

function NetNumAddresses(const N: TIpNetwork): string;
var
  I, HostBits: Integer;
begin
  if N.Addr.Version = 4 then
    HostBits := 32 - N.PrefixLen
  else
    HostBits := 128 - N.PrefixLen;
  Result := '1';
  { 2 to the power of the host bits, as a text }
  for I := 1 to HostBits do
    Result := DoubleDecimalStr(Result);
end;

function NetNumAddresses64(const N: TIpNetwork): UInt64;
var
  HostBits: Integer;
begin
  if N.Addr.Version = 4 then
    HostBits := 32 - N.PrefixLen
  else
    HostBits := 128 - N.PrefixLen;
  { no longer fits into 64 bits }
  if HostBits >= 64 then
    raise EIpError.Create(
      'num_addresses exceeds UInt64 range; use NetNumAddresses');
  Result := UInt64(1) shl HostBits;
end;

function NetWithPrefixlen(const N: TIpNetwork): string;
begin
  Result := IpNetworkToString(N);
end;

function NetWithNetmask(const N: TIpNetwork): string;
begin
  Result := Format('%s/%s', [IpToString(N.Addr), IpToString(NetNetmask(N))]);
end;

function NetWithHostmask(const N: TIpNetwork): string;
begin
  Result := Format('%s/%s', [IpToString(N.Addr), IpToString(NetHostmask(N))]);
end;

function NetContainsAddr(const N: TIpNetwork; const A: TIpAddress): Boolean;
var
  MHi, MLo: UInt64;
begin
  if N.Addr.Version <> A.Version then
    Exit(False);
  Mask128For(N.Addr.Version, N.PrefixLen, MHi, MLo);
  Result := ((A.Hi and MHi) = (N.Addr.Hi and MHi)) and
    ((A.Lo and MLo) = (N.Addr.Lo and MLo));
end;

function NetOverlaps(const A, B: TIpNetwork): Boolean;
begin
  { one end of either network lies in the other }
  Result := NetContainsAddr(B, A.Addr) or
    NetContainsAddr(B, NetBroadcastAddress(A)) or
    NetContainsAddr(A, B.Addr) or
    NetContainsAddr(A, NetBroadcastAddress(B));
end;

function NetSubnetOf(const N, Other: TIpNetwork): Boolean;
begin
  if N.Addr.Version <> Other.Addr.Version then
    raise EIpTypeError.Create(Format(
      '%s and %s are not of the same version',
      [IpNetworkToString(N), IpNetworkToString(Other)]));
  Result := NetContainsAddr(Other, N.Addr) and
    NetContainsAddr(Other, NetBroadcastAddress(N));
end;

function NetSupernetOf(const N, Other: TIpNetwork): Boolean;
begin
  Result := NetSubnetOf(Other, N);
end;

function AddrInV4ConstNet(V: UInt32; const Net: TIP4NetConst): Boolean;
begin
  Result := V4InNet(V, Net.Net, Net.PrefixLen);
end;

function NetIsPrivate(const N: TIpNetwork): Boolean;
var
  I: Integer;
  Bcast: TIpAddress;
  InPriv, InExc: Boolean;
begin
  { both ends must lie in the same private network }
  Bcast := NetBroadcastAddress(N);
  InPriv := False;
  InExc := False;
  if N.Addr.Version = 4 then
  begin
    for I := 0 to High(V4_PRIVATE) do
      if AddrInV4ConstNet(UInt32(N.Addr.Lo), V4_PRIVATE[I]) and
        AddrInV4ConstNet(UInt32(Bcast.Lo), V4_PRIVATE[I]) then
        InPriv := True;
    for I := 0 to High(V4_PRIVATE_EXC) do
      { one end in a public part is enough }
      if AddrInV4ConstNet(UInt32(N.Addr.Lo), V4_PRIVATE_EXC[I]) or
        AddrInV4ConstNet(UInt32(Bcast.Lo), V4_PRIVATE_EXC[I]) then
        InExc := True;
  end
  else
  begin
    for I := 0 to High(V6_PRIVATE) do
      if V6InNet(N.Addr.Hi, N.Addr.Lo, V6_PRIVATE[I]) and
        V6InNet(Bcast.Hi, Bcast.Lo, V6_PRIVATE[I]) then
        InPriv := True;
    for I := 0 to High(V6_PRIVATE_EXC) do
      if V6InNet(N.Addr.Hi, N.Addr.Lo, V6_PRIVATE_EXC[I]) or
        V6InNet(Bcast.Hi, Bcast.Lo, V6_PRIVATE_EXC[I]) then
        InExc := True;
  end;
  Result := InPriv and not InExc;
end;

function NetIsGlobal(const N: TIpNetwork): Boolean;
begin
  if N.Addr.Version = 4 then
  begin
    { the shared range is neither private nor global }
    if V4InNet(UInt32(N.Addr.Lo), UInt32($64400000), 10) and
      V4InNet(UInt32(NetBroadcastAddress(N).Lo), UInt32($64400000), 10) then
      Exit(False);
  end;
  Result := not NetIsPrivate(N);
end;

function NetIsLoopback(const N: TIpNetwork): Boolean;
begin
  Result := IpIsLoopback(N.Addr) and IpIsLoopback(NetBroadcastAddress(N));
end;

function NetIsLinkLocal(const N: TIpNetwork): Boolean;
begin
  Result := IpIsLinkLocal(N.Addr) and IpIsLinkLocal(NetBroadcastAddress(N));
end;

function NetIsMulticast(const N: TIpNetwork): Boolean;
begin
  Result := IpIsMulticast(N.Addr) and IpIsMulticast(NetBroadcastAddress(N));
end;

function NetIsReserved(const N: TIpNetwork): Boolean;
begin
  Result := IpIsReserved(N.Addr) and IpIsReserved(NetBroadcastAddress(N));
end;

function NetIsUnspecified(const N: TIpNetwork): Boolean;
begin
  Result := IpIsUnspecified(N.Addr) and
    IpIsUnspecified(NetBroadcastAddress(N));
end;

function NetV6IsSiteLocal(const N: TIpNetwork): Boolean;
begin
  Result := IpV6IsSiteLocal(N.Addr) and
    IpV6IsSiteLocal(NetBroadcastAddress(N));
end;

function MaxPrefixOf(const N: TIpNetwork): Integer;
begin
  if N.Addr.Version = 4 then
    Result := 32
  else
    Result := 128;
end;

procedure Add128(const Hi, Lo: UInt64; const SHi, SLo: UInt64;
  out OH, OL: UInt64);
begin
  {$PUSH}{$Q-}{$R-}  { modular 128-bit addition; callers test the carry }
  OL := Lo + SLo;
  OH := Hi + SHi;
  { the low half has gone past its end }
  if OL < Lo then
    Inc(OH);
  {$POP}
end;

function NetSubnets(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpNetworkArray;
var
  Diff, NewPlen, Count, I: Integer;
  StepHi, StepLo, CurHi, CurLo, NHi, NLo: UInt64;
  BitPos: Integer;
  Child: TIpNetwork;
begin
  Result := nil;
  { a single address cannot be cut any further }
  if N.PrefixLen = MaxPrefixOf(N) then
  begin
    SetLength(Result, 1);
    Result[0] := N;
    Exit;
  end;
  Diff := PrefixlenDiff;
  { the new length is given instead of the difference }
  if NewPrefix >= 0 then
  begin
    if NewPrefix < N.PrefixLen then
      raise EIpError.Create('new prefix must be longer');
    if PrefixlenDiff <> 1 then
      raise EIpError.Create('cannot set prefixlen_diff and new_prefix');
    Diff := NewPrefix - N.PrefixLen;
  end;
  if Diff < 0 then
    raise EIpError.Create('prefix length diff must be > 0');
  NewPlen := N.PrefixLen + Diff;
  if NewPlen > MaxPrefixOf(N) then
    raise EIpError.Create(Format(
      'prefix length diff %d is invalid for netblock %s',
      [NewPlen, IpNetworkToString(N)]));
  { this many networks would fill the memory }
  if Diff > 20 then
    raise EIpError.Create('subnets materialization limit exceeded (2^20)');
  Count := 1 shl Diff;
  { the distance from one network to the next is one bit }
  BitPos := MaxPrefixOf(N) - N.PrefixLen - Diff;
  StepHi := 0;
  StepLo := 0;
  if BitPos >= 64 then
    StepHi := UInt64(1) shl (BitPos - 64)
  else
    StepLo := UInt64(1) shl BitPos;
  CurHi := N.Addr.Hi;
  CurLo := N.Addr.Lo;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    Child.Addr := MakeAddr(N.Addr.Version, CurHi, CurLo);
    Child.PrefixLen := NewPlen;
    Result[I] := Child;
    Add128(CurHi, CurLo, StepHi, StepLo, NHi, NLo);
    CurHi := NHi;
    CurLo := NLo;
  end;
end;

function NetSupernet(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpNetwork;
var
  Diff, NewPlen: Integer;
  MHi, MLo, NHi, NLo: UInt64;
begin
  { the whole space has nothing above it }
  if N.PrefixLen = 0 then
    Exit(N);
  Diff := PrefixlenDiff;
  if NewPrefix >= 0 then
  begin
    if NewPrefix > N.PrefixLen then
      raise EIpError.Create('new prefix must be shorter');
    if PrefixlenDiff <> 1 then
      raise EIpError.Create('cannot set prefixlen_diff and new_prefix');
    Diff := N.PrefixLen - NewPrefix;
  end;
  NewPlen := N.PrefixLen - Diff;
  if NewPlen < 0 then
    raise EIpError.Create(Format(
      'current prefixlen is %d, cannot have a prefixlen_diff of %d',
      [N.PrefixLen, Diff]));
  { cut the address to the shorter prefix }
  Mask128For(N.Addr.Version, NewPlen, MHi, MLo);
  NHi := N.Addr.Hi and MHi;
  NLo := N.Addr.Lo and MLo;
  Result.Addr := MakeAddr(N.Addr.Version, NHi, NLo);
  Result.PrefixLen := NewPlen;
end;

function NetAddressExclude(const N, Other: TIpNetwork): TIpNetworkArray;
var
  Oth: TIpNetwork;
  S1, S2: TIpNetworkArray;
  Cur1, Cur2: TIpNetwork;
  Guard: Integer;
begin
  Result := nil;
  if N.Addr.Version <> Other.Addr.Version then
    raise EIpTypeError.Create(Format(
      '%s and %s are not of the same version',
      [IpNetworkToString(N), IpNetworkToString(Other)]));
  if not NetSubnetOf(Other, N) then
    raise EIpError.Create(Format('%s not contained in %s',
      [IpNetworkToString(Other), IpNetworkToString(N)]));
  { nothing is left }
  if NetEqual(Other, N) then
    Exit;
  Oth := MakeNetworkFromAddr(Other.Addr, Other.PrefixLen, True);
  { cut into halves until one of them is the network itself }
  S1 := NetSubnets(N);
  Cur1 := S1[0];
  Cur2 := S1[1];
  Guard := 0;
  while not NetEqual(Cur1, Oth) and not NetEqual(Cur2, Oth) do
  begin
    Inc(Guard);
    if Guard > 10000 then
      raise EIpError.Create('Error performing exclusion');
    { it lies in the first half, so the second one stays whole }
    if NetSubnetOf(Oth, Cur1) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur2;
      S2 := NetSubnets(Cur1);
      Cur1 := S2[0];
      Cur2 := S2[1];
    end
    else if NetSubnetOf(Oth, Cur2) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur1;
      S2 := NetSubnets(Cur2);
      Cur1 := S2[0];
      Cur2 := S2[1];
    end
    else
      raise EIpError.Create('Error performing exclusion');
  end;
  { of the last two, keep the other one }
  if NetEqual(Cur1, Oth) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur2;
  end
  else
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur1;
  end;
end;

{ ---- interfaces ---- }

function ParseInterfaceCommon(const S: string; Version: Integer): TIpInterface;
var
  AddrStr, MaskStr: string;
  HasMask: Boolean;
  Addr: TIpAddress;
  PrefixLen: Integer;
begin
  SplitOptionalNetmask(S, AddrStr, MaskStr, HasMask);
  if Version = 4 then
  begin
    Addr := ParseIpv4Address(AddrStr);
    PrefixLen := NetMaskPrefixV4(MaskStr, HasMask);
  end
  else
  begin
    Addr := ParseIpv6Address(AddrStr);
    PrefixLen := NetMaskPrefixV6(MaskStr, HasMask);
  end;
  Result.Addr := Addr;
  Result.PrefixLen := PrefixLen;
end;

function ParseIpv4Interface(const S: string): TIpInterface;
begin
  Result := ParseInterfaceCommon(S, 4);
end;

function ParseIpv6Interface(const S: string): TIpInterface;
begin
  Result := ParseInterfaceCommon(S, 6);
end;

function ParseIpInterfaceStr(const S: string): TIpInterface;
begin
  try
    Exit(ParseIpv4Interface(S));
  except
    { not this version, so try the other one }
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  try
    Exit(ParseIpv6Interface(S));
  except
    on E: EAddressValueError do ;
    on E: ENetmaskValueError do ;
  end;
  raise EIpError.Create(Format(
    '%s does not appear to be an IPv4 or IPv6 interface', [ReprStr(S)]));
end;

function IfaceIp(const I: TIpInterface): TIpAddress;
begin
  Result := I.Addr;
  { the address without the name of the network card }
  Result.ScopeId := '';
end;

function IfaceNetwork(const I: TIpInterface): TIpNetwork;
begin
  { the interface keeps its host bits, the network does not }
  Result := MakeNetworkFromAddr(I.Addr, I.PrefixLen, False);
end;

function IfaceToString(const I: TIpInterface): string;
begin
  Result := Format('%s/%d', [IpToString(I.Addr), I.PrefixLen]);
end;

function IfaceAddrPlain(const I: TIpInterface): string;
begin
  if I.Addr.Version = 6 then
    Result := V6StringFromHiLo(I.Addr.Hi, I.Addr.Lo)
  else
    Result := IpToString(IfaceIp(I));
end;

function IfaceWithPrefixlen(const I: TIpInterface): string;
begin
  Result := Format('%s/%d', [IfaceAddrPlain(I), I.PrefixLen]);
end;

function IfaceWithNetmask(const I: TIpInterface): string;
begin
  Result := Format('%s/%s', [IfaceAddrPlain(I),
    IpToString(NetNetmask(IfaceNetwork(I)))]);
end;

function IfaceWithHostmask(const I: TIpInterface): string;
begin
  Result := Format('%s/%s', [IfaceAddrPlain(I),
    IpToString(NetHostmask(IfaceNetwork(I)))]);
end;

// ==== Depth pass 2026-12-17 ===============================================

function MaxPrefixOfVersion(Version: Integer): Integer;
begin
  if Version = 4 then
    Result := 32
  else
    Result := 128;
end;

{ Decimal text of a magnitude held as 32-bit limbs, most significant
  first. }
function LimbsToDec(Limbs: array of LongWord): string;
var
  I: Integer;
  Rem, Cur: UInt64;
  AllZero: Boolean;
begin
  Result := '';
  repeat
    { one round divides the whole number by 10 }
    Rem := 0;
    AllZero := True;
    for I := 0 to High(Limbs) do
    begin
      Cur := (Rem shl 32) or Limbs[I];
      Limbs[I] := LongWord(Cur div 10);
      Rem := Cur mod 10;
      if Limbs[I] <> 0 then
        { the rest is the next digit from the right }
        AllZero := False;
    end;
    Result := Chr(Ord('0') + Rem) + Result;
  until AllZero;
end;

function Dec129(Carry: Boolean; Hi, Lo: UInt64): string;
var
  L: array[0..4] of LongWord;
begin
  { the 129th bit }
  L[0] := Ord(Carry);
  L[1] := LongWord(Hi shr 32);
  L[2] := LongWord(Hi);
  L[3] := LongWord(Lo shr 32);
  L[4] := LongWord(Lo);
  Result := LimbsToDec(L);
end;

function IpToDecimal(const A: TIpAddress): string;
begin
  Result := Dec129(False, A.Hi, A.Lo);
end;

{ The address class constructor on a signed 129-bit value
  (_check_int_address). }
function AddrFromWide(Version: Integer; Neg, Carry: Boolean;
  Hi, Lo: UInt64): TIpAddress;
var
  Txt: string;
begin
  if Neg then
  begin
    Txt := '-' + Dec129(False, Hi, Lo);
    raise EAddressValueError.Create(Format(
      '%s (< 0) is not permitted as an IPv%d address', [Txt, Version]));
  end;
  { too big for this version }
  if Carry or ((Version = 4) and ((Hi <> 0) or (Lo > $FFFFFFFF))) then
    raise EAddressValueError.Create(Format(
      '%s (>= 2**%d) is not permitted as an IPv%d address',
      [Dec129(Carry, Hi, Lo), MaxPrefixOfVersion(Version), Version]));
  Result := MakeAddr(Version, Hi, Lo);
end;

{ int(A) + D for a signed D, as sign + 129-bit magnitude. }
procedure AddSigned(const A: TIpAddress; D: Int64; out Neg, Carry: Boolean;
  out Hi, Lo: UInt64);
var
  M: UInt64;
begin
  Neg := False;
  Carry := False;
  {$PUSH}{$Q-}{$R-}
  if D >= 0 then
  begin
    { a sum that is smaller than before has gone past the end }
    Lo := A.Lo + UInt64(D);
    Hi := A.Hi;
    if Lo < A.Lo then
    begin
      Inc(Hi);
      { even the upper half has gone past its end }
      if Hi = 0 then
        Carry := True;
    end;
  end
  else
  begin
    M := UInt64(-(D + 1)) + 1;  { |D| without overflowing Low(Int64) }
    { the result is below zero }
    if (A.Hi = 0) and (A.Lo < M) then
    begin
      Neg := True;
      Hi := 0;
      Lo := M - A.Lo;
    end
    else
    begin
      Lo := A.Lo - M;
      Hi := A.Hi;
      { borrow one from the upper half }
      if Lo > A.Lo then
        Dec(Hi);
    end;
  end;
  {$POP}
end;

function IpAddInt(const A: TIpAddress; Delta: Int64): TIpAddress;
var
  Neg, Carry: Boolean;
  Hi, Lo: UInt64;
begin
  AddSigned(A, Delta, Neg, Carry, Hi, Lo);
  Result := AddrFromWide(A.Version, Neg, Carry, Hi, Lo);
end;

function IpSubInt(const A: TIpAddress; Delta: Int64): TIpAddress;
var
  Neg, Carry: Boolean;
  Hi, Lo, M: UInt64;
begin
  if Delta <> Low(Int64) then
    { the lowest number has no positive partner }
    Exit(IpAddInt(A, -Delta));
  { int(A) + 2**63 }
  M := UInt64(1) shl 63;
  Neg := False;
  Carry := False;
  {$PUSH}{$Q-}{$R-}
  Lo := A.Lo + M;
  Hi := A.Hi;
  if Lo < A.Lo then
  begin
    Inc(Hi);
    if Hi = 0 then
      Carry := True;
  end;
  {$POP}
  Result := AddrFromWide(A.Version, Neg, Carry, Hi, Lo);
end;

function V4IntToPacked(V: Int64): TByteArray;
begin
  if (V < 0) or (V > $FFFFFFFF) then
    raise EIpError.Create('Address negative or too large for IPv4');
  Result := IpPacked(Ipv4FromUInt32(UInt32(V)));
end;

function V6IntToPacked(Hi, Lo: UInt64): TByteArray;
begin
  Result := IpPacked(Ipv6FromHiLo(Hi, Lo));
end;

{ ---- iteration ---- }

function RangeIter(Version: Integer; FHi, FLo, LHi, LLo: UInt64):
  TIpAddressIterator;
begin
  Result.Version := Version;
  Result.CurHi := FHi;
  Result.CurLo := FLo;
  Result.LastHi := LHi;
  Result.LastLo := LLo;
  { an empty range is done from the start }
  Result.Done := Cmp128(FHi, FLo, LHi, LLo) > 0;
end;

function NetIter(const N: TIpNetwork): TIpAddressIterator;
var
  B: TIpAddress;
begin
  B := NetBroadcastAddress(N);
  Result := RangeIter(N.Addr.Version, N.Addr.Hi, N.Addr.Lo, B.Hi, B.Lo);
end;

function NetHosts(const N: TIpNetwork): TIpAddressIterator;
var
  B: TIpAddress;
  FHi, FLo, LHi, LLo: UInt64;
  Max: Integer;
begin
  Max := MaxPrefixOf(N);
  if N.PrefixLen >= Max - 1 then
    Exit(NetIter(N));  { /31 and /127: __iter__; /32 and /128: [addr] }
  B := NetBroadcastAddress(N);
  { network + 1 }
  Add128(N.Addr.Hi, N.Addr.Lo, 0, 1, FHi, FLo);
  LHi := B.Hi;
  LLo := B.Lo;
  if N.Addr.Version = 4 then
    LLo := LLo - 1;  { broadcast - 1; the prefix is at most 30 here }
  Result := RangeIter(N.Addr.Version, FHi, FLo, LHi, LLo);
end;

function IpIterNext(var It: TIpAddressIterator; out A: TIpAddress): Boolean;
var
  NHi, NLo: UInt64;
begin
  A := MakeAddr(It.Version, 0, 0);
  if It.Done then
    Exit(False);
  A := MakeAddr(It.Version, It.CurHi, It.CurLo);
  { the end is tested before the step, as the step could go past it }
  if (It.CurHi = It.LastHi) and (It.CurLo = It.LastLo) then
    It.Done := True
  else
  begin
    Add128(It.CurHi, It.CurLo, 0, 1, NHi, NLo);
    It.CurHi := NHi;
    It.CurLo := NLo;
  end;
  Result := True;
end;

function NetGetItem(const N: TIpNetwork; Index: Int64): TIpAddress;
var
  B: TIpAddress;
  Neg, Carry: Boolean;
  Hi, Lo: UInt64;
begin
  B := NetBroadcastAddress(N);
  { a negative index counts from the end }
  if Index >= 0 then
  begin
    { network + n > broadcast }
    AddSigned(N.Addr, Index, Neg, Carry, Hi, Lo);
    if Carry or (Cmp128(Hi, Lo, B.Hi, B.Lo) > 0) then
      raise EIpIndexError.Create('address out of range');
  end
  else
  begin
    { broadcast + (n + 1) < network }
    AddSigned(B, Index + 1, Neg, Carry, Hi, Lo);
    if Neg or (Cmp128(Hi, Lo, N.Addr.Hi, N.Addr.Lo) < 0) then
      raise EIpIndexError.Create('address out of range');
  end;
  Result := MakeAddr(N.Addr.Version, Hi, Lo);
end;

function NetSubnetsIter(const N: TIpNetwork; PrefixlenDiff: Integer = 1;
  NewPrefix: Integer = -1): TIpSubnetIterator;
var
  Diff, NewPlen, BitPos: Integer;
  B: TIpAddress;
  MHi, MLo: UInt64;
begin
  Result.Version := N.Addr.Version;
  Result.Done := False;
  if N.PrefixLen = MaxPrefixOf(N) then
  begin
    { yield self }
    Result.NewPrefixLen := N.PrefixLen;
    Result.CurHi := N.Addr.Hi;
    Result.CurLo := N.Addr.Lo;
    Result.LastHi := N.Addr.Hi;
    Result.LastLo := N.Addr.Lo;
    Result.StepHi := 0;
    Result.StepLo := 1;
    Exit;
  end;
  Diff := PrefixlenDiff;
  if NewPrefix >= 0 then
  begin
    if NewPrefix < N.PrefixLen then
      raise EIpError.Create('new prefix must be longer');
    if PrefixlenDiff <> 1 then
      raise EIpError.Create('cannot set prefixlen_diff and new_prefix');
    Diff := NewPrefix - N.PrefixLen;
  end;
  if Diff < 0 then
    raise EIpError.Create('prefix length diff must be > 0');
  NewPlen := N.PrefixLen + Diff;
  if NewPlen > MaxPrefixOf(N) then
    raise EIpError.Create(Format(
      'prefix length diff %d is invalid for netblock %s',
      [NewPlen, IpNetworkToString(N)]));
  Result.NewPrefixLen := NewPlen;
  { the distance from one network to the next is one bit }
  BitPos := MaxPrefixOf(N) - NewPlen;
  Result.StepHi := 0;
  Result.StepLo := 0;
  if BitPos >= 64 then
    Result.StepHi := UInt64(1) shl (BitPos - 64)
  else
    Result.StepLo := UInt64(1) shl BitPos;
  Result.CurHi := N.Addr.Hi;
  Result.CurLo := N.Addr.Lo;
  B := NetBroadcastAddress(N);
  { the last network, cut to the new length }
  Mask128For(N.Addr.Version, NewPlen, MHi, MLo);
  Result.LastHi := B.Hi and MHi;
  Result.LastLo := B.Lo and MLo;
end;

function NetSubnetsNext(var It: TIpSubnetIterator;
  out Net: TIpNetwork): Boolean;
var
  NHi, NLo: UInt64;
begin
  Net.Addr := MakeAddr(It.Version, It.CurHi, It.CurLo);
  Net.PrefixLen := It.NewPrefixLen;
  { the first value is set above, even when nothing is left }
  if It.Done then
    Exit(False);
  if (It.CurHi = It.LastHi) and (It.CurLo = It.LastLo) then
    It.Done := True
  else
  begin
    Add128(It.CurHi, It.CurLo, It.StepHi, It.StepLo, NHi, NLo);
    It.CurHi := NHi;
    It.CurLo := NLo;
  end;
  Result := True;
end;

{ ---- summarize_address_range / collapse_addresses ---- }

function BitLength128(Hi, Lo: UInt64): Integer;
begin
  Result := 0;
  if Hi <> 0 then
  begin
    Result := 64;
    while Hi <> 0 do
    begin
      Inc(Result);
      Hi := Hi shr 1;
    end;
  end
  else
    while Lo <> 0 do
    begin
      Inc(Result);
      Lo := Lo shr 1;
    end;
end;

function CountRighthandZeroBits(Hi, Lo: UInt64; Bits: Integer): Integer;
begin
  if (Hi = 0) and (Lo = 0) then
    Exit(Bits);
  Result := 0;
  { all in the upper half }
  if Lo = 0 then
  begin
    Result := 64;
    Lo := Hi;
  end;
  while (Lo and 1) = 0 do
  begin
    Inc(Result);
    Lo := Lo shr 1;
  end;
  if Result > Bits then
    Result := Bits;
end;

procedure AppendNet(var Arr: TIpNetworkArray; const N: TIpNetwork);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := N;
end;

function SummarizeAddressRange(const First, Last: TIpAddress): TIpNetworkArray;
var
  IpBits, NBits, Z, L: Integer;
  FHi, FLo, DHi, DLo, NHi, NLo, SHi, SLo: UInt64;
  Net: TIpNetwork;
  Wrapped: Boolean;
begin
  Result := nil;
  if First.Version <> Last.Version then
    raise EIpTypeError.Create(Format('%s and %s are not of the same version',
      [IpToString(First), IpToString(Last)]));
  if Cmp128(First.Hi, First.Lo, Last.Hi, Last.Lo) > 0 then
    raise EIpError.Create('last IP address must be greater than first');
  IpBits := MaxPrefixOfVersion(First.Version);
  FHi := First.Hi;
  FLo := First.Lo;
  while Cmp128(FHi, FLo, Last.Hi, Last.Lo) <= 0 do
  begin
    { (last_int - first_int + 1).bit_length() - 1 }
    {$PUSH}{$Q-}{$R-}
    DLo := Last.Lo - FLo;
    DHi := Last.Hi - FHi;
    if DLo > Last.Lo then
      Dec(DHi);
    Inc(DLo);
    if DLo = 0 then
      Inc(DHi);
    {$POP}
    if (DHi = 0) and (DLo = 0) then
      L := 128  { the whole IPv6 space: 2**128 }
    else
      L := BitLength128(DHi, DLo) - 1;
    { a block must begin at a multiple of its size }
    Z := CountRighthandZeroBits(FHi, FLo, IpBits);
    NBits := Z;
    { and it must not be longer than the rest }
    if L < NBits then
      NBits := L;
    Net.Addr := MakeAddr(First.Version, FHi, FLo);
    Net.PrefixLen := IpBits - NBits;
    AppendNet(Result, Net);
    SHi := 0;
    SLo := 0;
    if NBits >= 128 then
      { a shift that big is not possible }
      Break;  { first_int - 1 == _ALL_ONES after the whole space }
    if NBits >= 64 then
      SHi := UInt64(1) shl (NBits - 64)
    else
      SLo := UInt64(1) shl NBits;
    Add128(FHi, FLo, SHi, SLo, NHi, NLo);
    Wrapped := Cmp128(NHi, NLo, FHi, FLo) <= 0;
    FHi := NHi;
    FLo := NLo;
    { first_int - 1 == ip._ALL_ONES }
    if Wrapped then
      Break;
    { the end of the IPv4 space }
    if (First.Version = 4) and (FHi = 0) and (FLo = UInt64($100000000)) then
      Break;
  end;
end;

function CollapseInternal(const Addrs: TIpNetworkArray): TIpNetworkArray;
var
  ToMerge, Keys, Vals, Sorted: TIpNetworkArray;
  Net, Sup, Tmp: TIpNetwork;
  I, J, K: Integer;
  Found: Boolean;
  LastB, B: TIpAddress;
  HaveLast: Boolean;
begin
  Result := nil;
  ToMerge := Copy(Addrs, 0, Length(Addrs));
  Keys := nil;
  Vals := nil;
  while Length(ToMerge) > 0 do
  begin
    { take the last one from the list }
    Net := ToMerge[High(ToMerge)];
    SetLength(ToMerge, Length(ToMerge) - 1);
    { the network that is twice as big }
    Sup := NetSupernet(Net);
    Found := False;
    for I := 0 to High(Keys) do
      if NetEqual(Keys[I], Sup) then
      begin
        Found := True;
        { both halves are there, so the bigger one takes their place }
        if not NetEqual(Vals[I], Net) then
        begin
          for J := I to High(Keys) - 1 do
          begin
            Keys[J] := Keys[J + 1];
            Vals[J] := Vals[J + 1];
          end;
          SetLength(Keys, Length(Keys) - 1);
          SetLength(Vals, Length(Vals) - 1);
          { it may join with others again }
          AppendNet(ToMerge, Sup);
        end;
        Break;
      end;
    { the first half: wait for the other one }
    if not Found then
    begin
      AppendNet(Keys, Sup);
      AppendNet(Vals, Net);
    end;
  end;
  { sorted(subnets.values()): insertion sort by NetCompare }
  Sorted := Copy(Vals, 0, Length(Vals));
  for I := 1 to High(Sorted) do
  begin
    Tmp := Sorted[I];
    K := I - 1;
    while (K >= 0) and (NetCompare(Tmp, Sorted[K]) < 0) do
    begin
      Sorted[K + 1] := Sorted[K];
      Dec(K);
    end;
    Sorted[K + 1] := Tmp;
  end;
  HaveLast := False;
  LastB := MakeAddr(4, 0, 0);
  for I := 0 to High(Sorted) do
  begin
    B := NetBroadcastAddress(Sorted[I]);
    { it lies inside the one before }
    if HaveLast and (Cmp128(LastB.Hi, LastB.Lo, B.Hi, B.Lo) >= 0) then
      Continue;
    AppendNet(Result, Sorted[I]);
    LastB := B;
    HaveLast := True;
  end;
end;

function GetMixedTypeKey(const A: TIpAddress): TIpMixedKey;
begin
  Result.IsNetwork := False;
  Result.IsInterface := False;
  Result.Addr := A;
  Result.NetMask := A;
  { no mask for an address }
  Result.PrefixLen := -1;
end;

function GetMixedTypeKey(const N: TIpNetwork): TIpMixedKey;
begin
  Result.IsNetwork := True;
  Result.IsInterface := False;
  Result.Addr := N.Addr;
  Result.NetMask := NetNetmask(N);
  Result.PrefixLen := N.PrefixLen;
end;

function GetMixedTypeKey(const I: TIpInterface): TIpMixedKey;
begin
  Result.IsNetwork := False;
  Result.IsInterface := True;
  Result.Addr := I.Addr;
  Result.NetMask := NetNetmask(IfaceNetwork(I));
  Result.PrefixLen := I.PrefixLen;
end;

{ the interface of a key }
function KeyInterface(const Key: TIpMixedKey): TIpInterface;
begin
  Result.Addr := Key.Addr;
  Result.PrefixLen := Key.PrefixLen;
end;

function IpMixedCompare(const A, B: TIpMixedKey): Integer;
begin
  { IPv4 before IPv6 }
  Result := A.Addr.Version - B.Addr.Version;
  if (Result = 0) and (A.IsInterface or B.IsInterface) then
  begin
    { everything else goes before an interface }
    Result := Ord(A.IsInterface) - Ord(B.IsInterface);
    if Result = 0 then
      Result := IfaceCompare(KeyInterface(A), KeyInterface(B));
    Exit;
  end;
  if Result = 0 then
    Result := IpCompare(A.Addr, B.Addr);
  if Result <> 0 then
    Exit;
  { the shorter tuple is the smaller one }
  Result := Ord(A.IsNetwork) - Ord(B.IsNetwork);
  if (Result = 0) and A.IsNetwork then
    Result := IpCompare(A.NetMask, B.NetMask);
end;

procedure IpMixedSort(var Keys: array of TIpMixedKey);
var
  I, J: Integer;
  Key: TIpMixedKey;
begin
  for I := 1 to High(Keys) do
  begin
    Key := Keys[I];
    J := I;
    while (J > 0) and (IpMixedCompare(Key, Keys[J - 1]) < 0) do
    begin
      Keys[J] := Keys[J - 1];
      Dec(J);
    end;
    Keys[J] := Key;
  end;
end;

function IpMixedToString(const Key: TIpMixedKey): string;
var
  N: TIpNetwork;
begin
  if not (Key.IsNetwork or Key.IsInterface) then
    Exit(IpToString(Key.Addr));
  N.Addr := Key.Addr;
  N.PrefixLen := Key.PrefixLen;
  Result := IpNetworkToString(N);
end;

function CollapseAddresses(const Items: array of TIpMixedKey):
  TIpNetworkArray;
var
  Ips: array of TIpMixedKey = nil;
  NetList, Addrs, Part: TIpNetworkArray;
  I, J, K: Integer;
  Tmp: TIpMixedKey;
  First, Last, Next: TIpAddress;
begin
  NetList := nil;
  Addrs := nil;
  for I := 0 to High(Items) do
    { single addresses and networks are kept apart }
    if (not Items[I].IsNetwork) or
      (Items[I].PrefixLen = MaxPrefixOfVersion(Items[I].Addr.Version)) then
    begin
      if (Length(Ips) > 0) and
        (Ips[High(Ips)].Addr.Version <> Items[I].Addr.Version) then
        raise EIpTypeError.Create(Format(
          '%s and %s are not of the same version',
          { only the last one is compared, as all others were the same }
          [IpMixedToString(Items[I]), IpMixedToString(Ips[High(Ips)])]));
      SetLength(Ips, Length(Ips) + 1);
      Ips[High(Ips)] := Items[I];
      if Items[I].IsNetwork then
        Ips[High(Ips)] := GetMixedTypeKey(MakeAddr(Items[I].Addr.Version,
          Items[I].Addr.Hi, Items[I].Addr.Lo));
    end
    else
    begin
      if (Length(NetList) > 0) and
        (NetList[High(NetList)].Addr.Version <>
        Items[I].Addr.Version) then
        raise EIpTypeError.Create(Format(
          '%s and %s are not of the same version',
          [IpMixedToString(Items[I]),
          IpNetworkToString(NetList[High(NetList)])]));
      SetLength(NetList, Length(NetList) + 1);
      NetList[High(NetList)].Addr := Items[I].Addr;
      NetList[High(NetList)].PrefixLen := Items[I].PrefixLen;
    end;
  { sorted(set(ips)) }
  for I := 1 to High(Ips) do
  begin
    Tmp := Ips[I];
    K := I - 1;
    while (K >= 0) and (IpMixedCompare(Tmp, Ips[K]) < 0) do
    begin
      Ips[K + 1] := Ips[K];
      Dec(K);
    end;
    Ips[K + 1] := Tmp;
  end;
  J := 0;
  { drop equal ones, which stand side by side now }
  for I := 0 to High(Ips) do
    if (J = 0) or (IpMixedCompare(Ips[I], Ips[J - 1]) <> 0) then
    begin
      Ips[J] := Ips[I];
      Inc(J);
    end;
  SetLength(Ips, J);
  { _find_address_range + summarize_address_range }
  if Length(Ips) > 0 then
  begin
    First := Ips[0].Addr;
    Last := First;
    { one round more, to close the last range }
    for I := 1 to High(Ips) + 1 do
    begin
      if I <= High(Ips) then
      begin
        Next := Ips[I].Addr;
        { the address right after the last one: the range goes on }
        if ((Last.Lo <> High(UInt64)) and (Next.Hi = Last.Hi) and
          (Next.Lo = Last.Lo + 1)) or
          ((Last.Lo = High(UInt64)) and (Next.Lo = 0) and
          (Last.Hi <> High(UInt64)) and (Next.Hi = Last.Hi + 1)) then
        begin
          Last := Next;
          Continue;
        end;
      end;
      Part := SummarizeAddressRange(First, Last);
      for K := 0 to High(Part) do
        AppendNet(Addrs, Part[K]);
      if I <= High(Ips) then
      begin
        First := Next;
        Last := Next;
      end;
    end;
  end;
  for I := 0 to High(NetList) do
    AppendNet(Addrs, NetList[I]);
  Result := CollapseInternal(Addrs);
end;

function CollapseAddresses(const Nets: array of TIpNetwork): TIpNetworkArray;
var
  Items: array of TIpMixedKey;
  I: Integer;
begin
  Items := nil;
  SetLength(Items, Length(Nets));
  for I := 0 to High(Nets) do
    Items[I] := GetMixedTypeKey(Nets[I]);
  Result := CollapseAddresses(Items);
end;

{ the lowest 64 bits of a number that is not negative }
function LowLimbs(const B: TBigNum): UInt64;
begin
  Result := 0;
  if Length(B.Limbs) > 0 then
    Result := B.Limbs[0];
  if Length(B.Limbs) > 1 then
    Result := Result or (UInt64(B.Limbs[1]) shl 32);
end;

function IpFromDecimal(const Digits: string;
  Version: Integer): TIpAddress;
var
  B, High64: TBigNum;
  Bits: Integer;
begin
  B := BigNum.BigFromString(Digits);
  Bits := 128;
  if (Version = 4) or ((Version = 0) and (BigNum.BigSign(B) >= 0) and
    (BigNum.BigBitLength(B) <= 32)) then
    Bits := 32;
  if (BigNum.BigSign(B) < 0) or (BigNum.BigBitLength(B) > Bits) then
  begin
    { ip_address() tries both classes and has a message of its own }
    if Version = 0 then
      raise EIpError.Create(BigNum.BigToString(B) +
        ' does not appear to be an IPv4 or IPv6 address');
    if BigNum.BigSign(B) < 0 then
      raise EAddressValueError.Create(Format('%s (< 0) is not permitted ' +
        'as an IPv%d address', [BigNum.BigToString(B), Version]));
    raise EAddressValueError.Create(Format('%s (>= 2**%d) is not ' +
      'permitted as an IPv%d address',
      [BigNum.BigToString(B), Bits, Version]));
  end;
  High64 := BigNum.BigShr(B, 64);
  B := BigNum.BigSub(B, BigNum.BigShl(High64, 64));
  Result := MakeAddr(4 + 2 * Ord(Bits = 128), LowLimbs(High64),
    LowLimbs(B));
end;

{ the address as an int in the bases 2 and 16 }
function FormatNumber(const A: TIpAddress; const Spec: string;
  out Text: string): Boolean;
var
  I, Bits, Step, Digit: Integer;
  Base: Char;
  Alt, Group: Boolean;
  Part: string;
begin
  { (#?)(_?)([xbnX]) }
  I := 1;
  Alt := Copy(Spec, I, 1) = '#';
  Inc(I, Ord(Alt));
  Group := Copy(Spec, I, 1) = '_';
  Inc(I, Ord(Group));
  Result := (I = Length(Spec)) and (Spec[I] in ['x', 'b', 'n', 'X']);
  Text := '';
  if not Result then
    Exit;
  Base := Spec[I];
  { binary is usual for IPv4 and hex for IPv6 }
  if Base = 'n' then
    if A.Version = 4 then
      Base := 'b'
    else
      Base := 'x';
  Bits := MaxPrefixOfVersion(A.Version);
  Step := 4;
  if Base = 'b' then
    Step := 1;
  for I := 0 to Bits div Step - 1 do
  begin
    { an underscore after each four digits, counted from the right }
    if Group and (I > 0) and (I mod 4 = 0) then
      Text := '_' + Text;
    Digit := ExtractBits(A.Hi, A.Lo, I * Step, Step);
    Part := IntToHex(Digit, 1);
    if Base = 'x' then
      Part := LowerCase(Part);
    Text := Part + Text;
  end;
  if Alt then
    Text := '0' + Base + Text;
end;

{ Text is the str() of the object, and Name its class }
function FormatAny(const A: TIpAddress; const Text, Name,
  Spec: string): string;
var
  F: TStringFormatter;
begin
  if Spec = '' then
    Exit(Text);
  if Spec[Length(Spec)] = 's' then
  begin
    F := TStringFormatter.Create;
    try
      try
        Exit(F.FormatField(Json.JsonString(Text), Spec));
      except
        { the ValueError of this unit }
        on E: EFormatterValueError do
          raise EIpError.Create(E.Message);
      end;
    finally
      F.Free;
    end;
  end;
  if not FormatNumber(A, Spec, Result) then
    raise EIpTypeError.Create('unsupported format string passed to ' +
      Name + '.__format__');
end;

function IpFormat(const A: TIpAddress; const Spec: string): string;
begin
  Result := FormatAny(A, IpToString(A),
    Format('IPv%dAddress', [A.Version]), Spec);
end;

function IfaceFormat(const I: TIpInterface; const Spec: string): string;
begin
  Result := FormatAny(I.Addr, IfaceToString(I),
    Format('IPv%dInterface', [I.Addr.Version]), Spec);
end;

function IpRepr(const A: TIpAddress): string;
begin
  Result := Format('IPv%dAddress(%s)', [A.Version,
    ReprStr(IpToString(A))]);
end;

function NetRepr(const N: TIpNetwork): string;
begin
  Result := Format('IPv%dNetwork(%s)', [N.Addr.Version,
    ReprStr(IpNetworkToString(N))]);
end;

function IfaceRepr(const I: TIpInterface): string;
begin
  Result := Format('IPv%dInterface(%s)', [I.Addr.Version,
    ReprStr(IfaceToString(I))]);
end;

function NetExploded(const N: TIpNetwork): string;
var
  Hi, Lo: UInt64;
begin
  if N.Addr.Version = 4 then
    Exit(IpNetworkToString(N));
  { CPython reads the text again, which fails with a scope id }
  if N.Addr.ScopeId <> '' then
    V6IntFromString(IpToString(N.Addr), Hi, Lo);
  { without the dots of a mapped IPv4 address, unlike IpExploded }
  Result := Format('%s/%d', [V6ExplodedPlain(N.Addr), N.PrefixLen]);
end;

{ str(self).split('.') from the last to the first, with the prefix where
  it stands }
function ReverseParts(const S: string): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := SplitChar(S, '.');
  Result := '';
  for I := High(Parts) downto 0 do
    Result := Result + Parts[I] + '.';
  Result := Result + 'in-addr.arpa';
end;

function NetReversePointer(const N: TIpNetwork): string;
begin
  if N.Addr.Version = 4 then
    Result := ReverseParts(IpNetworkToString(N))
  else
    Result := ReverseDigits(NetExploded(N));
end;

function NetCompareNetworks(const A, B: TIpNetwork): Integer;
begin
  if A.Addr.Version <> B.Addr.Version then
    raise EIpTypeError.Create(Format('%s and %s are not of the same type',
      [IpNetworkToString(A), IpNetworkToString(B)]));
  Result := NetCompare(A, B);
end;

function NetFromMask(const Addr: TIpAddress; const Mask: string;
  Strict: Boolean): TIpNetwork;
begin
  if Addr.Version = 4 then
    Result := MakeNetworkFromAddr(Addr, NetMaskPrefixV4(Mask, True), Strict)
  else
    Result := MakeNetworkFromAddr(Addr, NetMaskPrefixV6(Mask, True),
      Strict);
end;

function IfaceFromMask(const Addr: TIpAddress;
  const Mask: string): TIpInterface;
begin
  Result.Addr := Addr;
  Result.PrefixLen := NetFromMask(Addr, Mask, False).PrefixLen;
end;

function IfaceNetmask(const I: TIpInterface): TIpAddress;
begin
  Result := NetNetmask(IfaceNetwork(I));
end;

function IfaceHostmask(const I: TIpInterface): TIpAddress;
begin
  Result := NetHostmask(IfaceNetwork(I));
end;

function IfaceExploded(const I: TIpInterface): string;
var
  V4: TIpAddress;
begin
  if I.Addr.Version = 4 then
    Exit(IfaceToString(I));
  { a mapped IPv4 address loses the prefix in CPython }
  if Ipv4MappedAddr(I.Addr, V4) then
    Exit(Copy(V6ExplodedPlain(I.Addr), 1, 30) + IpToString(V4));
  Result := Format('%s/%d', [V6ExplodedPlain(I.Addr), I.PrefixLen]);
end;

function IfaceReversePointer(const I: TIpInterface): string;
var
  V4: TIpAddress;
begin
  if I.Addr.Version = 4 then
    Exit(ReverseParts(IfaceToString(I)));
  { the prefix belongs to the text that is turned round, but for a mapped
    IPv4 address }
  if Ipv4MappedAddr(I.Addr, V4) then
    Result := IpReversePointer(IfaceIp(I))
  else
    Result := ReverseDigits(IfaceExploded(I));
end;

function IfaceEqual(const A, B: TIpInterface): Boolean;
begin
  Result := IpEqual(A.Addr, B.Addr) and (A.PrefixLen = B.PrefixLen);
end;

function IfaceCompare(const A, B: TIpInterface): Integer;
begin
  if A.Addr.Version <> B.Addr.Version then
    raise EIpTypeError.Create(Format(
      '%s and %s are not of the same version',
      [IfaceToString(A), IfaceToString(B)]));
  Result := NetCompare(IfaceNetwork(A), IfaceNetwork(B));
  if Result = 0 then
    Result := IpCompare(A.Addr, B.Addr);
end;

function IfaceIsUnspecified(const I: TIpInterface): Boolean;
begin
  { CPython compares an IPv4 interface with the address 0.0.0.0, which is
    never equal to it }
  Result := (I.Addr.Version = 6) and (I.Addr.Hi = 0) and
    (I.Addr.Lo = 0) and NetIsUnspecified(IfaceNetwork(I));
end;

function IfaceIsLoopback(const I: TIpInterface): Boolean;
begin
  Result := IpIsLoopback(I.Addr) and ((I.Addr.Version = 4) or
    NetIsLoopback(IfaceNetwork(I)));
end;

end.
