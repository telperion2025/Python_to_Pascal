program test_IpAddress;

{ Console test runner for IpAddress. Expected values from real
  CPython 3.12 ipaddress output on 2026-12-11. Since 2026-12-17
  ipaddress_goldens.inc (src/ipaddress_goldens.py, recorded from
  CPython 3.12.13) drives iteration, hosts(), indexing, subnets(),
  address arithmetic, int(), v4/v6_int_to_packed,
  summarize_address_range and collapse_addresses, including their
  error paths; TestGoldens checks them all. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, IpAddress;

{$I ipaddress_goldens.inc}

var
  PassCount, FailCount: Integer;
  EMsg: string;
  Caught: Boolean;
  V4Tmp, V4Tmp2: TIpAddress;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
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

function BytesHex(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + '0123456789abcdef'[(B[I] shr 4) + 1] + '0123456789abcdef'[(B[I] and 15) + 1];
end;

function JoinNets(const A: TIpNetworkArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + IpNetworkToString(A[I]);
  end;
end;


{ --- CPython-recorded goldens (ipaddress_goldens.inc) --- }

function ExcName(E: Exception): string;
begin
  if E is EAddressValueError then Result := 'AddressValueError'
  else if E is ENetmaskValueError then Result := 'NetmaskValueError'
  else if E is EIpError then Result := 'ValueError'
  else if E is EIpTypeError then Result := 'TypeError'
  else if E is EIpIndexError then Result := 'IndexError'
  else Result := E.ClassName;
end;

{ A JSON list of strings (none here needs escaping). }
procedure JAdd(var J: string; const S: string);
begin
  if J <> '' then
    J := J + ',';
  J := J + '"' + S + '"';
end;

function JList(const Items: string; Tail: string = ''): string;
begin
  if (Items <> '') and (Tail <> '') then
    Tail := ',' + Tail;
  Result := '[' + Items + Tail + ']';
end;

function TakeAddrs(var It: TIpAddressIterator; N: Integer): string;
var
  A: TIpAddress;
  J: string;
  K: Integer;
begin
  J := '';
  K := 0;
  while IpIterNext(It, A) do
  begin
    if K = N then
      Exit(JList(J, 'false'));
    JAdd(J, IpToString(A));
    Inc(K);
  end;
  Result := JList(J, 'true');
end;

function TakeNets(var It: TIpSubnetIterator; N: Integer): string;
var
  Net: TIpNetwork;
  J: string;
  K: Integer;
begin
  J := '';
  K := 0;
  while NetSubnetsNext(It, Net) do
  begin
    if K = N then
      Exit(JList(J, 'false'));
    JAdd(J, IpNetworkToString(Net));
    Inc(K);
  end;
  Result := JList(J, 'true');
end;

function NetsJson(const A: TIpNetworkArray): string;
var
  I: Integer;
  J: string;
begin
  J := '';
  for I := 0 to High(A) do
    JAdd(J, IpNetworkToString(A[I]));
  Result := JList(J);
end;

{ the items of the case F, sorted }
function MixedJson(const F: TStringArray): string;
var
  Keys: array of TIpMixedKey;
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  if (Length(F) > 1) and (F[1] <> '') then
    Parts := F[1].Split([',']);
  Keys := nil;
  SetLength(Keys, Length(Parts));
  for I := 0 to High(Parts) do
    if Pos('/', Parts[I]) > 0 then
      Keys[I] := IpAddress.GetMixedTypeKey(ParseIpNetworkStr(Parts[I]))
    else
      Keys[I] := IpAddress.GetMixedTypeKey(ParseIpAddressStr(Parts[I]));
  IpAddress.IpMixedSort(Keys);
  Result := '';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + '"' + IpAddress.IpMixedToString(Keys[I]) + '"';
  end;
  Result := '[' + Result + ']';
end;

{ an address, a network or, with an I before it, an interface }
function KeyOf(const S: string): TIpMixedKey;
begin
  if Copy(S, 1, 1) = 'I' then
    Result := IpAddress.GetMixedTypeKey(IpAddress.ParseIpInterfaceStr(
      Copy(S, 2, Length(S))))
  else if Pos('/', S) > 0 then
    Result := IpAddress.GetMixedTypeKey(IpAddress.ParseIpNetworkStr(S))
  else
    Result := IpAddress.GetMixedTypeKey(IpAddress.ParseIpAddressStr(S));
end;

function KeyIface(const K: TIpMixedKey): TIpInterface;
begin
  Result.Addr := K.Addr;
  Result.PrefixLen := K.PrefixLen;
end;

function KeyNet(const K: TIpMixedKey): TIpNetwork;
begin
  Result.Addr := K.Addr;
  Result.PrefixLen := K.PrefixLen;
end;

function KeysJson(const F: TStringArray; Collapse: Boolean): string;
var
  Keys: array of TIpMixedKey;
  Parts: TStringArray;
  I: Integer;
  J, Mark: string;
begin
  Parts := nil;
  if (Length(F) > 1) and (F[1] <> '') then
    Parts := F[1].Split([',']);
  Keys := nil;
  SetLength(Keys, Length(Parts));
  for I := 0 to High(Parts) do
    Keys[I] := KeyOf(Parts[I]);
  if Collapse then
    Exit(NetsJson(IpAddress.CollapseAddresses(Keys)));
  IpAddress.IpMixedSort(Keys);
  J := '';
  for I := 0 to High(Keys) do
  begin
    Mark := '';
    if Keys[I].IsInterface then
      Mark := 'I';
    JAdd(J, Mark + IpAddress.IpMixedToString(Keys[I]));
  end;
  Result := JList(J);
end;

function BoolJson(B: Boolean): string;
begin
  if B then
    Result := 'true'
  else
    Result := 'false';
end;

{ repr, exploded and so on }
function DescribeKey(const K: TIpMixedKey): string;
var
  N: TIpNetwork;
  I: TIpInterface;
begin
  Result := '';
  if K.IsInterface then
  begin
    I := KeyIface(K);
    JAdd(Result, IpAddress.IfaceRepr(I));
    JAdd(Result, IpAddress.IfaceExploded(I));
    JAdd(Result, IpAddress.IfaceReversePointer(I));
    JAdd(Result, IpAddress.IpToString(IpAddress.IfaceNetmask(I)));
    JAdd(Result, IpAddress.IpToString(IpAddress.IfaceHostmask(I)));
    Result := Result + ',' + BoolJson(IpAddress.IfaceIsUnspecified(I)) +
      ',' + BoolJson(IpAddress.IfaceIsLoopback(I));
    JAdd(Result, IpAddress.IpNetworkToString(IpAddress.IfaceNetwork(I)));
    JAdd(Result, IpAddress.IpToString(IpAddress.IfaceIp(I)));
    JAdd(Result, IpAddress.IfaceWithPrefixlen(I));
  end
  else if K.IsNetwork then
  begin
    N := KeyNet(K);
    JAdd(Result, IpAddress.NetRepr(N));
    JAdd(Result, IpAddress.NetExploded(N));
    JAdd(Result, IpAddress.NetReversePointer(N));
  end
  else
  begin
    JAdd(Result, IpAddress.IpRepr(K.Addr));
    JAdd(Result, IpAddress.IpExploded(K.Addr));
    JAdd(Result, IpAddress.IpReversePointer(K.Addr));
  end;
  Result := JList(Result);
end;

function ComparedKeys(const A, B: TIpMixedKey): string;
var
  C: Integer;
begin
  if A.IsNetwork then
    Exit(IntToStr(IpAddress.NetCompareNetworks(KeyNet(A), KeyNet(B))));
  C := IpAddress.IfaceCompare(KeyIface(A), KeyIface(B));
  Result := '[' + BoolJson(IpAddress.IfaceEqual(KeyIface(A),
    KeyIface(B))) + ',' + BoolJson(C < 0) + ',' + BoolJson(C > 0) + ']';
end;

function MaskedJson(const A: TIpAddress; const Mask: string;
  Strict: Boolean): string;
begin
  Result := '';
  JAdd(Result, IpAddress.IfaceToString(IpAddress.IfaceFromMask(A, Mask)));
  JAdd(Result, IpAddress.IpNetworkToString(
    IpAddress.NetFromMask(A, Mask, Strict)));
  Result := JList(Result);
end;

function FormattedKey(const K: TIpMixedKey; const Spec: string): string;
begin
  if K.IsInterface then
    Result := IpAddress.IfaceFormat(KeyIface(K), Spec)
  else
    Result := IpAddress.IpFormat(K.Addr, Spec);
end;

function RunIpCase(const C: string): string;
var
  F, Parts: TStringArray;
  N: TIpNetwork;
  Nets: TIpNetworkArray;
  It: TIpAddressIterator;
  SIt: TIpSubnetIterator;
  A, B: TIpAddress;
  I: Integer;
begin
  F := C.Split(['`']);
  try
    case F[0] of
      'i', 'h':
        begin
          N := ParseIpNetworkStr(F[1]);
          if F[0] = 'i' then
            It := NetIter(N)
          else
            It := NetHosts(N);
          Result := TakeAddrs(It, 6);
        end;
      'g':
        begin
          N := ParseIpNetworkStr(F[1]);
          Result := IpToString(NetGetItem(N, StrToInt64(F[2])));
        end;
      'n':
        begin
          N := ParseIpNetworkStr(F[1]);
          SIt := NetSubnetsIter(N, StrToInt(F[2]), StrToInt(F[3]));
          Result := TakeNets(SIt, 5);
        end;
      'a', 's':
        begin
          A := ParseIpAddressStr(F[1]);
          if F[0] = 'a' then
            B := IpAddInt(A, StrToInt64(F[2]))
          else
            B := IpSubInt(A, StrToInt64(F[2]));
          Result := IpToString(B);
        end;
      'd': Result := IpToDecimal(ParseIpAddressStr(F[1]));
      'p': Result := BytesHex(V4IntToPacked(StrToInt64(F[1])));
      'q': Result := BytesHex(V6IntToPacked(StrToQWord(F[1]),
        StrToQWord(F[2])));
      'r':
        begin
          A := ParseIpAddressStr(F[1]);
          B := ParseIpAddressStr(F[2]);
          Result := NetsJson(SummarizeAddressRange(A, B));
        end;
      'c':
        begin
          Nets := nil;
          if (Length(F) > 1) and (F[1] <> '') then
            Parts := F[1].Split([','])
          else
            Parts := nil;
          SetLength(Nets, Length(Parts));
          for I := 0 to High(Parts) do
            Nets[I] := ParseIpNetworkStr(Parts[I]);
          Result := NetsJson(CollapseAddresses(Nets));
        end;
      'm': Result := MixedJson(F);
      'M', 'C': Result := KeysJson(F, F[0] = 'C');
      'x': Result := DescribeKey(KeyOf(F[1]));
      'y': Result := ComparedKeys(KeyOf(F[1]), KeyOf(F[2]));
      'f':
        begin
          Parts := F;
          SetLength(Parts, 3);
          Result := FormattedKey(KeyOf(F[1]), Parts[2]);
        end;
      'D':
        Result := IpAddress.IpToString(IpAddress.IpFromDecimal(F[1],
          StrToInt(F[2])));
      'k':
        Result := MaskedJson(IpAddress.ParseIpAddressStr(F[1]), F[2],
          F[3] = '1');
    else
      Result := 'unknown case kind ' + F[0];
    end;
  except
    on E: Exception do
      Result := 'E:' + ExcName(E) + ':' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to IpCaseCount - 1 do
  begin
    Got := RunIpCase(IpCases[I]);
    if Got <> IpExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 25 then
        WriteLn('golden ', I, ': ', Copy(IpCases[I], 1, 200), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(IpExpected[I], 1, 300));
    end;
    Check(Got = IpExpected[I], 'ipaddress golden ' + IntToStr(I));
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('192.168.1.1', IpToString(ParseIpv4Address('192.168.1.1')), 'v4 str 192.168.1.1 golden');
  CheckStr('192.168.1.1', IpExploded(ParseIpv4Address('192.168.1.1')), 'v4 exploded 192.168.1.1 golden');
  CheckStr('1.1.168.192.in-addr.arpa', IpReversePointer(ParseIpv4Address('192.168.1.1')), 'v4 reverse 192.168.1.1 golden');
  CheckStr('c0a80101', BytesHex(IpPacked(ParseIpv4Address('192.168.1.1'))), 'v4 packed 192.168.1.1 golden');
  CheckStr('0.0.0.0', IpToString(ParseIpv4Address('0.0.0.0')), 'v4 str 0.0.0.0 golden');
  CheckStr('0.0.0.0', IpExploded(ParseIpv4Address('0.0.0.0')), 'v4 exploded 0.0.0.0 golden');
  CheckStr('0.0.0.0.in-addr.arpa', IpReversePointer(ParseIpv4Address('0.0.0.0')), 'v4 reverse 0.0.0.0 golden');
  CheckStr('00000000', BytesHex(IpPacked(ParseIpv4Address('0.0.0.0'))), 'v4 packed 0.0.0.0 golden');
  CheckStr('255.255.255.255', IpToString(ParseIpv4Address('255.255.255.255')), 'v4 str 255.255.255.255 golden');
  CheckStr('255.255.255.255', IpExploded(ParseIpv4Address('255.255.255.255')), 'v4 exploded 255.255.255.255 golden');
  CheckStr('255.255.255.255.in-addr.arpa', IpReversePointer(ParseIpv4Address('255.255.255.255')), 'v4 reverse 255.255.255.255 golden');
  CheckStr('ffffffff', BytesHex(IpPacked(ParseIpv4Address('255.255.255.255'))), 'v4 packed 255.255.255.255 golden');
  CheckStr('1.2.3.4', IpToString(ParseIpv4Address('1.2.3.4')), 'v4 str 1.2.3.4 golden');
  CheckStr('1.2.3.4', IpExploded(ParseIpv4Address('1.2.3.4')), 'v4 exploded 1.2.3.4 golden');
  CheckStr('4.3.2.1.in-addr.arpa', IpReversePointer(ParseIpv4Address('1.2.3.4')), 'v4 reverse 1.2.3.4 golden');
  CheckStr('01020304', BytesHex(IpPacked(ParseIpv4Address('1.2.3.4'))), 'v4 packed 1.2.3.4 golden');
  CheckStr('127.0.0.1', IpToString(ParseIpv4Address('127.0.0.1')), 'v4 str 127.0.0.1 golden');
  CheckStr('127.0.0.1', IpExploded(ParseIpv4Address('127.0.0.1')), 'v4 exploded 127.0.0.1 golden');
  CheckStr('1.0.0.127.in-addr.arpa', IpReversePointer(ParseIpv4Address('127.0.0.1')), 'v4 reverse 127.0.0.1 golden');
  CheckStr('7f000001', BytesHex(IpPacked(ParseIpv4Address('127.0.0.1'))), 'v4 packed 127.0.0.1 golden');
  CheckStr('192.168.1.1', IpToString(Ipv4FromUInt32(UInt32($C0A80101))), 'v4 from int 3232235777 golden');
  Check(ParseIpv4Address('192.168.1.1').Lo = UInt64(3232235777), 'v4 int value 192.168.1.1 golden');
  CheckStr('0.0.0.1', IpToString(Ipv4FromUInt32(UInt32($00000001))), 'v4 from int 1 golden');
  Check(ParseIpv4Address('0.0.0.1').Lo = UInt64(1), 'v4 int value 0.0.0.1 golden');
  ResetCatch;
  try ParseIpv4Address(''); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises  golden');
  CheckStr('EAddressValueError:Address cannot be empty', EMsg, 'v4 err msg  golden');
  ResetCatch;
  try ParseIpv4Address('1.2.3'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1.2.3 golden');
  CheckStr('EAddressValueError:Expected 4 octets in ''1.2.3''', EMsg, 'v4 err msg 1.2.3 golden');
  ResetCatch;
  try ParseIpv4Address('1.2.3.4.5'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1.2.3.4.5 golden');
  CheckStr('EAddressValueError:Expected 4 octets in ''1.2.3.4.5''', EMsg, 'v4 err msg 1.2.3.4.5 golden');
  ResetCatch;
  try ParseIpv4Address('01.2.3.4'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 01.2.3.4 golden');
  CheckStr('EAddressValueError:Leading zeros are not permitted in ''01'' in ''01.2.3.4''', EMsg, 'v4 err msg 01.2.3.4 golden');
  ResetCatch;
  try ParseIpv4Address('256.1.1.1'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 256.1.1.1 golden');
  CheckStr('EAddressValueError:Octet 256 (> 255) not permitted in ''256.1.1.1''', EMsg, 'v4 err msg 256.1.1.1 golden');
  ResetCatch;
  try ParseIpv4Address('1.2.3.x'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1.2.3.x golden');
  CheckStr('EAddressValueError:Only decimal digits permitted in ''x'' in ''1.2.3.x''', EMsg, 'v4 err msg 1.2.3.x golden');
  ResetCatch;
  try ParseIpv4Address('1..3.4'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1..3.4 golden');
  CheckStr('EAddressValueError:Empty octet not permitted in ''1..3.4''', EMsg, 'v4 err msg 1..3.4 golden');
  ResetCatch;
  try ParseIpv4Address('1.2.3.4/24'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1.2.3.4/24 golden');
  CheckStr('EAddressValueError:Unexpected ''/'' in ''1.2.3.4/24''', EMsg, 'v4 err msg 1.2.3.4/24 golden');
  ResetCatch;
  try ParseIpv4Address(' 1.2.3.4'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises  1.2.3.4 golden');
  CheckStr('EAddressValueError:Only decimal digits permitted in '' 1'' in '' 1.2.3.4''', EMsg, 'v4 err msg  1.2.3.4 golden');
  ResetCatch;
  try ParseIpv4Address('1.2.3.04'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1.2.3.04 golden');
  CheckStr('EAddressValueError:Leading zeros are not permitted in ''04'' in ''1.2.3.04''', EMsg, 'v4 err msg 1.2.3.04 golden');
  ResetCatch;
  try ParseIpv4Address('1234.1.1.1'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises 1234.1.1.1 golden');
  CheckStr('EAddressValueError:At most 3 characters permitted in ''1234'' in ''1234.1.1.1''', EMsg, 'v4 err msg 1234.1.1.1 golden');
  ResetCatch;
  try ParseIpv4Address('-1.2.3.4'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4 err raises -1.2.3.4 golden');
  CheckStr('EAddressValueError:Only decimal digits permitted in ''-1'' in ''-1.2.3.4''', EMsg, 'v4 err msg -1.2.3.4 golden');
  ResetCatch;
  try Ipv4FromInt64(-1); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:-1 (< 0) is not permitted as an IPv4 address', EMsg, 'v4 int range -1 golden');
  ResetCatch;
  try Ipv4FromInt64(4294967296); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:4294967296 (>= 2**32) is not permitted as an IPv4 address', EMsg, 'v4 int range 4294967296 golden');
  ResetCatch;
  try Ipv4FromPacked(BA([1, 2, 3])); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:b''' + Chr(92) + 'x01' + Chr(92) + 'x02' + Chr(92) + 'x03'' (len 3 != 4) is not permitted as an IPv4 address', EMsg, 'v4 packed len golden');
  Check((IpIsPrivate(ParseIpv4Address('10.0.0.1'))) = True, 'v4 10.0.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('10.0.0.1'))) = False, 'v4 10.0.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('172.16.0.5'))) = True, 'v4 172.16.0.5 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('172.16.0.5'))) = False, 'v4 172.16.0.5 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('192.168.1.1'))) = True, 'v4 192.168.1.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('192.168.1.1'))) = False, 'v4 192.168.1.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('8.8.8.8'))) = True, 'v4 8.8.8.8 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('8.8.8.8'))) = False, 'v4 8.8.8.8 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('100.64.0.1'))) = False, 'v4 100.64.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('100.128.0.1'))) = True, 'v4 100.128.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('100.128.0.1'))) = False, 'v4 100.128.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('127.0.0.1'))) = True, 'v4 127.0.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('127.0.0.1'))) = False, 'v4 127.0.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('127.0.0.1'))) = True, 'v4 127.0.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('127.0.0.1'))) = False, 'v4 127.0.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('127.0.0.1'))) = False, 'v4 127.0.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('127.0.0.1'))) = False, 'v4 127.0.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('127.0.0.1'))) = False, 'v4 127.0.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('169.254.1.1'))) = True, 'v4 169.254.1.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('169.254.1.1'))) = False, 'v4 169.254.1.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('169.254.1.1'))) = False, 'v4 169.254.1.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('169.254.1.1'))) = True, 'v4 169.254.1.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('169.254.1.1'))) = False, 'v4 169.254.1.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('169.254.1.1'))) = False, 'v4 169.254.1.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('169.254.1.1'))) = False, 'v4 169.254.1.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('224.0.0.1'))) = False, 'v4 224.0.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('224.0.0.1'))) = True, 'v4 224.0.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('224.0.0.1'))) = False, 'v4 224.0.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('224.0.0.1'))) = False, 'v4 224.0.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('224.0.0.1'))) = True, 'v4 224.0.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('224.0.0.1'))) = False, 'v4 224.0.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('224.0.0.1'))) = False, 'v4 224.0.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('240.0.0.1'))) = True, 'v4 240.0.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('240.0.0.1'))) = False, 'v4 240.0.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('240.0.0.1'))) = False, 'v4 240.0.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('240.0.0.1'))) = False, 'v4 240.0.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('240.0.0.1'))) = False, 'v4 240.0.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('240.0.0.1'))) = True, 'v4 240.0.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('240.0.0.1'))) = False, 'v4 240.0.0.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('0.0.0.0'))) = True, 'v4 0.0.0.0 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('0.0.0.0'))) = False, 'v4 0.0.0.0 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('0.0.0.0'))) = False, 'v4 0.0.0.0 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('0.0.0.0'))) = False, 'v4 0.0.0.0 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('0.0.0.0'))) = False, 'v4 0.0.0.0 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('0.0.0.0'))) = False, 'v4 0.0.0.0 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('0.0.0.0'))) = True, 'v4 0.0.0.0 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('192.0.0.9'))) = True, 'v4 192.0.0.9 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('192.0.0.9'))) = False, 'v4 192.0.0.9 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('192.0.2.1'))) = True, 'v4 192.0.2.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('192.0.2.1'))) = False, 'v4 192.0.2.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('198.51.100.1'))) = True, 'v4 198.51.100.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('198.51.100.1'))) = False, 'v4 198.51.100.1 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('255.255.255.255'))) = True, 'v4 255.255.255.255 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('255.255.255.255'))) = False, 'v4 255.255.255.255 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('255.255.255.255'))) = False, 'v4 255.255.255.255 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('255.255.255.255'))) = False, 'v4 255.255.255.255 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('255.255.255.255'))) = False, 'v4 255.255.255.255 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('255.255.255.255'))) = True, 'v4 255.255.255.255 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('255.255.255.255'))) = False, 'v4 255.255.255.255 is_unspecified golden');
  Check((IpIsPrivate(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv4Address('172.32.0.1'))) = True, 'v4 172.32.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv4Address('172.32.0.1'))) = False, 'v4 172.32.0.1 is_unspecified golden');
  CheckStr('::1', IpToString(ParseIpv6Address('::1')), 'v6 str ::1 golden');
  CheckStr('0000:0000:0000:0000:0000:0000:0000:0001', IpExploded(ParseIpv6Address('::1')), 'v6 exploded ::1 golden');
  CheckStr('00000000000000000000000000000001', BytesHex(IpPacked(ParseIpv6Address('::1'))), 'v6 packed ::1 golden');
  CheckStr('::', IpToString(ParseIpv6Address('::')), 'v6 str :: golden');
  CheckStr('0000:0000:0000:0000:0000:0000:0000:0000', IpExploded(ParseIpv6Address('::')), 'v6 exploded :: golden');
  CheckStr('00000000000000000000000000000000', BytesHex(IpPacked(ParseIpv6Address('::'))), 'v6 packed :: golden');
  CheckStr('2001:db8::1', IpToString(ParseIpv6Address('2001:db8::1')), 'v6 str 2001:db8::1 golden');
  CheckStr('2001:0db8:0000:0000:0000:0000:0000:0001', IpExploded(ParseIpv6Address('2001:db8::1')), 'v6 exploded 2001:db8::1 golden');
  CheckStr('20010db8000000000000000000000001', BytesHex(IpPacked(ParseIpv6Address('2001:db8::1'))), 'v6 packed 2001:db8::1 golden');
  CheckStr('2001:db8::1', IpToString(ParseIpv6Address('2001:DB8::1')), 'v6 str 2001:DB8::1 golden');
  CheckStr('2001:0db8:0000:0000:0000:0000:0000:0001', IpExploded(ParseIpv6Address('2001:DB8::1')), 'v6 exploded 2001:DB8::1 golden');
  CheckStr('20010db8000000000000000000000001', BytesHex(IpPacked(ParseIpv6Address('2001:DB8::1'))), 'v6 packed 2001:DB8::1 golden');
  CheckStr('::ffff:192.0.2.1', IpToString(ParseIpv6Address('::ffff:192.0.2.1')), 'v6 str ::ffff:192.0.2.1 golden');
  CheckStr('0000:0000:0000:0000:0000:ffff:192.0.2.1', IpExploded(ParseIpv6Address('::ffff:192.0.2.1')), 'v6 exploded ::ffff:192.0.2.1 golden');
  CheckStr('00000000000000000000ffffc0000201', BytesHex(IpPacked(ParseIpv6Address('::ffff:192.0.2.1'))), 'v6 packed ::ffff:192.0.2.1 golden');
  CheckStr('::ffff:192.0.2.1', IpToString(ParseIpv6Address('::ffff:c000:201')), 'v6 str ::ffff:c000:201 golden');
  CheckStr('0000:0000:0000:0000:0000:ffff:192.0.2.1', IpExploded(ParseIpv6Address('::ffff:c000:201')), 'v6 exploded ::ffff:c000:201 golden');
  CheckStr('00000000000000000000ffffc0000201', BytesHex(IpPacked(ParseIpv6Address('::ffff:c000:201'))), 'v6 packed ::ffff:c000:201 golden');
  CheckStr('2001:0:0:1::1', IpToString(ParseIpv6Address('2001:0:0:1:0:0:0:1')), 'v6 str 2001:0:0:1:0:0:0:1 golden');
  CheckStr('2001:0000:0000:0001:0000:0000:0000:0001', IpExploded(ParseIpv6Address('2001:0:0:1:0:0:0:1')), 'v6 exploded 2001:0:0:1:0:0:0:1 golden');
  CheckStr('20010000000000010000000000000001', BytesHex(IpPacked(ParseIpv6Address('2001:0:0:1:0:0:0:1'))), 'v6 packed 2001:0:0:1:0:0:0:1 golden');
  CheckStr('::1:0:0:0:1', IpToString(ParseIpv6Address('0:0:0:1:0:0:0:1')), 'v6 str 0:0:0:1:0:0:0:1 golden');
  CheckStr('0000:0000:0000:0001:0000:0000:0000:0001', IpExploded(ParseIpv6Address('0:0:0:1:0:0:0:1')), 'v6 exploded 0:0:0:1:0:0:0:1 golden');
  CheckStr('00000000000000010000000000000001', BytesHex(IpPacked(ParseIpv6Address('0:0:0:1:0:0:0:1'))), 'v6 packed 0:0:0:1:0:0:0:1 golden');
  CheckStr('2001:db8:0:1:1:1:1:1', IpToString(ParseIpv6Address('2001:db8:0:1:1:1:1:1')), 'v6 str 2001:db8:0:1:1:1:1:1 golden');
  CheckStr('2001:0db8:0000:0001:0001:0001:0001:0001', IpExploded(ParseIpv6Address('2001:db8:0:1:1:1:1:1')), 'v6 exploded 2001:db8:0:1:1:1:1:1 golden');
  CheckStr('20010db8000000010001000100010001', BytesHex(IpPacked(ParseIpv6Address('2001:db8:0:1:1:1:1:1'))), 'v6 packed 2001:db8:0:1:1:1:1:1 golden');
  CheckStr('fe80::1%eth0', IpToString(ParseIpv6Address('fe80::1%eth0')), 'v6 str fe80::1%eth0 golden');
  CheckStr('fe800000000000000000000000000001', BytesHex(IpPacked(ParseIpv6Address('fe80::1%eth0'))), 'v6 packed fe80::1%eth0 golden');
  CheckStr('1:2:3:4:5:6:7:8', IpToString(ParseIpv6Address('1:2:3:4:5:6:7:8')), 'v6 str 1:2:3:4:5:6:7:8 golden');
  CheckStr('0001:0002:0003:0004:0005:0006:0007:0008', IpExploded(ParseIpv6Address('1:2:3:4:5:6:7:8')), 'v6 exploded 1:2:3:4:5:6:7:8 golden');
  CheckStr('00010002000300040005000600070008', BytesHex(IpPacked(ParseIpv6Address('1:2:3:4:5:6:7:8'))), 'v6 packed 1:2:3:4:5:6:7:8 golden');
  CheckStr('2001:db8:85a3:8d3:1319:8a2e:370:7348', IpToString(ParseIpv6Address('2001:db8:85a3:8d3:1319:8a2e:370:7348')), 'v6 str 2001:db8:85a3:8d3:1319:8a2e:370:7348 golden');
  CheckStr('2001:0db8:85a3:08d3:1319:8a2e:0370:7348', IpExploded(ParseIpv6Address('2001:db8:85a3:8d3:1319:8a2e:370:7348')), 'v6 exploded 2001:db8:85a3:8d3:1319:8a2e:370:7348 golden');
  CheckStr('20010db885a308d313198a2e03707348', BytesHex(IpPacked(ParseIpv6Address('2001:db8:85a3:8d3:1319:8a2e:370:7348'))), 'v6 packed 2001:db8:85a3:8d3:1319:8a2e:370:7348 golden');
  CheckStr('::ffff:8.8.8.8', IpToString(ParseIpv6Address('::ffff:808:808')), 'v6 str ::ffff:808:808 golden');
  CheckStr('0000:0000:0000:0000:0000:ffff:8.8.8.8', IpExploded(ParseIpv6Address('::ffff:808:808')), 'v6 exploded ::ffff:808:808 golden');
  CheckStr('00000000000000000000ffff08080808', BytesHex(IpPacked(ParseIpv6Address('::ffff:808:808'))), 'v6 packed ::ffff:808:808 golden');
  CheckStr('eth0', ParseIpv6Address('fe80::1%eth0').ScopeId, 'v6 scope golden');
  ResetCatch;
  try IpExploded(ParseIpv6Address('fe80::1%eth0')); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:Only hex digits permitted in ''1%eth0'' in ''fe80::1%eth0''', EMsg, 'v6 scoped exploded raises golden');
  CheckStr('1.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.8.b.d.0.1.0.0.2.ip6.arpa', IpReversePointer(ParseIpv6Address('2001:db8::1')), 'v6 reverse golden');
  CheckStr('1.0.2.0.0.0.0.c.f.f.f.f.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.ip6.arpa', IpReversePointer(ParseIpv6Address('::ffff:192.0.2.1')), 'v6 mapped reverse golden');
  ResetCatch;
  try ParseIpv6Address('1:2:3'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 1:2:3 golden');
  CheckStr('EAddressValueError:Exactly 8 parts expected without ''::'' in ''1:2:3''', EMsg, 'v6 err msg 1:2:3 golden');
  ResetCatch;
  try ParseIpv6Address('1::2::3'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 1::2::3 golden');
  CheckStr('EAddressValueError:At most one ''::'' permitted in ''1::2::3''', EMsg, 'v6 err msg 1::2::3 golden');
  ResetCatch;
  try ParseIpv6Address(':1:2:3:4:5:6:7'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises :1:2:3:4:5:6:7 golden');
  CheckStr('EAddressValueError:Leading '':'' only permitted as part of ''::'' in '':1:2:3:4:5:6:7''', EMsg, 'v6 err msg :1:2:3:4:5:6:7 golden');
  ResetCatch;
  try ParseIpv6Address('1:2:3:4:5:6:7:'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 1:2:3:4:5:6:7: golden');
  CheckStr('EAddressValueError:Trailing '':'' only permitted as part of ''::'' in ''1:2:3:4:5:6:7:''', EMsg, 'v6 err msg 1:2:3:4:5:6:7: golden');
  ResetCatch;
  try ParseIpv6Address('gggg::1'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises gggg::1 golden');
  CheckStr('EAddressValueError:Only hex digits permitted in ''gggg'' in ''gggg::1''', EMsg, 'v6 err msg gggg::1 golden');
  ResetCatch;
  try ParseIpv6Address('12345::'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 12345:: golden');
  CheckStr('EAddressValueError:At most 4 characters permitted in ''12345'' in ''12345::''', EMsg, 'v6 err msg 12345:: golden');
  ResetCatch;
  try ParseIpv6Address('1:2:3:4:5:6:7:8:9'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 1:2:3:4:5:6:7:8:9 golden');
  CheckStr('EAddressValueError:Exactly 8 parts expected without ''::'' in ''1:2:3:4:5:6:7:8:9''', EMsg, 'v6 err msg 1:2:3:4:5:6:7:8:9 golden');
  ResetCatch;
  try ParseIpv6Address(''); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises  golden');
  CheckStr('EAddressValueError:Address cannot be empty', EMsg, 'v6 err msg  golden');
  ResetCatch;
  try ParseIpv6Address('::ffff:999.1.1.1'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises ::ffff:999.1.1.1 golden');
  CheckStr('EAddressValueError:Octet 999 (> 255) not permitted in ''999.1.1.1'' in ''::ffff:999.1.1.1''', EMsg, 'v6 err msg ::ffff:999.1.1.1 golden');
  ResetCatch;
  try ParseIpv6Address('fe80::1%'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises fe80::1% golden');
  CheckStr('EAddressValueError:Invalid IPv6 address: "''fe80::1%''"', EMsg, 'v6 err msg fe80::1% golden');
  ResetCatch;
  try ParseIpv6Address('fe80::1%a%b'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises fe80::1%a%b golden');
  CheckStr('EAddressValueError:Invalid IPv6 address: "''fe80::1%a%b''"', EMsg, 'v6 err msg fe80::1%a%b golden');
  ResetCatch;
  try ParseIpv6Address('1:2:3:4:5:6:7:8:9:10'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6 err raises 1:2:3:4:5:6:7:8:9:10 golden');
  CheckStr('EAddressValueError:At most 8 colons permitted in ''1:2:3:4:5:6:7:8:9:10''', EMsg, 'v6 err msg 1:2:3:4:5:6:7:8:9:10 golden');
  ResetCatch;
  try ParseIpv6Address('111111111111111111111111111111111111111111111111111111111111'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:At most 45 characters expected in ''111111111111111111111111111111111111111111111111111111111111''', EMsg, 'v6 long msg golden');
  ResetCatch;
  try ParseIpv6Address('abababababababababababababababababababababababababababababababababababababababababababababababababababababababababababab'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EAddressValueError:At most 45 characters expected in ''ababababababababababababababababababababababa(30 chars elided)babababababababababababababababababababababab''', EMsg, 'v6 elided msg golden');
  Check((IpIsPrivate(ParseIpv6Address('::1'))) = True, 'v6 ::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('::1'))) = False, 'v6 ::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('::1'))) = True, 'v6 ::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('::1'))) = False, 'v6 ::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('::1'))) = False, 'v6 ::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('::1'))) = True, 'v6 ::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('::1'))) = False, 'v6 ::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('::1'))) = False, 'v6 ::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('::'))) = True, 'v6 :: is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('::'))) = False, 'v6 :: is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('::'))) = False, 'v6 :: is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('::'))) = False, 'v6 :: is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('::'))) = False, 'v6 :: is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('::'))) = True, 'v6 :: is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('::'))) = True, 'v6 :: is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('::'))) = False, 'v6 :: is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('fe80::1'))) = True, 'v6 fe80::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('fe80::1'))) = True, 'v6 fe80::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('fe80::1'))) = False, 'v6 fe80::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('ff02::1'))) = True, 'v6 ff02::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('ff02::1'))) = True, 'v6 ff02::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('ff02::1'))) = False, 'v6 ff02::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('fec0::1'))) = True, 'v6 fec0::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('fec0::1'))) = False, 'v6 fec0::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('fec0::1'))) = True, 'v6 fec0::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('fd00::1'))) = True, 'v6 fd00::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('fd00::1'))) = False, 'v6 fd00::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('2001:db8::1'))) = True, 'v6 2001:db8::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('2001:db8::1'))) = False, 'v6 2001:db8::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('::ffff:192.168.0.1'))) = True, 'v6 ::ffff:192.168.0.1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('::ffff:192.168.0.1'))) = False, 'v6 ::ffff:192.168.0.1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('::ffff:8.8.8.8'))) = True, 'v6 ::ffff:8.8.8.8 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('::ffff:8.8.8.8'))) = False, 'v6 ::ffff:8.8.8.8 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('2001:4860:4860::8888'))) = True, 'v6 2001:4860:4860::8888 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('2001:4860:4860::8888'))) = False, 'v6 2001:4860:4860::8888 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('100::1'))) = True, 'v6 100::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('100::1'))) = True, 'v6 100::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('100::1'))) = False, 'v6 100::1 is_site_local golden');
  Check((IpIsPrivate(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_private golden');
  Check((IpIsGlobal(ParseIpv6Address('2001:1::1'))) = True, 'v6 2001:1::1 is_global golden');
  Check((IpIsLoopback(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_loopback golden');
  Check((IpIsLinkLocal(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_link_local golden');
  Check((IpIsMulticast(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_multicast golden');
  Check((IpIsReserved(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_reserved golden');
  Check((IpIsUnspecified(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_unspecified golden');
  Check((IpV6IsSiteLocal(ParseIpv6Address('2001:1::1'))) = False, 'v6 2001:1::1 is_site_local golden');
  Check((Ipv4Mapped(ParseIpv6Address('::ffff:192.168.0.1'), V4Tmp)) = True, 'mapped present golden');
  CheckStr('192.168.0.1', IpToString(V4Tmp), 'mapped value golden');
  Check((Ipv4Mapped(ParseIpv6Address('2001:db8::1'), V4Tmp)) = False, 'mapped absent golden');
  if IpTeredo(ParseIpv6Address('2001:0:4136:e378:8000:63bf:3fff:fdd2'), V4Tmp, V4Tmp2) then
  begin
  CheckStr('65.54.227.120', IpToString(V4Tmp), 'teredo server golden');
  CheckStr('192.0.2.45', IpToString(V4Tmp2), 'teredo client golden');
  end;
  Check(IpSixtoFour(ParseIpv6Address('2002:c0a8:101::1'), V4Tmp), 'sixtofour present golden');
  CheckStr('192.168.1.1', IpToString(V4Tmp), 'sixtofour golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(ParseIpNetworkStr('192.168.1.0/24', true)), 'v4net24 str golden');
  CheckStr('192.168.1.0', IpToString(NetNetworkAddress(ParseIpNetworkStr('192.168.1.0/24', true))), 'v4net24 netaddr golden');
  CheckStr('192.168.1.255', IpToString(NetBroadcastAddress(ParseIpNetworkStr('192.168.1.0/24', true))), 'v4net24 broadcast golden');
  CheckStr('255.255.255.0', IpToString(NetNetmask(ParseIpNetworkStr('192.168.1.0/24', true))), 'v4net24 netmask golden');
  CheckStr('0.0.0.255', IpToString(NetHostmask(ParseIpNetworkStr('192.168.1.0/24', true))), 'v4net24 hostmask golden');
  CheckInt(24, ParseIpNetworkStr('192.168.1.0/24', true).PrefixLen, 'v4net24 prefixlen golden');
  CheckStr('256', NetNumAddresses(ParseIpNetworkStr('192.168.1.0/24', true)), 'v4net24 numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('192.168.1.0/24', true))) = True, 'v4net24 is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('192.168.1.0/24', true))) = False, 'v4net24 is_unspecified golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true)), 'v4net dumbmask str golden');
  CheckStr('192.168.1.0', IpToString(NetNetworkAddress(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))), 'v4net dumbmask netaddr golden');
  CheckStr('192.168.1.255', IpToString(NetBroadcastAddress(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))), 'v4net dumbmask broadcast golden');
  CheckStr('255.255.255.0', IpToString(NetNetmask(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))), 'v4net dumbmask netmask golden');
  CheckStr('0.0.0.255', IpToString(NetHostmask(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))), 'v4net dumbmask hostmask golden');
  CheckInt(24, ParseIpNetworkStr('192.168.1.0/255.255.255.0', true).PrefixLen, 'v4net dumbmask prefixlen golden');
  CheckStr('256', NetNumAddresses(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true)), 'v4net dumbmask numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = True, 'v4net dumbmask is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('192.168.1.0/255.255.255.0', true))) = False, 'v4net dumbmask is_unspecified golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true)), 'v4net hostmaskform str golden');
  CheckStr('192.168.1.0', IpToString(NetNetworkAddress(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))), 'v4net hostmaskform netaddr golden');
  CheckStr('192.168.1.255', IpToString(NetBroadcastAddress(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))), 'v4net hostmaskform broadcast golden');
  CheckStr('255.255.255.0', IpToString(NetNetmask(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))), 'v4net hostmaskform netmask golden');
  CheckStr('0.0.0.255', IpToString(NetHostmask(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))), 'v4net hostmaskform hostmask golden');
  CheckInt(24, ParseIpNetworkStr('192.168.1.0/0.0.0.255', true).PrefixLen, 'v4net hostmaskform prefixlen golden');
  CheckStr('256', NetNumAddresses(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true)), 'v4net hostmaskform numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = True, 'v4net hostmaskform is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('192.168.1.0/0.0.0.255', true))) = False, 'v4net hostmaskform is_unspecified golden');
  ResetCatch;
  try ParseIpNetworkStr('192.168.1.5/24', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4net strict hostbits raises golden');
  CheckStr('EIpError:192.168.1.5/24 has host bits set', EMsg, 'v4net strict hostbits msg golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(ParseIpNetworkStr('192.168.1.5/24', false)), 'v4net nonstrict str golden');
  CheckStr('192.168.1.0', IpToString(NetNetworkAddress(ParseIpNetworkStr('192.168.1.5/24', false))), 'v4net nonstrict netaddr golden');
  CheckStr('192.168.1.255', IpToString(NetBroadcastAddress(ParseIpNetworkStr('192.168.1.5/24', false))), 'v4net nonstrict broadcast golden');
  CheckStr('255.255.255.0', IpToString(NetNetmask(ParseIpNetworkStr('192.168.1.5/24', false))), 'v4net nonstrict netmask golden');
  CheckStr('0.0.0.255', IpToString(NetHostmask(ParseIpNetworkStr('192.168.1.5/24', false))), 'v4net nonstrict hostmask golden');
  CheckInt(24, ParseIpNetworkStr('192.168.1.5/24', false).PrefixLen, 'v4net nonstrict prefixlen golden');
  CheckStr('256', NetNumAddresses(ParseIpNetworkStr('192.168.1.5/24', false)), 'v4net nonstrict numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('192.168.1.5/24', false))) = True, 'v4net nonstrict is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('192.168.1.5/24', false))) = False, 'v4net nonstrict is_unspecified golden');
  ResetCatch;
  try ParseIpNetworkStr('192.168.1.0/33', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4net badprefix raises golden');
  CheckStr('EIpError:''192.168.1.0/33'' does not appear to be an IPv4 or IPv6 network', EMsg, 'v4net badprefix msg golden');
  ResetCatch;
  try ParseIpNetworkStr('192.168.1.0/255.0.255.0', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v4net mixedmask raises golden');
  CheckStr('EIpError:''192.168.1.0/255.0.255.0'' does not appear to be an IPv4 or IPv6 network', EMsg, 'v4net mixedmask msg golden');
  CheckStr('10.1.2.3/32', IpNetworkToString(ParseIpNetworkStr('10.1.2.3', true)), 'v4net nomask str golden');
  CheckStr('10.1.2.3', IpToString(NetNetworkAddress(ParseIpNetworkStr('10.1.2.3', true))), 'v4net nomask netaddr golden');
  CheckStr('10.1.2.3', IpToString(NetBroadcastAddress(ParseIpNetworkStr('10.1.2.3', true))), 'v4net nomask broadcast golden');
  CheckStr('255.255.255.255', IpToString(NetNetmask(ParseIpNetworkStr('10.1.2.3', true))), 'v4net nomask netmask golden');
  CheckStr('0.0.0.0', IpToString(NetHostmask(ParseIpNetworkStr('10.1.2.3', true))), 'v4net nomask hostmask golden');
  CheckInt(32, ParseIpNetworkStr('10.1.2.3', true).PrefixLen, 'v4net nomask prefixlen golden');
  CheckStr('1', NetNumAddresses(ParseIpNetworkStr('10.1.2.3', true)), 'v4net nomask numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('10.1.2.3', true))) = True, 'v4net nomask is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('10.1.2.3', true))) = False, 'v4net nomask is_unspecified golden');
  CheckStr('100.64.0.0/10', IpNetworkToString(ParseIpNetworkStr('100.64.0.0/10', true)), 'v4net public10 str golden');
  CheckStr('100.64.0.0', IpToString(NetNetworkAddress(ParseIpNetworkStr('100.64.0.0/10', true))), 'v4net public10 netaddr golden');
  CheckStr('100.127.255.255', IpToString(NetBroadcastAddress(ParseIpNetworkStr('100.64.0.0/10', true))), 'v4net public10 broadcast golden');
  CheckStr('255.192.0.0', IpToString(NetNetmask(ParseIpNetworkStr('100.64.0.0/10', true))), 'v4net public10 netmask golden');
  CheckStr('0.63.255.255', IpToString(NetHostmask(ParseIpNetworkStr('100.64.0.0/10', true))), 'v4net public10 hostmask golden');
  CheckInt(10, ParseIpNetworkStr('100.64.0.0/10', true).PrefixLen, 'v4net public10 prefixlen golden');
  CheckStr('4194304', NetNumAddresses(ParseIpNetworkStr('100.64.0.0/10', true)), 'v4net public10 numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('100.64.0.0/10', true))) = False, 'v4net public10 is_unspecified golden');
  CheckStr('2001:db8::/32', IpNetworkToString(ParseIpNetworkStr('2001:db8::/32', true)), 'v6net32 str golden');
  CheckStr('2001:db8::', IpToString(NetNetworkAddress(ParseIpNetworkStr('2001:db8::/32', true))), 'v6net32 netaddr golden');
  CheckStr('2001:db8:ffff:ffff:ffff:ffff:ffff:ffff', IpToString(NetBroadcastAddress(ParseIpNetworkStr('2001:db8::/32', true))), 'v6net32 broadcast golden');
  CheckStr('ffff:ffff::', IpToString(NetNetmask(ParseIpNetworkStr('2001:db8::/32', true))), 'v6net32 netmask golden');
  CheckStr('::ffff:ffff:ffff:ffff:ffff:ffff', IpToString(NetHostmask(ParseIpNetworkStr('2001:db8::/32', true))), 'v6net32 hostmask golden');
  CheckInt(32, ParseIpNetworkStr('2001:db8::/32', true).PrefixLen, 'v6net32 prefixlen golden');
  CheckStr('79228162514264337593543950336', NetNumAddresses(ParseIpNetworkStr('2001:db8::/32', true)), 'v6net32 numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('2001:db8::/32', true))) = True, 'v6net32 is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('2001:db8::/32', true))) = False, 'v6net32 is_unspecified golden');
  CheckStr('2001:db8::1/128', IpNetworkToString(ParseIpNetworkStr('2001:db8::1', true)), 'v6net nomask str golden');
  CheckStr('2001:db8::1', IpToString(NetNetworkAddress(ParseIpNetworkStr('2001:db8::1', true))), 'v6net nomask netaddr golden');
  CheckStr('2001:db8::1', IpToString(NetBroadcastAddress(ParseIpNetworkStr('2001:db8::1', true))), 'v6net nomask broadcast golden');
  CheckStr('ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff', IpToString(NetNetmask(ParseIpNetworkStr('2001:db8::1', true))), 'v6net nomask netmask golden');
  CheckStr('::', IpToString(NetHostmask(ParseIpNetworkStr('2001:db8::1', true))), 'v6net nomask hostmask golden');
  CheckInt(128, ParseIpNetworkStr('2001:db8::1', true).PrefixLen, 'v6net nomask prefixlen golden');
  CheckStr('1', NetNumAddresses(ParseIpNetworkStr('2001:db8::1', true)), 'v6net nomask numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('2001:db8::1', true))) = True, 'v6net nomask is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('2001:db8::1', true))) = False, 'v6net nomask is_unspecified golden');
  CheckStr('2001:db8::/64', IpNetworkToString(ParseIpNetworkStr('2001:db8::1/64', false)), 'v6net nonstrict str golden');
  CheckStr('2001:db8::', IpToString(NetNetworkAddress(ParseIpNetworkStr('2001:db8::1/64', false))), 'v6net nonstrict netaddr golden');
  CheckStr('2001:db8::ffff:ffff:ffff:ffff', IpToString(NetBroadcastAddress(ParseIpNetworkStr('2001:db8::1/64', false))), 'v6net nonstrict broadcast golden');
  CheckStr('ffff:ffff:ffff:ffff::', IpToString(NetNetmask(ParseIpNetworkStr('2001:db8::1/64', false))), 'v6net nonstrict netmask golden');
  CheckStr('::ffff:ffff:ffff:ffff', IpToString(NetHostmask(ParseIpNetworkStr('2001:db8::1/64', false))), 'v6net nonstrict hostmask golden');
  CheckInt(64, ParseIpNetworkStr('2001:db8::1/64', false).PrefixLen, 'v6net nonstrict prefixlen golden');
  CheckStr('18446744073709551616', NetNumAddresses(ParseIpNetworkStr('2001:db8::1/64', false)), 'v6net nonstrict numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('2001:db8::1/64', false))) = True, 'v6net nonstrict is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('2001:db8::1/64', false))) = False, 'v6net nonstrict is_unspecified golden');
  ResetCatch;
  try ParseIpNetworkStr('2001:db8::1/64', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6net strictbits raises golden');
  CheckStr('EIpError:2001:db8::1/64 has host bits set', EMsg, 'v6net strictbits msg golden');
  CheckStr('::/0', IpNetworkToString(ParseIpNetworkStr('::/0', true)), 'v6net0 str golden');
  CheckStr('::', IpToString(NetNetworkAddress(ParseIpNetworkStr('::/0', true))), 'v6net0 netaddr golden');
  CheckStr('ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff', IpToString(NetBroadcastAddress(ParseIpNetworkStr('::/0', true))), 'v6net0 broadcast golden');
  CheckStr('::', IpToString(NetNetmask(ParseIpNetworkStr('::/0', true))), 'v6net0 netmask golden');
  CheckStr('ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff', IpToString(NetHostmask(ParseIpNetworkStr('::/0', true))), 'v6net0 hostmask golden');
  CheckInt(0, ParseIpNetworkStr('::/0', true).PrefixLen, 'v6net0 prefixlen golden');
  CheckStr('340282366920938463463374607431768211456', NetNumAddresses(ParseIpNetworkStr('::/0', true)), 'v6net0 numaddr golden');
  Check((NetIsPrivate(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_private golden');
  Check((NetIsGlobal(ParseIpNetworkStr('::/0', true))) = True, 'v6net0 is_global golden');
  Check((NetIsLoopback(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_loopback golden');
  Check((NetIsLinkLocal(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_link_local golden');
  Check((NetIsMulticast(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_multicast golden');
  Check((NetIsReserved(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_reserved golden');
  Check((NetIsUnspecified(ParseIpNetworkStr('::/0', true))) = False, 'v6net0 is_unspecified golden');
  ResetCatch;
  try ParseIpNetworkStr('2001:db8::/129', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'v6net badprefix raises golden');
  CheckStr('EIpError:''2001:db8::/129'' does not appear to be an IPv4 or IPv6 network', EMsg, 'v6net badprefix msg golden');
  ResetCatch;
  try ParseIpNetworkStr('foo', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'net dispatch fail raises golden');
  CheckStr('EIpError:''foo'' does not appear to be an IPv4 or IPv6 network', EMsg, 'net dispatch fail msg golden');
  ResetCatch;
  try ParseIpNetworkStr('10.0.0.0/8/9', true); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'net two slashes raises golden');
  CheckStr('EIpError:''10.0.0.0/8/9'' does not appear to be an IPv4 or IPv6 network', EMsg, 'net two slashes msg golden');
  Check((NetContainsAddr(ParseIpNetworkStr('192.168.1.0/24'), ParseIpv4Address('192.168.1.5'))) = True, 'contains 0 golden');
  Check((NetContainsAddr(ParseIpNetworkStr('192.168.1.0/24'), ParseIpv4Address('192.168.2.5'))) = False, 'contains 1 golden');
  Check((NetContainsAddr(ParseIpNetworkStr('192.168.1.0/24'), ParseIpv6Address('2001:db8::1'))) = False, 'contains 2 golden');
  Check((NetSubnetOf(ParseIpNetworkStr('192.168.1.128/25'), ParseIpNetworkStr('192.168.1.0/24'))) = True, 'subnet 0 golden');
  Check((NetSubnetOf(ParseIpNetworkStr('192.168.1.0/24'), ParseIpNetworkStr('192.168.1.128/25'))) = False, 'subnet 1 golden');
  Check((NetSubnetOf(ParseIpNetworkStr('192.168.0.0/23'), ParseIpNetworkStr('192.168.1.0/24'))) = False, 'subnet 2 golden');
  Check((NetOverlaps(ParseIpNetworkStr('10.0.0.0/8'), ParseIpNetworkStr('192.168.0.0/16'))) = False, 'overlap 3 golden');
  Check((NetOverlaps(ParseIpNetworkStr('10.0.0.0/8'), ParseIpNetworkStr('10.128.0.0/9'))) = True, 'overlap 4 golden');
  CheckStr('192.168.1.0/25,192.168.1.128/25', JoinNets(NetSubnets(ParseIpv4Network('192.168.1.0/24'))), 'subnets golden');
  CheckStr('192.168.1.0/26,192.168.1.64/26,192.168.1.128/26,192.168.1.192/26', JoinNets(NetSubnets(ParseIpv4Network('192.168.1.0/24'), 1, 26)), 'subnets newprefix golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(NetSupernet(ParseIpv4Network('192.168.1.128/25'))), 'supernet golden');
  CheckStr('192.0.2.8/29,192.0.2.4/30,192.0.2.2/31,192.0.2.0/32', JoinNets(NetAddressExclude(ParseIpv4Network('192.0.2.0/28'), ParseIpv4Network('192.0.2.1/32'))), 'address_exclude golden');
  ResetCatch;
  try NetSubnets(ParseIpv4Network('192.168.1.0/24'), 1, 23); except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'subnets newprefix shorter raises golden');
  CheckStr('new prefix must be longer', EMsg, 'subnets newprefix shorter msg golden');
  ResetCatch;
  try NetSupernet(ParseIpv4Network('192.168.1.0/24'), 2, 25); except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'supernet newprefix longer raises golden');
  CheckStr('new prefix must be shorter', EMsg, 'supernet newprefix longer msg golden');
  CheckStr('192.168.1.5/24', IfaceToString(ParseIpv4Interface('192.168.1.5/24')), 'v4iface str 192.168.1.5/24 golden');
  CheckStr('192.168.1.5', IpToString(IfaceIp(ParseIpv4Interface('192.168.1.5/24'))), 'v4iface ip 192.168.1.5/24 golden');
  CheckStr('192.168.1.0/24', IpNetworkToString(IfaceNetwork(ParseIpv4Interface('192.168.1.5/24'))), 'v4iface net 192.168.1.5/24 golden');
  CheckStr('192.168.1.5/255.255.255.0', IfaceWithNetmask(ParseIpv4Interface('192.168.1.5/24')), 'v4iface withnetmask 192.168.1.5/24 golden');
  CheckStr('192.168.1.5/0.0.0.255', IfaceWithHostmask(ParseIpv4Interface('192.168.1.5/24')), 'v4iface withhostmask 192.168.1.5/24 golden');
  CheckStr('10.0.0.1/32', IfaceToString(ParseIpv4Interface('10.0.0.1')), 'v4iface str 10.0.0.1 golden');
  CheckStr('10.0.0.1', IpToString(IfaceIp(ParseIpv4Interface('10.0.0.1'))), 'v4iface ip 10.0.0.1 golden');
  CheckStr('10.0.0.1/32', IpNetworkToString(IfaceNetwork(ParseIpv4Interface('10.0.0.1'))), 'v4iface net 10.0.0.1 golden');
  CheckStr('10.0.0.1/255.255.255.255', IfaceWithNetmask(ParseIpv4Interface('10.0.0.1')), 'v4iface withnetmask 10.0.0.1 golden');
  CheckStr('10.0.0.1/0.0.0.0', IfaceWithHostmask(ParseIpv4Interface('10.0.0.1')), 'v4iface withhostmask 10.0.0.1 golden');
  CheckStr('2001:db8::1/64', IfaceToString(ParseIpv6Interface('2001:db8::1/64')), 'v6iface str 2001:db8::1/64 golden');
  CheckStr('2001:db8::1/64', IfaceWithPrefixlen(ParseIpv6Interface('2001:db8::1/64')), 'v6iface withprefix 2001:db8::1/64 golden');
  CheckStr('2001:db8::/64', IpNetworkToString(IfaceNetwork(ParseIpv6Interface('2001:db8::1/64'))), 'v6iface net 2001:db8::1/64 golden');
  CheckStr('::ffff:192.0.2.1/120', IfaceToString(ParseIpv6Interface('::ffff:192.0.2.1/120')), 'v6iface str ::ffff:192.0.2.1/120 golden');
  CheckStr('::ffff:c000:201/120', IfaceWithPrefixlen(ParseIpv6Interface('::ffff:192.0.2.1/120')), 'v6iface withprefix ::ffff:192.0.2.1/120 golden');
  CheckStr('::ffff:192.0.2.0/120', IpNetworkToString(IfaceNetwork(ParseIpv6Interface('::ffff:192.0.2.1/120'))), 'v6iface net ::ffff:192.0.2.1/120 golden');
  CheckStr('1.2.3.4', IpToString(ParseIpAddressStr('1.2.3.4')), 'dispatch addr v4 golden');
  CheckStr('::1', IpToString(ParseIpAddressStr('::1')), 'dispatch addr v6 golden');
  ResetCatch;
  try ParseIpAddressStr('nope'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EIpError:''nope'' does not appear to be an IPv4 or IPv6 address', EMsg, 'dispatch addr fail golden');

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
