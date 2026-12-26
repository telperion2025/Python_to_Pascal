program test_UnicodeDataX;

{ Tests of UnicodeDataX, against src/unicodedata_goldens.py: every code
  point of both databases, all aliases and named sequences, and random texts
  to normalize. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, md5, Json, Codecs, Encodings,
  Re, UnicodeDataX;

{$I unicodedata_goldens.inc}

const
  Forms: array[0..3] of string = ('NFC', 'NFKC', 'NFD', 'NFKD');

{ UTF-8, with surrogates as three bytes }
function Utf8Of(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ line() of the generator }
function LineOf(Db: TUcd; Cp: Integer): string;
var
  C, F: string;
  Num: Double;
begin
  C := Utf8Of(Cp);
  Result := Db.Category(C) + '|' + Db.Bidirectional(C) + '|' +
    IntToStr(Db.Combining(C)) + '|' + IntToStr(Db.Mirrored(C)) + '|' +
    Db.EastAsianWidth(C) + '|' + Db.Decomposition(C) + '|' +
    IntToStr(Db.Decimal(C, -1)) + '|' + IntToStr(Db.Digit(C, -1)) + '|';
  Num := Db.Numeric(C, -1);
  if Num <> -1 then
    Result := Result + Json.PythonFloatRepr(Num);
  Result := Result + '|' + Db.Name(C, '');
  for F in Forms do
    Result := Result + '|' + Db.Normalize(F, C);
  for F in Forms do
    Result := Result + '|' + IntToStr(Ord(Db.IsNormalized(F, C)));
  Result := Result + #10;
end;

procedure TestDigests(Module: TUcd);
var
  Db: TUcd;
  I, K: Integer;
  Text: string;
begin
  for I := 0 to High(UcdDigests) do
  begin
    Db := Module;
    if I >= 272 then
      Db := UnicodeDataX.Ucd320;
    Text := '';
    for K := 0 to 4095 do
      Text := Text + LineOf(Db, (I mod 272) * 4096 + K);
    CheckStr(UcdDigests[I], md5.MD5Print(md5.MD5String(Text)),
      Format('%s from U+%x', [Db.Version, (I mod 272) * 4096]));
  end;
end;

procedure TestNames;
var
  Row, Name, Cp, Text: string;
  I, K, Wrong: Integer;
begin
  for Row in UcdNames do
  begin
    I := Pos('=', Row);
    Name := Copy(Row, 1, I - 1);
    Text := '';
    for Cp in Copy(Row, I + 1, MaxInt).Split([' ']) do
      Text := Text + Utf8Of(StrToInt('$' + Cp));
    CheckStr(Text, UnicodeDataX.Lookup(Name), Name);
  end;
  { every name leads back to its character }
  Wrong := 0;
  for K := 0 to $10FFFF do
  begin
    Text := Utf8Of(K);
    Name := UnicodeDataX.Name(Text, '');
    if (Name <> '') and (UnicodeDataX.Lookup(Name) <> Text) then
      Inc(Wrong);
  end;
  CheckInt(0, Wrong, 'names that do not lead back');
end;

function Answer(Module: TUcd; const V: TJsonValue): TJsonValue;
var
  Db: TUcd;
  A: string;
begin
  Db := Module;
  if V.Items[0].NumberValue = 1 then
    Db := UnicodeDataX.Ucd320;
  A := V.Items[2].StringValue;
  try
    case V.Items[1].StringValue of
      'normalize': Result := Json.JsonString(Db.Normalize(A,
        V.Items[3].StringValue));
      'is_normalized': Result := Json.JsonBool(Db.IsNormalized(A,
        V.Items[3].StringValue));
      'category': Result := Json.JsonString(Db.Category(A));
      'bidirectional': Result := Json.JsonString(Db.Bidirectional(A));
      'combining': Result := Json.JsonInt(Db.Combining(A));
      'mirrored': Result := Json.JsonInt(Db.Mirrored(A));
      'east_asian_width': Result := Json.JsonString(Db.EastAsianWidth(A));
      'decomposition': Result := Json.JsonString(Db.Decomposition(A));
      'decimal': Result := Json.JsonInt(Db.Decimal(A));
      'digit': Result := Json.JsonInt(Db.Digit(A));
      'numeric': Result := Json.JsonNumber(Db.Numeric(A));
      'name': Result := Json.JsonString(Db.Name(A));
    else
      Result := Json.JsonString(Db.Lookup(A));
    end;
  except
    on E: EPyError do
      Result := Json.JsonString(E.PyName + ': ' + E.Message);
  end;
end;

procedure TestCases(Module: TUcd);
var
  I: Integer;
begin
  for I := 0 to High(UcdCases) do
    CheckStr(UcdExpected[I], Json.JsonDump(Answer(Module,
      Json.JsonParse(UcdCases[I]))), UcdCases[I]);
end;

{ the routines of the module are those of the current database }
procedure TestModule;
begin
  CheckStr('15.0.0', UnicodeDataX.UnidataVersion, 'unidata_version');
  CheckStr('Lu', UnicodeDataX.Category('A'), 'category');
  CheckStr('AN', UnicodeDataX.Bidirectional(Utf8Of($660)), 'bidirectional');
  CheckInt(230, UnicodeDataX.Combining(Utf8Of($301)), 'combining');
  CheckInt(1, UnicodeDataX.Mirrored('('), 'mirrored');
  CheckStr('W', UnicodeDataX.EastAsianWidth(Utf8Of($4E00)), 'width');
  CheckStr('0065 0301', UnicodeDataX.Decomposition('é'), 'decomposition');
  CheckInt(5, UnicodeDataX.Decimal('5'), 'decimal');
  CheckInt(-7, UnicodeDataX.Decimal('x', -7), 'decimal, with a default');
  CheckInt(2, UnicodeDataX.Digit('²'), 'digit');
  CheckInt(9, UnicodeDataX.Digit('x', 9), 'digit, with a default');
  CheckNear(0.5, UnicodeDataX.Numeric('½'), 'numeric');
  CheckNear(9.5, UnicodeDataX.Numeric('x', 9.5), 'numeric, with a default');
  CheckStr('LATIN SMALL LETTER E WITH ACUTE', UnicodeDataX.Name('é'), 'name');
  CheckStr('none', UnicodeDataX.Name(#0, 'none'), 'name, with a default');
  CheckStr('é', UnicodeDataX.Normalize('NFC', 'e' + Utf8Of($301)),
    'normalize');
  CheckBool(False, UnicodeDataX.IsNormalized('NFD', 'é'), 'is_normalized');
  { a byte that is not UTF-8 stays what it is }
  CheckStr('e'#$CC#$81#$FF'a'#$C3, UnicodeDataX.Normalize('NFD',
    'é'#$FF'a'#$C3), 'bytes that are not UTF-8');
end;

{ the names in the unit Codecs }
procedure TestCodecs;
var
  Row: string;
  V: TJsonValue;
  Bytes: TByteArray;
  Text: string;
begin
  for Row in UcdEscapes do
  begin
    V := Json.JsonParse(Row);
    Bytes := Codecs.CodecEncodeText(V.Items[1].StringValue,
      V.Items[0].StringValue, 'namereplace');
    CheckStr(V.Items[2].StringValue,
      Codecs.CodecDecodeBytes(Bytes, 'latin-1'), Row);
  end;
end;

function Matched(const Pattern: string): string;
var
  M: TReMatch;
begin
  try
    M := Re.ReSearch(Pattern, 'xyz');
    Result := 'no match';
    if M <> nil then
      Result := 'match';
    M.Free;
  except
    on E: EReError do
      Result := 'error: ' + E.Message;
  end;
end;

{ \N in the units Codecs and Re }
procedure TestEscapes;
var
  Row, Text: string;
  V: TJsonValue;
  Bytes: TByteArray;
begin
  for Row in UcdDecodes do
  begin
    V := Json.JsonParse(Row);
    Text := V.Items[0].StringValue;
    Bytes := nil;
    SetLength(Bytes, Length(Text));
    Move(Text[1], Bytes[0], Length(Text));
    try
      Text := Codecs.CodecDecodeBytes(Bytes, 'unicode_escape');
    except
      on E: ECodecsUnicodeDecodeError do
        Text := 'UnicodeDecodeError: ' + E.Message;
    end;
    CheckStr(V.Items[1].StringValue, Text, Row);
    CheckStr(V.Items[2].StringValue, Matched(V.Items[0].StringValue), Row);
    CheckStr(V.Items[3].StringValue,
      Matched('[' + V.Items[0].StringValue + ']'), Row);
  end;
end;

var
  Module: TUcd;
begin
  Module := TUcd.Create(False);
  TestDigests(Module);
  TestNames;
  TestCases(Module);
  TestModule;
  TestCodecs;
  TestEscapes;
  Module.Free;
  Halt(TestFinish);
end.
