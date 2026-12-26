unit Dns;

{ Dns - questions to name servers, in the shape of dnspython (original code,
  from RFC 1034, 1035, 2181, 2782, 3403, 3596, 3597, 4034, 4255, 5936, 6698,
  6891 and 8659).

  TDnsResolver asks the name servers of the system or others and returns the
  records of a name; ResolveAddress asks for the name of an address.
  Transfer copies a whole zone from a server that allows it. Under these are
  TDnsMessage, which reads and writes the messages, QueryUdp and QueryTcp,
  and functions for names and for the text of records.

  A record holds its data as it stands in a message, without compressed
  names; RecordText gives the text that a zone file would have. Text goes
  both ways for A, AAAA, NS, CNAME, PTR, DNAME, MX, SOA, TXT, SPF, SRV,
  NAPTR, HINFO, RP, AFSDB, CAA, DS, CDS, DNSKEY, CDNSKEY, SSHFP, TLSA, RRSIG
  and NSEC. Other types have the text of RFC 3597, \# length hex, where
  dnspython knows more of them.

  Differences from dnspython:
  - Names are strings in the form that dnspython prints, absolute ones with
    a dot at the end. Names are ASCII; international ones have to be given
    in their xn-- form.
  - The search list of resolv.conf is not used, as in dnspython's default;
    every name is taken for absolute.
  Not here: DNSSEC validation, TSIG, updates, DNS over TLS, HTTPS and QUIC,
  zone files, a cache. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF WINDOWS}DynLibs,{$ENDIF}
  SysUtils, DateUtils, PyTypes, PyErrors, IpAddress, Base64X, SocketX,
  Secrets;

const
  DNS_A = 1;
  DNS_NS = 2;
  DNS_CNAME = 5;
  DNS_SOA = 6;
  DNS_PTR = 12;
  DNS_HINFO = 13;
  DNS_MX = 15;
  DNS_TXT = 16;
  DNS_AAAA = 28;
  DNS_SRV = 33;
  DNS_OPT = 41;
  DNS_AXFR = 252;
  DNS_ANY = 255;

  DNS_IN = 1;

  { bits of TDnsMessage.Flags }
  DNS_QR = $8000;
  DNS_AA = $0400;
  DNS_TC = $0200;
  DNS_RD = $0100;
  DNS_RA = $0080;
  DNS_AD = $0020;
  DNS_CD = $0010;

  RCODE_NOERROR = 0;
  RCODE_FORMERR = 1;
  RCODE_SERVFAIL = 2;
  RCODE_NXDOMAIN = 3;
  RCODE_NOTIMP = 4;
  RCODE_REFUSED = 5;

type
  EDnsError = class(Exception);
  { a message or a name that breaks the rules }
  EDnsFormError = class(EDnsError);
  { dns.resolver.NXDOMAIN: there is no such name }
  EDnsNXDomain = class(EDnsError);
  { NoAnswer: the name has no record of that type }
  EDnsNoAnswer = class(EDnsError);
  { NoNameservers: each server failed or refused }
  EDnsNoNameservers = class(EDnsError);
  { LifetimeTimeout, and a timeout of one query }
  EDnsTimeout = class(EDnsError);
  { TransferError: the server refused the transfer of a zone }
  EDnsTransfer = class(EDnsError);

  TDnsRecord = record
    Name: string;
    Kind, RClass: Word;
    Ttl: LongWord;
    Data: string;
  end;
  TDnsRecords = array of TDnsRecord;

  TDnsQuestion = record
    Name: string;
    Kind, QClass: Word;
  end;

  TDnsMessage = class
  public
    Id, Flags: Word;
    Questions: array of TDnsQuestion;
    Answer, Authority, Additional: TDnsRecords;
    { EDNS: the greatest answer over UDP that the sender takes; 0 for none }
    Payload: Word;
    EdnsFlags: LongWord;
    constructor Create;
    { dns.message.from_wire; EDnsFormError }
    constructor FromWire(const Wire: string);
    { dns.message.make_query }
    constructor Query(const Name: string; Kind: Word = DNS_A;
      QClass: Word = DNS_IN; WantPayload: Word = 0);
    { an empty answer to a question }
    constructor ResponseTo(Question: TDnsMessage);
    procedure AddQuestion(const Name: string; Kind: Word;
      QClass: Word = DNS_IN);
    function ToWire: string;
    { as dnspython prints a message }
    function ToText: string;
    function Opcode: Integer;
    { with the upper bits of EDNS }
    function RCode: Integer;
    procedure SetRCode(Value: Integer);
  end;

  { what Resolve returns }
  TDnsAnswer = record
    { the question, and the name behind its CNAMEs }
    Name, CanonicalName: string;
    Kind: Word;
    Records: TDnsRecords;
    { the smallest one on the way }
    Ttl: LongWord;
    NameServer: string;
    { the text of each record }
    function Texts: TStringArray;
    function Count: Integer;
  end;

  TDnsResolver = class
  public
    { addresses, asked in this order }
    NameServers: TStringArray;
    Port: Integer;
    { seconds for one query, and for all of them }
    Timeout, Lifetime: Double;
    { EDNS payload of the queries; 0 for none }
    Payload: Word;
    { with the name servers of the system, or without any }
    constructor Create(Configure: Boolean = True);
    { Kind is a name such as 'MX' }
    function Resolve(const Name: string; const Kind: string = 'A';
      Tcp: Boolean = False): TDnsAnswer;
    { the names of an address, from its PTR records }
    function ResolveAddress(const Address: string): TStringArray;
    { the name behind the CNAMEs }
    function CanonicalName(const Name: string): string;
  end;

{ ---- names ---- }
{ checks a name and gives it its final dot; EDnsFormError }
function AbsoluteName(const Name: string): string;
{ whether Name is Zone or below it (dns.name.Name.is_subdomain) }
function IsSubdomain(const Name, Zone: string): Boolean;
function SameName(const A, B: string): Boolean;
{ the labels of a name, without escapes and without the empty one }
function NameLabels(const Name: string): TStringArray;
{ dns.reversename.from_address: 4.3.2.1.in-addr.arpa. }
function ReverseName(const Address: string): string;
{ dns.reversename.to_address }
function ReverseToAddress(const Name: string): string;

{ ---- records ---- }
{ 'MX' and 15; TYPE4711 for one without a name }
function TypeText(Kind: Word): string;
function TypeFromText(const Text: string): Word;
function ClassText(RClass: Word): string;
function RCodeText(RCode: Integer): string;
{ the data of a record as text }
function RecordText(const R: TDnsRecord): string;
{ the parts of that text, without quotes: preference and host of an MX }
function RecordFields(const R: TDnsRecord): TStringArray;
{ a record from its text, as 10 mail.example.org. }
function MakeRecord(const Name: string; Ttl: LongWord; Kind: Word;
  const Text: string; RClass: Word = DNS_IN): TDnsRecord;
{ a whole line: www.example.org. 300 IN A 192.0.2.1 }
function RecordLine(const R: TDnsRecord): string;

{ ---- queries ---- }
{ dns.query.udp and dns.query.tcp: one question, one answer, which the
  caller frees. An answer with DNS_TC in its flags was cut }
function QueryUdp(Question: TDnsMessage; const Server: string;
  Timeout: Double = 5; Port: Integer = 53): TDnsMessage;
function QueryTcp(Question: TDnsMessage; const Server: string;
  Timeout: Double = 5; Port: Integer = 53): TDnsMessage;
{ dns.query.xfr: all records of a zone, the SOA first and not repeated. Few
  servers allow it to others than their own partners }
function Transfer(const Server, Zone: string; Timeout: Double = 10;
  Port: Integer = 53): TDnsRecords;
{ the name servers that the system uses }
function SystemNameServers: TStringArray;

