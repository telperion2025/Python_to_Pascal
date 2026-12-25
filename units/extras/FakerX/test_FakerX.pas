program test_FakerX;

{ Console test runner for FakerX (units/extras). The expected values are
  what Faker 40.83.0 makes with the same seeds (src/fakerx_data.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, FakerX;

{$I fakerx_goldens.inc}

var
  Fake: TFaker;

function Made(const Name: string): string;
begin
  case Name of
    'words5': Result := string.Join(' ', Fake.Words(5));
    'words4u': Result := string.Join(' ', Fake.Words(4, True));
    'sentence10': Result := Fake.Sentence(10, False);
    'text20': Result := Fake.Text(20);
    'text80': Result := Fake.Text(80);
    'text500': Result := Fake.Text(500);
    'paragraphs2': Result := string.Join('/', Fake.Paragraphs(2));
    'int5': Result := IntToStr(Fake.RandomInt(10, 90, 5));
    'number3': Result := IntToStr(Fake.RandomNumber(3, True));
    'bothify': Result := Fake.Bothify('??-## %$!@ x');
    'hexify': Result := Fake.Hexify('^^^^-^^', True);
    'boolean': Result := BoolToStr(Fake.Boolean_(25), 'True', 'False');
    'emailat': Result := Fake.Email(True, 'shop.test');
    'emailany': Result := Fake.Email(False);
    'password20': Result := Fake.Password(20, False);
    'elements': Result := string.Join('', Fake.RandomElements(
      ['a', 'b', 'c', 'd', 'e', 'f'], 4));
    'sample': Result := string.Join('', Fake.RandomSample(
      ['a', 'b', 'c', 'd', 'e', 'f'], 4));
    'date': Result := FormatDateTime('yyyy-mm-dd', Fake.DateBetween(
      EncodeDate(2020, 1, 1), EncodeDate(2025, 12, 31)));
    'datetime': Result := FormatDateTime('yyyy-mm-dd hh:nn:ss',
      Fake.DateTimeBetween(EncodeDate(2024, 1, 1), EncodeDate(2024, 1, 3)));
    'parse': Result := Fake.Parse('{{last_name}}, {{first_name}}: {{job}}');
    'domain2': Result := Fake.DomainName(2);
    'text seed': Result := Fake.Name;
    'unique': Result := Fake.Unique('city_prefix');
  else
    Result := Fake.Format(Name);
  end;
end;

procedure TestGoldens;
var
  I, J, Times: Integer;
  Got: string;
begin
  for I := 0 to High(FAKER_GOLDENS) do
  begin
    if FAKER_GOLDENS[I].Name = 'text seed' then
      Fake.SeedInstance('text seed')
    else
      Fake.SeedInstance(FAKER_GOLDENS[I].Seed);
    Times := 4;
    if FAKER_GOLDENS[I].Name = 'unique' then
      Times := 7;
    Got := '';
    for J := 1 to Times do
    begin
      if J > 1 then
        Got := Got + '|';
      Got := Got + Made(FAKER_GOLDENS[I].Name);
    end;
    TestKit.CheckStr(FAKER_GOLDENS[I].Want, Got, FAKER_GOLDENS[I].Name +
      ' with seed ' + IntToStr(FAKER_GOLDENS[I].Seed));
  end;
end;

procedure TestErrors;
var
  Msg: string;
begin
  { all seven are used up by the goldens }
  Msg := '';
  try
    Fake.Unique('city_prefix');
  except
    on E: EFakerUniquenessException do Msg := E.Message;
  end;
  TestKit.CheckStr('Got duplicated values after 1,000 iterations.', Msg,
    'no more unique values');
  Fake.ClearUnique;
  TestKit.Check(Fake.Unique('city_prefix') <> '', 'after ClearUnique');
  Msg := '';
  try
    Fake.Format('nonsense');
  except
    on E: EFakerAttributeError do Msg := E.Message;
  end;
  TestKit.CheckStr('''Generator'' object has no attribute ''nonsense''', Msg,
    'an unknown formatter');
  Msg := '';
  try
    Fake.Text(4);
  except
    on E: EFakerValueError do Msg := E.Message;
  end;
  TestKit.CheckStr('text() can only generate text of at least 5 characters',
    Msg, 'a text of four characters');
  Msg := '';
  try
    Fake.Password(3);
  except
    on E: EFakerValueError do Msg := E.Message;
  end;
  TestKit.CheckStr('Required length is shorter than required characters',
    Msg, 'a short password');
end;

procedure TestOthers;
var
  Name: string;
  Other: TFaker;
  I, Dots: Integer;
  C: Char;
  Born: TDateTime;
begin
  for Name in FakerFormatters do
    TestKit.Check(Fake.Format(Name) <> '', 'formatter ' + Name);
  Dots := 0;
  for C in Fake.Ipv4 do
    if C = '.' then
      Inc(Dots);
  TestKit.CheckInt(3, Dots, 'the dots of an address');
  for I := 1 to 20 do
  begin
    Born := Fake.DateOfBirth(18, 30);
    TestKit.Check((Born <= IncMonth(Date, -18 * 12)) and
      (Born > IncMonth(Date, -31 * 12)), 'an age from 18 to 30');
  end;
  Other := TFaker.Create;
  try
    Fake.Free;
    Fake := TFaker.Create;
    TestKit.Check(Other.Text(300) <> Fake.Text(300),
      'two generators without a seed differ');
  finally
    Other.Free;
  end;
end;

begin
  Fake := TFaker.Create(0);
  try
    TestGoldens;
    TestErrors;
    TestOthers;
  finally
    Fake.Free;
  end;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
