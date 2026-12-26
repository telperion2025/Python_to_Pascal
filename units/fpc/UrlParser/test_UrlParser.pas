program test_UrlParser;

{ Console test runner for UrlParser. Expected values from real
  CPython 3.12 urllib.parse output on 2026-12-11.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Json, Codecs, Encodings, UrlParser;

{$I urlparse_goldens.inc}

var
  EMsg: string;
  Caught: Boolean;
  DoseqLists: array[0..1] of TStringArray;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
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
  HD: string;
begin
  HD := '0123456789abcdef';
  Result := '';
  for I := 0 to High(B) do
    Result := Result + HD[(B[I] shr 4) + 1] + HD[(B[I] and 15) + 1];
end;

function Fields31Parse(const P: TParseResult): string;
begin
  Result := P.Scheme + Chr(31) + P.Netloc + Chr(31) + P.Path + Chr(31) +
    P.Params + Chr(31) + P.Query + Chr(31) + P.Fragment;
end;

function Fields31Split(const P: TSplitResult): string;
begin
  Result := P.Scheme + Chr(31) + P.Netloc + Chr(31) + P.Path + Chr(31) +
    P.Query + Chr(31) + P.Fragment;
end;

function DefragFields(const D: TUrlDefragResult): string;
begin
  Result := D.Url + Chr(31) + D.Fragment;
end;

function JoinPairs(const P: TNameValueArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + Chr(31);
    Result := Result + P[I].Name + '=' + P[I].Value;
  end;
end;

function JoinGroups(const G: TQueryGroups): string;
var
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(G) do
  begin
    if I > 0 then
      Result := Result + Chr(31);
    Result := Result + G[I].Name + ':';
    for J := 0 to High(G[I].Values) do
    begin
      if J > 0 then
        Result := Result + ',';
      Result := Result + G[I].Values[J];
    end;
  end;
end;

function MkPairs(const Flat: array of string): TNameValueArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Flat) div 2 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Name := Flat[I * 2];
    Result[High(Result)].Value := Flat[I * 2 + 1];
  end;
end;

function SplitTypeStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitType(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := Chr(31) + B;
end;

function SplitHostStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitHost(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := Chr(31) + B;
end;

function SplitUserStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitUser(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := Chr(31) + B;
end;

function SplitPasswdStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitPasswd(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := A + Chr(31);
end;

function SplitPortStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitPort(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := A + Chr(31);
end;

function SplitQueryStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitQuery(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := A + Chr(31);
end;

function SplitTagStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitTag(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := A + Chr(31);
end;

function SplitValueStr(const U: string): string;
var
  A, B: string;
  F: Boolean;
begin
  SplitValue(U, A, B, F);
  if F then Result := A + Chr(31) + B else Result := A + Chr(31);
end;

function SplitAttrStr(const U: string): string;
var
  First: string;
  Rest: TStringArray;
  I: Integer;
begin
  SplitAttr(U, First, Rest);
  Result := First;
  for I := 0 to High(Rest) do
    Result := Result + Chr(31) + Rest[I];
end;

function SplitNPortStr(const U: string; Defport: Integer): string;
var
  H: string;
  P: Integer;
  IsNone: Boolean;
begin
  SplitNPort(U, Defport, H, P, IsNone);
  if IsNone then
    Result := H + '|None'
  else
    Result := H + '|' + IntToStr(P);
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
const
  { characters whose normal form holds one of / ? # @ : }
  Bad: array[0..10] of string = (#$E2#$81#$87, #$E2#$81#$88,
    #$E2#$84#$81, #$E2#$84#$85, #$E2#$A9#$B4, #$EF#$B8#$93,
    #$EF#$B8#$96, #$EF#$B9#$95, #$EF#$B9#$96, #$EF#$B9#$9F,
    #$EF#$B9#$AB);
var
  I: Integer;
  EMsg: string;
begin
  for I := 0 to High(Bad) do
  begin
    EMsg := '';
    try
      UrlParser.UrlSplit('http://a' + Bad[I] + 'b/');
    except
      on E: EUrlParseError do
        EMsg := E.Message;
    end;
    CheckStr('netloc ''a' + Bad[I] + 'b'' contains invalid characters ' +
      'under NFKC normalization', EMsg, 'netloc sign ' + IntToStr(I));
  end;
end;

{ ---- the cases of CPython ---- }

function JStr(const S: string): TJsonValue;
begin
  Result := Json.JsonString(S);
end;

function StrOrNone(const S: string; Has: Boolean): TJsonValue;
begin
  if Has then
    Result := Json.JsonString(S)
  else
    Result := Json.JsonNull;
end;

function Strings(const A: array of string): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(A));
  for I := 0 to High(A) do
    Result.Items[I] := Json.JsonString(A[I]);
end;

function Two(const A, B: TJsonValue): TJsonValue;
begin
  Result := Json.JsonArray([A, B]);
end;

function ErrorValue(const Msg: string): TJsonValue;
begin
  Result := Json.JsonNull;
  Result.Kind := jkObject;
  SetLength(Result.Keys, 1);
  SetLength(Result.Values, 1);
  Result.Keys[0] := 'error';
  Result.Values[0] := Json.JsonString(Msg);
end;

{ the attributes of a result: username, password, hostname, port }
function NetlocValues(const Netloc: string): TJsonValue;
var
  Port: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, 4);
  Result.Items[0] := StrOrNone(UrlParser.NetlocUsername(Netloc),
    UrlParser.NetlocHasUsername(Netloc));
  Result.Items[1] := StrOrNone(UrlParser.NetlocPassword(Netloc),
    UrlParser.NetlocHasPassword(Netloc));
  Result.Items[2] := StrOrNone(UrlParser.NetlocHostname(Netloc),
    UrlParser.NetlocHostname(Netloc) <> '');
  try
    Port := UrlParser.NetlocPort(Netloc);
    if Port < 0 then
      Result.Items[3] := Json.JsonNull
    else
      Result.Items[3] := Json.JsonInt(Port);
  except
    on E: EUrlParseError do
      Result.Items[3] := ErrorValue(E.Message);
  end;
end;


function BytesOf(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Ord(S[I]);
end;

function StringOf(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function PairsValue(const Pairs: TNameValueArray): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(Pairs));
  for I := 0 to High(Pairs) do
    Result.Items[I] := Strings([Pairs[I].Name, Pairs[I].Value]);
end;

{ the same for bytes, which the cases hold as Latin-1 }
function BytePairsValue(const Pairs: TNameValueArray): TJsonValue;
var
  I: Integer;
  Copied: TNameValueArray;
begin
  Copied := nil;
  SetLength(Copied, Length(Pairs));
  for I := 0 to High(Pairs) do
  begin
    Copied[I].Name := Codecs.CodecDecodeBytes(
      BytesOf(Pairs[I].Name), 'latin-1');
    Copied[I].Value := Codecs.CodecDecodeBytes(
      BytesOf(Pairs[I].Value), 'latin-1');
  end;
  Result := PairsValue(Copied);
end;

function GroupsValue(const Groups: TQueryGroups): TJsonValue;
var
  I: Integer;
  Name, Values: TJsonValue;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(Groups));
  for I := 0 to High(Groups) do
  begin
    Name := JStr(Groups[I].Name);
    Values := Strings(Groups[I].Values);
    Result.Items[I] := Two(Name, Values);
  end;
end;

{ the bytes of a text that has a character for each byte }
function Latin1(const S: string): RawByteString;
begin
  Result := StringOf(Codecs.CodecEncodeText(S, 'latin-1'));
end;

{ the functions with a longer list of arguments }
function CallParse(const Name: string; const A: TJsonValue): TJsonValue;
var
  S: TSplitResult;
  P: TParseResult;
  D: TUrlDefragResult;
  Parts, Whole: TJsonValue;

  function Arg(I: Integer): string;
  begin
    Result := A.Items[I].StringValue;
  end;

  function Limit(I: Integer): Integer;
  begin
    if A.Items[I].Kind = jkNull then
      Result := -1
    else
      Result := A.Items[I].IntValue;
  end;

  function Flag(I: Integer): Boolean;
  begin
    Result := A.Items[I].BoolValue;
  end;

  function Via: TQuoteVia;
  begin
    if Arg(5) = 'quote' then
      Result := @UrlParser.Quote
    else
      Result := @UrlParser.QuotePlus;
  end;

begin
  case Name of
    'split':
    begin
      S := UrlParser.UrlSplit(Arg(0), Arg(1), Flag(2));
      Parts := Strings([S.Scheme, S.Netloc, S.Path, S.Query, S.Fragment]);
      Whole := JStr(UrlParser.SplitResultGetUrl(S));
      Result := Two(Parts, Whole);
      SetLength(Result.Items, 3);
      Result.Items[2] := NetlocValues(S.Netloc);
    end;
    'parse':
    begin
      P := UrlParser.UrlParse(Arg(0), Arg(1), Flag(2));
      Parts := Strings([P.Scheme, P.Netloc, P.Path, P.Params, P.Query,
        P.Fragment]);
      Whole := JStr(UrlParser.ParseResultGetUrl(P));
      Result := Two(Parts, Whole);
    end;
    'join':
      Result := JStr(UrlParser.UrlJoin(Arg(0), Arg(1), Flag(2)));
    'defrag':
    begin
      D := UrlParser.UrlDefrag(Arg(0));
      Result := Strings([D.Url, D.Fragment]);
    end;
    'unsplit':
    begin
      S.Scheme := Arg(0);
      S.Netloc := Arg(1);
      S.Path := Arg(2);
      S.Query := Arg(3);
      S.Fragment := Arg(4);
      Result := JStr(UrlParser.UrlUnsplit(S));
    end;
    'unparse':
    begin
      P.Scheme := Arg(0);
      P.Netloc := Arg(1);
      P.Path := Arg(2);
      P.Params := Arg(3);
      P.Query := Arg(4);
      P.Fragment := Arg(5);
      Result := JStr(UrlParser.UrlUnparse(P));
    end;
    'qsl':
      Result := PairsValue(UrlParser.ParseQsl(Arg(0), Flag(1), Flag(2),
        Arg(3), Arg(4), Limit(5), Arg(6)));
    'qs':
      Result := GroupsValue(UrlParser.ParseQs(Arg(0), Flag(1), Flag(2),
        Arg(3), Arg(4), Limit(5), Arg(6)));
    'qsl_bytes':
      Result := BytePairsValue(UrlParser.ParseQslBytes(Latin1(Arg(0)),
        Flag(1), Flag(2), Limit(3), Arg(4)));
    'urlencode':
      Result := JStr(UrlParser.UrlEncodeQuery(A.Items[0], Flag(1), Arg(2),
        Arg(3), Arg(4), Via()));
  else
    raise Exception.Create('no such function: ' + Name);
  end;
end;

function CallQuote(const Name: string; const A: TJsonValue): TJsonValue;
var
  T, Text, First, Second: string;
begin
  T := A.Items[0].StringValue;
  First := '';
  if Length(A.Items) > 1 then
    First := A.Items[1].StringValue;
  Second := '';
  if Length(A.Items) > 2 then
    Second := A.Items[2].StringValue;
  Text := '';
  case Name + IntToStr(Length(A.Items)) of
    'quote2': Text := UrlParser.Quote(T, First);
    'quote3': Text := UrlParser.Quote(T, First, Second);
    'quote4': Text := UrlParser.Quote(T, First, Second,
      A.Items[3].StringValue);
    'quote_plus2': Text := UrlParser.QuotePlus(T, First);
    'quote_plus4': Text := UrlParser.QuotePlus(T, First, Second,
      A.Items[3].StringValue);
    'unquote1': Text := UrlParser.Unquote(T);
    'unquote2': Text := UrlParser.Unquote(T, First);
    'unquote3': Text := UrlParser.Unquote(T, First, Second);
    'unquote_plus1': Text := UrlParser.UnquotePlus(T);
    'unquote_plus3': Text := UrlParser.UnquotePlus(T, First, Second);
    'to_bytes1': Text := UrlParser.ToBytes(T);
    'unwrap1': Text := UrlParser.Unwrap(T);
  end;
  Result := JStr(Text);
end;

function CallSplitter(const Name: string; const A: TJsonValue): TJsonValue;
var
  T, First, Second: string;
  One, Other: TJsonValue;
  Rest: TStringArray;
  Found, FirstIsNone: Boolean;
  Port: Integer;
begin
  T := A.Items[0].StringValue;
  First := '';
  Second := '';
  Found := True;
  { which of the two is None if there is no separator }
  FirstIsNone := (Name = 'splittype') or (Name = 'splithost') or
    (Name = 'splituser');
  case Name of
    'splittype': UrlParser.SplitType(T, First, Second, Found);
    'splithost': UrlParser.SplitHost(T, First, Second, Found);
    'splituser': UrlParser.SplitUser(T, First, Second, Found);
    'splitpasswd': UrlParser.SplitPasswd(T, First, Second, Found);
    'splitport': UrlParser.SplitPort(T, First, Second, Found);
    'splitquery': UrlParser.SplitQuery(T, First, Second, Found);
    'splittag': UrlParser.SplitTag(T, First, Second, Found);
    'splitvalue': UrlParser.SplitValue(T, First, Second, Found);
    'splitattr':
    begin
      UrlParser.SplitAttr(T, First, Rest);
      One := JStr(First);
      Other := Strings(Rest);
      Exit(Two(One, Other));
    end;
    'splitnport':
    begin
      UrlParser.SplitNPort(T, A.Items[1].IntValue, First, Port, Found);
      One := JStr(First);
      Other := Json.JsonInt(Port);
      if Found then
        Other := Json.JsonNull;
      Exit(Two(One, Other));
    end;
  end;
  One := StrOrNone(First, Found or not FirstIsNone);
  Other := StrOrNone(Second, Found or FirstIsNone);
  Result := Two(One, Other);
end;

procedure TestCases;
var
  I: Integer;
  Item, Got: TJsonValue;
  Name, Wanted: string;
begin
  Encodings.RegisterEncodings;
  for I := 0 to High(cUrlCases) do
  begin
    Item := Json.JsonParse(cUrlCases[I]);
    Name := Item.Items[0].StringValue;
    try
      case Name of
        'quote', 'quote_plus', 'unquote', 'unquote_plus', 'to_bytes',
          'unwrap':
          Got := CallQuote(Name, Item.Items[1]);
        'splita'..'splitz':
          Got := CallSplitter(Name, Item.Items[1]);
      else
        Got := CallParse(Name, Item.Items[1]);
      end;
    except
      on E: EUrlParseError do
        Got := ErrorValue(E.Message);
    end;
    Wanted := Json.JsonDump(Item.Items[2]);
    CheckStr(Wanted, Json.JsonDump(Got), Json.JsonDump(Item));
  end;
end;

{ every character of a host, against the normal forms of CPython }
procedure TestForbiddenCharacters;
var
  Cp, I, Bad: Integer;
  Refused, Known: Boolean;
  S: string;
begin
  Bad := 0;
  for Cp := 128 to $10FFFF do
  begin
    { half of a surrogate pair is no character }
    if (Cp >= $D800) and (Cp <= $DFFF) then
      Continue;
    if Cp < $800 then
      S := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and 63))
    else if Cp < $10000 then
      S := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and 63)) +
        Chr($80 or (Cp and 63))
    else
      S := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and 63)) +
        Chr($80 or ((Cp shr 6) and 63)) + Chr($80 or (Cp and 63));
    Known := False;
    for I := 0 to High(cForbidden) do
      if cForbidden[I] = Cp then
        Known := True;
    { an exception for each character would take too long in the debugger,
      but there are only a few }
    Refused := False;
    try
      UrlParser.UrlSplit('//a' + S);
    except
      on EUrlParseError do
        Refused := True;
    end;
    if Refused <> Known then
      Inc(Bad);
  end;
  CheckInt(0, Bad, 'characters that are taken or refused wrongly');
end;

{ a quote_via of the program }
function QuoteLoud(const S, Safe, Encoding, Errors: string): string;
begin
  Result := UpperCase(UrlParser.Quote(S, Safe, Encoding, Errors)) + '!';
end;

procedure TestLongPort;
var
  Host: string;
  Port: Integer;
  IsNone: Boolean;
begin
  UrlParser.SplitNPort('h:99999999999999', -1, Host, Port, IsNone);
  CheckStr('h', Host, 'the host before a long port');
  CheckInt(MaxInt, Port, 'a port that is too long');
end;

procedure TestBytesAndQuoteVia;
var
  Pairs: TNameValueArray;
  Groups: TQueryGroups;
begin
  CheckStr('http://h/', UrlParser.CheckAsciiUrl('http://h/'), 'ascii url');
  ResetCatch;
  try
    UrlParser.CheckAsciiUrl('http://h' + #$C3#$A9);
  except
    on E: EUrlParseError do
      EMsg := E.Message;
  end;
  CheckStr('''ascii'' codec can''t decode byte 0xc3 in position 8: ' +
    'ordinal not in range(128)', EMsg, 'url with other bytes');
  Groups := UrlParser.ParseQsBytes('a=%FF&b=1&a=+');
  CheckInt(2, Length(Groups), 'parse_qs of bytes');
  CheckStr(#$FF, Groups[0].Values[0], 'bytes are not decoded');
  CheckStr(' ', Groups[0].Values[1], 'a plus sign in bytes');
  Pairs := MkPairs(['a b', 'c/d', 'e', 'f']);
  CheckStr('a%20b=c/d&e=f', UrlParser.UrlEncode(Pairs, '/', 'utf-8',
    'strict', @UrlParser.Quote), 'quote_via of urlencode');
  CheckStr('A%20B!=C%2FD!&E!=F!', UrlParser.UrlEncode(Pairs, '', 'utf-8',
    'strict', @QuoteLoud), 'quote_via of the program');
  CheckStr('a=%E9&a=%3F', UrlParser.UrlEncodeDoseq(SA(['a']),
    [SA([#$C3#$A9, #$E2#$82#$AC])], '', 'latin-1', 'replace'),
    'urlencode with an encoding');
end;

begin
  SetLength(DoseqLists[0], 2);
  DoseqLists[0][0] := '1';
  DoseqLists[0][1] := '2';
  SetLength(DoseqLists[1], 1);
  DoseqLists[1][0] := '3';

  CheckStr('http' + Chr(31) + 'user:pass@host.com:8080' + Chr(31) + '/a/b' + Chr(31) + 'c=d' + Chr(31) + 'x=1&y=2' + Chr(31) + 'frag', Fields31Parse(UrlParse('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', '', true)), 'urlparse case 0 golden');
  CheckStr('http' + Chr(31) + 'user:pass@host.com:8080' + Chr(31) + '/a/b;c=d' + Chr(31) + 'x=1&y=2' + Chr(31) + 'frag', Fields31Split(UrlSplit('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', '', true)), 'urlsplit case 0 golden');
  CheckStr('http' + Chr(31) + 'host' + Chr(31) + '/path;params/more' + Chr(31) + Chr(31) + 'x' + Chr(31) + 'y', Fields31Parse(UrlParse('http://host/path;params/more?x#y', '', true)), 'urlparse case 1 golden');
  CheckStr('http' + Chr(31) + 'host' + Chr(31) + '/path;params/more' + Chr(31) + 'x' + Chr(31) + 'y', Fields31Split(UrlSplit('http://host/path;params/more?x#y', '', true)), 'urlsplit case 1 golden');
  CheckStr(Chr(31) + 'host' + Chr(31) + '/path' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('//host/path', '', true)), 'urlparse case 2 golden');
  CheckStr(Chr(31) + 'host' + Chr(31) + '/path' + Chr(31) + Chr(31), Fields31Split(UrlSplit('//host/path', '', true)), 'urlsplit case 2 golden');
  CheckStr(Chr(31) + Chr(31) + 'a/b' + Chr(31) + Chr(31) + 'c' + Chr(31) + 'd', Fields31Parse(UrlParse('a/b?c#d', '', true)), 'urlparse case 3 golden');
  CheckStr(Chr(31) + Chr(31) + 'a/b' + Chr(31) + 'c' + Chr(31) + 'd', Fields31Split(UrlSplit('a/b?c#d', '', true)), 'urlsplit case 3 golden');
  CheckStr('mailto' + Chr(31) + Chr(31) + 'user@example.com' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('mailto:user@example.com', '', true)), 'urlparse case 4 golden');
  CheckStr('mailto' + Chr(31) + Chr(31) + 'user@example.com' + Chr(31) + Chr(31), Fields31Split(UrlSplit('mailto:user@example.com', '', true)), 'urlsplit case 4 golden');
  CheckStr('http' + Chr(31) + Chr(31) + 'foo' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('http:foo', '', true)), 'urlparse case 5 golden');
  CheckStr('http' + Chr(31) + Chr(31) + 'foo' + Chr(31) + Chr(31), Fields31Split(UrlSplit('http:foo', '', true)), 'urlsplit case 5 golden');
  CheckStr('http' + Chr(31) + Chr(31) + 'foo/bar' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('foo/bar', 'http', true)), 'urlparse case 6 golden');
  CheckStr('http' + Chr(31) + Chr(31) + 'foo/bar' + Chr(31) + Chr(31), Fields31Split(UrlSplit('foo/bar', 'http', true)), 'urlsplit case 6 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/p' + Chr(31) + Chr(31) + 'x#y' + Chr(31), Fields31Parse(UrlParse('http://h/p?x#y', '', false)), 'urlparse case 7 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/p' + Chr(31) + 'x#y' + Chr(31), Fields31Split(UrlSplit('http://h/p?x#y', '', false)), 'urlsplit case 7 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse(Chr(1) + Chr(2) + 'http://h/', '', true)), 'urlparse case 8 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/' + Chr(31) + Chr(31), Fields31Split(UrlSplit(Chr(1) + Chr(2) + 'http://h/', '', true)), 'urlsplit case 8 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/path' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('htt' + Chr(9) + 'p://h/' + Chr(10) + 'pa' + Chr(10) + 'th', '', true)), 'urlparse case 9 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/path' + Chr(31) + Chr(31), Fields31Split(UrlSplit('htt' + Chr(9) + 'p://h/' + Chr(10) + 'pa' + Chr(10) + 'th', '', true)), 'urlsplit case 9 golden');
  CheckStr('http' + Chr(31) + 'H' + Chr(31) + '/P' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('HTTP://H/P', '', true)), 'urlparse case 10 golden');
  CheckStr('http' + Chr(31) + 'H' + Chr(31) + '/P' + Chr(31) + Chr(31), Fields31Split(UrlSplit('HTTP://H/P', '', true)), 'urlsplit case 10 golden');
  CheckStr('http' + Chr(31) + '[2001:db8::1]:8080' + Chr(31) + '/p' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('http://[2001:db8::1]:8080/p', '', true)), 'urlparse case 11 golden');
  CheckStr('http' + Chr(31) + '[2001:db8::1]:8080' + Chr(31) + '/p' + Chr(31) + Chr(31), Fields31Split(UrlSplit('http://[2001:db8::1]:8080/p', '', true)), 'urlsplit case 11 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('', '', true)), 'urlparse case 12 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + Chr(31), Fields31Split(UrlSplit('', '', true)), 'urlsplit case 12 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + Chr(31) + Chr(31) + 'frag', Fields31Parse(UrlParse('#frag', '', true)), 'urlparse case 13 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + Chr(31) + 'frag', Fields31Split(UrlSplit('#frag', '', true)), 'urlsplit case 13 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + Chr(31) + 'q' + Chr(31), Fields31Parse(UrlParse('?q', '', true)), 'urlparse case 14 golden');
  CheckStr(Chr(31) + Chr(31) + Chr(31) + 'q' + Chr(31), Fields31Split(UrlSplit('?q', '', true)), 'urlsplit case 14 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('http://h', '', true)), 'urlparse case 15 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + Chr(31) + Chr(31), Fields31Split(UrlSplit('http://h', '', true)), 'urlsplit case 15 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('http://h/', '', true)), 'urlparse case 16 golden');
  CheckStr('http' + Chr(31) + 'h' + Chr(31) + '/' + Chr(31) + Chr(31), Fields31Split(UrlSplit('http://h/', '', true)), 'urlsplit case 16 golden');
  CheckStr('file' + Chr(31) + Chr(31) + '/etc/passwd' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('file:///etc/passwd', '', true)), 'urlparse case 17 golden');
  CheckStr('file' + Chr(31) + Chr(31) + '/etc/passwd' + Chr(31) + Chr(31), Fields31Split(UrlSplit('file:///etc/passwd', '', true)), 'urlsplit case 17 golden');
  CheckStr('http' + Chr(31) + 'a' + Chr(31) + '/b/c/d' + Chr(31) + 'p' + Chr(31) + 'q' + Chr(31), Fields31Parse(UrlParse('http://a/b/c/d;p?q', '', true)), 'urlparse case 18 golden');
  CheckStr('http' + Chr(31) + 'a' + Chr(31) + '/b/c/d;p' + Chr(31) + 'q' + Chr(31), Fields31Split(UrlSplit('http://a/b/c/d;p?q', '', true)), 'urlsplit case 18 golden');
  CheckStr('gopher' + Chr(31) + 'h' + Chr(31) + '/1path;type' + Chr(31) + Chr(31) + Chr(31), Fields31Parse(UrlParse('gopher://h/1path;type', '', true)), 'urlparse case 19 golden');
  CheckStr('gopher' + Chr(31) + 'h' + Chr(31) + '/1path;type' + Chr(31) + Chr(31), Fields31Split(UrlSplit('gopher://h/1path;type', '', true)), 'urlsplit case 19 golden');
  ResetCatch;
  try UrlParse('http://[::1'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'bracket unclosed raises golden');
  CheckStr('EUrlParseError:Invalid IPv6 URL', EMsg, 'bracket unclosed msg golden');
  ResetCatch;
  try UrlParse('http://x[::1]/'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'bracket before data raises golden');
  CheckStr('EUrlParseError:Invalid IPv6 URL', EMsg, 'bracket before data msg golden');
  ResetCatch;
  try UrlParse('http://[::1]x/'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'bracket after data raises golden');
  CheckStr('EUrlParseError:Invalid IPv6 URL', EMsg, 'bracket after data msg golden');
  ResetCatch;
  try UrlParse('http://[1.2.3.4]/'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'bracketed ipv4 raises golden');
  CheckStr('EUrlParseError:An IPv4 address cannot be in brackets', EMsg, 'bracketed ipv4 msg golden');
  ResetCatch;
  try UrlParse('http://[vzz]/'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'ipvfuture invalid raises golden');
  CheckStr('EUrlParseError:IPvFuture address is invalid', EMsg, 'ipvfuture invalid msg golden');
  ResetCatch;
  try UrlParse('http://examp／le.com/'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'nfkc netloc raises golden');
  CheckStr('EUrlParseError:netloc ''examp' + Chr(239) + Chr(188) + Chr(143) + 'le.com'' contains invalid characters under NFKC normalization', EMsg, 'nfkc netloc msg golden');
  CheckStr('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', ParseResultGetUrl(UrlParse('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', '', true)), 'geturl parse 0 golden');
  CheckStr('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', SplitResultGetUrl(UrlSplit('http://user:pass@host.com:8080/a/b;c=d?x=1&y=2#frag', '', true)), 'geturl split 0 golden');
  CheckStr('http://host/path;params/more?x#y', ParseResultGetUrl(UrlParse('http://host/path;params/more?x#y', '', true)), 'geturl parse 1 golden');
  CheckStr('http://host/path;params/more?x#y', SplitResultGetUrl(UrlSplit('http://host/path;params/more?x#y', '', true)), 'geturl split 1 golden');
  CheckStr('//host/path', ParseResultGetUrl(UrlParse('//host/path', '', true)), 'geturl parse 2 golden');
  CheckStr('//host/path', SplitResultGetUrl(UrlSplit('//host/path', '', true)), 'geturl split 2 golden');
  CheckStr('a/b?c#d', ParseResultGetUrl(UrlParse('a/b?c#d', '', true)), 'geturl parse 3 golden');
  CheckStr('a/b?c#d', SplitResultGetUrl(UrlSplit('a/b?c#d', '', true)), 'geturl split 3 golden');
  CheckStr('mailto:user@example.com', ParseResultGetUrl(UrlParse('mailto:user@example.com', '', true)), 'geturl parse 4 golden');
  CheckStr('mailto:user@example.com', SplitResultGetUrl(UrlSplit('mailto:user@example.com', '', true)), 'geturl split 4 golden');
  CheckStr('http:foo', ParseResultGetUrl(UrlParse('http:foo', '', true)), 'geturl parse 5 golden');
  CheckStr('http:foo', SplitResultGetUrl(UrlSplit('http:foo', '', true)), 'geturl split 5 golden');
  CheckStr('http:foo/bar', ParseResultGetUrl(UrlParse('foo/bar', 'http', true)), 'geturl parse 6 golden');
  CheckStr('http:foo/bar', SplitResultGetUrl(UrlSplit('foo/bar', 'http', true)), 'geturl split 6 golden');
  CheckStr('http://h/p?x#y', ParseResultGetUrl(UrlParse('http://h/p?x#y', '', false)), 'geturl parse 7 golden');
  CheckStr('http://h/p?x#y', SplitResultGetUrl(UrlSplit('http://h/p?x#y', '', false)), 'geturl split 7 golden');
  CheckStr('http://h/', ParseResultGetUrl(UrlParse(Chr(1) + Chr(2) + 'http://h/', '', true)), 'geturl parse 8 golden');
  CheckStr('http://h/', SplitResultGetUrl(UrlSplit(Chr(1) + Chr(2) + 'http://h/', '', true)), 'geturl split 8 golden');
  CheckStr('http://h/path', ParseResultGetUrl(UrlParse('htt' + Chr(9) + 'p://h/' + Chr(10) + 'pa' + Chr(10) + 'th', '', true)), 'geturl parse 9 golden');
  CheckStr('http://h/path', SplitResultGetUrl(UrlSplit('htt' + Chr(9) + 'p://h/' + Chr(10) + 'pa' + Chr(10) + 'th', '', true)), 'geturl split 9 golden');
  CheckStr('http://H/P', ParseResultGetUrl(UrlParse('HTTP://H/P', '', true)), 'geturl parse 10 golden');
  CheckStr('http://H/P', SplitResultGetUrl(UrlSplit('HTTP://H/P', '', true)), 'geturl split 10 golden');
  CheckStr('http://[2001:db8::1]:8080/p', ParseResultGetUrl(UrlParse('http://[2001:db8::1]:8080/p', '', true)), 'geturl parse 11 golden');
  CheckStr('http://[2001:db8::1]:8080/p', SplitResultGetUrl(UrlSplit('http://[2001:db8::1]:8080/p', '', true)), 'geturl split 11 golden');
  CheckStr('', ParseResultGetUrl(UrlParse('', '', true)), 'geturl parse 12 golden');
  CheckStr('', SplitResultGetUrl(UrlSplit('', '', true)), 'geturl split 12 golden');
  CheckStr('#frag', ParseResultGetUrl(UrlParse('#frag', '', true)), 'geturl parse 13 golden');
  CheckStr('#frag', SplitResultGetUrl(UrlSplit('#frag', '', true)), 'geturl split 13 golden');
  CheckStr('?q', ParseResultGetUrl(UrlParse('?q', '', true)), 'geturl parse 14 golden');
  CheckStr('?q', SplitResultGetUrl(UrlSplit('?q', '', true)), 'geturl split 14 golden');
  CheckStr('user', NetlocUsername('user:pass@host.com:8080'), 'netloc username 0 golden');
  CheckStr('pass', NetlocPassword('user:pass@host.com:8080'), 'netloc password 0 golden');
  CheckStr('host.com', NetlocHostname('user:pass@host.com:8080'), 'netloc hostname 0 golden');
  CheckInt(8080, NetlocPort('user:pass@host.com:8080'), 'netloc port 0 golden');
  CheckStr('', NetlocUsername('host'), 'netloc username 1 golden');
  CheckStr('', NetlocPassword('host'), 'netloc password 1 golden');
  CheckStr('host', NetlocHostname('host'), 'netloc hostname 1 golden');
  CheckInt(-1, NetlocPort('host'), 'netloc port 1 golden');
  CheckStr('user', NetlocUsername('user@host:99'), 'netloc username 2 golden');
  CheckStr('', NetlocPassword('user@host:99'), 'netloc password 2 golden');
  CheckStr('host', NetlocHostname('user@host:99'), 'netloc hostname 2 golden');
  CheckInt(99, NetlocPort('user@host:99'), 'netloc port 2 golden');
  CheckStr('', NetlocUsername('@host:'), 'netloc username 3 golden');
  CheckStr('', NetlocPassword('@host:'), 'netloc password 3 golden');
  CheckStr('host', NetlocHostname('@host:'), 'netloc hostname 3 golden');
  CheckInt(-1, NetlocPort('@host:'), 'netloc port 3 golden');
  CheckStr('a@b', NetlocUsername('a@b@host:7'), 'netloc username 4 golden');
  CheckStr('', NetlocPassword('a@b@host:7'), 'netloc password 4 golden');
  CheckStr('host', NetlocHostname('a@b@host:7'), 'netloc hostname 4 golden');
  CheckInt(7, NetlocPort('a@b@host:7'), 'netloc port 4 golden');
  CheckStr('', NetlocUsername('HOST:80'), 'netloc username 5 golden');
  CheckStr('', NetlocPassword('HOST:80'), 'netloc password 5 golden');
  CheckStr('host', NetlocHostname('HOST:80'), 'netloc hostname 5 golden');
  CheckInt(80, NetlocPort('HOST:80'), 'netloc port 5 golden');
  CheckStr('', NetlocUsername('[2001:DB8::1]:8080'), 'netloc username 6 golden');
  CheckStr('', NetlocPassword('[2001:DB8::1]:8080'), 'netloc password 6 golden');
  CheckStr('2001:db8::1', NetlocHostname('[2001:DB8::1]:8080'), 'netloc hostname 6 golden');
  CheckInt(8080, NetlocPort('[2001:DB8::1]:8080'), 'netloc port 6 golden');
  CheckStr('', NetlocUsername('[fe80::1%tESt]:1234'), 'netloc username 7 golden');
  CheckStr('', NetlocPassword('[fe80::1%tESt]:1234'), 'netloc password 7 golden');
  CheckStr('fe80::1%tESt', NetlocHostname('[fe80::1%tESt]:1234'), 'netloc hostname 7 golden');
  CheckInt(1234, NetlocPort('[fe80::1%tESt]:1234'), 'netloc port 7 golden');
  ResetCatch;
  try NetlocPort('host:abc'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'port alpha raises golden');
  CheckStr('EUrlParseError:Port could not be cast to integer value as ''abc''', EMsg, 'port alpha msg golden');
  ResetCatch;
  try NetlocPort('host:99999'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'port range raises golden');
  CheckStr('EUrlParseError:Port out of range 0-65535', EMsg, 'port range msg golden');
  CheckStr('g:h', UrlJoin('http://a/b/c/d;p?q', 'g:h'), 'urljoin 0 golden');
  CheckStr('http://a/b/c/g', UrlJoin('http://a/b/c/d;p?q', 'g'), 'urljoin 1 golden');
  CheckStr('http://a/b/c/g', UrlJoin('http://a/b/c/d;p?q', './g'), 'urljoin 2 golden');
  CheckStr('http://a/b/c/g/', UrlJoin('http://a/b/c/d;p?q', 'g/'), 'urljoin 3 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '/g'), 'urljoin 4 golden');
  CheckStr('http://g', UrlJoin('http://a/b/c/d;p?q', '//g'), 'urljoin 5 golden');
  CheckStr('http://a/b/c/d;p?y', UrlJoin('http://a/b/c/d;p?q', '?y'), 'urljoin 6 golden');
  CheckStr('http://a/b/c/g?y', UrlJoin('http://a/b/c/d;p?q', 'g?y'), 'urljoin 7 golden');
  CheckStr('http://a/b/c/d;p?q#s', UrlJoin('http://a/b/c/d;p?q', '#s'), 'urljoin 8 golden');
  CheckStr('http://a/b/c/g#s', UrlJoin('http://a/b/c/d;p?q', 'g#s'), 'urljoin 9 golden');
  CheckStr('http://a/b/c/g?y#s', UrlJoin('http://a/b/c/d;p?q', 'g?y#s'), 'urljoin 10 golden');
  CheckStr('http://a/b/c/;x', UrlJoin('http://a/b/c/d;p?q', ';x'), 'urljoin 11 golden');
  CheckStr('http://a/b/c/g;x', UrlJoin('http://a/b/c/d;p?q', 'g;x'), 'urljoin 12 golden');
  CheckStr('http://a/b/c/g;x?y#s', UrlJoin('http://a/b/c/d;p?q', 'g;x?y#s'), 'urljoin 13 golden');
  CheckStr('http://a/b/c/d;p?q', UrlJoin('http://a/b/c/d;p?q', ''), 'urljoin 14 golden');
  CheckStr('http://a/b/c/', UrlJoin('http://a/b/c/d;p?q', '.'), 'urljoin 15 golden');
  CheckStr('http://a/b/c/', UrlJoin('http://a/b/c/d;p?q', './'), 'urljoin 16 golden');
  CheckStr('http://a/b/c/', UrlJoin('http://a/b/c/d;p?q', '.'), 'urljoin 17 golden');
  CheckStr('http://a/b/', UrlJoin('http://a/b/c/d;p?q', '..'), 'urljoin 18 golden');
  CheckStr('http://a/b/', UrlJoin('http://a/b/c/d;p?q', '../'), 'urljoin 19 golden');
  CheckStr('http://a/b/g', UrlJoin('http://a/b/c/d;p?q', '../g'), 'urljoin 20 golden');
  CheckStr('http://a/', UrlJoin('http://a/b/c/d;p?q', '../..'), 'urljoin 21 golden');
  CheckStr('http://a/', UrlJoin('http://a/b/c/d;p?q', '../../'), 'urljoin 22 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '../../g'), 'urljoin 23 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '../../../g'), 'urljoin 24 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '../../../../g'), 'urljoin 25 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '/./g'), 'urljoin 26 golden');
  CheckStr('http://a/g', UrlJoin('http://a/b/c/d;p?q', '/../g'), 'urljoin 27 golden');
  CheckStr('http://a/b/c/g.', UrlJoin('http://a/b/c/d;p?q', 'g.'), 'urljoin 28 golden');
  CheckStr('http://a/b/c/g..', UrlJoin('http://a/b/c/d;p?q', 'g..'), 'urljoin 29 golden');
  CheckStr('http://a/b/g', UrlJoin('http://a/b/c/d;p?q', './../g'), 'urljoin 30 golden');
  CheckStr('http://a/b/c/g/', UrlJoin('http://a/b/c/d;p?q', './g/.'), 'urljoin 31 golden');
  CheckStr('http://a/b/c/g/h', UrlJoin('http://a/b/c/d;p?q', 'g/./h'), 'urljoin 32 golden');
  CheckStr('http://a/b/c/h', UrlJoin('http://a/b/c/d;p?q', 'g/../h'), 'urljoin 33 golden');
  CheckStr('http://a/b/c/g;x=1/y', UrlJoin('http://a/b/c/d;p?q', 'g;x=1/./y'), 'urljoin 34 golden');
  CheckStr('http://a/b/c/y', UrlJoin('http://a/b/c/d;p?q', 'g;x=1/../y'), 'urljoin 35 golden');
  CheckStr('http://a/b/c/d;p?q', UrlJoin('http://a/b/c/d;p?q', ''), 'urljoin 36 golden');
  CheckStr('http://x/y', UrlJoin('', 'http://x/y'), 'urljoin empty base golden');
  CheckStr('http://a/c#2', UrlJoin('http://a/b#1', 'c#2', False), 'urljoin frag off golden');
  CheckStr('http://h/p?q' + Chr(31) + 'frag', DefragFields(UrlDefrag('http://h/p?q#frag')), 'defrag 0 golden');
  CheckStr('http://h/p?q#frag', DefragResultGetUrl(UrlDefrag('http://h/p?q#frag')), 'defrag geturl 0 golden');
  CheckStr('http://h/p' + Chr(31), DefragFields(UrlDefrag('http://h/p')), 'defrag 1 golden');
  CheckStr('http://h/p', DefragResultGetUrl(UrlDefrag('http://h/p')), 'defrag geturl 1 golden');
  CheckStr('http://h/p' + Chr(31), DefragFields(UrlDefrag('http://h/p#')), 'defrag 2 golden');
  CheckStr('http://h/p', DefragResultGetUrl(UrlDefrag('http://h/p#')), 'defrag geturl 2 golden');
  CheckStr('abc%20def', Quote('abc def', '/'), 'quote case 0 golden');
  CheckStr('a/b%3Fc%3Dd%26e', Quote('a/b?c=d&e', '/'), 'quote case 1 golden');
  CheckStr('%C3%A9~', Quote(Chr(195) + Chr(169) + '~', '/'), 'quote case 2 golden');
  CheckStr('a%2Bb', QuotePlus('a+b', ''), 'quote_plus case 3 golden');
  CheckStr('a+b', QuotePlus('a b', ''), 'quote_plus case 4 golden');
  CheckStr('a%2Fb', QuotePlus('a/b', ''), 'quote_plus case 5 golden');
  CheckStr('a/b', QuotePlus('a/b', '/'), 'quote_plus case 6 golden');
  CheckStr('', Quote('', '/'), 'quote case 7 golden');
  CheckStr('%00%C3%BF', Quote(Chr(0) + Chr(195) + Chr(191), '/'), 'quote case 8 golden');
  CheckStr('%00abc%FF%20~', QuoteFromBytes(BA([0, 97, 98, 99, 255, 32, 126]), '/'), 'quote_from_bytes golden');
  CheckStr('abc def', Unquote('abc%20def'), 'unquote case 0 golden');
  CheckStr('abc def', UnquotePlus('abc%20def'), 'unquote_plus case 0 golden');
  CheckStr(Chr(195) + Chr(169), Unquote('%C3%A9'), 'unquote case 1 golden');
  CheckStr(Chr(195) + Chr(169), UnquotePlus('%C3%A9'), 'unquote_plus case 1 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), Unquote('%C3'), 'unquote case 2 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), UnquotePlus('%C3'), 'unquote_plus case 2 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189) + Chr(239) + Chr(191) + Chr(189), Unquote('%FF%FE'), 'unquote case 3 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189) + Chr(239) + Chr(191) + Chr(189), UnquotePlus('%FF%FE'), 'unquote_plus case 3 golden');
  CheckStr('a/b', Unquote('a%2fb'), 'unquote case 4 golden');
  CheckStr('a/b', UnquotePlus('a%2fb'), 'unquote_plus case 4 golden');
  CheckStr('%zz%', Unquote('%zz%'), 'unquote case 5 golden');
  CheckStr('%zz%', UnquotePlus('%zz%'), 'unquote_plus case 5 golden');
  CheckStr('%2', Unquote('%2'), 'unquote case 6 golden');
  CheckStr('%2', UnquotePlus('%2'), 'unquote_plus case 6 golden');
  CheckStr('%', Unquote('%'), 'unquote case 7 golden');
  CheckStr('%', UnquotePlus('%'), 'unquote_plus case 7 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189) + Chr(194) + Chr(169), Unquote('%C3' + Chr(194) + Chr(169)), 'unquote case 8 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189) + Chr(194) + Chr(169), UnquotePlus('%C3' + Chr(194) + Chr(169)), 'unquote_plus case 8 golden');
  CheckStr('plain', Unquote('plain'), 'unquote case 9 golden');
  CheckStr('plain', UnquotePlus('plain'), 'unquote_plus case 9 golden');
  CheckStr('AB', Unquote('%41%42'), 'unquote case 10 golden');
  CheckStr('AB', UnquotePlus('%41%42'), 'unquote_plus case 10 golden');
  CheckStr('', Unquote(''), 'unquote case 11 golden');
  CheckStr('', UnquotePlus(''), 'unquote_plus case 11 golden');
  CheckStr('a b c', UnquotePlus('a+b%20c'), 'unquote_plus golden');
  CheckStr('4100ff', BytesHex(UnquoteToBytes('%41' + Chr(0) + '%ff')), 'unquote_to_bytes golden');
  ResetCatch;
  try Unquote('%FF', 'utf-8', 'strict'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'unquote strict raises golden');
  CheckStr('EUrlParseError:''utf-8'' codec can''t decode byte 0xff in position 0: invalid start byte', EMsg, 'unquote strict msg golden');
  CheckStr('a=1' + Chr(31) + 'a=2' + Chr(31) + 'd=4', JoinPairs(ParseQsl('a=1&a=2&b=&c&d=4', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 0 golden');
  CheckStr('a:1,2' + Chr(31) + 'd:4', JoinGroups(ParseQs('a=1&a=2&b=&c&d=4', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 0 golden');
  CheckStr('a=1' + Chr(31) + 'a=2' + Chr(31) + 'b=' + Chr(31) + 'c=' + Chr(31) + 'd=4', JoinPairs(ParseQsl('a=1&a=2&b=&c&d=4', true, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 1 golden');
  CheckStr('a:1,2' + Chr(31) + 'b:' + Chr(31) + 'c:' + Chr(31) + 'd:4', JoinGroups(ParseQs('a=1&a=2&b=&c&d=4', true, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 1 golden');
  CheckStr('x=A B' + Chr(31) + 'y=%zz', JoinPairs(ParseQsl('x=%41+%42&y=%zz', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 2 golden');
  CheckStr('x:A B' + Chr(31) + 'y:%zz', JoinGroups(ParseQs('x=%41+%42&y=%zz', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 2 golden');
  CheckStr('', JoinPairs(ParseQsl('', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 3 golden');
  CheckStr('', JoinGroups(ParseQs('', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 3 golden');
  CheckStr('', JoinPairs(ParseQsl('a', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 4 golden');
  CheckStr('', JoinGroups(ParseQs('a', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 4 golden');
  CheckStr('b=2', JoinPairs(ParseQsl('a;b=2', false, False, 'utf-8', 'replace', -1, ';')), 'parse_qsl 5 golden');
  CheckStr('b:2', JoinGroups(ParseQs('a;b=2', false, False, 'utf-8', 'replace', -1, ';')), 'parse_qs 5 golden');
  CheckStr('a=1' + Chr(31) + 'b=2', JoinPairs(ParseQsl('a=1&&b=2', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 6 golden');
  CheckStr('a:1' + Chr(31) + 'b:2', JoinGroups(ParseQs('a=1&&b=2', false, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 6 golden');
  CheckStr('=v' + Chr(31) + 'k=', JoinPairs(ParseQsl('=v&k=', true, False, 'utf-8', 'replace', -1, '&')), 'parse_qsl 7 golden');
  CheckStr(':v' + Chr(31) + 'k:', JoinGroups(ParseQs('=v&k=', true, False, 'utf-8', 'replace', -1, '&')), 'parse_qs 7 golden');
  ResetCatch;
  try ParseQsl('a=1&bad', False, True); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'qsl strict raises golden');
  CheckStr('EUrlParseError:bad query field: ''bad''', EMsg, 'qsl strict msg golden');
  ResetCatch;
  try ParseQsl('a=1&b=2&c=3', False, False, 'utf-8', 'replace', 2); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'qsl maxfields raises golden');
  CheckStr('EUrlParseError:Max number of fields exceeded', EMsg, 'qsl maxfields msg golden');
  ResetCatch;
  try ParseQsl('a=1', False, False, 'utf-8', 'replace', -1, ''); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'qsl empty sep raises golden');
  CheckStr('EUrlParseError:Separator must be of type string or bytes.', EMsg, 'qsl empty sep msg golden');
  CheckStr('a=1&b=x+y&c=%C3%A9', UrlEncode(MkPairs(['a','1','b','x y','c','é'])), 'urlencode pairs golden');
  CheckStr('a=1&a=2&b=3', UrlEncodeDoseq(SA(['a','b']), DoseqLists), 'urlencode doseq golden');
  CheckStr('http' + Chr(31) + '//x/y', SplitTypeStr('http://x/y'), 'splittype golden');
  CheckStr(Chr(31) + '/x:y', SplitTypeStr('/x:y'), 'splittype none golden');
  CheckStr('host:80' + Chr(31) + '/p', SplitHostStr('//host:80/p'), 'splithost golden');
  CheckStr('u:p' + Chr(31) + 'h', SplitUserStr('u:p@h'), 'splituser golden');
  CheckStr('u' + Chr(31) + 'p', SplitPasswdStr('u:p'), 'splitpasswd golden');
  CheckStr('h' + Chr(31) + '80', SplitPortStr('h:80'), 'splitport golden');
  CheckStr('h:x' + Chr(31), SplitPortStr('h:x'), 'splitport none golden');
  CheckStr('/p' + Chr(31) + 'q=1', SplitQueryStr('/p?q=1'), 'splitquery golden');
  CheckStr('/p' + Chr(31) + 't', SplitTagStr('/p#t'), 'splittag golden');
  CheckStr('a' + Chr(31) + 'b', SplitValueStr('a=b'), 'splitvalue golden');
  CheckStr('abc' + Chr(31), SplitValueStr('abc'), 'splitvalue none golden');
  CheckStr('p' + Chr(31) + 'a=1' + Chr(31) + 'b=2', SplitAttrStr('p;a=1;b=2'), 'splitattr golden');
  CheckStr('h|80', SplitNPortStr('h:80', -1), 'splitnport golden');
  CheckStr('h|None', SplitNPortStr('h:x', -1), 'splitnport none golden');
  CheckStr('h|-1', SplitNPortStr('h', -1), 'splitnport def golden');

  TestLaterFixes;
  TestCases;
  TestLongPort;
  TestForbiddenCharacters;
  TestBytesAndQuoteVia;

  if TestFinish <> 0 then
    Halt(1);
end.