implementation

const
  { the layout of the data of a type: C a name that may be compressed, N one
    that may not, a an IPv4 and A an IPv6 address, 1 2 4 numbers, s a string,
    S strings to the end, u a string that needs no quotes, q quoted text to
    the end, x hexadecimal and b base64 to the end, t a type, T a set of
    types, d a time }
  TYPES: array[0..33] of record
    Kind: Word;
    Name, Layout: string;
  end = (
    (Kind: 1; Name: 'A'; Layout: 'a'),
    (Kind: 2; Name: 'NS'; Layout: 'C'),
    (Kind: 5; Name: 'CNAME'; Layout: 'C'),
    (Kind: 6; Name: 'SOA'; Layout: 'CC44444'),
    (Kind: 12; Name: 'PTR'; Layout: 'C'),
    (Kind: 13; Name: 'HINFO'; Layout: 'ss'),
    (Kind: 15; Name: 'MX'; Layout: '2C'),
    (Kind: 16; Name: 'TXT'; Layout: 'S'),
    (Kind: 17; Name: 'RP'; Layout: 'NN'),
    (Kind: 18; Name: 'AFSDB'; Layout: '2N'),
    (Kind: 28; Name: 'AAAA'; Layout: 'A'),
    (Kind: 29; Name: 'LOC'; Layout: ''),
    (Kind: 33; Name: 'SRV'; Layout: '222N'),
    (Kind: 35; Name: 'NAPTR'; Layout: '22sssN'),
    (Kind: 39; Name: 'DNAME'; Layout: 'N'),
    (Kind: 41; Name: 'OPT'; Layout: ''),
    (Kind: 43; Name: 'DS'; Layout: '211x'),
    (Kind: 44; Name: 'SSHFP'; Layout: '11x'),
    (Kind: 46; Name: 'RRSIG'; Layout: 't114dd2Nb'),
    (Kind: 47; Name: 'NSEC'; Layout: 'NT'),
    (Kind: 48; Name: 'DNSKEY'; Layout: '211b'),
    (Kind: 50; Name: 'NSEC3'; Layout: ''),
    (Kind: 51; Name: 'NSEC3PARAM'; Layout: ''),
    (Kind: 52; Name: 'TLSA'; Layout: '111x'),
    (Kind: 59; Name: 'CDS'; Layout: '211x'),
    (Kind: 60; Name: 'CDNSKEY'; Layout: '211b'),
    (Kind: 64; Name: 'SVCB'; Layout: ''),
    (Kind: 65; Name: 'HTTPS'; Layout: ''),
    (Kind: 99; Name: 'SPF'; Layout: 'S'),
    (Kind: 250; Name: 'TSIG'; Layout: ''),
    (Kind: 251; Name: 'IXFR'; Layout: ''),
    (Kind: 252; Name: 'AXFR'; Layout: ''),
    (Kind: 255; Name: 'ANY'; Layout: ''),
    (Kind: 257; Name: 'CAA'; Layout: '1uq'));

  { the answers of a server by their numbers }
  RCODES: array[0..10] of string = ('NOERROR', 'FORMERR', 'SERVFAIL',
    'NXDOMAIN', 'NOTIMP', 'REFUSED', 'YXDOMAIN', 'YXRRSET', 'NXRRSET',
    'NOTAUTH', 'NOTZONE');
  OPCODES: array[0..5] of string = ('QUERY', 'IQUERY', 'STATUS', '3',
    'NOTIFY', 'UPDATE');

procedure Bad(const Message: string);
begin
  raise EDnsFormError.Create(Message);
end;

{ ---- names ---- }

{ a label as it is printed: signs with a meaning get a backslash, others their
  code }
