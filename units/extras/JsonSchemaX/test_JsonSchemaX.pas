program test_JsonSchemaX;

{ Compares JsonSchemaX with what the Python package jsonschema says
  (jsonschemax_goldens.inc). }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, TestKit, Json, JsonSchemaX;

{$I jsonschemax_goldens.inc}

function ErrorText(const E: TSchemaError): string;
var
  I: Integer;
begin
  Result := E.JsonPath + ' | ';
  for I := 0 to High(E.SchemaPath) do
  begin
    if I > 0 then
      Result := Result + '/';
    if E.SchemaPath[I].IsIndex then
      Result := Result + IntToStr(E.SchemaPath[I].Index)
    else
      Result := Result + E.SchemaPath[I].Key;
  end;
  Result := Result + ' | ' + E.Validator + ' | ' + E.Message;
end;

procedure TestGoldens;
const
  DRAFTS: array[Boolean] of TSchemaDraft = (sdDraft202012, sdDraft7);
var
  I, J: Integer;
  Validator: TSchemaValidator;
  Found: TSchemaErrors;
  Instance: TJsonValue;
  Best: TSchemaError;
  Text, What: string;
begin
  for I := 0 to High(SCHEMA_GOLDENS) do
  begin
    What := SCHEMA_GOLDENS[I].Schema + ' with ' + SCHEMA_GOLDENS[I].Instance;
    Validator := TSchemaValidator.Create(SCHEMA_GOLDENS[I].Schema,
      DRAFTS[SCHEMA_GOLDENS[I].Seven]);
    try
      Validator.CheckFormats := SCHEMA_GOLDENS[I].Formats;
      Instance := Json.JsonParse(SCHEMA_GOLDENS[I].Instance);
      Found := Validator.Errors(Instance);
      Text := '';
      for J := 0 to High(Found) do
      begin
        if J > 0 then
          Text := Text + #10;
        Text := Text + ErrorText(Found[J]);
      end;
      TestKit.CheckStr(SCHEMA_GOLDENS[I].Errors, Text, What);
      JsonSchemaX.BestMatch(Found, Best);
      TestKit.CheckStr(SCHEMA_GOLDENS[I].Best, Best.Message,
        'best match: ' + What);
      TestKit.Check(Validator.IsValid(Instance) = (Text = ''),
        'is_valid: ' + What);
    finally
      Validator.Free;
    end;
  end;
end;

{ here Python forgets the place }
procedure TestFalse;
var
  Validator: TSchemaValidator;
begin
  Validator := TSchemaValidator.Create('{"properties": {"n": false}}');
  try
    TestKit.CheckStr('$.n | properties/n |  | False schema does not allow 1',
      ErrorText(Validator.Errors(Json.JsonParse('{"n": 1}'))[0]),
      'a schema that is false');
  finally
    Validator.Free;
  end;
end;

procedure TestValidate;
var
  Validator: TSchemaValidator;
  Message: string;
  Schema: TJsonValue;
begin
  Schema := Json.JsonParse('{"$schema": ' +
    '"http://json-schema.org/draft-07/schema#", "properties": ' +
    '{"a": {"$ref": "http://example.com/parts#/definitions/size"}, ' +
    '"b": {"type": "string"}}}');
  TestKit.Check(JsonSchemaX.DraftFor(Schema) = sdDraft7, 'draft 7');
  TestKit.Check(JsonSchemaX.DraftFor(Json.JsonBool(True)) = sdDraft202012,
    'the newest draft');
  Validator := TSchemaValidator.Create(Schema, sdDraft7);
  try
    Message := '';
    try
      Validator.Validate(Json.JsonParse('{"a": 1}'));
    except
      on E: ESchemaRefError do
        Message := E.Message;
    end;
    TestKit.CheckStr('Unresolvable: ' +
      'http://example.com/parts#/definitions/size', Message,
      'unknown document');
    Validator.AddSchema('http://example.com/parts', Json.JsonParse(
      '{"definitions": {"size": {"type": "integer", "maximum": 9}}}'));
    Validator.Validate(Json.JsonParse('{"a": 9, "b": "x"}'));
    Message := '';
    try
      Validator.Validate(Json.JsonParse('{"a": 10, "b": 1}'));
    except
      on E: ESchemaValidationError do
        Message := E.Error.JsonPath + ' ' + E.Message;
    end;
    TestKit.CheckStr('$.a 10 is greater than the maximum of 9', Message,
      'the first error');
  finally
    Validator.Free;
  end;
  Message := '';
  try
    JsonSchemaX.Validate(Json.JsonParse('{"name": "Eggs", "price": "x"}'),
      Json.JsonParse('{"type": "object", "properties": ' +
      '{"price": {"type": "number"}, "name": {"type": "string"}}}'));
  except
    on E: ESchemaValidationError do
      Message := E.Message;
  end;
  TestKit.CheckStr('''x'' is not of type ''number''', Message, 'validate');
end;

begin
  TestGoldens;
  TestFalse;
  TestValidate;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
