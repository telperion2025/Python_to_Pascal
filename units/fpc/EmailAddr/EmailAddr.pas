unit EmailAddr;

{ EmailAddr - parseaddr() and getaddresses() of Python's email.utils.

  Translated from the CPython 3.12 branch: AddrlistClass and AddressList of
  Lib/email/_parseaddr.py, and from Lib/email/utils.py parseaddr,
  getaddresses, formataddr and the checks of strict parsing, which 3.12.5
  and later have.

  Adaptations:
  - A pair (realname, address) is a TEmailPair.
  - formataddr() writes a name that is not ASCII in UTF-8, its default.
    The FormatAddr of the Email unit takes any character set.
  - AddressList + other, += other, - other and -= other are Union,
    UnionUpdate, Difference and DifferenceUpdate. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  TEmailPair = record
    RealName, Address: string;
  end;
  TEmailPairs = array of TEmailPair;

  { email._parseaddr.AddrlistClass }
  TAddrListParser = class
  private
    FField: string;
    FPos: Integer;             { counts from 1 }
    FComments: TStringArray;
    function More: Boolean;
    function GotoNext: string;
    function GetRouteAddr: string;
    function GetAddrSpec: string;
    function GetDomain: string;
    function GetDelimited(BeginChar: Char; const EndChars: TSysCharSet;
      AllowComments: Boolean): string;
    function GetQuote: string;
    function GetComment: string;
    function GetDomainLiteral: string;
    function GetAtom(const Ends: TSysCharSet): string;
    function GetPhraseList: TStringArray;
  public
    constructor Create(const Field: string);
    function GetAddrList: TEmailPairs;
    function GetAddress: TEmailPairs;
  end;

  { email._parseaddr.AddressList }
  TAddressList = class(TAddrListParser)
  private
    function GetItem(Index: Integer): TEmailPair;
  public
    Addresses: TEmailPairs;
    { an empty Field is also None }
    constructor Create(const Field: string);
    { len(a) }
    function Count: Integer;
    { pair in a }
    function Contains(const Pair: TEmailPair): Boolean;
    { new lists, which the caller owns }
    function Union(Other: TAddressList): TAddressList;
    function Difference(Other: TAddressList): TAddressList;
    { change this list }
    procedure UnionUpdate(Other: TAddressList);
    procedure DifferenceUpdate(Other: TAddressList);
    { a[Index]; a negative Index counts from the end }
    property Items[Index: Integer]: TEmailPair read GetItem; default;
  end;

{ parseaddr(addr, strict=Strict); ('', '') when it cannot be parsed }
function ParseAddr(const Addr: string; Strict: Boolean = True): TEmailPair;
function GetAddresses(const FieldValues: array of string;
  Strict: Boolean = True): TEmailPairs;
function FormatAddr(const RealName, Address: string): string;

implementation

uses
  StringX, Base64X;

const
  { white space within a line, and with line ends }
  LWS = [' ', #9];
  FWS = [' ', #9, #13, #10];
  { characters that have a meaning in addresses }
  SPECIALS = ['(', ')', '<', '>', '@', ',', ':', ';', '.', '"', '[', ']'];
  { what ends an atom, such as a part of a domain }
  ATOM_ENDS = SPECIALS + FWS;
  { RFC 2822 lists the dot in a phrase as obsolete syntax that must be
    recognized }
  PHRASE_ENDS = ATOM_ENDS - ['.'];

procedure Push(var A: TStringArray; const S: string);
begin
  { adds S at the end of A }
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function Join(const A: TStringArray; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    { the separator only between the parts }
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function OnePair(const RealName, Address: string): TEmailPairs;
begin
  { a list with a single address }
  Result := nil;
  SetLength(Result, 1);
  Result[0].RealName := RealName;
  Result[0].Address := Address;
end;

{ ---- AddrlistClass ---- }

constructor TAddrListParser.Create(const Field: string);
begin
  inherited Create;
  { the text of a header, for example of "To" }
  FField := Field;
  FPos := 1;
end;

function TAddrListParser.More: Boolean;
begin
  { is there still something to read }
  Result := FPos <= Length(FField);
end;

{ skips white space and takes the comments out }
function TAddrListParser.GotoNext: string;
begin
  Result := '';
  while More do
    if FField[FPos] in FWS then
    begin
      { line ends do not count for the result }
      if FField[FPos] in LWS then
        Result := Result + FField[FPos];
      Inc(FPos);
    end
    else if FField[FPos] = '(' then
      { comments are collected, they may hold the real name }
      Push(FComments, GetComment)
    else
      Break;
end;

function TAddrListParser.GetAddrList: TEmailPairs;
var
  Ad: TEmailPairs;
begin
  Result := nil;
  while More do
  begin
    Ad := GetAddress;
    { something that is no address gives an empty pair }
    if Ad = nil then
      Ad := OnePair('', '');
    Result := Concat(Result, Ad);
  end;
end;

function TAddrListParser.GetAddress: TEmailPairs;
var
  OldPos: Integer;
  Phrases: TStringArray;
  Spec, Name: string;
  Sub: TEmailPairs;
begin
  { the comments of this address only }
  FComments := nil;
  GotoNext;
  { the way back, in case that this is no name }
  OldPos := FPos;
  { a name, or the part before the @ }
  Phrases := GetPhraseList;
  GotoNext;
  Result := nil;
  if not More then
  begin
    { bad email address technically, no domain }
    if Phrases <> nil then
      Result := OnePair(Join(FComments, ' '), Phrases[0]);
  end
  else
    case FField[FPos] of
      '.', '@':
        begin
          { the address is just an addrspec, so start over. The comments
            found so far stay in the list: Python means to restore it, but
            its copy is the same list. }
          FPos := OldPos;
          Spec := GetAddrSpec;
          Result := OnePair(Join(FComments, ' '), Spec);
        end;
      ':':
        begin
          { a group }
          Inc(FPos);
          while More do
          begin
            GotoNext;
            if More and (FField[FPos] = ';') then
            begin
              Inc(FPos);
              Break;
            end;
            Sub := GetAddress();
            Result := Concat(Result, Sub);
          end;
        end;
      '<':
        begin
          { a phrase and a route addr }
          Spec := GetRouteAddr;
          { the name is what stood in front of the angle bracket }
          Name := Join(Phrases, ' ');
          { comments become a part of the name }
          if FComments <> nil then
            Name := Name + ' (' + Join(FComments, ' ') + ')';
          Result := OnePair(Name, Spec);
        end;
    { an unknown sign: skip it if nothing else can be done }
    else
      if Phrases <> nil then
        Result := OnePair(Join(FComments, ' '), Phrases[0])
      else if FField[FPos] in SPECIALS then
        Inc(FPos);
    end;
  GotoNext;
  { the comma between two addresses }
  if More and (FField[FPos] = ',') then
    Inc(FPos);
end;

{ skips the route and gives the addrspec }
function TAddrListParser.GetRouteAddr: string;
var
  ExpectRoute: Boolean;
begin
  Result := '';
  ExpectRoute := False;
  { step over the angle bracket }
  Inc(FPos);
  GotoNext;
  while More do
  begin
    { an old way to give a path: @host1,@host2: }
    if ExpectRoute then
    begin
      GetDomain;
      ExpectRoute := False;
    end
    else
      case FField[FPos] of
        '>':
          begin
            Inc(FPos);
            Break;
          end;
        '@':
          begin
            Inc(FPos);
            ExpectRoute := True;
          end;
        ':':
          Inc(FPos);
      else
        { the address itself; what follows it is skipped }
        Result := GetAddrSpec;
        Inc(FPos);
        Break;
      end;
    GotoNext;
  end;
end;

function TAddrListParser.GetAddrSpec: string;
var
  Parts: TStringArray;
  PreserveWs: Boolean;
  Ws, Domain: string;

  procedure DropBlank;
  begin
    { white space in front of a dot or at the end does not count }
    if (Parts <> nil) and (PythonSplit(Parts[High(Parts)], True) = nil) then
      SetLength(Parts, Length(Parts) - 1);
  end;

begin
  Parts := nil;
  GotoNext;
  while More do
  begin
    { white space after a dot is dropped }
    PreserveWs := True;
    if FField[FPos] = '.' then
    begin
      DropBlank;
      Push(Parts, '.');
      Inc(FPos);
      PreserveWs := False;
    end
    else if FField[FPos] = '"' then
      { the quotes and backslashes are written again }
      Push(Parts, '"' + StringReplace(StringReplace(GetQuote, '\', '\\',
        [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"')
    { the end of the part before the @ }
    else if FField[FPos] in ATOM_ENDS then
    begin
      DropBlank;
      Break;
    end
    else
      { a plain word }
      Push(Parts, GetAtom(ATOM_ENDS));
    Ws := GotoNext;
    if PreserveWs and (Ws <> '') then
      Push(Parts, Ws);
  end;
  Result := Join(Parts, '');
  { an address without a domain }
  if not More or (FField[FPos] <> '@') then
    Exit;
  Inc(FPos);
  GotoNext;
  Domain := GetDomain;
  if Domain = '' then
    { an empty address says that it is invalid }
    Result := ''
  else
    Result := Result + '@' + Domain;
end;

function TAddrListParser.GetDomain: string;
begin
  Result := '';
  while More do
    case FField[FPos] of
      ' ', #9:
        Inc(FPos);
      '(':
        Push(FComments, GetComment);
      '[':
        Result := Result + GetDomainLiteral;
      '.':
        { dots and words follow each other }
        begin
          Inc(FPos);
          Result := Result + '.';
        end;
      '@':
        { bpo-34155: no domains with two @ }
        Exit('');
    else
      { anything else ends the domain }
      if FField[FPos] in ATOM_ENDS then
        Break;
      Result := Result + GetAtom(ATOM_ENDS);
    end;
end;

function TAddrListParser.GetDelimited(BeginChar: Char;
  const EndChars: TSysCharSet; AllowComments: Boolean): string;
var
  Quoted: Boolean;
begin
  Result := '';
  { the text must begin with the right sign }
  if FField[FPos] <> BeginChar then
    Exit;
  Quoted := False;
  Inc(FPos);
  while More do
  begin
    { the character after a backslash is taken as it is }
    if Quoted then
    begin
      Result := Result + FField[FPos];
      Quoted := False;
    end
    { the end; it does not belong to the result }
    else if FField[FPos] in EndChars then
    begin
      Inc(FPos);
      Break;
    end
    { comments may hold comments }
    else if AllowComments and (FField[FPos] = '(') then
    begin
      Result := Result + GetComment;
      Continue;
    end
    else if FField[FPos] = '\' then
      Quoted := True
    else
      Result := Result + FField[FPos];
    Inc(FPos);
  end;
end;

{ the line end is a stop too, for texts without a closing quote }
function TAddrListParser.GetQuote: string;
begin
  Result := GetDelimited('"', ['"', #13], False);
end;

function TAddrListParser.GetComment: string;
begin
  Result := GetDelimited('(', [')', #13], True);
end;

function TAddrListParser.GetDomainLiteral: string;
begin
  Result := '[' + GetDelimited('[', [']', #13], False) + ']';
end;

function TAddrListParser.GetAtom(const Ends: TSysCharSet): string;
var
  Start: Integer;
begin
  { up to the next character that ends the word }
  Start := FPos;
  while More and not (FField[FPos] in Ends) do
    Inc(FPos);
  Result := Copy(FField, Start, FPos - Start);
end;

function TAddrListParser.GetPhraseList: TStringArray;
begin
  Result := nil;
  while More do
    { words, quoted texts and comments in any order }
    if FField[FPos] in FWS then
      Inc(FPos)
    else if FField[FPos] = '"' then
      Push(Result, GetQuote)
    else if FField[FPos] = '(' then
      Push(FComments, GetComment)
    else if FField[FPos] in PHRASE_ENDS then
      Break
    else
      Push(Result, GetAtom(PHRASE_ENDS));
end;

{ _AddressList(field).addresslist }
function AddressList(const Field: string): TEmailPairs;
var
  P: TAddrListParser;
begin
  P := TAddrListParser.Create(Field);
  try
    Result := P.GetAddrList;
  finally
    P.Free;
  end;
end;

{ ---- strict parsing ---- }

{ _strip_quoted_realnames: without what is between quotes }
function StripQuotedRealnames(const Addr: string): string;
var
  I, Start, Open: Integer;
begin
  { nothing to strip }
  if Pos('"', Addr) = 0 then
    Exit(Addr);
  Result := '';
  Start := 1;
  Open := 0;
  I := 1;
  while I <= Length(Addr) do
  begin
    { the character after a backslash does not count }
    if Addr[I] = '\' then
      Inc(I)
    else if Addr[I] = '"' then
      if Open = 0 then
        Open := I
      else
      { the text in front of the quotes is kept }
      begin
        Result := Result + Copy(Addr, Start, Open - Start);
        Start := I + 1;
        Open := 0;
      end;
    Inc(I);
  end;
  { the rest, also with a quote that was never closed }
  Result := Result + Copy(Addr, Start, MaxInt);
end;

function CheckParenthesis(const Addr: string): Boolean;
var
  S: string;
  I, Opens: Integer;
begin
  { brackets within quotes are no comments }
  S := StripQuotedRealnames(Addr);
  Opens := 0;
  I := 1;
  while I <= Length(S) do
  begin
    case S[I] of
      { the character after a backslash does not count }
      '\': Inc(I);
      '(': Inc(Opens);
      ')':
        begin
          Dec(Opens);
          { closed before it was opened }
          if Opens < 0 then
            Exit(False);
        end;
    end;
    Inc(I);
  end;
  Result := Opens = 0;
end;

function PreParse(const Value: string): string;
begin
  if CheckParenthesis(Value) then
    Result := Value
  else
    { the text of an empty pair, which gives no valid address }
    Result := '('''', '''')';
end;

{ a [ left after parsing says that a domain literal was malformed }
procedure PostParse(var Pairs: TEmailPairs);
var
  I: Integer;
begin
  for I := 0 to High(Pairs) do
    if Pos('[', Pairs[I].Address) > 0 then
    begin
      Pairs[I].RealName := '';
      Pairs[I].Address := '';
    end;
end;

function ParseAddr(const Addr: string; Strict: Boolean): TEmailPair;
var
  Pairs: TEmailPairs;
begin
  Result.RealName := '';
  Result.Address := '';
  { strict means: exactly one address, or none }
  if Strict then
  begin
    Pairs := AddressList(PreParse(Addr));
    PostParse(Pairs);
    if Length(Pairs) > 1 then
      Exit;
  end
  else
    Pairs := AddressList(Addr);
  { without strict the first address is taken }
  if Pairs <> nil then
    Result := Pairs[0];
end;

function GetAddresses(const FieldValues: array of string; Strict: Boolean):
  TEmailPairs;
var
  Values: TStringArray;
  I, Expected: Integer;
  C: Char;
begin
  Values := nil;
  SetLength(Values, Length(FieldValues));
  { look at each field on its own, then at all together }
  for I := 0 to High(Values) do
    if Strict then
      Values[I] := PreParse(FieldValues[I])
    else
      Values[I] := FieldValues[I];
  Result := AddressList(Join(Values, ', '));
  if not Strict then
    Exit;
  PostParse(Result);
  { a comma in a quoted name is no delimiter, any other is one }
  Expected := Length(Values);
  for I := 0 to High(Values) do
    for C in StripQuotedRealnames(Values[I]) do
      if C = ',' then
        Inc(Expected);
  { the number does not fit, so do not trust the result }
  if Length(Result) <> Expected then
    Result := OnePair('', '');
end;

{ ---- AddressList ---- }

constructor TAddressList.Create(const Field: string);
begin
  inherited Create(Field);
  Addresses := nil;
  if Field <> '' then
    Addresses := GetAddrList;
end;

function TAddressList.GetItem(Index: Integer): TEmailPair;
begin
  if Index < 0 then
    Index := Index + Length(Addresses);
  if (Index < 0) or (Index >= Length(Addresses)) then
    raise EPyIndexError.Create('list index out of range');
  Result := Addresses[Index];
end;

function TAddressList.Count: Integer;
begin
  Result := Length(Addresses);
end;

function TAddressList.Contains(const Pair: TEmailPair): Boolean;
var
  I: Integer;
begin
  { both parts must be the same }
  for I := 0 to High(Addresses) do
    if (Addresses[I].RealName = Pair.RealName) and
      (Addresses[I].Address = Pair.Address) then
      Exit(True);
  Result := False;
end;

procedure PushPair(var A: TEmailPairs; const Pair: TEmailPair);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Pair;
end;

function TAddressList.Union(Other: TAddressList): TAddressList;
var
  I: Integer;
begin
  Result := TAddressList.Create('');
  Result.Addresses := Copy(Addresses);
  { what Other has twice comes twice, as in Python }
  for I := 0 to High(Other.Addresses) do
    if not Contains(Other.Addresses[I]) then
      PushPair(Result.Addresses, Other.Addresses[I]);
end;

procedure TAddressList.UnionUpdate(Other: TAddressList);
var
  I: Integer;
begin
  for I := 0 to High(Other.Addresses) do
    if not Contains(Other.Addresses[I]) then
      PushPair(Addresses, Other.Addresses[I]);
end;

function TAddressList.Difference(Other: TAddressList): TAddressList;
var
  I: Integer;
begin
  Result := TAddressList.Create('');
  for I := 0 to High(Addresses) do
    if not Other.Contains(Addresses[I]) then
      PushPair(Result.Addresses, Addresses[I]);
end;

procedure TAddressList.DifferenceUpdate(Other: TAddressList);
var
  I, J: Integer;
  Pair: TEmailPair;
begin
  I := 0;
  { Other may be this list, which gets shorter on the way }
  while I < Length(Other.Addresses) do
  begin
    Pair := Other.Addresses[I];
    { only the first one that is the same goes }
    for J := 0 to High(Addresses) do
      if (Addresses[J].RealName = Pair.RealName) and
        (Addresses[J].Address = Pair.Address) then
      begin
        Delete(Addresses, J, 1);
        Break;
      end;
    Inc(I);
  end;
end;

{ Charset('utf-8').header_encode(Name) }
function EncodedName(const Name: string): string;
const
  SAFE = ['A'..'Z', 'a'..'z', '0'..'9', '-', '!', '*', '+', '/', ' '];
var
  I: Integer;
  Quoted: string;
  Data: TByteArray;
begin
  Quoted := '';
  Data := nil;
  SetLength(Data, Length(Name));
  for I := 1 to Length(Name) do
  begin
    Data[I - 1] := Ord(Name[I]);
    { half of a surrogate pair has no UTF-8 }
    if (Name[I] = #$ED) and (I < Length(Name)) and (Name[I + 1] >= #$A0) then
      raise EPyUnicodeError.Create('surrogates not allowed');
    if Name[I] = ' ' then
      Quoted := Quoted + '_'
    else if Name[I] in SAFE then
      Quoted := Quoted + Name[I]
    else
      Quoted := Quoted + '=' + IntToHex(Ord(Name[I]), 2);
  end;
  { the shorter form }
  if (Length(Name) + 2) div 3 * 4 < Length(Quoted) then
    Result := '=?utf-8?b?' + Base64X.B64Encode(Data) + '?='
  else
    Result := '=?utf-8?q?' + Quoted + '?=';
end;

function FormatAddr(const RealName, Address: string): string;
var
  C: Char;
  Quotes, Name: string;
  I, N: Integer;
begin
  N := 0;
  { the address must be ASCII }
  for I := 1 to Length(Address) do
  begin
    if Address[I] >= #128 then
      raise EPyUnicodeError.Create('the address is not ASCII: position ' +
        IntToStr(N));
    Inc(N);
  end;
  { without a name just the address }
  if RealName = '' then
    Exit(Address);
  Quotes := '';
  Name := '';
  for C in RealName do
  begin
    if C >= #128 then
      Exit(EncodedName(RealName) + ' <' + Address + '>');
    { characters that need quotes around the name }
    if C in ['[', ']', '\', '(', ')', '<', '>', '@', ',', ':', ';', '"', '.']
    then
      Quotes := '"';
    { and those that need a backslash as well }
    if C in ['\', '"'] then
      Name := Name + '\';
    Name := Name + C;
  end;
  Result := Quotes + Name + Quotes + ' <' + Address + '>';
end;

end.