function EscapeLabel(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    case C of
      '"', '(', ')', '.', ';', '\', '@', '$': Result := Result + '\' + C;
      '!', '#', '%'..'''', '*'..'-', '/'..':', '<'..'?', 'A'..'[',
        ']'..'~': Result := Result + C;
    else
      Result := Result + Format('\%.3d', [Ord(C)]);
    end;
end;

{ the labels of a name, with escapes taken off; the name may end with a dot or
  not }
function NameLabels(const Name: string): TStringArray;
var
  I, N, Code: Integer;
  Part: string;

  { a label has at most 63 bytes, because the two bits above are used for
    pointers }
  procedure Finish;
  begin
    if Part = '' then
      Bad('a DNS label is empty');
    if Length(Part) > 63 then
      Bad('a DNS label is > 63 octets long');
    SetLength(Result, N + 1);
    Result[N] := Part;
    Inc(N);
    Part := '';
  end;

begin
  Result := nil;
  if (Name = '') or (Name = '.') then
    Exit;
  N := 0;
  Part := '';
  I := 1;
  while I <= Length(Name) do
  begin
    case Name[I] of
      '.': Finish;
      '\':
        { a backslash with three digits is a byte by its number }
        if (I + 3 <= Length(Name)) and (Name[I + 1] in ['0'..'9']) and
          (Name[I + 2] in ['0'..'9']) and (Name[I + 3] in ['0'..'9']) then
        begin
          Code := StrToInt(Copy(Name, I + 1, 3));
          if Code > 255 then
            Bad('a DNS name has a bad escape');
          Part := Part + Chr(Code);
          Inc(I, 3);
        end
        else if (I < Length(Name)) and not (Name[I + 1] in ['0'..'9']) then
        begin
          Inc(I);
          Part := Part + Name[I];
        end
        else
          Bad('a DNS name has a bad escape');
      #128..#255: Bad('a DNS name is not ASCII: ''' + Name + '''');
    else
      Part := Part + Name[I];
    end;
    Inc(I);
  end;
  { the last label if there is no dot at the end }
  if Name[Length(Name)] <> '.' then
    Finish
  else if Part <> '' then
    { an escaped dot at the end }
    Finish;
  { as it is sent: one byte of length for each label, and the empty one at the
    end }
  Code := 1;
  for I := 0 to N - 1 do
    Inc(Code, Length(Result[I]) + 1);
  if Code > 255 then
    Bad('a DNS name is > 255 octets long');
end;

{ the absolute name, with a dot at the end; no labels are the root }
function JoinLabels(const Labels: TStringArray): string;
var
  Part: string;
begin
  Result := '';
  for Part in Labels do
    Result := Result + EscapeLabel(Part) + '.';
  if Result = '' then
    Result := '.';
end;

function AbsoluteName(const Name: string): string;
begin
  Result := JoinLabels(NameLabels(Name));
end;

{ upper and lower case do not matter in names }
function SameName(const A, B: string): Boolean;
begin
  Result := LowerCase(AbsoluteName(A)) = LowerCase(AbsoluteName(B));
end;

{ compared label by label from the end, so that badexample.org is not below
  example.org }
function IsSubdomain(const Name, Zone: string): Boolean;
var
  N, Z: TStringArray;
  I, Skip: Integer;
begin
  N := NameLabels(Name);
  Z := NameLabels(Zone);
  Skip := Length(N) - Length(Z);
  if Skip < 0 then
    Exit(False);
  for I := 0 to High(Z) do
    if LowerCase(N[Skip + I]) <> LowerCase(Z[I]) then
      Exit(False);
  Result := True;
end;

{ the name to ask for the owner of an address: the parts backwards below
  in-addr.arpa or ip6.arpa }
function ReverseName(const Address: string): string;
var
  A: TIpAddress;
begin
  A := IpAddress.ParseIpAddressStr(Address);
  Result := IpAddress.IpReversePointer(A) + '.';
end;

function ReverseToAddress(const Name: string): string;
var
  L: TStringArray;
  I: Integer;
  Hex: string;
  A: TIpAddress;
begin
  L := NameLabels(LowerCase(Name));
  { four numbers backwards }
  if (Length(L) = 6) and (L[4] = 'in-addr') and (L[5] = 'arpa') then
  begin
    A := IpAddress.ParseIpv4Address(L[3] + '.' + L[2] + '.' + L[1] + '.' +
      L[0]);
    Exit(IpAddress.IpToString(A));
  end;
  { 32 hexadecimal digits backwards, one in each label }
  if (Length(L) = 34) and (L[32] = 'ip6') and (L[33] = 'arpa') then
  begin
    Hex := '';
    for I := 31 downto 0 do
    begin
      { a colon after each four digits }
      Hex := Hex + L[I];
      if (I mod 4 = 0) and (I > 0) then
        Hex := Hex + ':';
    end;
    A := IpAddress.ParseIpv6Address(Hex);
    Exit(IpAddress.IpToString(A));
  end;
  Bad('unknown reverse-map address family: ''' + Name + '''');
  Result := '';
end;

{ all numbers have their high byte first }
{ ---- numbers in a message ---- }

function Put16(Value: Word): string;
begin
  Result := Chr(Value shr 8) + Chr(Value and 255);
end;

function Put32(Value: LongWord): string;
begin
  Result := Put16(Value shr 16) + Put16(Value and $FFFF);
end;

{ a check before each read }
procedure Want(const S: string; At, Count: SizeInt);
begin
  if (At < 1) or (Count < 0) or (At + Count - 1 > Length(S)) then
    Bad('DNS message is malformed: it ends too early');
end;

function Take8(const S: string; var At: SizeInt): Byte;
begin
  Want(S, At, 1);
  Result := Ord(S[At]);
  Inc(At);
end;

function Take16(const S: string; var At: SizeInt): Word;
begin
  Want(S, At, 2);
  Result := Ord(S[At]) shl 8 or Ord(S[At + 1]);
  Inc(At, 2);
end;

function Take32(const S: string; var At: SizeInt): LongWord;
begin
  Result := LongWord(Take16(S, At)) shl 16;
  Result := Result or Take16(S, At);
end;

{ one byte of length and the text }
function TakeString(const S: string; var At: SizeInt): string;
var
  Size: Integer;
begin
  Size := Take8(S, At);
  Want(S, At, Size);
  Result := Copy(S, At, Size);
  Inc(At, Size);
end;

{ a name at At, which may point back into the message }
function TakeName(const S: string; var At: SizeInt): string;
var
  Labels: TStringArray;
  P, Limit, Total: SizeInt;
  Size: Integer;
  Jumped: Boolean;
begin
  Labels := nil;
  { P goes along the name and its jumps; At ends behind the name as it stands
    here }
  P := At;
  Limit := At;
  Total := 1;
  Jumped := False;
  repeat
    Size := Take8(S, P);
    { the two top bits: the rest of the name is at the place in the other 14 }
    if Size >= $C0 then
    begin
      Size := (Size and $3F) shl 8 or Take8(S, P);
      { only the first jump decides where the reader goes on }
      if not Jumped then
        At := P;
      Jumped := True;
      { only backwards, so that it ends }
      if Size + 1 >= Limit then
        Bad('a DNS compression pointer points forward');
      P := Size + 1;
      Limit := P;
    end
    else if Size > 63 then
      Bad('a DNS label has an unknown type')
    else if Size > 0 then
    begin
      Want(S, P, Size);
      { the limit also stops names that are made endless by pointers }
      Inc(Total, Size + 1);
      if Total > 255 then
        Bad('a DNS name is > 255 octets long');
      SetLength(Labels, Length(Labels) + 1);
      Labels[High(Labels)] := Copy(S, P, Size);
      Inc(P, Size);
    end;
  until Size = 0;
  if not Jumped then
    At := P;
  Result := JoinLabels(Labels);
end;

{ a name without compression }
function PutName(const Name: string): string;
var
  Part: string;
begin
  Result := '';
  for Part in NameLabels(Name) do
    Result := Result + Chr(Length(Part)) + Part;
  Result := Result + #0;
end;

{ ---- records ---- }

{ the place of a type in the table, or -1 }
function TypeIndex(Kind: Word): Integer;
begin
  for Result := 0 to High(TYPES) do
    if TYPES[Result].Kind = Kind then
      Exit;
  Result := -1;
end;

function LayoutOf(Kind: Word): string;
var
  I: Integer;
begin
  I := TypeIndex(Kind);
  Result := '';
  if I >= 0 then
    Result := TYPES[I].Layout;
end;

{ the name of a type, or TYPE123 for one that is not in the table }
function TypeText(Kind: Word): string;
var
  I: Integer;
begin
  I := TypeIndex(Kind);
  if I >= 0 then
    Result := TYPES[I].Name
  else
    Result := 'TYPE' + IntToStr(Kind);
end;

{ the number of a type from its name or from TYPE123 }
function TypeFromText(const Text: string): Word;
var
  I, Number: Integer;
begin
  for I := 0 to High(TYPES) do
    if SameText(TYPES[I].Name, Text) then
      Exit(TYPES[I].Kind);
  if SameText(Copy(Text, 1, 4), 'TYPE') and TryStrToInt(Copy(Text, 5,
    MaxInt), Number) and (Number >= 0) and (Number <= $FFFF) then
    Exit(Number);
  raise EDnsError.CreateFmt('DNS resource record type is unknown: ''%s''',
    [Text]);
end;

function ClassText(RClass: Word): string;
begin
  case RClass of
    1: Result := 'IN';
    3: Result := 'CH';
    4: Result := 'HS';
    254: Result := 'NONE';
    255: Result := 'ANY';
  else
    Result := 'CLASS' + IntToStr(RClass);
  end;
end;

{ 16 only fits with the bits from EDNS }
function RCodeText(RCode: Integer): string;
begin
  if (RCode >= 0) and (RCode <= High(RCODES)) then
    Result := RCODES[RCode]
  else if RCode = 16 then
    Result := 'BADVERS'
  else
    Result := IntToStr(RCode);
end;

function OpcodeText(Opcode: Integer): string;
begin
  if Opcode <= High(OPCODES) then
    Result := OPCODES[Opcode]
  else
    Result := IntToStr(Opcode);
end;

function ToHex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

function FromHex(const S: string): string;
var
  I, Value: Integer;
