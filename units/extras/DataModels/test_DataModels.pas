program test_DataModels;

{ Compares DataModels with what the Python package pydantic says
  (datamodels_goldens.inc) and checks the examples of the Modern Python
  Cookbook. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, PyErrors, TestKit, Json, DateTimeX, DataModels;

{$I datamodels_goldens.inc}

{ the types of the goldens, by number }
function MakeKind(N: Integer): IDataType;
begin
  Result := nil;
  case N of
    0: Result := DataModels.StrType;
    1: Result := DataModels.IntType;
    2: Result := DataModels.FloatType;
    3: Result := DataModels.BoolType;
    4: Result := DataModels.DateType;
    5: Result := DataModels.DateTimeType;
    6: Result := DataModels.TimeType;
    7: Result := DataModels.EnumOf('Level', ['DEBUG', 'INFO', 'W'],
      ['DEBUG', 'INFO', 'WARN']);
    8: Result := DataModels.LiteralOf(['x']);
    9: Result := DataModels.LiteralOf(['x', 'y''', 'z']);
    10: Result := DataModels.ListOf(DataModels.IntType);
    11: Result := DataModels.DictOf(DataModels.IntType);
    12: Result := DataModels.OptionalOf(DataModels.IntType);
    13: Result := DataModels.ListOf(DataModels.DictOf(
      DataModels.OptionalOf(DataModels.FloatType)));
    14: Result := DataModels.FloatType.MultipleOf(0.1);
    15: Result := DataModels.FloatType.Lt(2).Ge(1.5);
    16: Result := DataModels.IntType.Gt(3).Le(7);
    17: Result := DataModels.StrType.MinLength(1).MaxLength(3);
    18: Result := DataModels.StrType.MinLength(2);
    19: Result := DataModels.DictOf(DataModels.IntType).MinLength(2);
    20: Result := DataModels.ListOf(DataModels.IntType).MaxLength(1);
  end;
end;

function Attempt(const Kind: IDataType; const Text: string): string;
begin
  try
    Result := Kind.Validate(Json.JsonParse(Text)).Repr;
  except
    on E: EDataValidationError do
      Result := E.Message;
  end;
end;

{ the first line without the name of the type }
function WithoutName(const S: string): string;
var
  P, E: Integer;
begin
  Result := S;
  E := Pos(#10, S);
  P := Pos(' for ', S);
  if (P > 0) and (E > P) then
    Result := Copy(S, 1, P - 1) + Copy(S, E, MaxInt);
end;

{ the same JSON text as Python's, whatever the spaces }
function Plain(const Text: string): string;
begin
  Result := Json.JsonDump(Json.JsonParse(Text));
end;

procedure TestTypes;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to High(CASE_KINDS) do
    TestKit.CheckStr(CASE_RESULTS[I],
      WithoutName(Attempt(MakeKind(CASE_KINDS[I]), CASE_VALUES[I])),
      Format('type %d with %s', [CASE_KINDS[I], CASE_VALUES[I]]));
  for I := 0 to High(KIND_SCHEMAS) do
  begin
    Got := Json.JsonDump(MakeKind(I).JsonSchema);
    if I <> 7 then
      TestKit.CheckStr(Plain(KIND_SCHEMAS[I]), Got,
        'schema of type ' + IntToStr(I));
  end;
end;

function Entry: IDataModel;
var
  Point: IDataModel;
begin
  Point := DataModels.Model('Point')
    .Field('x', DataModels.FloatType)
    .Field('y', DataModels.FloatType, 0);
  Result := DataModels.Model('Entry').ForbidExtra
    .Field('date', DataModels.DateTimeType)
    .Field('day', DataModels.DateType, DataModels.DateValue(
      DateTimeX.DateCreate(2024, 1, 2))).Describe('A day')
    .Field('t', DataModels.OptionalOf(DataModels.TimeType), DataModels.None)
    .Field('level', MakeKind(7))
    .Field('lit', DataModels.LiteralOf(['a', 'b']), 'a')
    .Field('module',
      DataModels.StrType.Pattern('^\w+$').MinLength(2).MaxLength(5))
    .Field('n', DataModels.IntType.Ge(1).Lt(10).MultipleOf(2), 2)
    .Field('f', DataModels.FloatType.Gt(0).Le(2.5), 1)
    .Field('pts', DataModels.ListOf(Point), DataModels.ListValue([]))
    .Field('tags', DataModels.ListOf(DataModels.StrType).MinLength(1)
      .MaxLength(2), DataModels.ListValue(['q']))
    .Field('m', DataModels.DictOf(DataModels.IntType),
      DataModels.DictValue([]))
    .Field('p', DataModels.OptionalOf(Point), DataModels.None)
    .Field('b', DataModels.BoolType, True)
    .Field('x', DataModels.AnyType, DataModels.None)
    .Field('high_low', DataModels.StrType).Alias('High/Low')
    .Field('some_text1_here', DataModels.StrType, 'é"'#10).Titled('Text');
end;

procedure TestEntries;
var
  I: Integer;
  Model: IDataModel;
begin
  Model := Entry;
  for I := 0 to High(ENTRIES) do
  begin
    TestKit.CheckStr(ENTRY_RESULTS[I], Attempt(Model, ENTRIES[I]),
      'entry ' + IntToStr(I));
    if ENTRY_DUMPS[I] <> '' then
      TestKit.CheckStr(ENTRY_DUMPS[I],
        Model.ValidateJson(ENTRIES[I]).ToJson, 'json ' + IntToStr(I));
  end;
  TestKit.CheckStr(ENTRY_PRETTY, Model.ValidateJson(ENTRIES[2]).ToJson(2),
    'json with indent');
  TestKit.CheckStr(Plain(ENTRY_SCHEMA), Json.JsonDump(Model.JsonSchema),
    'schema of the model');
end;

function InDaylight(const V: TDataValue): TDataValue;
begin
  if (V.AsTime.Hour < 10) or (V.AsTime.Hour > 16) then
    raise EPyAssertionError.Create('dark');
  Result := V;
end;

function NotNegative(const V: TDataValue): TDataValue;
begin
  if V.AsFloat < 0 then
    raise EPyValueError.Create('negative');
  Result := V;
end;

function Together(const V: TDataValue): TDataValue;
begin
  if V['height'].AsFloat > 5 then
    raise EPyValueError.Create('too high');
  Result := V;
end;

procedure TestTides;
var
  Model: IDataModel;
  I: Integer;
begin
  Model := DataModels.Model('Tide')
    .Field('time', DataModels.TimeType.After(@InDaylight))
    .Field('height', DataModels.FloatType.After(@NotNegative))
    .Check(@Together);
  for I := 0 to High(TIDES) do
    TestKit.CheckStr(TIDE_RESULTS[I], Attempt(Model, TIDES[I]),
      'tide ' + IntToStr(I));
end;

{ the date of a tide table is not written as Python wants it }
function SlashDate(const V: TDataValue): TDataValue;
begin
  if V.Kind = dkDate then
    Exit(V);
  Result := DataModels.DateValue(
    DateTimeX.DateTimeParse(V.AsStr, '%Y/%m/%d').Date);
end;

function TrimText(const V: TDataValue): TDataValue;
begin
  Result := Trim(V.AsStr);
end;

procedure TestRecipes;
const
  NAMES: array[0..4] of string = ('Date ', 'Day', 'Time', 'Pred',
    'High/Low');
var
  LogData, Table: IDataModel;
  Row: TDataValue;
  Raised: string;
begin
  LogData := DataModels.Model('LogData')
    .Field('date', DataModels.DateTimeType)
    .Field('level', DataModels.EnumOf('LevelClass',
      ['DEBUG', 'INFO', 'WARNING', 'ERROR']))
    .Field('module', DataModels.StrType.Pattern('^\w+$'))
    .Field('message', DataModels.StrType);
  Row := LogData.ValidateStrings(['date', 'level', 'module', 'message'],
    ['2016-06-15 17:57:54,715', 'INFO', 'ch10_r10', 'Sample Message One']);
  TestKit.CheckStr('LogData(date=datetime.datetime(2016, 6, 15, 17, 57, ' +
    '54, 715000), level=<LevelClass.INFO: ''INFO''>, module=''ch10_r10'', ' +
    'message=''Sample Message One'')', Row.Repr, 'log entry');
  TestKit.CheckStr('{"date":"2016-06-15T17:57:54.715000","level":"INFO",' +
    '"module":"ch10_r10","message":"Sample Message One"}', Row.ToJson,
    'log entry as json');
  TestKit.CheckStr('INFO', Row['level'].AsStr, 'level');

  Table := DataModels.Model('TideTable')
    .Field('date', DataModels.DateType.Plain(@SlashDate)).Alias('Date ')
    .Field('day', DataModels.StrType.Before(@TrimText)).Alias('Day')
    .Field('time', DataModels.TimeType).Alias('Time')
    .Field('prediction', DataModels.FloatType).Alias('Pred')
    .Field('high_low', DataModels.EnumOf('HighLow', ['H', 'L'],
      ['high', 'low'])).Alias('High/Low');
  Row := Table.ValidateStrings(NAMES,
    ['2024/04/01', ' Mon ', '04:30', '-0.19', 'L']);
  TestKit.CheckStr('TideTable(date=datetime.date(2024, 4, 1), day=''Mon'', ' +
    'time=datetime.time(4, 30), prediction=-0.19, ' +
    'high_low=<HighLow.low: ''L''>)', Row.Repr, 'tide');
  TestKit.CheckInt(4, Row['date'].AsDate.Month, 'month');
  TestKit.CheckInt(30, Row['time'].AsTime.Minute, 'minute');
  TestKit.CheckNear(-0.19, Row['prediction'].AsFloat, 'prediction');
  TestKit.CheckStr('low', Row['high_low'].MemberName, 'member');
  TestKit.CheckStr(Row.Repr, Table.Validate(Row).Repr, 'a checked one');

  Raised := '';
  try
    Row['tide'];
  except
    on E: EPyKeyError do
      Raised := E.Message;
  end;
  TestKit.CheckStr('''tide''', Raised, 'no such field');
  Raised := '';
  try
    Row['day'].AsInt;
  except
    on E: EPyTypeError do
      Raised := E.Message;
  end;
  TestKit.CheckStr('not an int: ''Mon''', Raised, 'another type');
  Raised := '';
  try
    Table.ValidateJson('{"Day":');
  except
    on E: EDataValidationError do
      Raised := E.Errors[0].ErrorType;
  end;
  TestKit.CheckStr('json_invalid', Raised, 'wrong json');
end;

begin
  TestTypes;
  TestEntries;
  TestTides;
  TestRecipes;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
