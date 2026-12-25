unit JsonSchemaX;

{ JsonSchemaX - checks JSON documents with a JSON Schema, after the Python
  package jsonschema (ported from its version 4.26.0, Copyright (c) 2013
  Julian Berman, MIT licence; units/extras).

  A TSchemaValidator is made from a schema and one of its two drafts:
  draft 7 (Draft7Validator) or 2020-12 (Draft202012Validator, the newest).
  IsValid says whether a document fits, Errors gives all that is wrong,
  with the words of the Python package, and Validate raises an exception
  with the first of them. The function Validate is jsonschema.validate: it
  picks the draft from "$schema" and raises the best match.

  "$ref" finds what is in the same schema, by its place, "$anchor" or
  "$id", and the documents given to AddSchema. Nothing is fetched from the
  network.

  Differences: the schema itself is not checked (check_schema); a document
  for another draft than the two is read as 2020-12; "$dynamicRef" is the
  same as "$ref"; "format" is checked only when CheckFormats is set, and
  only date, email, ipv4, ipv6, regex and uuid; the error of a schema that
  is false also says where in the document it is. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, Json;

type
  TSchemaDraft = (sdDraft7, sdDraft202012);

  { a step on the way to a place: a name or a number }
  TSchemaStep = record
    IsIndex: Boolean;
    Index: Integer;
    Key: string;
  end;
  TSchemaPath = array of TSchemaStep;

  TSchemaError = record
    Message: string;
    { the keyword that does not fit, '' when the schema is false }
    Validator: string;
    ValidatorValue: TJsonValue;
    { the part of the document, and the part of the schema }
    Instance, Schema: TJsonValue;
    { the way to them }
    Path, SchemaPath: TSchemaPath;
    { for anyOf and oneOf: what is wrong with each of them }
    Context: array of TSchemaError;
    { all but Message and Context is filled in }
    Filled: Boolean;
    { '$.rows[2].name' }
    function JsonPath: string;
  end;
  TSchemaErrors = array of TSchemaError;

  { ValidationError }
  ESchemaValidationError = class(Exception)
  public
    Error: TSchemaError;
    constructor CreateError(const AError: TSchemaError);
  end;

  { "$ref" to something that is not there }
  ESchemaRefError = class(Exception);

  TSchemaValidator = class
  private
    FSchema: TJsonValue;
    FDraft: TSchemaDraft;
    FCheckFormats: Boolean;
    FUris: TStringArray;
    FDocs: array of TJsonValue;
    procedure Index(const Schema: TJsonValue; const Base: string;
      Top: Boolean);
    procedure AddDoc(const Uri: string; const Schema: TJsonValue);
    function BaseOf(const Schema: TJsonValue; const Base: string): string;
    function Resolve(const Base, Ref: string; out NewBase: string):
      TJsonValue;
    function Fits(const Instance, Schema: TJsonValue; const Base: string):
      Boolean;
    procedure Descend(var List: TSchemaErrors; const Instance,
      Schema: TJsonValue; Base: string);
    procedure Keyword(var List: TSchemaErrors; const Name: string;
      const Value, Instance, Schema: TJsonValue; const Base: string);
    procedure ArrayKeyword(var List: TSchemaErrors; const Name: string;
      const Value, Instance, Schema: TJsonValue; const Base: string);
    procedure ObjectKeyword(var List: TSchemaErrors; const Name: string;
      const Value, Instance, Schema: TJsonValue; const Base: string);
    procedure CombineKeyword(var List: TSchemaErrors; const Name: string;
      const Value, Instance, Schema: TJsonValue; const Base: string);
    procedure FindEvaluated(const Instance, Schema: TJsonValue;
      Base: string; var Seen: array of Boolean);
  public
    constructor Create(const ASchema: TJsonValue;
      ADraft: TSchemaDraft = sdDraft202012); overload;
    { the schema as JSON text }
    constructor Create(const ASchema: string;
      ADraft: TSchemaDraft = sdDraft202012); overload;
    { another document that "$ref" may name }
    procedure AddSchema(const Uri: string; const Schema: TJsonValue);
    function IsValid(const Instance: TJsonValue): Boolean;
    { iter_errors: everything that is wrong, in the order of the schema }
    function Errors(const Instance: TJsonValue): TSchemaErrors;
    { ESchemaValidationError with the first error }
    procedure Validate(const Instance: TJsonValue);
    property Schema: TJsonValue read FSchema;
    property Draft: TSchemaDraft read FDraft;
    { a FormatChecker; off as in Python }
    property CheckFormats: Boolean read FCheckFormats write FCheckFormats;
  end;

{ the draft that "$schema" names (validator_for) }
function DraftFor(const Schema: TJsonValue): TSchemaDraft;

{ jsonschema.validate: ESchemaValidationError with the best match }
procedure Validate(const Instance, Schema: TJsonValue);

{ the error that tells the most; False when there is none }
function BestMatch(const Errors: TSchemaErrors; out Best: TSchemaError):
  Boolean;

{ whether two documents are equal, 1 and 1.0 too, but not 1 and true }
function JsonEqual(const A, B: TJsonValue): Boolean;

{ repr() of a document as a Python value }
function JsonRepr(const V: TJsonValue): string;

implementation

uses
  Math, PyArgs, Re, UrlParser, DateTimeX, IpAddress;

{ ---- values ---- }

function JsonRepr(const V: TJsonValue): string;
begin
  { values in messages look as Python writes them }
  Result := PyArgs.PyRepr(PyArgs.PyFromJson(V));
end;

function Quoted(const S: string): string;
begin
  Result := JsonRepr(Json.JsonString(S));
end;

function KeyIndex(const V: TJsonValue; const Key: string): Integer;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    { from the end: when a key comes twice the last one counts, as in Python }
    for I := High(V.Keys) downto 0 do
      if V.Keys[I] = Key then
        Exit(I);
  Result := -1;
end;

function HasKey(const V: TJsonValue; const Key: string): Boolean;
begin
  Result := KeyIndex(V, Key) >= 0;
end;

{ the value of a key; null when it is not there }
function Item(const V: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  I := KeyIndex(V, Key);
  if I < 0 then
    Result := Json.JsonNull
  else
    Result := V.Values[I];
end;

function JsonEqual(const A, B: TJsonValue): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  if A.Kind <> B.Kind then
    Exit;
  case A.Kind of
    jkNull: Result := True;
    jkBool: Result := A.BoolValue = B.BoolValue;
    jkNumber:
      { whole numbers exactly, all others as floats, so 1 and 1.0 are equal }
      if A.IsInt and B.IsInt then
        Result := A.IntValue = B.IntValue
      else
        Result := A.NumberValue = B.NumberValue;
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        { the same length and the same items in the same order }
        if Length(A.Items) <> Length(B.Items) then
          Exit;
        for I := 0 to High(A.Items) do
          if not JsonEqual(A.Items[I], B.Items[I]) then
            Exit;
        Result := True;
      end;
    jkObject:
      begin
        { the order of the keys does not matter }
        if Length(A.Keys) <> Length(B.Keys) then
          Exit;
        for I := 0 to High(A.Keys) do
        begin
          J := KeyIndex(B, A.Keys[I]);
          if (J < 0) or not JsonEqual(A.Values[I], B.Values[J]) then
            Exit;
        end;
        Result := True;
      end;
  end;
end;

{ -1, 0 or 1 }
function CompareNumbers(const A, B: TJsonValue): Integer;
begin
  if A.IsInt and B.IsInt then
    { a comparison is 1 or 0, so the difference is the sign }
    Result := Ord(A.IntValue > B.IntValue) - Ord(A.IntValue < B.IntValue)
  else
    Result := Ord(A.NumberValue > B.NumberValue) -
      Ord(A.NumberValue < B.NumberValue);
end;

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { all bytes but the following ones of UTF-8, so characters are counted }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

function Found(const Pattern, S: string): Boolean;
var
  M: TReMatch;
begin
  { somewhere in the text, not only from its start }
  M := Re.ReSearch(Pattern, S);
  Result := M <> nil;
  M.Free;
end;

function IsType(const V: TJsonValue; const Name: string): Boolean;
begin
  case Name of
    'null': Result := V.Kind = jkNull;
    'boolean': Result := V.Kind = jkBool;
    'number': Result := V.Kind = jkNumber;
    { 1.0 is an integer, too }
    'integer': Result := (V.Kind = jkNumber) and (V.IsInt or
      (not IsNan(V.NumberValue) and not IsInfinite(V.NumberValue) and
      (Frac(V.NumberValue) = 0)));
    'string': Result := V.Kind = jkString;
    'array': Result := V.Kind = jkArray;
    'object': Result := V.Kind = jkObject;
  else
    { a name that no draft knows }
    raise ESchemaRefError.Create('Unknown type ' + Quoted(Name));
  end;
end;

{ a schema that is true or false, or anything that Python takes so }
function IsFalse(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) and not V.BoolValue;
end;

function NamesOf(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  { one name, or a list of them }
  if V.Kind = jkString then
  begin
    SetLength(Result, 1);
    Result[0] := V.StringValue;
  end
  else if V.Kind = jkArray then
  begin
    SetLength(Result, Length(V.Items));
    for I := 0 to High(V.Items) do
      Result[I] := V.Items[I].StringValue;
  end;
end;

function SortedQuoted(const Names: TStringArray; Sort: Boolean): string;
var
  I, J: Integer;
  Sorted: TStringArray;
  S: string;
begin
  Sorted := Copy(Names);
  { sorted by insertion, for these lists are short }
  if Sort then
    for I := 1 to High(Sorted) do
    begin
      S := Sorted[I];
      J := I;
      while (J > 0) and (CompareStr(Sorted[J - 1], S) > 0) do
      begin
        Sorted[J] := Sorted[J - 1];
        Dec(J);
      end;
      Sorted[J] := S;
    end;
  Result := '';
  for I := 0 to High(Sorted) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Quoted(Sorted[I]);
  end;
end;

function WasOrWere(Count: Integer): string;
begin
  if Count = 1 then
    Result := ' was'
  else
    Result := ' were';
end;

{ ---- errors ---- }

function KeyStep(const Key: string): TSchemaStep;
begin
  Result.IsIndex := False;
  Result.Index := 0;
  Result.Key := Key;
end;

function IndexStep(Index: Integer): TSchemaStep;
begin
  Result.IsIndex := True;
  Result.Index := Index;
  Result.Key := '';
end;

procedure Prepend(var Path: TSchemaPath; const Step: TSchemaStep);
var
  I: Integer;
begin
  { the path is made from the inside out, so each step goes to the front }
  SetLength(Path, Length(Path) + 1);
  for I := High(Path) downto 1 do
    Path[I] := Path[I - 1];
  Path[0] := Step;
end;

procedure Add(var List: TSchemaErrors; const Message: string);
var
  E: TSchemaError;
begin
  E := Default(TSchemaError);
  { where it is and what was checked is added later, on the way back }
  E.Message := Message;
  SetLength(List, Length(List) + 1);
  List[High(List)] := E;
end;

procedure AddFalse(var List: TSchemaErrors; const Instance,
  Schema: TJsonValue);
begin
  { there is no keyword to name here, so all is filled at once }
  Add(List, 'False schema does not allow ' + JsonRepr(Instance));
  List[High(List)].Instance := Instance;
  List[High(List)].Schema := Schema;
  List[High(List)].Filled := True;
end;

{ the errors from First on lie one step deeper }
procedure StepPath(var List: TSchemaErrors; First: Integer;
  const Step: TSchemaStep);
var
  I: Integer;
begin
  for I := First to High(List) do
    Prepend(List[I].Path, Step);
end;

procedure StepSchema(var List: TSchemaErrors; First: Integer;
  const Step: TSchemaStep);
var
  I: Integer;
begin
  for I := First to High(List) do
    Prepend(List[I].SchemaPath, Step);
end;

function TSchemaError.JsonPath: string;
var
  I, J: Integer;
  Plain: Boolean;
  Key: string;
begin
  Result := '$';
  for I := 0 to High(Path) do
    { $[0].name, and ['odd name'] for names that are not plain }
    if Path[I].IsIndex then
      Result := Result + '[' + IntToStr(Path[I].Index) + ']'
    else
    begin
      Key := Path[I].Key;
      Plain := (Key <> '') and (Key[1] in ['a'..'z', 'A'..'Z', '_']);
      for J := 2 to Length(Key) do
        if not (Key[J] in ['a'..'z', 'A'..'Z', '_', '0'..'9']) then
          Plain := False;
      if Plain then
        Result := Result + '.' + Key
      else
        Result := Result + '[''' + StringReplace(StringReplace(Key, '\',
          { backslashes first, then quotes }
          '\\', [rfReplaceAll]), '''', '\''', [rfReplaceAll]) + ''']';
    end;
end;

constructor ESchemaValidationError.CreateError(const AError: TSchemaError);
begin
  inherited Create(AError.Message);
  Error := AError;
end;

function ComparePaths(const A, B: TSchemaPath): Integer;
var
  I: Integer;
begin
  for I := 0 to Min(High(A), High(B)) do
  begin
    { numbers as numbers, names as texts }
    if A[I].IsIndex and B[I].IsIndex then
      Result := A[I].Index - B[I].Index
    else
      Result := CompareStr(A[I].Key, B[I].Key);
    if Result <> 0 then
      Exit;
  end;
  { one is the start of the other: the shorter one first }
  Result := Length(A) - Length(B);
end;

function MatchesType(const E: TSchemaError): Boolean;
var
  Name: string;
begin
  Result := False;
  { one name is enough }
  for Name in NamesOf(Item(E.Schema, 'type')) do
    if IsType(E.Instance, Name) then
      Exit(True);
end;

{ jsonschema.exceptions.relevance: the greater, the better }
function CompareRelevance(const A, B: TSchemaError): Integer;

  function Weak(const E: TSchemaError): Integer;
  begin
    { an anyOf or oneOf says little, its inner errors say more }
    Result := Ord((E.Validator <> 'anyOf') and (E.Validator <> 'oneOf'));
  end;

begin
  { an error near the top is better than one deep inside }
  Result := Length(B.Path) - Length(A.Path);
  if Result = 0 then
    { then the path that comes later }
    Result := ComparePaths(A.Path, B.Path);
  if Result = 0 then
    { then the keyword }
    Result := Weak(A) - Weak(B);
  if Result = 0 then
    { then the one whose instance does not even have the type }
    Result := Ord(not MatchesType(A)) - Ord(not MatchesType(B));
end;

function BestMatch(const Errors: TSchemaErrors; out Best: TSchemaError):
  Boolean;
var
  I, First: Integer;
  Same: Boolean;
  Inner: TSchemaErrors;
begin
  Best := Default(TSchemaError);
  Result := Errors <> nil;
  if not Result then
    Exit;
  First := 0;
  for I := 1 to High(Errors) do
    { the best at the top level; of equal ones the first }
    if CompareRelevance(Errors[I], Errors[First]) > 0 then
      First := I;
  Best := Errors[First];
  while Best.Context <> nil do
  begin
    { the deepest one, when there is only one }
    Inner := nil;
    SetLength(Inner, Length(Best.Context));
    for I := 0 to High(Inner) do
      Inner[I] := Best.Context[I];
    First := 0;
    for I := 1 to High(Inner) do
      { but inside of an anyOf the deepest one: it came closest to a fit }
      if CompareRelevance(Inner[I], Inner[First]) < 0 then
        First := I;
    Same := False;
    for I := 0 to High(Inner) do
      if (I <> First) and (CompareRelevance(Inner[I], Inner[First]) = 0) then
        Same := True;
    { no clear winner: the error of the anyOf itself is the answer }
    if Same then
      Exit;
    Best := Inner[First];
  end;
end;

{ ---- TSchemaValidator: documents ---- }

constructor TSchemaValidator.Create(const ASchema: TJsonValue;
  ADraft: TSchemaDraft);
begin
  inherited Create;
  FSchema := ASchema;
  FDraft := ADraft;
  { the schema itself has the empty address }
  AddDoc('', ASchema);
  Index(ASchema, '', True);
end;

constructor TSchemaValidator.Create(const ASchema: string;
  ADraft: TSchemaDraft);
begin
  Create(Json.JsonParse(ASchema), ADraft);
end;

procedure TSchemaValidator.AddDoc(const Uri: string;
  const Schema: TJsonValue);
begin
  SetLength(FUris, Length(FUris) + 1);
  SetLength(FDocs, Length(FDocs) + 1);
  FUris[High(FUris)] := Uri;
  FDocs[High(FDocs)] := Schema;
end;

procedure TSchemaValidator.AddSchema(const Uri: string;
  const Schema: TJsonValue);
var
  Plain: string;
begin
  { without the part after # }
  Plain := UrlParser.UrlDefrag(Uri).Url;
  AddDoc(Plain, Schema);
  Index(Schema, Plain, True);
end;

function TSchemaValidator.BaseOf(const Schema: TJsonValue;
  const Base: string): string;
var
  Id: TJsonValue;
begin
  Result := Base;
  Id := Item(Schema, '$id');
  { in draft 7 what stands beside "$ref" does not count }
  { a # alone in $id is an anchor of draft 7 and no address }
  if (Id.Kind <> jkString) or
    ((FDraft = sdDraft7) and HasKey(Schema, '$ref')) or
    (Copy(Id.StringValue, 1, 1) = '#') then
    Exit;
  { a relative $id counts from the address around it }
  Result := UrlParser.UrlDefrag(UrlParser.UrlJoin(Base,
    Id.StringValue)).Url;
end;

{ remembers everything that has an address of its own }
procedure TSchemaValidator.Index(const Schema: TJsonValue;
  const Base: string; Top: Boolean);
var
  I: Integer;
  Own: string;
  Anchor: TJsonValue;
begin
  { schemas can stand in lists, such as in allOf }
  if Schema.Kind = jkArray then
    for I := 0 to High(Schema.Items) do
      Index(Schema.Items[I], Base, False)
  else if Schema.Kind = jkObject then
  begin
    Own := BaseOf(Schema, Base);
    { a new address starts here }
    if Own <> Base then
      AddDoc(Own, Schema);
    Anchor := Item(Schema, '$id');
    { the anchor of draft 7 }
    if (FDraft = sdDraft7) and (Anchor.Kind = jkString) and
      (Copy(Anchor.StringValue, 1, 1) = '#') then
      AddDoc(Own + Anchor.StringValue, Schema);
    { the anchors of the newer draft }
    Anchor := Item(Schema, '$anchor');
    if Anchor.Kind = jkString then
      AddDoc(Own + '#' + Anchor.StringValue, Schema);
    Anchor := Item(Schema, '$dynamicAnchor');
    if Anchor.Kind = jkString then
      AddDoc(Own + '#' + Anchor.StringValue, Schema);
    for I := 0 to High(Schema.Keys) do
      { the values of enum and const are data, not schemas }
      if (Schema.Keys[I] <> 'enum') and (Schema.Keys[I] <> 'const') then
        Index(Schema.Values[I], Own, False);
  end;
  { only the whole schema is checked, for inner values can be keywords of any
    kind }
  if Top and (Schema.Kind <> jkObject) and (Schema.Kind <> jkBool) then
    raise ESchemaRefError.Create('A schema is an object, true or false');
end;

function TSchemaValidator.Resolve(const Base, Ref: string;
  out NewBase: string): TJsonValue;
var
  Uri, Fragment, Step: string;
  Steps: TStringArray;
  I, N: Integer;

  function FindDoc(const Name: string): Integer;
  var
    K: Integer;
  begin
    for K := 0 to High(FUris) do
      if FUris[K] = Name then
        Exit(K);
    Result := -1;
  end;

  procedure Missing;
  begin
    { the text as it stands in the schema }
    raise ESchemaRefError.Create('Unresolvable: ' + Ref);
  end;

begin
  { within the same document }
  if Copy(Ref, 1, 1) = '#' then
    Uri := Base
  else
    Uri := UrlParser.UrlDefrag(UrlParser.UrlJoin(Base, Ref)).Url;
  Fragment := UrlParser.UrlDefrag(Ref).Fragment;
  NewBase := Uri;
  { a fragment without a slash is an anchor }
  if (Fragment <> '') and (Fragment[1] <> '/') then
  begin
    N := FindDoc(Uri + '#' + Fragment);
    if N < 0 then
      Missing;
    Exit(FDocs[N]);
  end;
  { the document itself }
  N := FindDoc(Uri);
  if N < 0 then
    Missing;
  Result := FDocs[N];
  { without a fragment it is the whole document }
  if Fragment = '' then
    Exit;
  { a JSON pointer: one step for each part between slashes }
  Steps := UrlParser.Unquote(Copy(Fragment, 2, MaxInt)).Split(['/']);
  for I := 0 to High(Steps) do
  begin
    { ~1 stands for a slash and ~0 for a tilde, in this order }
    Step := StringReplace(StringReplace(Steps[I], '~1', '/',
      [rfReplaceAll]), '~0', '~', [rfReplaceAll]);
    { in a list the step is a number from 0 on }
    if Result.Kind = jkArray then
    begin
      N := StrToIntDef(Step, -1);
      if (N < 0) or (N > High(Result.Items)) then
        Missing;
      Result := Result.Items[N];
    end
    else
    begin
      N := KeyIndex(Result, Step);
      if N < 0 then
        Missing;
      Result := Result.Values[N];
    end;
    { an $id on the way changes the address for what is below it }
    if I < High(Steps) then
      NewBase := BaseOf(Result, NewBase);
  end;
end;

{ ---- TSchemaValidator: checking ---- }

function TSchemaValidator.Fits(const Instance, Schema: TJsonValue;
  const Base: string): Boolean;
var
  List: TSchemaErrors;
begin
  List := nil;
  { all errors are collected only to see whether there are any }
  Descend(List, Instance, Schema, Base);
  Result := List = nil;
end;

procedure TSchemaValidator.Descend(var List: TSchemaErrors; const Instance,
  Schema: TJsonValue; Base: string);
var
  I, J, First: Integer;
begin
  { true allows everything, false nothing }
  if Schema.Kind = jkBool then
  begin
    if not Schema.BoolValue then
      AddFalse(List, Instance, Schema);
    Exit;
  end;
  if Schema.Kind <> jkObject then
    raise ESchemaRefError.Create(JsonRepr(Schema) + ' is not a schema');
  Base := BaseOf(Schema, Base);
  for I := 0 to High(Schema.Keys) do
  begin
    { in draft 7 a $ref hides its neighbours }
    if (FDraft = sdDraft7) and (Schema.Keys[I] <> '$ref') and
      HasKey(Schema, '$ref') then
      Continue;
    First := Length(List);
    Keyword(List, Schema.Keys[I], Schema.Values[I], Instance, Schema, Base);
    { only the errors that this keyword has added }
    for J := First to High(List) do
    begin
      { errors from deeper inside are filled already }
      if not List[J].Filled then
      begin
        { some keywords have set another name themselves }
        if List[J].Validator = '' then
        begin
          List[J].Validator := Schema.Keys[I];
          List[J].ValidatorValue := Schema.Values[I];
        end;
        List[J].Instance := Instance;
        List[J].Schema := Schema;
        List[J].Filled := True;
      end;
      { if and $ref do not show in the path, as in jsonschema }
      if (Schema.Keys[I] <> 'if') and (Schema.Keys[I] <> '$ref') then
        Prepend(List[J].SchemaPath, KeyStep(Schema.Keys[I]));
    end;
  end;
end;

function IsFormat(const S, Name: string): Boolean;
var
  I: Integer;
begin
  { a format that is not known allows everything }
  Result := True;
  case Name of
    'email', 'idn-email':
      { the same simple check as in jsonschema }
      Result := Pos('@', S) > 0;
    'date', 'ipv4', 'ipv6', 'regex':
      try
        case Name of
          'date':
            begin
              { the plain form only, not the other forms of ISO 8601 }
              if (Length(S) <> 10) or (S[5] <> '-') or (S[8] <> '-') then
                Exit(False);
              DateTimeX.DateFromIsoFormat(S);
            end;
          'ipv4': IpAddress.ParseIpv4Address(S);
          'ipv6':
            begin
              IpAddress.ParseIpv6Address(S);
              { without a zone }
              Result := Pos('%', S) = 0;
            end;
        else
          { it is a pattern if it can be compiled }
          Re.ReCompile(S);
        end;
      except
        on Exception do
          Result := False;
      end;
    'uuid':
      begin
        if Length(S) <> 36 then
          Exit(False);
        for I := 1 to 36 do
          { the four dashes }
          if I in [9, 14, 19, 24] then
          begin
            if S[I] <> '-' then
              Exit(False);
          end
          else if not (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
            Exit(False);
      end;
  end;
end;

function IsMultiple(const V, Step: TJsonValue): Boolean;
var
  Quotient: Double;
begin
  { whole numbers without rounding }
  if V.IsInt and Step.IsInt then
    Exit(V.IntValue mod Step.IntValue = 0);
  if Step.IsInt then
    { the % of Python with a float }
    Exit(Math.FMod(V.NumberValue, Step.NumberValue) = 0);
  { how it is checked otherwise: the quotient must be a whole number }
  Quotient := V.NumberValue / Step.NumberValue;
  Result := not IsNan(Quotient) and not IsInfinite(Quotient) and
    (Int(Quotient) = Quotient);
end;

procedure TSchemaValidator.Keyword(var List: TSchemaErrors;
  const Name: string; const Value, Instance, Schema: TJsonValue;
  const Base: string);
var
  I, N: Integer;
  Good: Boolean;
  NewBase: string;
  Target: TJsonValue;

  procedure Fail(const What: string);
  begin
    Add(List, JsonRepr(Instance) + ' ' + What);
  end;

begin
  case Name of
    '$ref', '$dynamicRef':
      { $dynamicRef is new in 2020-12; here it is resolved like $ref }
      if (Name = '$ref') or (FDraft = sdDraft202012) then
      begin
        Target := Resolve(Base, Value.StringValue, NewBase);
        Descend(List, Instance, Target, NewBase);
      end;
    'type':
      begin
        Good := False;
        { one type is enough; NewBase is only a name for the loop }
        for NewBase in NamesOf(Value) do
          Good := Good or IsType(Instance, NewBase);
        if not Good then
          Fail('is not of type ' + SortedQuoted(NamesOf(Value), False));
      end;
    'enum':
      begin
        Good := False;
        for I := 0 to High(Value.Items) do
          Good := Good or JsonEqual(Value.Items[I], Instance);
        if not Good then
          Fail('is not one of ' + JsonRepr(Value));
      end;
    'const':
      if not JsonEqual(Instance, Value) then
        Add(List, JsonRepr(Value) + ' was expected');
    'minimum', 'maximum', 'exclusiveMinimum', 'exclusiveMaximum',
    { other kinds than numbers are allowed by these keywords }
    'multipleOf':
      if Instance.Kind = jkNumber then
      begin
        { the sign says which one is larger }
        N := CompareNumbers(Instance, Value);
        case Name of
          'minimum':
            if N < 0 then
              Fail('is less than the minimum of ' + JsonRepr(Value));
          'maximum':
            if N > 0 then
              Fail('is greater than the maximum of ' + JsonRepr(Value));
          'exclusiveMinimum':
            if N <= 0 then
              Fail('is less than or equal to the minimum of ' +
                JsonRepr(Value));
          'exclusiveMaximum':
            if N >= 0 then
              Fail('is greater than or equal to the maximum of ' +
                JsonRepr(Value));
        else
          if not IsMultiple(Instance, Value) then
            Fail('is not a multiple of ' + JsonRepr(Value));
        end;
      end;
    'minLength':
      { the length is in characters, not in bytes }
      if (Instance.Kind = jkString) and
        (CharCount(Instance.StringValue) < Value.NumberValue) then
        if Value.NumberValue = 1 then
          Fail('should be non-empty')
        else
          Fail('is too short');
    'maxLength':
      if (Instance.Kind = jkString) and
        (CharCount(Instance.StringValue) > Value.NumberValue) then
        if Value.NumberValue = 0 then
          Fail('is expected to be empty')
        else
          Fail('is too long');
    'pattern':
      { the pattern can be anywhere in the text }
      if (Instance.Kind = jkString) and
        not Found(Value.StringValue, Instance.StringValue) then
        Fail('does not match ' + JsonRepr(Value));
    'format':
      { formats are checked only on request }
      if FCheckFormats and (Instance.Kind = jkString) and
        ((FDraft = sdDraft202012) or (Value.StringValue <> 'uuid')) and
        not IsFormat(Instance.StringValue, Value.StringValue) then
        Fail('is not a ' + JsonRepr(Value));
    'items', 'prefixItems', 'additionalItems', 'contains', 'minItems',
    { lists have their own routine; other instances are allowed }
    'maxItems', 'uniqueItems', 'unevaluatedItems':
      if Instance.Kind = jkArray then
        ArrayKeyword(List, Name, Value, Instance, Schema, Base);
    'properties', 'patternProperties', 'additionalProperties',
    'propertyNames', 'required', 'minProperties', 'maxProperties',
    'dependentRequired', 'dependentSchemas', 'dependencies',
    'unevaluatedProperties':
      if Instance.Kind = jkObject then
        ObjectKeyword(List, Name, Value, Instance, Schema, Base);
    'allOf', 'anyOf', 'oneOf', 'not', 'if':
      { these take the instance as a whole }
      CombineKeyword(List, Name, Value, Instance, Schema, Base);
  end;
end;

procedure TSchemaValidator.ArrayKeyword(var List: TSchemaErrors;
  const Name: string; const Value, Instance, Schema: TJsonValue;
  const Base: string);
var
  I, J, First, Prefix, Total, Matches, Least, Most: Integer;
  Rest: TJsonValue;
  Text: string;
  Seen: array of Boolean;

  procedure CheckItem(At: Integer; const S: TJsonValue; WithIndex: Boolean);
  begin
    First := Length(List);
    Descend(List, Instance.Items[At], S, Base);
    { the place in the instance }
    StepPath(List, First, IndexStep(At));
    { and in the schema, when each item has a schema of its own }
    if WithIndex then
      StepSchema(List, First, IndexStep(At));
  end;

  { the items from At on, as in a message }
  function Names(At: Integer): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := At to Total - 1 do
    begin
      if K > At then
        Result := Result + ', ';
      Result := Result + JsonRepr(Instance.Items[K]);
    end;
  end;

begin
  Total := Length(Instance.Items);
  case Name of
    'items':
      if FDraft = sdDraft7 then
      begin
        { draft 7: a list of schemas for the first items, or one for all }
        if Value.Kind = jkArray then
          for I := 0 to Min(Total, Length(Value.Items)) - 1 do
            CheckItem(I, Value.Items[I], True)
        else
          for I := 0 to Total - 1 do
            CheckItem(I, Value, False);
      end
      else
      begin
        { here items is for those after prefixItems only }
        Prefix := Length(Item(Schema, 'prefixItems').Items);
        if Total <= Prefix then
          Exit;
        { false: no more items are allowed }
        if IsFalse(Value) then
        begin
          { a single one is shown without a list around it }
          if Total - Prefix = 1 then
            Rest := Instance.Items[Prefix]
          else
          begin
            Rest := Json.JsonArray([]);
            SetLength(Rest.Items, Total - Prefix);
            for I := Prefix to Total - 1 do
              Rest.Items[I - Prefix] := Instance.Items[I];
          end;
          Text := 'items';
          if Prefix = 1 then
            Text := 'item';
          Add(List, Format('Expected at most %d %s but found %d extra: ',
            [Prefix, Text, Total - Prefix]) + JsonRepr(Rest));
        end
        else
          { each of the rest against the same schema }
          for I := Prefix to Total - 1 do
            CheckItem(I, Value, False);
      end;
    'prefixItems':
      if FDraft = sdDraft202012 then
        { items that are not there are no error }
        for I := 0 to Min(Total, Length(Value.Items)) - 1 do
          CheckItem(I, Value.Items[I], True);
    'additionalItems':
      begin
        Rest := Item(Schema, 'items');
        { draft 7 only, and only when items is a list }
        if (FDraft <> sdDraft7) or (Rest.Kind <> jkArray) then
          Exit;
        Prefix := Length(Rest.Items);
        { a schema for all the rest }
        if Value.Kind = jkObject then
          for I := Prefix to Total - 1 do
            CheckItem(I, Value, False)
        else if IsFalse(Value) and (Total > Prefix) then
          Add(List, 'Additional items are not allowed (' + Names(Prefix) +
            WasOrWere(Total - Prefix) + ' unexpected)');
      end;
    'contains':
      begin
        { without limits one is enough }
        Least := 1;
        Most := Total;
        if FDraft = sdDraft202012 then
        begin
          if HasKey(Schema, 'minContains') then
            Least := Item(Schema, 'minContains').IntValue;
          if HasKey(Schema, 'maxContains') then
            Most := Item(Schema, 'maxContains').IntValue;
        end;
        Matches := 0;
        for I := 0 to Total - 1 do
          if Fits(Instance.Items[I], Value, Base) then
          begin
            Inc(Matches);
            { no need to look at the others }
            if Matches > Most then
            begin
              Add(List, 'Too many items match the given schema ' +
                '(expected at most ' + IntToStr(Most) + ')');
              { the keyword that has failed is maxContains, not contains }
              List[High(List)].Validator := 'maxContains';
              List[High(List)].ValidatorValue := Json.JsonInt(Most);
              Exit;
            end;
          end;
        { enough of them }
        if Matches >= Least then
          Exit;
        if FDraft = sdDraft7 then
          Add(List, 'None of ' + JsonRepr(Instance) +
            ' are valid under the given schema')
        else if Matches = 0 then
          Add(List, JsonRepr(Instance) +
            ' does not contain items matching the given schema')
        else
        begin
          Add(List, Format('Too few items match the given schema ' +
            '(expected at least %d but only %d matched)', [Least, Matches]));
          List[High(List)].Validator := 'minContains';
          List[High(List)].ValidatorValue := Json.JsonInt(Least);
        end;
      end;
    'minItems':
      { a limit can be written as 2.0, so it is compared as a float }
      if Total < Value.NumberValue then
        if Value.NumberValue = 1 then
          Add(List, JsonRepr(Instance) + ' should be non-empty')
        else
          Add(List, JsonRepr(Instance) + ' is too short');
    'maxItems':
      if Total > Value.NumberValue then
        if Value.NumberValue = 0 then
          Add(List, JsonRepr(Instance) + ' is expected to be empty')
        else
          Add(List, JsonRepr(Instance) + ' is too long');
    'uniqueItems':
      if Value.BoolValue then
        for I := 1 to Total - 1 do
          { each with all those before it }
          for J := 0 to I - 1 do
            if JsonEqual(Instance.Items[I], Instance.Items[J]) then
            begin
              Add(List, JsonRepr(Instance) + ' has non-unique elements');
              { one message is enough }
              Exit;
            end;
    'unevaluatedItems':
      if FDraft = sdDraft202012 then
      begin
        Seen := nil;
        SetLength(Seen, Total);
        { marks what the other keywords have looked at }
        FindEvaluated(Instance, Schema, Base, Seen);
        Text := '';
        Matches := 0;
        { the others are in the message }
        for I := 0 to Total - 1 do
          if not Seen[I] then
          begin
            if Matches > 0 then
              Text := Text + ', ';
            Text := Text + JsonRepr(Instance.Items[I]);
            Inc(Matches);
          end;
        if Matches > 0 then
          Add(List, 'Unevaluated items are not allowed (' + Text +
            WasOrWere(Matches) + ' unexpected)');
      end;
  end;
end;

{ whether "properties" or "patternProperties" name this key }
function IsKnownKey(const Schema: TJsonValue; const Key: string): Boolean;
var
  Pattern: string;
begin
  Result := True;
  if HasKey(Item(Schema, 'properties'), Key) then
    Exit;
  for Pattern in Item(Schema, 'patternProperties').Keys do
    { one pattern that is found is enough }
    if Found(Pattern, Key) then
      Exit;
  Result := False;
end;

procedure TSchemaValidator.ObjectKeyword(var List: TSchemaErrors;
  const Name: string; const Value, Instance, Schema: TJsonValue;
  const Base: string);
var
  I, J, At, First: Integer;
  Extras: TStringArray;
  Seen: array of Boolean;
  Verb: string;
  Dependency: TJsonValue;

  procedure CheckValue(Place: Integer; const S: TJsonValue;
    const Under: string; HasUnder: Boolean);
  begin
    First := Length(List);
    { the value against the schema of its key }
    Descend(List, Instance.Values[Place], S, Base);
    StepPath(List, First, KeyStep(Instance.Keys[Place]));
    if HasUnder then
      StepSchema(List, First, KeyStep(Under));
  end;

  procedure AddExtra(const Key: string);
  begin
    SetLength(Extras, Length(Extras) + 1);
    Extras[High(Extras)] := Key;
  end;

begin
  Extras := nil;
  case Name of
    'properties':
      for I := 0 to High(Value.Keys) do
      begin
        At := KeyIndex(Instance, Value.Keys[I]);
        { a key that is not there is no error here }
        if At >= 0 then
          CheckValue(At, Value.Values[I], Value.Keys[I], True);
      end;
    'patternProperties':
      for I := 0 to High(Value.Keys) do
        for J := 0 to High(Instance.Keys) do
          { a key can fit more than one pattern, then all of them count }
          if Found(Value.Keys[I], Instance.Keys[J]) then
            CheckValue(J, Value.Values[I], Value.Keys[I], True);
    'additionalProperties':
      begin
        for I := 0 to High(Instance.Keys) do
          if not IsKnownKey(Schema, Instance.Keys[I]) then
            { a schema for the others, or false }
            if Value.Kind = jkObject then
              CheckValue(I, Value, '', False)
            else
              AddExtra(Instance.Keys[I]);
        { true allows them }
        if (Extras = nil) or not IsFalse(Value) then
          Exit;
        { with patterns the message is another one }
        if HasKey(Schema, 'patternProperties') then
        begin
          Verb := ' do';
          if Length(Extras) = 1 then
            Verb := ' does';
          Add(List, SortedQuoted(Extras, True) + Verb +
            ' not match any of the regexes: ' +
            SortedQuoted(Item(Schema, 'patternProperties').Keys, True));
        end
        else
          Add(List, 'Additional properties are not allowed (' +
            SortedQuoted(Extras, True) + WasOrWere(Length(Extras)) +
            ' unexpected)');
      end;
    'propertyNames':
      for I := 0 to High(Instance.Keys) do
        { the names are checked like texts }
        Descend(List, Json.JsonString(Instance.Keys[I]), Value, Base);
    'required':
      for I := 0 to High(Value.Items) do
        { one message for each missing key }
        if not HasKey(Instance, Value.Items[I].StringValue) then
          Add(List, JsonRepr(Value.Items[I]) + ' is a required property');
    'minProperties':
      if Length(Instance.Keys) < Value.NumberValue then
        if Value.NumberValue = 1 then
          Add(List, JsonRepr(Instance) + ' should be non-empty')
        else
          Add(List, JsonRepr(Instance) +
            ' does not have enough properties');
    'maxProperties':
      if Length(Instance.Keys) > Value.NumberValue then
        if Value.NumberValue = 0 then
          Add(List, JsonRepr(Instance) + ' is expected to be empty')
        else
          Add(List, JsonRepr(Instance) + ' has too many properties');
    'dependencies', 'dependentRequired', 'dependentSchemas':
      begin
        { dependencies is draft 7, the other two came later }
        if (Name = 'dependencies') <> (FDraft = sdDraft7) then
          Exit;
        for I := 0 to High(Value.Keys) do
        begin
          { the rule counts only when the key is there }
          if not HasKey(Instance, Value.Keys[I]) then
            Continue;
          Dependency := Value.Values[I];
          { a list: these keys have to be there, too }
          if Dependency.Kind = jkArray then
          begin
            for J := 0 to High(Dependency.Items) do
              if not HasKey(Instance, Dependency.Items[J].StringValue) then
                Add(List, JsonRepr(Dependency.Items[J]) +
                  ' is a dependency of ' + Quoted(Value.Keys[I]));
          end
          else
          begin
            First := Length(List);
            { a schema: the whole object has to fit it }
            Descend(List, Instance, Dependency, Base);
            StepSchema(List, First, KeyStep(Value.Keys[I]));
          end;
        end;
      end;
    'unevaluatedProperties':
      if FDraft = sdDraft202012 then
      begin
        Seen := nil;
        SetLength(Seen, Length(Instance.Keys));
        FindEvaluated(Instance, Schema, Base, Seen);
        for I := 0 to High(Instance.Keys) do
          { keys that no other keyword has looked at must fit this schema }
          if not Seen[I] and not Fits(Instance.Values[I], Value, Base) then
            AddExtra(Instance.Keys[I]);
        if Extras = nil then
          Exit;
        if IsFalse(Value) then
          Add(List, 'Unevaluated properties are not allowed (' +
            SortedQuoted(Extras, True) + WasOrWere(Length(Extras)) +
            ' unexpected)')
        else
          Add(List, 'Unevaluated properties are not valid under the given ' +
            'schema (' + SortedQuoted(Extras, False) +
            WasOrWere(Length(Extras)) + ' unevaluated and invalid)');
      end;
  end;
end;

procedure TSchemaValidator.CombineKeyword(var List: TSchemaErrors;
  const Name: string; const Value, Instance, Schema: TJsonValue;
  const Base: string);
var
  I, J, First, Valid: Integer;
  Inner, All: TSchemaErrors;
  More: string;
begin
  case Name of
    { all of them; each error is kept }
    'allOf':
      for I := 0 to High(Value.Items) do
      begin
        First := Length(List);
        Descend(List, Instance, Value.Items[I], Base);
        StepSchema(List, First, IndexStep(I));
      end;
    'anyOf', 'oneOf':
      begin
        All := nil;
        { -1: none has fitted yet }
        Valid := -1;
        for I := 0 to High(Value.Items) do
        begin
          Inner := nil;
          Descend(Inner, Instance, Value.Items[I], Base);
          if Inner = nil then
          begin
            Valid := I;
            { one is enough for anyOf; oneOf looks at the others below }
            Break;
          end;
          { the number of the alternative }
          StepSchema(Inner, 0, IndexStep(I));
          First := Length(All);
          SetLength(All, First + Length(Inner));
          for J := 0 to High(Inner) do
            All[First + J] := Inner[J];
        end;
        if Valid < 0 then
        begin
          Add(List, JsonRepr(Instance) +
            ' is not valid under any of the given schemas');
          { the errors of all alternatives are kept with this one }
          SetLength(List[High(List)].Context, Length(All));
          for J := 0 to High(All) do
            List[High(List)].Context[J] := All[J];
        end
        { one has fitted; no other may }
        else if Name = 'oneOf' then
        begin
          More := '';
          for I := Valid + 1 to High(Value.Items) do
            { those before Valid did not fit, so only later ones are tried }
            if Fits(Instance, Value.Items[I], Base) then
              More := More + JsonRepr(Value.Items[I]) + ', ';
          if More <> '' then
            Add(List, JsonRepr(Instance) + ' is valid under each of ' +
              More + JsonRepr(Value.Items[Valid]));
        end;
      end;
    'not':
      if Fits(Instance, Value, Base) then
        Add(List, JsonRepr(Instance) + ' should not be valid under ' +
          JsonRepr(Value));
    'if':
      begin
        { the errors of the if itself are not reported, it only decides }
        More := 'else';
        if Fits(Instance, Value, Base) then
          More := 'then';
        { a missing branch allows everything }
        if HasKey(Schema, More) then
        begin
          First := Length(List);
          Descend(List, Instance, Item(Schema, More), Base);
          StepSchema(List, First, KeyStep(More));
        end;
      end;
  end;
end;

{ marks the items or the properties that some keyword has looked at }
procedure TSchemaValidator.FindEvaluated(const Instance, Schema: TJsonValue;
  Base: string; var Seen: array of Boolean);
var
  I, J, K: Integer;
  Value, Target: TJsonValue;
  NewBase, Name, Pattern: string;
  IsList: Boolean;
begin
  { true and false look at nothing }
  if Schema.Kind <> jkObject then
    Exit;
  IsList := Instance.Kind = jkArray;
  Base := BaseOf(Schema, Base);
  for K := 0 to High(Schema.Keys) do
  begin
    Name := Schema.Keys[K];
    Value := Schema.Values[K];
    case Name of
      '$ref', '$dynamicRef':
        begin
          Target := Resolve(Base, Value.StringValue, NewBase);
          FindEvaluated(Instance, Target, NewBase, Seen);
        end;
      'items':
        { Seen has one mark for each item, or for each property }
        if IsList then
          for I := 0 to High(Seen) do
            Seen[I] := True;
      'prefixItems':
        if IsList then
          for I := 0 to Min(High(Seen), High(Value.Items)) do
            Seen[I] := True;
      'contains', 'unevaluatedItems':
        if IsList then
          for I := 0 to High(Seen) do
            { only those that fit count as looked at }
            if Fits(Instance.Items[I], Value, Base) then
              Seen[I] := True;
      'properties':
        if not IsList then
          for I := 0 to High(Seen) do
            if HasKey(Value, Instance.Keys[I]) then
              Seen[I] := True;
      'additionalProperties', 'unevaluatedProperties':
        if not IsList then
          for I := 0 to High(Seen) do
            if Fits(Instance.Values[I], Value, Base) then
              Seen[I] := True;
      'patternProperties':
        if not IsList then
          for I := 0 to High(Seen) do
            for Pattern in Value.Keys do
              if Found(Pattern, Instance.Keys[I]) then
                Seen[I] := True;
      'dependentSchemas':
        { only the schemas whose key is there }
        for J := 0 to High(Value.Keys) do
          if HasKey(Instance, Value.Keys[J]) then
            FindEvaluated(Instance, Value.Values[J], Base, Seen);
      'allOf', 'oneOf', 'anyOf':
        for J := 0 to High(Value.Items) do
          { only alternatives that fit }
          if Fits(Instance, Value.Items[J], Base) then
            FindEvaluated(Instance, Value.Items[J], Base, Seen);
      'if':
        if Fits(Instance, Value, Base) then
        begin
          FindEvaluated(Instance, Value, Base, Seen);
          { the condition holds, so its own marks count, too }
          FindEvaluated(Instance, Item(Schema, 'then'), Base, Seen);
        end
        else
          FindEvaluated(Instance, Item(Schema, 'else'), Base, Seen);
    end;
  end;
end;

function TSchemaValidator.IsValid(const Instance: TJsonValue): Boolean;
begin
  Result := Fits(Instance, FSchema, '');
end;

function TSchemaValidator.Errors(const Instance: TJsonValue): TSchemaErrors;
begin
  Result := nil;
  { the empty base is the schema itself }
  Descend(Result, Instance, FSchema, '');
end;

procedure TSchemaValidator.Validate(const Instance: TJsonValue);
var
  List: TSchemaErrors;
begin
  List := Errors(Instance);
  if List <> nil then
    { the first error; the function Validate below gives the best one }
    raise ESchemaValidationError.CreateError(List[0]);
end;

{ ---- functions ---- }

function DraftFor(const Schema: TJsonValue): TSchemaDraft;
begin
  { any other draft, or none, is taken as the newest }
  if Pos('json-schema.org/draft-07/', Item(Schema, '$schema').StringValue)
    > 0 then
    Result := sdDraft7
  else
    Result := sdDraft202012;
end;

procedure Validate(const Instance, Schema: TJsonValue);
var
  Validator: TSchemaValidator;
  Best: TSchemaError;
begin
  Validator := TSchemaValidator.Create(Schema, DraftFor(Schema));
  try
    { False when there are no errors }
    if BestMatch(Validator.Errors(Instance), Best) then
      raise ESchemaValidationError.CreateError(Best);
  finally
    Validator.Free;
  end;
end;

end.