begin
  Result := '';
  if Odd(Length(S)) then
    Bad('an odd number of hexadecimal digits');
  for I := 1 to Length(S) div 2 do
  begin
    if not TryStrToInt('$' + Copy(S, 2 * I - 1, 2), Value) then
      Bad('not hexadecimal: ''' + S + '''');
    Result := Result + Chr(Value);
  end;
end;

function Bytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Chars(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ in pieces of 32, as dnspython has it }
function ToBase64(const S: string): string;
var
  All: string;
  I: Integer;
begin
  All := Base64X.B64Encode(Bytes(S));
  Result := '';
  I := 1;
  while I <= Length(All) do
  begin
    if I > 1 then
      Result := Result + ' ';
    Result := Result + Copy(All, I, 32);
    Inc(I, 32);
  end;
end;

function QuoteText(const S: string): string;
var
  C: Char;
begin
  Result := '"';
  for C in S do
    case C of
      '"', '\': Result := Result + '\' + C;
      ' ', '!', '#'..'[', ']'..'~': Result := Result + C;
    else
      Result := Result + Format('\%.3d', [Ord(C)]);
    end;
  Result := Result + '"';
end;

{ the times of signatures are written as YYYYMMDDHHMMSS in UTC }
function TimeText(Seconds: LongWord): string;
begin
  Result := FormatDateTime('yyyymmddhhnnss', UnixToDateTime(Seconds));
end;

function TimeFromText(const S: string): LongWord;
var
  I: Integer;
  Number: Int64;
begin
  if not TryStrToInt64(S, Number) then
    Bad('not a time: ''' + S + '''');
  { anything else than 14 digits is the number of seconds itself }
  if Length(S) <> 14 then
    Exit(LongWord(Number and $FFFFFFFF));
  for I := 1 to 14 do
    if not (S[I] in ['0'..'9']) then
      Bad('not a time: ''' + S + '''');
  Result := LongWord(DateTimeToUnix(EncodeDateTime(StrToInt(Copy(S, 1, 4)),
    StrToInt(Copy(S, 5, 2)), StrToInt(Copy(S, 7, 2)),
    StrToInt(Copy(S, 9, 2)), StrToInt(Copy(S, 11, 2)),
    StrToInt(Copy(S, 13, 2)), 0)) and $FFFFFFFF);
end;

function AddressText(const Raw: string): string;
var
  A: TIpAddress;
begin
  A := IpAddress.IpFromPacked(Bytes(Raw));
  Result := IpAddress.IpToString(A);
end;

{ for each 256 types a window: its number, the bytes, and a bit for each type,
  the highest first }
{ the types in the bit map of an NSEC record }
function TypeSetText(const S: string): string;
var
  At: SizeInt;
  Window, Size, I, Bit: Integer;
  Value: Byte;
begin
  At := 1;
  Result := '';
  while At <= Length(S) do
  begin
    Window := Take8(S, At);
    Size := Take8(S, At);
    for I := 0 to Size - 1 do
    begin
      Value := Take8(S, At);
      for Bit := 0 to 7 do
        if Value and ($80 shr Bit) <> 0 then
        begin
          if Result <> '' then
            Result := Result + ' ';
          Result := Result + TypeText(Window * 256 + I * 8 + Bit);
        end;
    end;
  end;
end;

{ the other way round }
function TypeSetFromText(const Kinds: array of string): string;
var
  Map: array[0..255] of string;
  I, Window: Integer;
  Kind: Word;
begin
  Result := '';
  for I := 0 to 255 do
    Map[I] := '';
  for I := 0 to High(Kinds) do
  begin
    Kind := TypeFromText(Kinds[I]);
    Window := Kind shr 8;
    { only as many bytes as are needed for the highest type }
    while Length(Map[Window]) <= (Kind and 255) div 8 do
      Map[Window] := Map[Window] + #0;
    Kind := Kind and 255;
    Map[Window][Kind div 8 + 1] := Chr(Ord(Map[Window][Kind div 8 + 1]) or
      ($80 shr (Kind mod 8)));
  end;
  { empty windows are left out }
  for I := 0 to 255 do
    if Map[I] <> '' then
      Result := Result + Chr(I) + Chr(Length(Map[I])) + Map[I];
end;

type
  TParts = record
    { the text, and whether it is printed between quotes }
    Texts: TStringArray;
    Quoted: array of Boolean;
  end;

{ takes the data apart along the layout, one entry for each field }
{ the fields of the data at S[At..], which ends at Last }
procedure Split(const S, Layout: string; out P: TParts);
var
  At: SizeInt;
  Code: Char;

  procedure Add(const Text: string; Quote: Boolean = False);
  var
    N: Integer;
  begin
    N := Length(P.Texts);
    SetLength(P.Texts, N + 1);
    SetLength(P.Quoted, N + 1);
    P.Texts[N] := Text;
    P.Quoted[N] := Quote;
  end;

  function Rest: string;
  begin
    Result := Copy(S, At, MaxInt);
    At := Length(S) + 1;
  end;

  function Fixed(Count: Integer): string;
  begin
    Want(S, At, Count);
    Result := Copy(S, At, Count);
    Inc(At, Count);
  end;

begin
  P.Texts := nil;
  P.Quoted := nil;
  At := 1;
  for Code in Layout do
    case Code of
      { names in the data of a record are written out by now, so no pointer
        leads outside of it }
      'C', 'N': Add(TakeName(S, At));
      'a': Add(AddressText(Fixed(4)));
      'A': Add(AddressText(Fixed(16)));
      '1': Add(IntToStr(Take8(S, At)));
      '2': Add(IntToStr(Take16(S, At)));
      '4': Add(IntToStr(Take32(S, At)));
      's': Add(TakeString(S, At), True);
      'S':
        repeat
          Add(TakeString(S, At), True);
        until At > Length(S);
      'u': Add(TakeString(S, At));
      'q': Add(Rest, True);
      'x': Add(ToHex(Rest));
      'b': Add(ToBase64(Rest));
      't': Add(TypeText(Take16(S, At)));
      'T': Add(TypeSetText(Rest));
      'd': Add(TimeText(Take32(S, At)));
    end;
  { bytes that no field accounts for }
  if At <= Length(S) then
    Bad('DNS message is malformed: a record is too long');
end;

{ the data as in a zone file }
function RecordText(const R: TDnsRecord): string;
var
  P: TParts;
  Layout: string;
  I: Integer;
begin
  Layout := LayoutOf(R.Kind);
  { types without a layout are printed as in RFC 3597: the length and
    hexadecimal }
  if Layout = '' then
    Exit(Format('\# %d %s', [Length(R.Data), ToHex(R.Data)]));
  Split(R.Data, Layout, P);
  Result := '';
  for I := 0 to High(P.Texts) do
  begin
    if I > 0 then
      Result := Result + ' ';
    if P.Quoted[I] then
      Result := Result + QuoteText(P.Texts[I])
    else
      Result := Result + P.Texts[I];
  end;
end;

{ the same without quotes and joined up, one text for each field }
function RecordFields(const R: TDnsRecord): TStringArray;
var
  P: TParts;
  Layout: string;
begin
  Layout := LayoutOf(R.Kind);
  if Layout = '' then
    Exit(TStringArray.Create(R.Data));
  Split(R.Data, Layout, P);
  Result := P.Texts;
end;

{ a whole line: name, time to live, class, type and data }
function RecordLine(const R: TDnsRecord): string;
begin
  Result := Format('%s %d %s %s %s', [R.Name, R.Ttl, ClassText(R.RClass),
    TypeText(R.Kind), RecordText(R)]);
end;

{ the words of a line of a zone file, quotes and escapes taken off, but the
  escapes of words outside quotes left, for they may be names }
function Words(const Text: string): TStringArray;
var
  I, N: Integer;
  Word: string;
  Quote, Any: Boolean;
begin
  Result := nil;
  I := 1;
  N := 0;
  while I <= Length(Text) do
  begin
    { blanks between the words }
    if Text[I] in [' ', #9] then
    begin
      Inc(I);
      Continue;
    end;
    Word := '';
    Quote := Text[I] = '"';
    if Quote then
      Inc(I);
    { whether the quote at the end was found }
    Any := False;
    while I <= Length(Text) do
    begin
      if Quote and (Text[I] = '"') then
      begin
        Any := True;
        Inc(I);
        Break;
      end;
      if not Quote and (Text[I] in [' ', #9]) then
        Break;
      { outside of quotes the escape stays, and the sign behind it is not
        looked at }
      if Text[I] = '\' then
        if not Quote then
        begin
          Word := Word + '\';
          Inc(I);
          if I > Length(Text) then
            Break;
        end
        else if (I + 3 <= Length(Text)) and (Text[I + 1] in ['0'..'2']) and
          (Text[I + 2] in ['0'..'9']) and (Text[I + 3] in ['0'..'9']) then
        begin
          Word := Word + Chr(StrToInt(Copy(Text, I + 1, 3)) and 255);
          Inc(I, 4);
          Continue;
        end
        else
          Inc(I);
      if I <= Length(Text) then
        Word := Word + Text[I];
      Inc(I);
    end;
    if Quote and not Any then
      Bad('a string without its end: ' + Text);
    SetLength(Result, N + 1);
    Result[N] := Word;
    Inc(N);
  end;
end;

{ the bytes of a record from its text; the counterpart of Split }
function DataFromText(Kind: Word; const Text: string): string;
var
  W: TStringArray;
  I: Integer;
  Code: Char;
  Joined, Layout: string;
  A: TIpAddress;

  { the next word, which has to be there }
  function Next: string;
  begin
    if I > High(W) then
      Bad(Format('a %s record needs more than ''%s''', [TypeText(Kind),
        Text]));
    Result := W[I];
    Inc(I);
  end;

  function Number(Greatest: Int64): Int64;
  var
    S: string;
  begin
    S := Next;
    if not TryStrToInt64(S, Result) or (Result < 0) or (Result > Greatest)
      then
      Bad('not a number for a record: ''' + S + '''');
  end;

  { hexadecimal and Base64 may be spread over several words }
  function Rest: string;
  begin
    Result := '';
    while I <= High(W) do
      Result := Result + Next;
  end;

  function ShortString255(const S: string): string;
  begin
    if Length(S) > 255 then
      Bad('a string of a record is > 255 octets long');
    Result := Chr(Length(S)) + S;
  end;

begin
  W := Words(Text);
  I := 0;
  Result := '';
  { the general form, which works for every type }
  if (Length(W) >= 2) and (W[0] = '\#') then
  begin
    I := 1;
    Code := #0;
    A := Default(TIpAddress);
    Joined := IntToStr(Number($FFFF));
    Result := FromHex(Rest);
    if Length(Result) <> StrToInt(Joined) then
      Bad('generic record data has the wrong length');
    Exit;
  end;
  Layout := LayoutOf(Kind);
  if Layout = '' then
    Bad(Format('the text of a %s record is \# length hexadecimal',
      [TypeText(Kind)]));
  for Code in Layout do
    case Code of
      'C', 'N': Result := Result + PutName(Next);
      'a':
        begin
          A := IpAddress.ParseIpv4Address(Next);
          Result := Result + Chars(IpAddress.IpPacked(A));
        end;
      'A':
        begin
          A := IpAddress.ParseIpv6Address(Next);
          Result := Result + Chars(IpAddress.IpPacked(A));
        end;
      '1': Result := Result + Chr(Number(255));
      '2': Result := Result + Put16(Number($FFFF));
      '4': Result := Result + Put32(Number($FFFFFFFF));
      's', 'u': Result := Result + ShortString255(Next);
      'S':
        repeat
          Result := Result + ShortString255(Next);
        until I > High(W);
      'q': Result := Result + Next;
      'x': Result := Result + FromHex(Rest);
      'b': Result := Result + Chars(Base64X.B64Decode(Rest));
      't': Result := Result + Put16(TypeFromText(Next));
      'T':
        begin
          Result := Result + TypeSetFromText(Copy(W, I, MaxInt));
          I := Length(W);
        end;
      'd': Result := Result + Put32(TimeFromText(Next));
    end;
  if I <= High(W) then
    Bad(Format('too much for a %s record: ''%s''', [TypeText(Kind), Text]));
