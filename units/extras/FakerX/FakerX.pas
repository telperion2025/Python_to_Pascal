unit FakerX;

{ FakerX - made-up names, addresses, companies, texts and other test data
  after the Python package Faker (original implementation, units/extras;
  the word lists are those of Faker 40.83.0 for en_US, MIT licence, see
  fakerx_data.inc).

  With the same seed the results are the same as those of
  Faker('en_US') in CPython 3.12, because the random numbers come from
  RandomX. Any formatter can be called by its Python name with Format,
  used in a template with Parse ('last_name' between double braces), and
  asked for values that do not repeat with Unique. The most used ones have
  a method of their own.

  Differences: one locale; a generator that was not seeded takes its seed
  from the system; dates are given as TDateTime values and not as texts
  such as '-30y'; no user agents, bank, card, bar code, file, passport or
  profile formatters, and ipv4 is any address and not one that skips the
  reserved blocks. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, RandomX;

const
  { how often Unique tries before it gives up }
  FAKER_UNIQUE_ATTEMPTS = 1000;

type
  EFakerError = class(Exception);
  { a formatter that does not exist }
  EFakerAttributeError = class(EFakerError);
  { an argument out of range }
  EFakerValueError = class(EFakerError);
  { Unique found no new value }
  EFakerUniquenessException = class(EFakerError);

  TFaker = class
  private
    FState: TRandomState;
    FSeen: TStringList;
    function Element(const ListName: string): string;
    function TextOf(MaxNbChars: Integer): string;
    function IPv6: string;
    function PostcodeInState(const Abbr: string): string;
  public
    { Seeded from the system. }
    constructor Create;
    constructor Create(Seed: Int64);
    destructor Destroy; override;
    procedure SeedInstance(Seed: Int64);
    procedure SeedInstance(const Seed: string);

    { The formatter with this Python name, with its default arguments. }
    function Format(const Formatter: string): string;
    { Replaces every formatter name between double braces. }
    function Parse(const Template: string): string;
    { As Format, but never the same value twice for one formatter. }
    function Unique(const Formatter: string): string;
    procedure ClearUnique;

    { base }
    function RandomInt(Min: Int64 = 0; Max: Int64 = 9999;
      Step: Int64 = 1): Int64;
    function RandomDigit: Integer;
    function RandomNumber(Digits: Integer = -1;
      FixLen: Boolean = False): Int64;
    function RandomElement(const Elements: array of string): string;
    function RandomElements(const Elements: array of string;
      Length: Integer): TStringArray;
    function RandomSample(const Elements: array of string;
      Length: Integer): TStringArray;
    function RandomizeNbElements(Number: Integer; Min: Integer = 0): Integer;
    { # digit, % not 0, $ from 2 to 9, ! digit or nothing, @ not 0 or
      nothing }
    function Numerify(const Text: string = '###'): string;
    { ? letter }
    function Lexify(const Text: string = '????';
      const Letters: string = ''): string;
    function Bothify(const Text: string = '## ??'): string;
    { ^ hexadecimal digit }
    function Hexify(const Text: string = '^^^^';
      Upper: Boolean = False): string;
    function Boolean_(ChanceOfGettingTrue: Integer = 50): Boolean;

    { persons }
    function Name: string;
    function NameMale: string;
    function NameFemale: string;
    function FirstName: string;
    function FirstNameMale: string;
    function FirstNameFemale: string;
    function LastName: string;
    function Job: string;

    { places and companies }
    function Address: string;
    function StreetAddress: string;
    function City: string;
    function State: string;
    { '' picks a state }
    function Postcode(const StateAbbr: string = ''): string;
    function Country: string;
    function Company: string;
    function CatchPhrase: string;
    function PhoneNumber: string;

    { internet }
    function UserName: string;
    { At a domain that belongs to nobody, unless Safe is False or a domain
      is given. }
    function Email(Safe: Boolean = True; const Domain: string = ''): string;
    function DomainName(Levels: Integer = 1): string;
    function Url: string;
    function Ipv4: string;
    function MacAddress: string;
    function Slug(const Value: string = ''): string;

    { texts }
    function Word: string;
    function Words(Nb: Integer = 3; Distinct: Boolean = False): TStringArray;
    function Sentence(NbWords: Integer = 6; Variable: Boolean = True): string;
    function Sentences(Nb: Integer = 3): TStringArray;
    function Paragraph(NbSentences: Integer = 3;
      Variable: Boolean = True): string;
    function Paragraphs(Nb: Integer = 3): TStringArray;
    { Whole words, sentences or paragraphs, at most so many characters. }
    function Text(MaxNbChars: Integer = 200): string;

    { others }
    function Uuid4: string;
    function Password(Length: Integer = 10; SpecialChars: Boolean = True;
      Digits: Boolean = True; UpperCase: Boolean = True;
      LowerCase: Boolean = True): string;
    function DateBetween(StartDate, EndDate: TDateTime): TDateTime;
    function DateTimeBetween(StartDate, EndDate: TDateTime): TDateTime;
    { Somebody of this age today. }
    function DateOfBirth(MinimumAge: Integer = 0;
      MaximumAge: Integer = 115): TDateTime;
    { The state of the generator, for the functions of RandomX. }
    property Random: TRandomState read FState write FState;
  end;

{ All names that Format knows. }
function FakerFormatters: TStringArray;

implementation

uses
  DateUtils, Secrets;

type
  TFakerData = record
    Name: string;
    Weighted: Boolean;
    Items: string;
  end;

{$I fakerx_data.inc}

const
  ASCII_LOWER = 'abcdefghijklmnopqrstuvwxyz';
  ASCII_UPPER = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  ASCII_DIGITS = '0123456789';
  PASSWORD_SPECIAL = '!@#$%^&*()_+';

  { what Format makes in code and not from a list }
  MADE: array[0..41] of string = (
    'address', 'ascii_email', 'boolean', 'bs', 'catch_phrase',
    'company_email', 'domain_name', 'domain_word', 'email', 'free_email',
    'hex_color', 'hostname', 'ipv4', 'ipv6', 'mac_address', 'military_apo',
    'military_dpo', 'paragraph', 'password', 'port_number',
    'postalcode', 'postcode', 'postcode_in_state', 'random_digit',
    'random_digit_not_null', 'random_int', 'random_letter',
    'random_lowercase_letter', 'random_number', 'random_uppercase_letter',
    'rgb_color', 'safe_email', 'sentence', 'slug', 'text', 'uri', 'url',
    'user_name', 'uuid4', 'zipcode', 'zipcode_in_state', 'zipcode_plus4');

type
  { a list taken apart, once }
  TWordList = record
    Items: TStringArray;
    CumWeights: TDoubleArray;
  end;

var
  WordLists: array[0..High(FAKER_LISTS)] of TWordList;

procedure LoadLists;
var
  I, J, P, Code: Integer;
  Total, W: Double;
begin
  { the lists are in the source as one text each, with bars between the items
    }
  for I := 0 to High(FAKER_LISTS) do
  begin
    WordLists[I].Items := FAKER_LISTS[I].Items.Split(['|']);
    { without weights every item is equally likely }
    if not FAKER_LISTS[I].Weighted then
      Continue;
    SetLength(WordLists[I].CumWeights, Length(WordLists[I].Items));
    Total := 0;
    for J := 0 to High(WordLists[I].Items) do
    begin
      { with weights the item is name~weight }
      P := Pos('~', WordLists[I].Items[J]);
      Val(Copy(WordLists[I].Items[J], P + 1, 40), W, Code);
      if Code <> 0 then
        raise EFakerError.Create('bad weight in ' + FAKER_LISTS[I].Name);
      { the weight is cut off the item }
      SetLength(WordLists[I].Items[J], P - 1);
      Total := Total + W;
      { the sums so far; a random number below the last one finds the item }
      WordLists[I].CumWeights[J] := Total;
    end;
  end;
end;

function FindList(const Name: string): Integer;
begin
  { -1 when there is no such list }
  Result := High(FAKER_LISTS);
  while (Result >= 0) and (FAKER_LISTS[Result].Name <> Name) do
    Dec(Result);
end;

function FakerFormatters: TStringArray;
var
  L: TStringList;
  I, P: Integer;
  S: string;
begin
  L := TStringList.Create;
  try
    { sorted, without doubles }
    L.Sorted := True;
    L.Duplicates := dupIgnore;
    for I := 0 to High(MADE) do
      L.Add(MADE[I]);
    for I := 0 to High(FAKER_LISTS) do
    begin
      S := FAKER_LISTS[I].Name;
      { lists with a prefix such as format: are known by the name after it }
      P := Pos(':', S);
      Delete(S, 1, P);
      { a digit at the end marks a part of another list, which is not a
        formatter }
      if not (S[Length(S)] in ['0'..'2']) then
        L.Add(S);
    end;
    Result := nil;
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
      Result[I] := L[I];
  finally
    L.Free;
  end;
end;

{ slugify(value, allow_unicode=True): letters, digits, _ and - }
function SlugifyText(const S: string): string;
var
  I: Integer;
  T: string;
begin
  T := '';
  { all other characters are left out, as are letters outside ASCII }
  for I := 1 to Length(S) do
    if S[I] in ['a'..'z', 'A'..'Z', '0'..'9', '_', '-', ' ', #9..#13] then
      T := T + S[I];
  T := LowerCase(Trim(T));
  Result := '';
  { each run of blanks and dashes becomes one dash }
  for I := 1 to Length(T) do
    if not (T[I] in ['-', ' ', #9..#13]) then
      Result := Result + T[I]
    else if (I = 1) or not (T[I - 1] in ['-', ' ', #9..#13]) then
      Result := Result + '-';
end;

function JoinText(const A: TStringArray; const Sep: string): string;
begin
  Result := string.Join(Sep, A);
end;

{ ---- TFaker ---- }

constructor TFaker.Create;
begin
  { a new start value each time, so two programs give different data }
  Create(Int64(Secrets.RandBits(62)));
end;

constructor TFaker.Create(Seed: Int64);
begin
  inherited Create;
  FSeen := TStringList.Create;
  { the values already given by Unique; compared byte by byte }
  FSeen.CaseSensitive := True;
  FSeen.UseLocale := False;
  FSeen.Sorted := True;
  SeedInstance(Seed);
end;

destructor TFaker.Destroy;
begin
  FSeen.Free;
  inherited Destroy;
end;

procedure TFaker.SeedInstance(Seed: Int64);
begin
  { the same number gives the same data as in Python }
  RandomX.SeedInt(FState, Seed);
end;

procedure TFaker.SeedInstance(const Seed: string);
begin
  RandomX.SeedStr(FState, Seed);
end;

function TFaker.Element(const ListName: string): string;
var
  I: Integer;
  Index: TIndexArray;
begin
  I := FindList(ListName);
  if I < 0 then
    raise EFakerAttributeError.CreateFmt(
      '''Generator'' object has no attribute ''%s''', [ListName]);
  { the same calls of the random numbers as in Python, or the results would
    differ }
  if FAKER_LISTS[I].Weighted then
  begin
    Index := RandomX.ChoicesCumWeightsIndices(FState,
      WordLists[I].CumWeights, 1);
    Result := WordLists[I].Items[Index[0]];
  end
  else
    Result := WordLists[I].Items[RandomX.RandBelow(FState,
      Length(WordLists[I].Items))];
end;

function TFaker.Format(const Formatter: string): string;

  { one word of each of three lists }
  function Three(const Prefix: string): string;
  { one statement for each word: the order of the calls sets the random
    numbers }
  begin
    Result := Element(Prefix + '0') + ' ';
    Result := Result + Element(Prefix + '1') + ' ';
    Result := Result + Element(Prefix + '2');
  end;

  function AtDomain(const What: string): string;
  begin
    { the name before the @ is made first }
    Result := UserName + '@';
    Result := Result + Format(What);
  end;

  { http or https and an address; for a uri a path too }
  function Web(WithPath: Boolean): string;
  var
    Pattern, Path: string;
  begin
    { the scheme first, then the form of the address }
    Pattern := RandomElement(['http', 'https']) + '://';
    Pattern := Pattern + Element('format:url');
    Path := '';
    if WithPath then
    begin
      { the parts of the path are chosen before the address is filled in, as
        in Faker }
      Path := Format('uri_path');
      Path := Path + Element('uri_page');
      Path := Path + Element('uri_extension');
    end;
    Result := Parse(Pattern) + Path;
  end;

var
  I, N: Integer;
begin
  case Formatter of
    'bs': Result := Three('bs');
    'catch_phrase': Result := Three('catch');
    'boolean': Result := BoolToStr(Boolean_, 'True', 'False');
    'ipv4': Result := Ipv4;
    'ipv6': Result := IPv6;
    'mac_address': Result := MacAddress;
    'port_number': Result := IntToStr(RandomInt(0, 65535));
    'domain_name': Result := DomainName;
    { the first word of a company, without other characters }
    'domain_word':
      begin
        Result := Company;
        N := Pos(' ', Result);
        if N > 0 then
          SetLength(Result, N - 1);
        Result := SlugifyText(Result);
      end;
    { such as web-12.example.com }
    'hostname':
      begin
        Result := Element('hostname_prefix') + '-';
        Result := Result + Numerify('##') + '.';
        Result := Result + DomainName;
      end;
    'user_name': Result := UserName;
    'email': Result := Email;
    'safe_email': Result := AtDomain('safe_domain_name');
    'free_email': Result := AtDomain('free_email_domain');
    'company_email': Result := AtDomain('domain_name');
    'ascii_email': Result := Email(False);
    'url': Result := Web(False);
    'uri': Result := Web(True);
    { one to three words between slashes }
    'uri_path':
      begin
        N := RandomX.RandInt(FState, 1, 3);
        I := FindList('uri_path');
        Result := JoinText(RandomElements(WordLists[I].Items, N), '/');
      end;
    'slug': Result := Slug;
    'military_apo': Result := Numerify('PSC ####, Box ####');
    'military_dpo': Result := Numerify('Unit #### Box ####');
    { from 00501 to 99950, the range in use in the United States }
    'postcode', 'zipcode', 'postalcode':
      Result := SysUtils.Format('%.5d', [RandomX.RandInt(FState, 501,
        99950)]);
    { five digits, a dash and four digits }
    'zipcode_plus4':
      begin
        Result := Format('postcode') + '-';
        Result := Result + SysUtils.Format('%.4d',
          [RandomX.RandInt(FState, 1, 9999)]);
      end;
    'postcode_in_state', 'zipcode_in_state': Result := PostcodeInState('');
    'state_abbr': Result := Element('state_abbr');
    'sentence': Result := Sentence;
    'paragraph': Result := Paragraph;
    'text': Result := Text;
    'uuid4': Result := Uuid4;
    'password': Result := Password;
    { without 000000, as in Faker }
    'hex_color': Result := '#' + LowerCase(HexStr(RandomInt(1, 16777215),
      6));
    { three numbers with commas }
    'rgb_color':
      begin
        Result := IntToStr(RandomInt(0, 255)) + ',';
        Result := Result + IntToStr(RandomInt(0, 255)) + ',';
        Result := Result + IntToStr(RandomInt(0, 255));
      end;
    'random_digit': Result := IntToStr(RandomDigit);
    'random_digit_not_null': Result := IntToStr(RandomInt(1, 9));
    'random_int': Result := IntToStr(RandomInt);
    'random_number': Result := IntToStr(RandomNumber);
    'random_letter': Result := Lexify('?');
    'random_lowercase_letter': Result := Lexify('?', ASCII_LOWER);
    'random_uppercase_letter': Result := Lexify('?', ASCII_UPPER);
  else
    { not made in code: a pattern to fill in, a pattern of digits, or a plain
      list }
    if FindList('format:' + Formatter) >= 0 then
      Result := Parse(Element('format:' + Formatter))
    else if FindList('number:' + Formatter) >= 0 then
      Result := Numerify(Element('number:' + Formatter))
    else
      Result := Element(Formatter);
  end;
end;

function TFaker.Parse(const Template: string): string;
var
  P, Q: Integer;
  Rest: string;
begin
  Result := '';
  Rest := Template;
  repeat
    { the next name in double braces }
    P := Pos('{{', Rest);
    Q := 0;
    if P > 0 then
      Q := Pos('}}', Rest, P);
    { none, or one without an end: the rest is plain text }
    if Q = 0 then
      Exit(Result + Rest);
    Result := Result + Copy(Rest, 1, P - 1);
    { the name is a formatter, which can hold further names }
    Result := Result + Format(Trim(Copy(Rest, P + 2, Q - P - 2)));
    { go on behind the two closing braces }
    Delete(Rest, 1, Q + 1);
  until False;
end;

function TFaker.Unique(const Formatter: string): string;
var
  I: Integer;
begin
  { try until there is a value that was not given before }
  for I := 1 to FAKER_UNIQUE_ATTEMPTS do
  begin
    Result := Format(Formatter);
    { formatter and value together; the zero byte cannot be part of either }
    if FSeen.IndexOf(Formatter + #0 + Result) < 0 then
    begin
      FSeen.Add(Formatter + #0 + Result);
      Exit;
    end;
  end;
  { the list is used up, or nearly }
  raise EFakerUniquenessException.Create(
    'Got duplicated values after 1,000 iterations.');
end;

procedure TFaker.ClearUnique;
begin
  FSeen.Clear;
end;

{ ---- base ---- }

function TFaker.RandomInt(Min, Max, Step: Int64): Int64;
begin
  { Max is included; RandRange leaves out its end }
  Result := RandomX.RandRange(FState, Min, Max + 1, Step);
end;

function TFaker.RandomDigit: Integer;
begin
  Result := RandomX.RandInt(FState, 0, 9);
end;

function TFaker.RandomNumber(Digits: Integer; FixLen: Boolean): Int64;
var
  I: Integer;
  Ten: Int64;
begin
  { -1: the number of digits is random, too }
  if Digits = -1 then
    Digits := RandomX.RandInt(FState, 1, 9);
  if Digits < 0 then
    raise EFakerValueError.Create(
      'The digit parameter must be greater than or equal to 0.');
  if FixLen and (Digits = 0) then
    raise EFakerValueError.Create(
      'A number of fixed length cannot have less than 1 digit in it.');
  { more would not fit in 64 bits }
  if Digits > 18 then
    raise EFakerValueError.Create('at most 18 digits');
  Ten := 1;
  for I := 1 to Digits do
    Ten := Ten * 10;
  { the first digit is not 0 }
  if FixLen then
    Result := RandomX.RandInt(FState, Ten div 10, Ten - 1)
  { may have fewer digits }
  else
    Result := RandomX.RandInt(FState, 0, Ten - 1);
end;

function TFaker.RandomElement(const Elements: array of string): string;
begin
  if Length(Elements) = 0 then
    raise EFakerValueError.Create('Cannot choose from an empty sequence');
  Result := Elements[RandomX.RandBelow(FState, Length(Elements))];
end;

function TFaker.RandomElements(const Elements: array of string;
  Length: Integer): TStringArray;
var
  Index: TIndexArray;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length);
  { one element is drawn in another way than several, as in Python }
  if Length = 1 then
    Result[0] := RandomElement(Elements)
  else if Length > 0 then
  begin
    if System.Length(Elements) = 0 then
      raise EFakerValueError.Create('Cannot choose from an empty sequence');
    { with repeats }
    Index := RandomX.ChoicesIndices(FState, System.Length(Elements), Length);
    for I := 0 to Length - 1 do
      Result[I] := Elements[Index[I]];
  end;
end;

function TFaker.RandomSample(const Elements: array of string;
  Length: Integer): TStringArray;
var
  Index: TIndexArray;
  I: Integer;
begin
  { without repeats, so there must be enough elements }
  if Length > System.Length(Elements) then
    raise EFakerValueError.Create('Sample length cannot be longer than ' +
      'the number of unique elements to pick from.');
  Index := RandomX.SampleIndices(FState, System.Length(Elements), Length);
  Result := nil;
  SetLength(Result, Length);
  for I := 0 to Length - 1 do
    Result[I] := Elements[Index[I]];
end;

function TFaker.RandomizeNbElements(Number, Min: Integer): Integer;
begin
  { between 60 and 140 percent of the number }
  Result := Number * RandomX.RandInt(FState, 60, 140) div 100;
  if Result < Min then
    Result := Min;
end;

{ # digit, % digit but not 0, $ digit from 2, ! digit or nothing, @ digit but
  not 0 or nothing }
function TFaker.Numerify(const Text: string): string;

  procedure Pass(Mark: Char);
  var
    I: Integer;
    S: string;
  begin
    S := '';
    for I := 1 to Length(Result) do
      if Result[I] <> Mark then
        S := S + Result[I]
      else
        case Mark of
          '#': S := S + IntToStr(RandomDigit);
          '%': S := S + IntToStr(RandomInt(1, 9));
          '$': S := S + IntToStr(RandomInt(2, 9));
          '!': if RandomX.RandInt(FState, 0, 1) = 1 then
                 S := S + IntToStr(RandomDigit);
          '@': if RandomX.RandInt(FState, 0, 1) = 1 then
                 S := S + IntToStr(RandomInt(1, 9));
        end;
    Result := S;
  end;

begin
  { one mark after the other, not from left to right, to use the random
    numbers in the order of Faker }
  Result := Text;
  Pass('#');
  Pass('%');
  Pass('$');
  Pass('!');
  Pass('@');
end;

function TFaker.Lexify(const Text, Letters: string): string;
var
  I: Integer;
  Pick: string;
begin
  Pick := Letters;
  { without letters given: all of both cases }
  if Pick = '' then
    Pick := ASCII_LOWER + ASCII_UPPER;
  Result := Text;
  for I := 1 to Length(Result) do
    if Result[I] = '?' then
      Result[I] := Pick[1 + RandomX.RandBelow(FState, Length(Pick))];
end;

function TFaker.Bothify(const Text: string): string;
begin
  { digits first, then letters }
  Result := Lexify(Numerify(Text));
end;

function TFaker.Hexify(const Text: string; Upper: Boolean): string;
var
  I: Integer;
  Pick: string;
begin
  Pick := '0123456789abcdef';
  if Upper then
    Pick := UpperCase(Pick);
  Result := Text;
  for I := 1 to Length(Result) do
    { each ^ is one hex digit }
    if Result[I] = '^' then
      Result[I] := Pick[1 + RandomX.RandBelow(FState, 16)];
end;

function TFaker.Boolean_(ChanceOfGettingTrue: Integer): Boolean;
begin
  { the chance is in percent }
  Result := RandomX.RandInt(FState, 1, 100) <= ChanceOfGettingTrue;
end;

{ ---- persons, places, companies ---- }

function TFaker.Name: string;
begin
  Result := Format('name');
end;

function TFaker.NameMale: string;
begin
  Result := Format('name_male');
end;

function TFaker.NameFemale: string;
begin
  Result := Format('name_female');
end;

function TFaker.FirstName: string;
begin
  Result := Element('first_name');
end;

function TFaker.FirstNameMale: string;
begin
  Result := Element('first_name_male');
end;

function TFaker.FirstNameFemale: string;
begin
  Result := Element('first_name_female');
end;

function TFaker.LastName: string;
begin
  Result := Element('last_name');
end;

function TFaker.Job: string;
begin
  Result := Element('job');
end;

function TFaker.Address: string;
begin
  Result := Format('address');
end;

function TFaker.StreetAddress: string;
begin
  Result := Format('street_address');
end;

function TFaker.City: string;
begin
  Result := Format('city');
end;

function TFaker.State: string;
begin
  Result := Element('state');
end;

function TFaker.Postcode(const StateAbbr: string): string;
begin
  if StateAbbr = '' then
    Result := Format('postcode')
  else
    Result := PostcodeInState(StateAbbr);
end;

{ The first 51 of the abbreviations are the states; the others can be
  asked for by name. }
function TFaker.PostcodeInState(const Abbr: string): string;
var
  Which, Row: string;
  Parts: TStringArray;
  I: Integer;
begin
  Which := Abbr;
  if Which = '' then
  { no state given: one of the first 51 }
  begin
    I := FindList('state_abbr');
    Which := WordLists[I].Items[RandomX.RandBelow(FState, 51)];
  end;
  { each entry is the state and its lowest and highest code }
  for Row in FAKER_POSTCODES.Split(['|']) do
  begin
    Parts := Row.Split(['~']);
    if Parts[0] = Which then
      { a number in the range of the state, always with five digits }
      Exit(SysUtils.Format('%.5d', [RandomX.RandInt(FState,
        StrToInt(Parts[1]), StrToInt(Parts[2]))]));
  end;
  raise EFakerValueError.Create('State Abbreviation not found in list');
end;

function TFaker.Country: string;
begin
  Result := Element('country');
end;

function TFaker.Company: string;
begin
  Result := Format('company');
end;

function TFaker.CatchPhrase: string;
begin
  Result := Format('catch_phrase');
end;

function TFaker.PhoneNumber: string;
begin
  Result := Format('phone_number');
end;

{ ---- internet ---- }

function TFaker.UserName: string;
begin
  { a pattern such as a first letter and a last name; its marks are filled and
    the rest is cleaned }
  Result := SlugifyText(LowerCase(Bothify(Parse(
    Element('format:user_name')))));
end;

function TFaker.Email(Safe: Boolean; const Domain: string): string;
begin
  if Domain <> '' then
    Result := UserName + '@' + Domain
  else if Safe then
  begin
    Result := UserName + '@';
    Result := Result + Element('safe_domain_name');
  end
  else
    { a blank in a last name must not be in an address }
    Result := StringReplace(Parse(Element('format:email')), ' ', '',
      [rfReplaceAll]);
  Result := LowerCase(Result);
end;

function TFaker.DomainName(Levels: Integer): string;
begin
  if Levels < 1 then
    raise EFakerValueError.Create(
      'levels must be greater than or equal to 1');
  { the word of a company, and behind the last point a real ending such as com
    }
  Result := Format('domain_word') + '.';
  if Levels = 1 then
    Result := Result + Element('tld')
  else
    { one level less for the rest }
    Result := Result + DomainName(Levels - 1);
  Result := LowerCase(Result);
end;

function TFaker.Url: string;
begin
  Result := Format('url');
end;

function TFaker.Ipv4: string;
var
  { one number of 32 bits is cut into four bytes }
  A: UInt64;
begin
  A := RandomX.GetRandBits(FState, 32);
  Result := SysUtils.Format('%d.%d.%d.%d', [A shr 24, (A shr 16) and 255,
    (A shr 8) and 255, A and 255]);
end;

function TFaker.IPv6: string;
var
  I: Integer;
begin
  { eight groups, without a zero one that would have to be shortened }
  Result := '';
  for I := 1 to 8 do
    Result := Result + LowerCase(SysUtils.Format('%x',
      [RandomX.RandInt(FState, 1, $FFFF)])) + ':';
  { without the last colon }
  SetLength(Result, Length(Result) - 1);
end;

function TFaker.MacAddress: string;
var
  I: Integer;
begin
  Result := '';
  { the last five bytes come first, the first byte after them, as in Faker }
  for I := 1 to 5 do
    Result := Result + ':' + LowerCase(HexStr(RandomInt(0, 255), 2));
  { an even first byte: an address of one device and not of a group }
  Result := LowerCase(HexStr(RandomX.RandRange(FState, 0, 256, 2), 2)) +
    Result;
end;

function TFaker.Slug(const Value: string): string;
begin
  if Value = '' then
    { without a value: a short text of up to 20 characters }
    Result := SlugifyText(TextOf(20))
  else
    Result := SlugifyText(Value);
end;

{ ---- texts ---- }

function TFaker.Word: string;
begin
  Result := Element('word');
end;

function TFaker.Words(Nb: Integer; Distinct: Boolean): TStringArray;
var
  I: Integer;
begin
  I := FindList('word');
  if Distinct then
    { distinct words are drawn without repeats }
    Result := RandomSample(WordLists[I].Items, Nb)
  else
    Result := RandomElements(WordLists[I].Items, Nb);
end;

function TFaker.Sentence(NbWords: Integer; Variable: Boolean): string;
begin
  if NbWords <= 0 then
    Exit('');
  { the number of words varies, but there is at least one }
  if Variable then
    NbWords := RandomizeNbElements(NbWords, 1);
  Result := JoinText(Words(NbWords), ' ') + '.';
  { the words of the list have small letters only }
  Result[1] := UpCase(Result[1]);
end;

function TFaker.Sentences(Nb: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Nb);
  for I := 0 to Nb - 1 do
    Result[I] := Sentence;
end;

function TFaker.Paragraph(NbSentences: Integer; Variable: Boolean): string;
begin
  if NbSentences <= 0 then
    Exit('');
  if Variable then
    NbSentences := RandomizeNbElements(NbSentences, 1);
  Result := JoinText(Sentences(NbSentences), ' ');
end;

function TFaker.Paragraphs(Nb: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Nb);
  for I := 0 to Nb - 1 do
    Result[I] := Paragraph;
end;

function TFaker.TextOf(MaxNbChars: Integer): string;
var
  Piece, Before: string;
begin
  if MaxNbChars < 5 then
    raise EFakerValueError.Create(
      'text() can only generate text of at least 5 characters');
  repeat
    { pieces until there are too many characters; the last one goes }
    Result := '';
    repeat
      Before := Result;
      { the longer the text may be, the larger the pieces }
      if MaxNbChars < 25 then
        Piece := Word
      else if MaxNbChars < 100 then
        Piece := Sentence
      else
        Piece := Paragraph;
      if Result <> '' then
        if MaxNbChars < 100 then
          Piece := ' ' + Piece
        else
          Piece := #10 + Piece;
      Result := Result + Piece;
    until Length(Result) >= MaxNbChars;
    { the text without the piece that was too much }
    Result := Before;
  { empty when the first piece was too long already; then try again }
  until Result <> '';
  { single words get a capital letter and a full stop, sentences have them }
  if MaxNbChars < 25 then
  begin
    Result[1] := UpCase(Result[1]);
    Result := Result + '.';
  end;
end;

function TFaker.Text(MaxNbChars: Integer): string;
begin
  Result := TextOf(MaxNbChars);
end;

{ ---- others ---- }

function TFaker.Uuid4: string;
var
  W: RandomX.TUInt32Array;
begin
  { 128 random bits, the lowest 32 in W[0] }
  W := RandomX.GetRandBitsWords(FState, 128);
  { the version, 4, in its place }
  W[2] := (W[2] and $FFFF0FFF) or $4000;
  { the two bits that mark the usual variant }
  W[1] := (W[1] and $3FFFFFFF) or $80000000;
  Result := HexStr(W[3], 8) + HexStr(W[2], 8) + HexStr(W[1], 8) +
    HexStr(W[0], 8);
  { the dashes from the right, so that the places further left stay valid }
  Insert('-', Result, 21);
  Insert('-', Result, 17);
  Insert('-', Result, 13);
  Insert('-', Result, 9);
  Result := LowerCase(Result);
end;

function TFaker.Password(Length: Integer; SpecialChars, Digits, UpperCase,
  LowerCase: Boolean): string;
var
  Choices, Needed: string;
  { the set of places, in the order in which a Python set of numbers from
    0 to Length - 1 is walked: a table of eight }
  Table: array[0..7] of Integer;
  Index: TIndexArray;
  I, Slot, Place, Count: Integer;
  Perturb: LongWord;

  procedure Need(const Chars: string);
  begin
    { one character of each kind asked for is certain to be in the password }
    Needed := Needed + Chars[1 + RandomX.RandBelow(FState,
      System.Length(Chars))];
    { and the kind is among the characters for the rest }
    Choices := Choices + Chars;
  end;

begin
  Choices := '';
  Needed := '';
  { the order of the kinds sets the random numbers }
  if SpecialChars then
    Need(PASSWORD_SPECIAL);
  if Digits then
    Need(ASCII_DIGITS);
  if UpperCase then
    Need(ASCII_UPPER);
  if LowerCase then
    Need(ASCII_LOWER);
  { no kind at all }
  if Choices = '' then
    raise EFakerValueError.Create('Cannot choose from an empty sequence');
  { no room for one of each kind }
  if System.Length(Needed) > Length then
    raise EFakerValueError.Create(
      'Required length is shorter than required characters');
  { first a password of any allowed characters }
  Result := '';
  if Length = 1 then
    Result := Choices[1 + RandomX.RandBelow(FState, System.Length(Choices))]
  else
  begin
    Index := RandomX.ChoicesIndices(FState, System.Length(Choices), Length);
    for I := 0 to High(Index) do
      Result := Result + Choices[1 + Index[I]];
  end;
  for I := 0 to 7 do
    Table[I] := -1;
  { then different places for the characters that are needed }
  Count := 0;
  while Count < System.Length(Needed) do
  begin
    Place := RandomX.RandInt(FState, 0, Length - 1);
    Perturb := Place;
    { the search for a free place in the hash table of Python }
    Slot := Place and 7;
    while (Table[Slot] >= 0) and (Table[Slot] <> Place) do
    begin
      Perturb := Perturb shr 5;
      Slot := (Int64(Slot) * 5 + 1 + Perturb) and 7;
    end;
    { a place that is taken already is not counted, so another is drawn }
    if Table[Slot] < 0 then
    begin
      Table[Slot] := Place;
      Inc(Count);
    end;
  end;
  Count := 0;
  { in the order of the table; each place gets the next needed character }
  for I := 0 to 7 do
    if Table[I] >= 0 then
    begin
      Inc(Count);
      Result[Table[I] + 1] := Needed[Count];
    end;
end;

function TFaker.DateTimeBetween(StartDate, EndDate: TDateTime): TDateTime;
var
  A, B: Int64;
  Seconds: Double;
begin
  { whole seconds since 1970 }
  A := DateUtils.DateTimeToUnix(StartDate);
  B := DateUtils.DateTimeToUnix(EndDate);
  if A > B then
    raise EFakerValueError.Create('empty range for _rand_seconds: start ' +
      'datetime must be before than end datetime');
  { without a range there is no random number to draw }
  if A = B then
    Seconds := A
  else if B - A <= 1 then
    Seconds := A + RandomX.Random(FState)
  else
    Seconds := RandomX.Uniform(FState, A, B);
  { whole seconds }
  { Trunc goes towards zero; before 1970 the floor is one less }
  A := Trunc(Seconds);
  if A > Seconds then
    Dec(A);
  Result := DateUtils.UnixToDateTime(A);
end;

function TFaker.DateBetween(StartDate, EndDate: TDateTime): TDateTime;
var
  A, B: Int64;
  Seconds: Double;
begin
  { without the time of day }
  A := DateUtils.DateTimeToUnix(Int(StartDate));
  B := DateUtils.DateTimeToUnix(Int(EndDate));
  if A > B then
    raise EFakerValueError.Create('empty range for _rand_seconds: start ' +
      'datetime must be before than end datetime');
  Seconds := RandomX.Uniform(FState, A, B);
  A := Trunc(Seconds);
  if A > Seconds then
    Dec(A);
  { the day only }
  Result := Int(DateUtils.UnixToDateTime(A));
end;

function TFaker.DateOfBirth(MinimumAge, MaximumAge: Integer): TDateTime;
var
  First: TDateTime;
begin
  if MaximumAge < 0 then
    raise EFakerValueError.Create(
      'maximum_age must be greater than or equal to zero.');
  if MinimumAge < 0 then
    raise EFakerValueError.Create(
      'minimum_age must be greater than or equal to zero.');
  if MinimumAge > MaximumAge then
    raise EFakerValueError.Create(
      'minimum_age must be less than or equal to maximum_age.');
  { one year more than the largest age: on that day the person would be one
    year too old }
  First := DateUtils.IncYear(SysUtils.Date, -(MaximumAge + 1));
  Result := DateBetween(First, DateUtils.IncYear(SysUtils.Date,
    -MinimumAge));
  { so that day itself is moved by one }
  if Result = First then
    Result := Result + 1;
end;

initialization
  { once, at the start of the program }
  LoadLists;
end.