end;

function MakeRecord(const Name: string; Ttl: LongWord; Kind: Word;
  const Text: string; RClass: Word): TDnsRecord;
begin
  Result.Name := AbsoluteName(Name);
  Result.Kind := Kind;
  Result.RClass := RClass;
  Result.Ttl := Ttl;
  Result.Data := DataFromText(Kind, Text);
end;

{ ---- TDnsMessage ---- }

{ a number that nobody can guess, since the number is what protects against
  false answers }
function NewId: Word;
var
  B: TByteArray;
begin
  B := Secrets.TokenBytes(2);
  Result := B[0] shl 8 or B[1];
end;

constructor TDnsMessage.Create;
begin
  inherited Create;
  Id := NewId;
end;

{ a question as a program asks it: with the wish that the server follows the
  names itself }
constructor TDnsMessage.Query(const Name: string; Kind, QClass: Word;
  WantPayload: Word);
begin
  Create;
  Flags := DNS_RD;
  Payload := WantPayload;
  AddQuestion(Name, Kind, QClass);
end;

{ the number and the question are repeated, and of the flags the wish and the
  kind of request }
constructor TDnsMessage.ResponseTo(Question: TDnsMessage);
begin
  Create;
  Id := Question.Id;
  Flags := DNS_QR or Question.Flags and (DNS_RD or $7800);
  Questions := Copy(Question.Questions);
end;

procedure TDnsMessage.AddQuestion(const Name: string; Kind, QClass: Word);
var
  N: Integer;
begin
  N := Length(Questions);
  SetLength(Questions, N + 1);
  Questions[N].Name := AbsoluteName(Name);
  Questions[N].Kind := Kind;
  Questions[N].QClass := QClass;
end;

{ four bits in the middle of the flags }
function TDnsMessage.Opcode: Integer;
begin
  Result := Flags shr 11 and 15;
end;

{ four bits in the flags, and eight more in the flags of EDNS }
function TDnsMessage.RCode: Integer;
begin
  Result := Flags and 15 or (EdnsFlags shr 20 and $FF0);
end;

procedure TDnsMessage.SetRCode(Value: Integer);
begin
  Flags := Flags and not 15 or Value and 15;
  EdnsFlags := EdnsFlags and $FFFFFF or LongWord(Value and $FF0) shl 20;
end;

{ a message from its bytes; anything wrong in it raises EDnsFormError }
constructor TDnsMessage.FromWire(const Wire: string);
var
  At: SizeInt;
  Counts: array[0..3] of Word;
  I: Integer;

  { reads records: name, type, class, time to live, size and data }
  procedure Section(var Records: TDnsRecords; Count: Integer);
  var
    J, N, K: Integer;
    R: TDnsRecord;
    Size: Word;
    P, Last: SizeInt;
    Layout: string;
    Code: Char;
    Parts: TParts;
  begin
    N := 0;
    for J := 1 to Count do
    begin
      R.Name := TakeName(Wire, At);
      R.Kind := Take16(Wire, At);
      R.RClass := Take16(Wire, At);
      R.Ttl := Take32(Wire, At);
      Size := Take16(Wire, At);
      Want(Wire, At, Size);
      Last := At + Size;
      { no real record: the class is the size of answers that the sender can
        take, and the time to live holds more flags }
      if R.Kind = DNS_OPT then
      begin
        Payload := R.RClass;
        EdnsFlags := R.Ttl;
        At := Last;
        Continue;
      end;
      { write out the names that are compressed }
      R.Data := '';
      Layout := LayoutOf(R.Kind);
      P := At;
      for Code in Layout do
      begin
        case Code of
          'C', 'N': R.Data := R.Data + PutName(TakeName(Wire, P));
          '1': K := 1;
          '2', 't': K := 2;
          '4', 'd': K := 4;
        else
          { no name comes after these }
          Break;
        end;
        if Code in ['C', 'N'] then
          Continue;
        Want(Wire, P, K);
        R.Data := R.Data + Copy(Wire, P, K);
        Inc(P, K);
      end;
      { NAPTR has strings before its name, but never a compressed one }
      if P > Last then
        Bad('DNS message is malformed: a record is too short');
      R.Data := R.Data + Copy(Wire, P, Last - P);
      { raises if the rest of the data is wrong }
      if Layout <> '' then
        Split(R.Data, Layout, Parts);
      At := Last;
      if N = Length(Records) then
        SetLength(Records, 2 * N + 4);
      Records[N] := R;
      Inc(N);
    end;
    SetLength(Records, N);
  end;

begin
  inherited Create;
  At := 1;
  Id := Take16(Wire, At);
  Flags := Take16(Wire, At);
  { how many questions, answers, authorities and additional records there are
    }
  for I := 0 to 3 do
    Counts[I] := Take16(Wire, At);
  for I := 0 to Counts[0] - 1 do
  begin
    SetLength(Questions, I + 1);
    Questions[I].Name := TakeName(Wire, At);
    Questions[I].Kind := Take16(Wire, At);
    Questions[I].QClass := Take16(Wire, At);
  end;
  Section(Answer, Counts[1]);
  Section(Authority, Counts[2]);
  Section(Additional, Counts[3]);
  if At <= Length(Wire) then
    Bad('trailing junk after a DNS message');
end;

{ the bytes of the message, with names that repeat written as pointers }
function TDnsMessage.ToWire: string;
var
  { the ends of names that are in the message already, and where }
  Known: TStringArray;
  Places: array of Integer;
  KnownCount, Extra: Integer;
  Body: string;
  I: Integer;

  { for each end of the name: a pointer if it was written before, else its
    first label }
  procedure WriteName(const Name: string);
  var
    Labels: TStringArray;
    J, K: Integer;
    Tail: string;
  begin
    Labels := NameLabels(Name);
    for J := 0 to High(Labels) do
    begin
      { the ends are compared in their form without compression }
      Tail := PutName(JoinLabels(Copy(Labels, J, MaxInt)));
      for K := 0 to KnownCount - 1 do
        if SameText(Known[K], Tail) then
        begin
          { a pointer has the two top bits set }
          Body := Body + Put16($C000 or Places[K]);
          Exit;
        end;
      { a pointer reaches only the first 16 KB }
      if Length(Body) < $4000 then
      begin
        if KnownCount = Length(Known) then
        begin
          SetLength(Known, 2 * KnownCount + 8);
          SetLength(Places, Length(Known));
        end;
        Known[KnownCount] := Tail;
        Places[KnownCount] := Length(Body);
        Inc(KnownCount);
      end;
      Body := Body + Chr(Length(Labels[J])) + Labels[J];
    end;
    Body := Body + #0;
  end;

  procedure Section(const Records: TDnsRecords);
  var
    J, Start: Integer;
    P: SizeInt;
    Layout: string;
    Code: Char;
    Size: string;
  begin
    for J := 0 to High(Records) do
    begin
      WriteName(Records[J].Name);
      Body := Body + Put16(Records[J].Kind) + Put16(Records[J].RClass) +
        { the size is filled in afterwards }
        Put32(Records[J].Ttl) + #0#0;
      Start := Length(Body);
      P := 1;
      Layout := LayoutOf(Records[J].Kind);
      for Code in Layout do
        { only the types of the first standard may have pointers in their data
          }
        case Code of
          'C': WriteName(TakeName(Records[J].Data, P));
          '2':
            begin
              Want(Records[J].Data, P, 2);
              Body := Body + Copy(Records[J].Data, P, 2);
              Inc(P, 2);
            end;
        else
          Break;
        end;
      Body := Body + Copy(Records[J].Data, P, MaxInt);
      if Length(Body) - Start > $FFFF then
        Bad('a DNS record is too long');
      Size := Put16(Length(Body) - Start);
      Body[Start - 1] := Size[1];
      Body[Start] := Size[2];
    end;
  end;

begin
  Known := nil;
  Places := nil;
  KnownCount := 0;
  { the record for EDNS counts as one more }
  Extra := Ord(Payload <> 0);
  Body := Put16(Id) + Put16(Flags) + Put16(Length(Questions)) +
    Put16(Length(Answer)) + Put16(Length(Authority)) +
    Put16(Length(Additional) + Extra);
  for I := 0 to High(Questions) do
  begin
    WriteName(Questions[I].Name);
    Body := Body + Put16(Questions[I].Kind) + Put16(Questions[I].QClass);
  end;
  Section(Answer);
  Section(Authority);
  Section(Additional);
  { its name is the root, and it has no data }
  if Extra > 0 then
    Body := Body + #0 + Put16(DNS_OPT) + Put16(Payload) + Put32(EdnsFlags) +
      #0#0;
  Result := Body;
end;

{ the message as dnspython prints it }
function TDnsMessage.ToText: string;
const
  FLAG_NAMES: array[0..6] of record
    Bit: Word;
    Name: string;
  end = ((Bit: DNS_QR; Name: 'QR'), (Bit: DNS_AA; Name: 'AA'),
    (Bit: DNS_TC; Name: 'TC'), (Bit: DNS_RD; Name: 'RD'),
    (Bit: DNS_RA; Name: 'RA'), (Bit: DNS_AD; Name: 'AD'),
    (Bit: DNS_CD; Name: 'CD'));
var
  I: Integer;
  Text: string;

  procedure Section(const Title: string; const Records: TDnsRecords);
  var
    J: Integer;
  begin
    Text := Text + #10';' + Title;
    for J := 0 to High(Records) do
      Text := Text + #10 + RecordLine(Records[J]);
  end;

begin
  Text := Format('id %d'#10'opcode %s'#10'rcode %s'#10'flags', [Id,
    OpcodeText(Opcode), RCodeText(RCode)]);
  for I := 0 to High(FLAG_NAMES) do
    if Flags and FLAG_NAMES[I].Bit <> 0 then
      Text := Text + ' ' + FLAG_NAMES[I].Name;
  if Payload <> 0 then
  begin
    { the version is in the third byte of the flags }
    Text := Text + #10'edns ' + IntToStr(EdnsFlags shr 16 and 255);
    if EdnsFlags and $FFFF <> 0 then
    begin
      Text := Text + #10'eflags';
      if EdnsFlags and $8000 <> 0 then
        Text := Text + ' DO';
    end;
    Text := Text + #10'payload ' + IntToStr(Payload);
  end;
  Text := Text + #10';QUESTION';
  for I := 0 to High(Questions) do
    Text := Text + Format(#10'%s %s %s', [Questions[I].Name,
      ClassText(Questions[I].QClass), TypeText(Questions[I].Kind)]);
  Section('ANSWER', Answer);
  Section('AUTHORITY', Authority);
  Section('ADDITIONAL', Additional);
  Result := Text;
end;

{ ---- queries ---- }

function DeadlineIn(Seconds: Double): Int64;
begin
  Result := SocketX.MonotonicNs + Round(Seconds * 1e9);
end;

{ so each wait gets what is left of the whole time }
{ seconds that are left; EDnsTimeout if none }
function Left(Deadline: Int64): Double;
begin
  Result := (Deadline - SocketX.MonotonicNs) / 1e9;
  if Result <= 0 then
    raise EDnsTimeout.Create('The DNS operation timed out.');
end;

{ a colon only occurs in IPv6 addresses }
function NewSocket(const Server: string; Kind: Integer): TPySocket;
begin
  if Pos(':', Server) > 0 then
    Result := TPySocket.Create(AF_INET6, Kind)
  else
    Result := TPySocket.Create(AF_INET, Kind);
end;

function AddressOf(const Server: string; Port: Integer): TSockAddress;
begin
  if Pos(':', Server) > 0 then
    Result := SocketX.Inet6Addr(Server, Port)
  else
    Result := SocketX.InetAddr(Server, Port);
end;

{ a check against answers that somebody else sends: the number and the
  question have to agree }
{ whether Reply answers Question }
function Answers(Reply, Question: TDnsMessage): Boolean;
begin
  if (Reply.Flags and DNS_QR = 0) or (Reply.Id <> Question.Id) or
    (Reply.Opcode <> Question.Opcode) then
    Exit(False);
  { some errors come without the question }
  if (Length(Reply.Questions) = 0) and (Reply.RCode in [RCODE_FORMERR,
    RCODE_SERVFAIL, RCODE_NOTIMP, RCODE_REFUSED]) then
    Exit(True);
  Result := (Length(Reply.Questions) = Length(Question.Questions)) and
    ((Length(Question.Questions) = 0) or
    (Reply.Questions[0].Kind = Question.Questions[0].Kind) and
    (Reply.Questions[0].QClass = Question.Questions[0].QClass) and
    SameName(Reply.Questions[0].Name, Question.Questions[0].Name));
end;

function QueryUdp(Question: TDnsMessage; const Server: string;
  Timeout: Double; Port: Integer): TDnsMessage;
var
  S: TPySocket;
  Deadline: Int64;
  Data: string;
  Reply: TDnsMessage;
begin
  Deadline := DeadlineIn(Timeout);
  S := NewSocket(Server, SOCK_DGRAM);
  try
    try
      S.SetTimeout(Left(Deadline));
      { connected, so that only this server can answer }
      S.Connect(AddressOf(Server, Port));
      S.SendStr(Question.ToWire);
      { false or damaged packets do not end the wait, or anyone could disturb
        it }
      repeat
        S.SetTimeout(Left(Deadline));
        Data := S.RecvStr(65535);
        Reply := nil;
        try
          Reply := TDnsMessage.FromWire(Data);
        except
          { something else came: go on waiting }
          on E: EDnsFormError do;
        end;
        if Reply <> nil then
          if Answers(Reply, Question) then
            Exit(Reply)
          else
            Reply.Free;
      until False;
    except
      on E: EPyTimeoutError do
        raise EDnsTimeout.Create('The DNS operation timed out.');
    end;
  finally
    S.Free;
  end;
end;

{ over TCP each message has its size in front, in two bytes }
procedure TcpSend(S: TPySocket; Question: TDnsMessage);
var
  Wire: string;
begin
  Wire := Question.ToWire;
  S.SendAllStr(Put16(Length(Wire)) + Wire);
end;

function TcpRead(S: TPySocket; Deadline: Int64): TDnsMessage;

  { TCP may deliver the bytes in pieces }
  function Exactly(Count: Integer): string;
  var
    Part: string;
  begin
    Result := '';
    while Length(Result) < Count do
    begin
      S.SetTimeout(Left(Deadline));
      Part := S.RecvStr(Count - Length(Result));
      if Part = '' then
        raise EDnsError.Create('the name server closed the connection');
      Result := Result + Part;
    end;
  end;

var
  Head: string;
begin
  Head := Exactly(2);
  Result := TDnsMessage.FromWire(Exactly(Ord(Head[1]) shl 8 or
    Ord(Head[2])));
end;

function QueryTcp(Question: TDnsMessage; const Server: string;
  Timeout: Double; Port: Integer): TDnsMessage;
var
  S: TPySocket;
  Deadline: Int64;
begin
  Deadline := DeadlineIn(Timeout);
  S := NewSocket(Server, SOCK_STREAM);
  try
    try
      S.SetTimeout(Left(Deadline));
      S.Connect(AddressOf(Server, Port));
      TcpSend(S, Question);
      Result := TcpRead(S, Deadline);
    except
      on E: EPyTimeoutError do
        raise EDnsTimeout.Create('The DNS operation timed out.');
    end;
    if not Answers(Result, Question) then
    begin
      Result.Free;
      raise EDnsError.Create('A DNS query response does not respond to the' +
        ' question asked.');
    end;
  finally
    S.Free;
  end;
end;

{ all records of a zone, as a second server gets them. The first and the last
  one are the SOA of the zone }
function Transfer(const Server, Zone: string; Timeout: Double;
  Port: Integer): TDnsRecords;
var
  S: TPySocket;
  Deadline: Int64;
  Question, Reply: TDnsMessage;
  I, N, Soas: Integer;
begin
  Result := nil;
  N := 0;
  Soas := 0;
  Deadline := DeadlineIn(Timeout);
  Reply := nil;
  S := nil;
  Question := TDnsMessage.Query(Zone, DNS_AXFR);
  try
    Question.Flags := 0;
    S := NewSocket(Server, SOCK_STREAM);
    try
      S.SetTimeout(Left(Deadline));
      S.Connect(AddressOf(Server, Port));
      TcpSend(S, Question);
      { the zone can take several messages }
      repeat
        FreeAndNil(Reply);
        Reply := TcpRead(S, Deadline);
        if (Reply.Id <> Question.Id) or (Reply.Flags and DNS_QR = 0) then
          raise EDnsError.Create('A DNS query response does not respond to' +
            ' the question asked.');
        if Reply.RCode <> RCODE_NOERROR then
          raise EDnsTransfer.Create('Zone transfer error: ' +
            RCodeText(Reply.RCode));
        if Length(Reply.Answer) = 0 then
          raise EDnsFormError.Create('No answer or RRset not for zone origin');
        for I := 0 to High(Reply.Answer) do
        begin
          { nothing may come after the second SOA }
          if Soas = 2 then
            raise EDnsFormError.Create('answers after final SOA');
          if Reply.Answer[I].Kind = DNS_SOA then
          begin
            if not SameName(Reply.Answer[I].Name, Zone) then
              raise EDnsFormError.Create(
                'No answer or RRset not for zone origin');
            Inc(Soas);
            { the same record as the first, so it is not repeated in the
              result }
            if Soas = 2 then
              Continue;
          end
          else if Soas = 0 then
            raise EDnsFormError.Create('first RRset is not an SOA');
          if N = Length(Result) then
            SetLength(Result, 2 * N + 64);
          { the list grows by doubling and is cut at the end }
          Result[N] := Reply.Answer[I];
          Inc(N);
        end;
      until Soas = 2;
    except
      on E: EPyTimeoutError do
        raise EDnsTimeout.Create('The DNS operation timed out.');
    end;
    SetLength(Result, N);
  finally
    Reply.Free;
    Question.Free;
    S.Free;
  end;
end;

{ ---- the resolver ---- }

{$IFDEF WINDOWS}
type
  PIpAddrString = ^TIpAddrString;
  TIpAddrString = record
    Next: PIpAddrString;
    Address, Mask: array[0..15] of AnsiChar;
    Context: LongWord;
  end;
  TFixedInfo = record
    HostName, DomainName: array[0..131] of AnsiChar;
    CurrentDnsServer: PIpAddrString;
    DnsServerList: TIpAddrString;
    Rest: array[0..1023] of Byte;
  end;
  TGetNetworkParams = function(Info: Pointer; var Size: LongWord): LongWord;
    stdcall;

{ the name servers from the settings of Windows }
function SystemNameServers: TStringArray;
var
  Lib: TLibHandle;
  Get: TGetNetworkParams;
  Buffer: TByteArray;
  Size: LongWord;
  P: PIpAddrString;
begin
  Result := nil;
  Lib := LoadLibrary('iphlpapi.dll');
  if Lib = NilHandle then
    Exit;
  Pointer(Get) := GetProcedureAddress(Lib, 'GetNetworkParams');
  if Assigned(Get) then
  begin
    Buffer := nil;
    { the first call may say that it needs more room, and how much }
    Size := SizeOf(TFixedInfo);
    SetLength(Buffer, Size);
    { ERROR_BUFFER_OVERFLOW }
    if Get(@Buffer[0], Size) = 111 then
      SetLength(Buffer, Size);
    if Get(@Buffer[0], Size) = 0 then
    begin
      { a list whose first entry is part of the structure itself }
      P := @TFixedInfo(Pointer(@Buffer[0])^).DnsServerList;
      while P <> nil do
      begin
        if P^.Address[0] <> #0 then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := string(PAnsiChar(@P^.Address[0]));
        end;
        P := P^.Next;
      end;
    end;
  end;
  UnloadLibrary(Lib);
end;
{$ELSE}
function SystemNameServers: TStringArray;
var
  F: TextFile;
  Line: string;
  Part: TStringArray;
begin
  { the name servers from the file that all Unix systems have }
  Result := nil;
  if not FileExists('/etc/resolv.conf') then
    Exit;
  AssignFile(F, '/etc/resolv.conf');
  Reset(F);
  try
    while not Eof(F) do
    begin
      ReadLn(F, Line);
      Part := Line.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
      if (Length(Part) >= 2) and (Part[0] = 'nameserver') then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Part[1];
      end;
    end;
  finally
    CloseFile(F);
  end;
end;
{$ENDIF}

function TDnsAnswer.Texts: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Records));
  for I := 0 to High(Records) do
    Result[I] := RecordText(Records[I]);
end;

function TDnsAnswer.Count: Integer;
begin
  Result := Length(Records);
end;

constructor TDnsResolver.Create(Configure: Boolean);
begin
  inherited Create;
  { the values of dnspython: 2 seconds for one try, 5 for all }
  Port := 53;
  Timeout := 2;
  Lifetime := 5;
  if Configure then
    NameServers := SystemNameServers;
end;

{ follows the CNAMEs of an answer; Records is empty if there is none of the
  type }
procedure Collect(Reply: TDnsMessage; const Name: string; Kind: Word;
  out Answer: TDnsAnswer);
var
  I, Links: Integer;
  Found: Boolean;
begin
  Answer := Default(TDnsAnswer);
  Answer.Name := AbsoluteName(Name);
  Answer.CanonicalName := Answer.Name;
  Answer.Kind := Kind;
  { the smallest time to live on the way counts for the whole answer }
  Answer.Ttl := High(LongWord);
  Links := 0;
  repeat
    { the records that were asked for, under the name where the chain is now }
    for I := 0 to High(Reply.Answer) do
      if (Reply.Answer[I].Kind = Kind) and SameName(Reply.Answer[I].Name,
        Answer.CanonicalName) then
      begin
        SetLength(Answer.Records, Length(Answer.Records) + 1);
        Answer.Records[High(Answer.Records)] := Reply.Answer[I];
        if Reply.Answer[I].Ttl < Answer.Ttl then
          Answer.Ttl := Reply.Answer[I].Ttl;
      end;
    if (Answer.Records <> nil) or (Kind = DNS_CNAME) then
      Break;
    Found := False;
    { none: does the name stand for another one? }
    for I := 0 to High(Reply.Answer) do
      if (Reply.Answer[I].Kind = DNS_CNAME) and SameName(
        Reply.Answer[I].Name, Answer.CanonicalName) then
      begin
        Answer.CanonicalName := RecordText(Reply.Answer[I]);
        if Reply.Answer[I].Ttl < Answer.Ttl then
          Answer.Ttl := Reply.Answer[I].Ttl;
        Found := True;
        Break;
      end;
    Inc(Links);
    { a chain in a circle ends here }
    if Links > 16 then
      raise EDnsError.Create('The DNS CNAME chain is too long.');
  until not Found;
  if Answer.Ttl = High(LongWord) then
    Answer.Ttl := 0;
end;

{ asks the servers in turn, and all of them again after a pause, until one
  answers or the time is over }
function TDnsResolver.Resolve(const Name, Kind: string; Tcp: Boolean):
  TDnsAnswer;
var
  Question, Reply: TDnsMessage;
  Servers: TStringArray;
  Errors, Server, Failure, Asked: string;
  I: Integer;
  Started, Deadline: Int64;
  Rest, Wait, Pause: Double;
  Number: Word;
  Drop: Boolean;
begin
  Number := TypeFromText(Kind);
  Servers := Copy(NameServers);
  if Servers = nil then
    raise EDnsNoNameservers.Create('no nameservers');
  Started := SocketX.MonotonicNs;
  Deadline := DeadlineIn(Lifetime);
  Errors := '';
  Pause := 0.1;
  Question := TDnsMessage.Query(Name, Number, DNS_IN, Payload);
  Asked := Question.Questions[0].Name;
  try
    repeat
      I := 0;
      while I <= High(Servers) do
      begin
        Server := Servers[I];
        Rest := (Deadline - SocketX.MonotonicNs) / 1e9;
        if Rest <= 0 then
          raise EDnsTimeout.CreateFmt('The resolution lifetime expired' +
            ' after %.3f seconds: %s', [(SocketX.MonotonicNs - Started) / 1e9,
            Errors]);
        Wait := Timeout;
        { the last try gets only what is left }
        if Rest < Wait then
          Wait := Rest;
        Reply := nil;
        Failure := '';
        Drop := False;
        try
          if Tcp then
            Reply := QueryTcp(Question, Server, Wait, Port)
          else
          begin
            Reply := QueryUdp(Question, Server, Wait, Port);
            { the answer was too long for a packet, so it is asked for again
              over TCP }
            if Reply.Flags and DNS_TC <> 0 then
            begin
              FreeAndNil(Reply);
              Reply := QueryTcp(Question, Server, Wait, Port);
            end;
          end;
        except
          on E: EDnsTimeout do
            Failure := E.Message;
          on E: EDnsFormError do
          begin
            Failure := E.Message;
            { a server that sends rubbish is not asked again }
            Drop := True;
          end;
          on E: Exception do
            Failure := E.Message;
        end;
        if Reply <> nil then
          try
            case Reply.RCode of
              RCODE_NOERROR:
                begin
                  { records of the type, perhaps under another name }
                  Collect(Reply, Asked, Number, Result);
                  Result.NameServer := Server;
                  { the name exists, but has no record of this type }
                  if Result.Records = nil then
                    raise EDnsNoAnswer.CreateFmt('The DNS response does not' +
                      ' contain an answer to the question: %s IN %s',
                      [Asked, TypeText(Number)]);
                  Exit;
                end;
              { a clear answer as well: asking others would not change it }
              RCODE_NXDOMAIN:
                raise EDnsNXDomain.Create('The DNS query name does not' +
                  ' exist: ' + Asked);
            else
              Failure := RCodeText(Reply.RCode);
              { SERVFAIL may pass; one that refuses will do so again }
              Drop := Reply.RCode <> RCODE_SERVFAIL;
            end;
          finally
            Reply.Free;
          end;
        { all failures go into the message at the end }
        if Errors <> '' then
          Errors := Errors + '; ';
        Errors := Errors + Format('Server %s port %d answered %s', [Server,
          Port, Failure]);
        if Drop then
          Delete(Servers, I, 1)
        else
          Inc(I);
      end;
      { all servers were dropped }
      if Servers = nil then
        raise EDnsNoNameservers.CreateFmt('All nameservers failed to answer' +
          ' the query %s IN %s: %s', [Asked, TypeText(Number), Errors]);
      if (Deadline - SocketX.MonotonicNs) / 1e9 > Pause then
        Sleep(Round(Pause * 1000));
      { the pause doubles, up to 2 seconds }
      Pause := Pause * 2;
      if Pause > 2 then
        Pause := 2;
    until False;
  finally
    Question.Free;
  end;
end;

function TDnsResolver.ResolveAddress(const Address: string): TStringArray;
var
  Answer: TDnsAnswer;
begin
  Answer := Resolve(ReverseName(Address), 'PTR');
  Result := Answer.Texts;
end;

{ the name behind all CNAMEs }
function TDnsResolver.CanonicalName(const Name: string): string;
var
  Answer: TDnsAnswer;
begin
  Answer := Resolve(Name, 'A');
  Result := Answer.CanonicalName;
end;

end.
