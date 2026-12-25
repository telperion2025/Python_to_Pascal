unit DataModels;

{ DataModels - checks and converts data from files, forms and web services
  by a model of its fields, after the Python package pydantic (original
  implementation from the behaviour of its version 2.14, units/extras).

    LogData := DataModels.Model('LogData')
      .Field('date', DataModels.DateTimeType)
      .Field('level', DataModels.EnumOf('Level', ['DEBUG', 'INFO']))
      .Field('module', DataModels.StrType.Pattern('^\w+$'))
      .Field('lines', DataModels.IntType.Ge(0), 1);
    Entry := LogData.ValidateJson(Text);
    WriteLn(Entry['module'].AsStr, Entry['lines'].AsInt);

  A type says what a value has to be and how other values are converted:
  the text '12' is an int, too, and '2024-01-02 10:00' a date with a time.
  Types are interfaces, so nothing has to be freed. Validate gives a
  TDataValue with all fields, or raises EDataValidationError, which lists
  everything that is wrong in the words of pydantic.

  Functions of your own check or convert a value: After gets it when it
  has its type, Before as it comes, and Plain takes the place of the type.
  They raise EPyValueError or EPyAssertionError when it does not fit.

  ToJson is model_dump_json, Repr is repr(), and JsonSchema is
  model_json_schema, for example for JsonSchemaX.

  Differences: a model is made by calls and not by a class; a whole number
  as default of a float field becomes a float; whole numbers must fit into
  Int64; keys are texts; messages have no links to the documentation, and
  those about wrong JSON are of the unit Json; ToJson writes floats as
  Python does (1e-07, not 1e-7); the only setting is
  ForbidExtra; no strict mode, unions other than OptionalOf, or
  timedelta. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, Json, DateTimeX;

type
  TDataKind = (dkMissing, dkNone, dkBool, dkInt, dkFloat, dkStr, dkEnum,
    dkDate, dkTime, dkDateTime, dkList, dkDict, dkModel);

  TDataValue = record
  private
    FKind: TDataKind;
    FInt: Int64;
    FFloat: Double;
    { the text; the value of an enum member }
    FText: string;
    { the name of an enum or a model, and of the member }
    FTypeName, FMember: string;
    FWhen: TDateTimeRec;
    FKeys: TStringArray;
    FItems: array of TDataValue;
    function GetField(const Name: string): TDataValue;
    function GetCount: Integer;
    procedure Need(Ok: Boolean; const What: string);
  public
    property Kind: TDataKind read FKind;
    { a field of a model or the value of a key; KeyError without it }
    property Fields[const Name: string]: TDataValue read GetField; default;
    function Has(const Name: string): Boolean;
    { items of a list; keys and values of a dict or a model }
    property Count: Integer read GetCount;
    function Item(Index: Integer): TDataValue;
    function Key(Index: Integer): string;
    { TypeError when it is something else }
    function AsBool: Boolean;
    function AsInt: Int64;
    function AsFloat: Double;
    { also the value of an enum }
    function AsStr: string;
    function AsDate: TDateRec;
    function AsTime: TTimeRec;
    function AsDateTime: TDateTimeRec;
    function IsNone: Boolean;
    { the name of the member of an enum, or of a model }
    function MemberName: string;
    function TypeName: string;
    { repr() }
    function Repr: string;
    { json: dates as ISO texts. Indent -1: in one line }
    function ToJson(Indent: Integer = -1): string;
    function ToJsonValue: TJsonValue;
  end;
  TDataValues = array of TDataValue;

  { one thing that is wrong }
  TDataError = record
    { such as int_parsing }
    ErrorType: string;
    Message: string;
    { the way to the value: names and numbers }
    Location: TStringArray;
    Input: TDataValue;
  end;
  TDataErrors = array of TDataError;

  { ValidationError; Message is the text that Python shows }
  EDataValidationError = class(Exception)
  public
    Errors: TDataErrors;
    Title: string;
    constructor CreateErrors(const ATitle: string;
      const AErrors: TDataErrors);
  end;

  TDataFunc = function(const Value: TDataValue): TDataValue;

  IDataType = interface
    ['{5B1C5A42-6B1E-4D0E-9C57-3C6E1D1B7A01}']
    { limits of numbers; the largest and smallest value are Le and Ge }
    function Gt(const Limit: TDataValue): IDataType;
    function Ge(const Limit: TDataValue): IDataType;
    function Lt(const Limit: TDataValue): IDataType;
    function Le(const Limit: TDataValue): IDataType;
    function MultipleOf(const Step: TDataValue): IDataType;
    { of a text, a list or a dict }
    function MinLength(Limit: Integer): IDataType;
    function MaxLength(Limit: Integer): IDataType;
    { found anywhere in a text }
    function Pattern(const Expression: string): IDataType;
    { functions; several are called one after the other }
    function Before(Func: TDataFunc): IDataType;
    function After(Func: TDataFunc): IDataType;
    function Plain(Func: TDataFunc): IDataType;
    { EDataValidationError when it does not fit }
    function Validate(const Value: TDataValue): TDataValue;
    function ValidateJson(const Text: string): TDataValue;
    { json schema of the type }
    function JsonSchema: TJsonValue;
    function Implementor: TObject;
  end;

  IDataModel = interface(IDataType)
    ['{5B1C5A42-6B1E-4D0E-9C57-3C6E1D1B7A02}']
    function Field(const Name: string; const Kind: IDataType): IDataModel;
      overload;
    { a field that may be missing }
    function Field(const Name: string; const Kind: IDataType;
      const Default: TDataValue): IDataModel; overload;
    { these belong to the last field: the name in the data
      (validation_alias), the description and the title in the schema }
    function Alias(const Name: string): IDataModel;
    function Describe(const Text: string): IDataModel;
    function Titled(const Text: string): IDataModel;
    { names that are no fields are wrong (extra='forbid') }
    function ForbidExtra: IDataModel;
    { model_validator(mode='after'): checks the fields together }
    function Check(Func: TDataFunc): IDataModel;
    { a row of a file: names and values }
    function ValidateStrings(const Names, Values: array of string):
      TDataValue;
  end;

operator := (V: Int64): TDataValue;
operator := (V: Double): TDataValue;
operator := (V: Boolean): TDataValue;
operator := (const V: string): TDataValue;
operator := (const V: TJsonValue): TDataValue;

{ values }
function None: TDataValue;
function ListValue(const Items: array of TDataValue): TDataValue;
{ key, value, key, value... }
function DictValue(const KeysAndValues: array of TDataValue): TDataValue;
function DateValue(const D: TDateRec): TDataValue;
function TimeValue(const T: TTimeRec): TDataValue;
function DateTimeValue(const D: TDateTimeRec): TDataValue;
{ two values of the same type: 0, or which is greater }
function CompareValues(const A, B: TDataValue): Integer;

{ types }
function StrType: IDataType;
function IntType: IDataType;
function FloatType: IDataType;
function BoolType: IDataType;
function DateType: IDataType;
function TimeType: IDataType;
function DateTimeType: IDataType;
{ any value, without a check }
function AnyType: IDataType;
{ StrEnum: Names are the members, when they differ from their values }
function EnumOf(const Name: string; const Values: array of string):
  IDataType;
function EnumOf(const Name: string; const Values, Names: array of string):
  IDataType;
{ Literal['a', 'b'] }
function LiteralOf(const Values: array of string): IDataType;
function ListOf(const Item: IDataType): IDataType;
{ dict[str, ...] }
function DictOf(const Item: IDataType): IDataType;
{ Optional[...]: also None }
function OptionalOf(const Item: IDataType): IDataType;
function Model(const Name: string): IDataModel;

implementation

uses
  Math, PyArgs, PyErrors, Re;

type
  TTypeKind = (tkAny, tkStr, tkInt, tkFloat, tkBool, tkDate, tkTime,
    tkDateTime, tkEnum, tkLiteral, tkList, tkDict, tkOptional, tkModel);

  TDataFuncs = array of TDataFunc;

  TDataType = class(TInterfacedObject, IDataType)
  private
    FKind: TTypeKind;
    FName: string;
    FItem: IDataType;
    FValues, FNames: TStringArray;
    FGt, FGe, FLt, FLe, FStep: TDataValue;
    FMin, FMax: Integer;
    FPattern: string;
    FCompiled: TRePattern;
    FBefore, FAfter: TDataFuncs;
    FPlain: TDataFunc;
    function Convert(const V: TDataValue; const Loc: TStringArray;
      var Errors: TDataErrors; out R: TDataValue): Boolean; virtual;
    function CheckNumber(const V: TDataValue; const Loc: TStringArray;
      var Errors: TDataErrors; const Input: TDataValue): Boolean;
    function CheckLength(Count: Integer; const What, Things: string;
      const Loc: TStringArray; var Errors: TDataErrors;
      const Input: TDataValue): Boolean;
    function Run(const V: TDataValue; const Loc: TStringArray;
      var Errors: TDataErrors; out R: TDataValue): Boolean;
    { the schema without title and default; adds to Defs }
    function Schema(var Defs: TJsonValue): TJsonValue; virtual;
    function Title: string; virtual;
    { a default value: a whole number for a float is made a float }
    function Settle(const V: TDataValue): TDataValue;
  public
    constructor Create(AKind: TTypeKind);
    function Gt(const Limit: TDataValue): IDataType;
    function Ge(const Limit: TDataValue): IDataType;
    function Lt(const Limit: TDataValue): IDataType;
    function Le(const Limit: TDataValue): IDataType;
    function MultipleOf(const Step: TDataValue): IDataType;
    function MinLength(Limit: Integer): IDataType;
    function MaxLength(Limit: Integer): IDataType;
    function Pattern(const Expression: string): IDataType;
    function Before(Func: TDataFunc): IDataType;
    function After(Func: TDataFunc): IDataType;
    function Plain(Func: TDataFunc): IDataType;
    function Validate(const Value: TDataValue): TDataValue;
    function ValidateJson(const Text: string): TDataValue;
    function JsonSchema: TJsonValue;
    function Implementor: TObject;
  end;

  TModelField = record
    Name, Alias, Title, Description: string;
    Kind: IDataType;
    HasDefault: Boolean;
    Default: TDataValue;
  end;

  TDataModel = class(TDataType, IDataModel)
  private
    FFields: array of TModelField;
    FForbid: Boolean;
    FChecks: TDataFuncs;
    function Convert(const V: TDataValue; const Loc: TStringArray;
      var Errors: TDataErrors; out R: TDataValue): Boolean; override;
    function Schema(var Defs: TJsonValue): TJsonValue; override;
    function OwnSchema(var Defs: TJsonValue): TJsonValue;
  public
    function Field(const Name: string; const Kind: IDataType): IDataModel;
      overload;
    function Field(const Name: string; const Kind: IDataType;
      const Default: TDataValue): IDataModel; overload;
    function Alias(const Name: string): IDataModel;
    function Describe(const Text: string): IDataModel;
    function Titled(const Text: string): IDataModel;
    function ForbidExtra: IDataModel;
    function Check(Func: TDataFunc): IDataModel;
    function ValidateStrings(const Names, Values: array of string):
      TDataValue;
  end;

function Inside(const T: IDataType): TDataType;
begin
  { behind each interface there is one of the classes of this unit }
  Result := T.Implementor as TDataType;
end;

{ ---- values ---- }

function MakeValue(Kind: TDataKind): TDataValue;
begin
  Result := Default(TDataValue);
  Result.FKind := Kind;
end;

operator := (V: Int64): TDataValue;
begin
  Result := MakeValue(dkInt);
  Result.FInt := V;
end;

operator := (V: Double): TDataValue;
begin
  Result := MakeValue(dkFloat);
  Result.FFloat := V;
end;

operator := (V: Boolean): TDataValue;
begin
  Result := MakeValue(dkBool);
  { as in Python, a truth value is a number, too }
  Result.FInt := Ord(V);
end;

operator := (const V: string): TDataValue;
begin
  Result := MakeValue(dkStr);
  Result.FText := V;
end;

procedure PutKey(var D: TDataValue; const Key: string;
  const V: TDataValue);
var
  I: Integer;
begin
  { a key that is there gets the new value and keeps its place }
  for I := 0 to High(D.FKeys) do
    if D.FKeys[I] = Key then
    begin
      D.FItems[I] := V;
      Exit;
    end;
  I := Length(D.FKeys);
  SetLength(D.FKeys, I + 1);
  SetLength(D.FItems, I + 1);
  D.FKeys[I] := Key;
  D.FItems[I] := V;
end;

operator := (const V: TJsonValue): TDataValue;
var
  I: Integer;
begin
  Result := None;
  case V.Kind of
    jkNull: ;
    jkBool: Result := V.BoolValue;
    jkNumber:
      { 1 stays a whole number, 1.0 a float }
      if V.IsInt then
        Result := V.IntValue
      else
        Result := V.NumberValue;
    jkString: Result := V.StringValue;
    jkArray:
      begin
        Result := MakeValue(dkList);
        SetLength(Result.FItems, Length(V.Items));
        for I := 0 to High(V.Items) do
          Result.FItems[I] := V.Items[I];
      end;
    jkObject:
      begin
        Result := MakeValue(dkDict);
        for I := 0 to High(V.Keys) do
          PutKey(Result, V.Keys[I], V.Values[I]);
      end;
  end;
end;

function None: TDataValue;
begin
  Result := MakeValue(dkNone);
end;

function ListValue(const Items: array of TDataValue): TDataValue;
var
  I: Integer;
begin
  Result := MakeValue(dkList);
  SetLength(Result.FItems, Length(Items));
  for I := 0 to High(Items) do
    Result.FItems[I] := Items[I];
end;

function DictValue(const KeysAndValues: array of TDataValue): TDataValue;
var
  I: Integer;
begin
  if Odd(Length(KeysAndValues)) then
    raise EPyValueError.Create('DictValue needs a value for each key');
  Result := MakeValue(dkDict);
  for I := 0 to Length(KeysAndValues) div 2 - 1 do
    { only texts can be keys }
    PutKey(Result, KeysAndValues[2 * I].AsStr, KeysAndValues[2 * I + 1]);
end;

function DateValue(const D: TDateRec): TDataValue;
begin
  Result := MakeValue(dkDate);
  { a date uses the first half of the same record }
  Result.FWhen.Date := D;
end;

function TimeValue(const T: TTimeRec): TDataValue;
begin
  Result := MakeValue(dkTime);
  Result.FWhen.Time := T;
end;

function DateTimeValue(const D: TDateTimeRec): TDataValue;
begin
  Result := MakeValue(dkDateTime);
  Result.FWhen := D;
end;

function CompareValues(const A, B: TDataValue): Integer;
var
  FA, FB: Double;
  D: TTimedelta;
begin
  { whole numbers exactly, without a float }
  if (A.FKind in [dkInt, dkBool]) and (B.FKind in [dkInt, dkBool]) then
    Exit(Ord(A.FInt > B.FInt) - Ord(A.FInt < B.FInt));
  if (A.FKind in [dkInt, dkBool, dkFloat]) and
    (B.FKind in [dkInt, dkBool, dkFloat]) then
  begin
    { as soon as one is a float, both are }
    FA := A.AsFloat;
    FB := B.AsFloat;
    { with NaN no comparison is true, so the result is 0 }
    Exit(Ord(FA > FB) - Ord(FA < FB));
  end;
  { an enum counts as its text }
  if (A.FKind in [dkStr, dkEnum]) and (B.FKind in [dkStr, dkEnum]) then
    Exit(CompareStr(A.FText, B.FText));
  { a text and a number, for example, have no order }
  if A.FKind <> B.FKind then
    raise EPyTypeError.Create('values of different types');
  case A.FKind of
    dkNone:
      Result := 0;
    dkDate:
      { the number of the day since the year 1 }
      Result := DateTimeX.DateOrdinal(A.FWhen.Date) -
        DateTimeX.DateOrdinal(B.FWhen.Date);
    dkTime:
      begin
        { the same moment in two time zones is equal }
        FA := DateTimeX.TimeToMicroseconds(A.FWhen.Time) -
          A.FWhen.OffsetSeconds * 1e6;
        FB := DateTimeX.TimeToMicroseconds(B.FWhen.Time) -
          B.FWhen.OffsetSeconds * 1e6;
        Result := Ord(FA > FB) - Ord(FA < FB);
      end;
    dkDateTime:
      begin
        D := DateTimeX.DateTimeDiff(A.FWhen, B.FWhen);
        { the difference against an empty one }
        Result := DateTimeX.TimedeltaCompare(D, DateTimeX.TimedeltaMake);
      end;
  else
    raise EPyTypeError.Create('these values have no order');
  end;
end;

procedure TDataValue.Need(Ok: Boolean; const What: string);
begin
  if not Ok then
    raise EPyTypeError.Create('not ' + What + ': ' + Repr);
end;

function TDataValue.GetField(const Name: string): TDataValue;
var
  I: Integer;
begin
  Need(FKind in [dkDict, dkModel], 'a dict or a model');
  for I := 0 to High(FKeys) do
    if FKeys[I] = Name then
      Exit(FItems[I]);
  raise EPyKeyError.Create('''' + Name + '''');
end;

function TDataValue.Has(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FKeys) do
    if FKeys[I] = Name then
      Exit(True);
  Result := False;
end;

function TDataValue.GetCount: Integer;
begin
  Result := Length(FItems);
end;

function TDataValue.Item(Index: Integer): TDataValue;
begin
  if (Index < 0) or (Index > High(FItems)) then
    raise EPyIndexError.Create('list index out of range');
  Result := FItems[Index];
end;

function TDataValue.Key(Index: Integer): string;
begin
  if (Index < 0) or (Index > High(FKeys)) then
    raise EPyIndexError.Create('list index out of range');
  Result := FKeys[Index];
end;

function TDataValue.AsBool: Boolean;
begin
  Need(FKind = dkBool, 'a bool');
  Result := FInt <> 0;
end;

function TDataValue.AsInt: Int64;
begin
  Need(FKind in [dkInt, dkBool], 'an int');
  Result := FInt;
end;

function TDataValue.AsFloat: Double;
begin
  Need(FKind in [dkInt, dkBool, dkFloat], 'a float');
  { a whole number is fine for a float }
  if FKind = dkFloat then
    Result := FFloat
  else
    Result := FInt;
end;

function TDataValue.AsStr: string;
begin
  Need(FKind in [dkStr, dkEnum], 'a str');
  Result := FText;
end;

function TDataValue.AsDate: TDateRec;
begin
  Need(FKind in [dkDate, dkDateTime], 'a date');
  Result := FWhen.Date;
end;

function TDataValue.AsTime: TTimeRec;
begin
  Need(FKind in [dkTime, dkDateTime], 'a time');
  Result := FWhen.Time;
end;

function TDataValue.AsDateTime: TDateTimeRec;
begin
  Need(FKind in [dkDate, dkDateTime], 'a datetime');
  Result := FWhen;
end;

function TDataValue.IsNone: Boolean;
begin
  { missing is what was never set }
  Result := FKind in [dkNone, dkMissing];
end;

function TDataValue.MemberName: string;
begin
  Result := FMember;
end;

function TDataValue.TypeName: string;
begin
  Result := FTypeName;
end;

function TextRepr(const S: string): string;
begin
  Result := PyArgs.PyRepr(PyArgs.PyFromJson(Json.JsonString(S)));
end;

function TDataValue.Repr: string;
var
  I: Integer;

  function Zone: string;
  begin
    Result := '';
    if FWhen.HasTz then
      Result := ', tzinfo=TzInfo(' + IntToStr(FWhen.OffsetSeconds) + ')';
  end;

  function Clock: string;
  begin
    Result := Format('%d, %d', [FWhen.Time.Hour, FWhen.Time.Minute]);
    { seconds are left out when they and all behind them are 0, as in Python }
    if (FWhen.Time.Second <> 0) or (FWhen.Time.Microsecond <> 0) then
      Result := Result + ', ' + IntToStr(FWhen.Time.Second);
    if FWhen.Time.Microsecond <> 0 then
      Result := Result + ', ' + IntToStr(FWhen.Time.Microsecond);
  end;

begin
  Result := '';
  case FKind of
    dkMissing: Result := '<missing>';
    dkNone: Result := 'None';
    dkBool:
      if FInt <> 0 then
        Result := 'True'
      else
        Result := 'False';
    dkInt: Result := IntToStr(FInt);
    dkFloat: Result := Json.PythonFloatRepr(FFloat);
    dkStr: Result := TextRepr(FText);
    { such as Color.RED with its value }
    dkEnum: Result := '<' + FTypeName + '.' + FMember + ': ' +
      TextRepr(FText) + '>';
    dkDate: Result := Format('datetime.date(%d, %d, %d)',
      [FWhen.Date.Year, FWhen.Date.Month, FWhen.Date.Day]);
    dkTime: Result := 'datetime.time(' + Clock + Zone + ')';
    dkDateTime: Result := Format('datetime.datetime(%d, %d, %d, ',
      [FWhen.Date.Year, FWhen.Date.Month, FWhen.Date.Day]) + Clock + Zone +
      ')';
    dkList, dkDict, dkModel:
      begin
        { the items first, the brackets of each kind after that }
        for I := 0 to High(FItems) do
        begin
          if I > 0 then
            Result := Result + ', ';
          if FKind = dkDict then
            Result := Result + TextRepr(FKeys[I]) + ': '
          else if FKind = dkModel then
            Result := Result + FKeys[I] + '=';
          Result := Result + FItems[I].Repr;
        end;
        case FKind of
          dkList: Result := '[' + Result + ']';
          dkDict: Result := '{' + Result + '}';
        else
          Result := FTypeName + '(' + Result + ')';
        end;
      end;
  end;
end;

function ZoneText(const W: TDateTimeRec): string;
var
  Minutes: Integer;
begin
  Result := '';
  if not W.HasTz then
    Exit;
  { UTC has the short form }
  if W.OffsetSeconds = 0 then
    Exit('Z');
  { the minutes without a sign, which is added below }
  Minutes := Abs(W.OffsetSeconds) div 60;
  Result := Format('%.2d:%.2d', [Minutes div 60, Minutes mod 60]);
  if W.OffsetSeconds < 0 then
    Result := '-' + Result
  else
    Result := '+' + Result;
end;

function TDataValue.ToJsonValue: TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonNull;
  { all kinds without a case of their own are null }
  case FKind of
    dkBool: Result := Json.JsonBool(FInt <> 0);
    dkInt: Result := Json.JsonInt(FInt);
    dkFloat:
      { JSON has no NaN and no infinity; pydantic writes null, too }
      if not IsNan(FFloat) and not IsInfinite(FFloat) then
        Result := Json.JsonNumber(FFloat);
    dkStr, dkEnum: Result := Json.JsonString(FText);
    dkDate:
      Result := Json.JsonString(DateTimeX.DateIsoFormat(FWhen.Date));
    dkTime:
      Result := Json.JsonString(DateTimeX.TimeIsoFormat(FWhen.Time) +
        { dates and times go as text in the ISO form }
        ZoneText(FWhen));
    dkDateTime:
      Result := Json.JsonString(DateTimeX.DateIsoFormat(FWhen.Date) + 'T' +
        DateTimeX.TimeIsoFormat(FWhen.Time) + ZoneText(FWhen));
    dkList:
      begin
        Result := Json.JsonArray([]);
        SetLength(Result.Items, Length(FItems));
        for I := 0 to High(FItems) do
          Result.Items[I] := FItems[I].ToJsonValue;
      end;
    dkDict, dkModel:
      begin
        Result := Json.JsonObject(nil, []);
        { the keys keep their order }
        Result.Keys := Copy(FKeys);
        SetLength(Result.Values, Length(FItems));
        for I := 0 to High(FItems) do
          Result.Values[I] := FItems[I].ToJsonValue;
      end;
  end;
end;

function TDataValue.ToJson(Indent: Integer): string;
begin
  { a negative indent is one line without blanks }
  Result := Json.JsonDump(ToJsonValue, Indent, Indent < 0, False);
end;

{ ---- errors ---- }

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

{ a long text without its middle, as wide as in pydantic, in bytes }
function Shorten(const S: string): string;
var
  First, Last: Integer;
begin
  { up to 50 bytes the text is whole }
  if Length(S) <= 50 then
    Exit(S);
  First := 25;
  { a cut never goes through a character of UTF-8 }
  while Ord(S[First + 1]) and $C0 = $80 do
    Dec(First);
  Last := Length(S) - 23;
  while Ord(S[Last]) and $C0 = $80 do
    Inc(Last);
  Result := Copy(S, 1, First) + '...' + Copy(S, Last, MaxInt);
end;

function PyTypeName(const V: TDataValue): string;
begin
  case V.Kind of
    dkNone, dkMissing: Result := 'NoneType';
    dkBool: Result := 'bool';
    dkInt: Result := 'int';
    dkFloat: Result := 'float';
    dkStr: Result := 'str';
    dkDate: Result := 'date';
    dkTime: Result := 'time';
    dkDateTime: Result := 'datetime';
    dkList: Result := 'list';
    dkDict: Result := 'dict';
  else
    { an enum or a model has a name of its own }
    Result := V.TypeName;
  end;
end;

constructor EDataValidationError.CreateErrors(const ATitle: string;
  const AErrors: TDataErrors);
var
  I, J: Integer;
  Text, Input: string;
begin
  Text := IntToStr(Length(AErrors)) + ' validation error';
  if Length(AErrors) <> 1 then
    Text := Text + 's';
  Text := Text + ' for ' + ATitle;
  for I := 0 to High(AErrors) do
  begin
    Text := Text + #10;
    for J := 0 to High(AErrors[I].Location) do
    { the way to the value, with dots }
    begin
      if J > 0 then
        Text := Text + '.';
      Text := Text + AErrors[I].Location[J];
    end;
    if AErrors[I].Location <> nil then
      Text := Text + #10;
    { the input as Python writes it, shortened }
    Input := Shorten(AErrors[I].Input.Repr);
    Text := Text + '  ' + AErrors[I].Message + ' [type=' +
      AErrors[I].ErrorType + ', input_value=' + Input + ', input_type=' +
      PyTypeName(AErrors[I].Input) + ']';
  end;
  inherited Create(Text);
  Title := ATitle;
  Errors := AErrors;
end;

function Fail(var Errors: TDataErrors; const Loc: TStringArray;
  const ErrorType, Message: string; const Input: TDataValue): Boolean;
var
  N: Integer;
begin
  N := Length(Errors);
  SetLength(Errors, N + 1);
  Errors[N].ErrorType := ErrorType;
  Errors[N].Message := Message;
  Errors[N].Location := Loc;
  Errors[N].Input := Input;
  { False, so that a check can end with this call }
  Result := False;
end;

function Deeper(const Loc: TStringArray; const Step: string): TStringArray;
begin
  { a copy, for several errors share the start of the way }
  Result := Copy(Loc);
  SetLength(Result, Length(Loc) + 1);
  Result[High(Result)] := Step;
end;

{ ---- conversion of texts ---- }

function CleanNumber(const S: string; out Digits: string): Boolean;
var
  I: Integer;
begin
  Digits := '';
  Result := False;
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Digits := Digits + S[I]
    { an underscore only between digits }
    else if (I = 1) or (I = Length(S)) or not (S[I - 1] in ['0'..'9']) or
      not (S[I + 1] in ['0'..'9']) then
      Exit;
  Result := True;
end;

function TextToInt(const S: string; out V: Int64): Boolean;
var
  Digits: string;
  I, Code: Integer;
begin
  V := 0;
  { the point is looked for in the text as it came }
  I := Pos('.', S);
  Result := CleanNumber(Trim(S), Digits) and
    { no underscores behind the point }
    ((I = 0) or (Pos('_', S, I) = 0));
  if not Result then
    Exit;
  I := Pos('.', Digits);
  { 12.00 is taken as 12, but 12.50 and "12." are no whole numbers }
  if I > 1 then
  begin
    for Code := I + 1 to Length(Digits) do
      if Digits[Code] <> '0' then
        Exit(False);
    if I = Length(Digits) then
      Exit(False);
    SetLength(Digits, I - 1);
  end;
  I := 1;
  if (Digits <> '') and (Digits[1] in ['+', '-']) then
    I := 2;
  { at least one digit }
  Result := I <= Length(Digits);
  for Code := I to Length(Digits) do
    if not (Digits[Code] in ['0'..'9']) then
      Result := False;
  if not Result then
    Exit;
  { Val takes a leading zero as decimal, too }
  Val(Digits, V, Code);
  { a number too large for 64 bits fails here }
  Result := Code = 0;
end;

function TextToFloat(const S: string; out V: Double): Boolean;
var
  Digits: string;
  I, N: Integer;
begin
  V := 0;
  Result := CleanNumber(Trim(S), Digits);
  if not Result then
    Exit;
  Digits := LowerCase(Digits);
  I := 1;
  if (Digits <> '') and (Digits[1] in ['+', '-']) then
    I := 2;
  { the words that Python knows, in any case }
  case Copy(Digits, I, MaxInt) of
    'inf', 'infinity':
      begin
        V := Infinity;
        if Digits[1] = '-' then
          V := NegInfinity;
        Exit;
      end;
    'nan':
      begin
        V := NaN;
        Exit;
      end;
  end;
  Result := False;
  { N counts the digits before and after the point }
  N := 0;
  while (I <= Length(Digits)) and (Digits[I] in ['0'..'9']) do
  begin
    Inc(I);
    Inc(N);
  end;
  if (I <= Length(Digits)) and (Digits[I] = '.') then
  begin
    Inc(I);
    while (I <= Length(Digits)) and (Digits[I] in ['0'..'9']) do
    begin
      Inc(I);
      Inc(N);
    end;
  end;
  { a point alone is no number }
  if N = 0 then
    Exit;
  if (I <= Length(Digits)) and (Digits[I] = 'e') then
  begin
    Inc(I);
    if (I <= Length(Digits)) and (Digits[I] in ['+', '-']) then
      Inc(I);
    N := I;
    while (I <= Length(Digits)) and (Digits[I] in ['0'..'9']) do
      Inc(I);
    { an exponent needs digits }
    if I = N then
      Exit;
  end;
  { something is left that does not belong to a number }
  if I <= Length(Digits) then
    Exit;
  { the form is checked, so this reads it exactly }
  V := Json.PythonFloatParse(Digits);
  Result := True;
end;

const
  TOO_SHORT = 'input is too short';
  EXTRA = 'unexpected extra characters at the end of the input';

{ two digits at P within Lo..Hi, else what is wrong }
function TwoDigits(const S: string; P, Lo, Hi: Integer;
  const What, Range: string; out V: Integer): string;
{ the texts are those of pydantic }
begin
  V := 0;
  if (P + 1 > Length(S)) or not (S[P] in ['0'..'9']) or
    not (S[P + 1] in ['0'..'9']) then
    Exit('invalid character in ' + What);
  V := StrToInt(Copy(S, P, 2));
  if (V < Lo) or (V > Hi) then
    Exit(What + ' value is outside expected range' + Range);
  Result := '';
end;

{ YYYY-MM-DD at the start of S; '' or what is wrong }
function ReadDate(const S: string; out D: TDateRec): string;
var
  I: Integer;
begin
  D := Default(TDateRec);
  if Length(S) < 10 then
    Exit(TOO_SHORT);
  for I := 1 to 4 do
    if not (S[I] in ['0'..'9']) then
      Exit('invalid character in year');
  D.Year := StrToInt(Copy(S, 1, 4));
  if S[5] <> '-' then
    Exit('invalid date separator, expected `-`');
  Result := TwoDigits(S, 6, 1, 12, 'month', ' of 1-12', D.Month);
  if Result <> '' then
    Exit;
  if S[8] <> '-' then
    Exit('invalid date separator, expected `-`');
  { 29 February only in leap years; year 0 is no real year, so the check takes
    1 }
  Result := TwoDigits(S, 9, 1, DateTimeX.DaysInMonth(Max(D.Year, 1),
    D.Month), 'day', '', D.Day);
end;

{ HH:MM[:SS[.ffffff]][zone] from P on }
function ReadTime(const S: string; P: Integer; out W: TDateTimeRec): string;
var
  Scale, Sign, H, M: Integer;
begin
  W := Default(TDateTimeRec);
  if Length(S) - P + 1 < 5 then
    Exit(TOO_SHORT);
  Result := TwoDigits(S, P, 0, 23, 'hour', ' of 0-23', W.Time.Hour);
  if Result <> '' then
    Exit;
  if S[P + 2] <> ':' then
    Exit('invalid time separator, expected `:`');
  Result := TwoDigits(S, P + 3, 0, 59, 'minute', ' of 0-59', W.Time.Minute);
  if Result <> '' then
    Exit;
  Inc(P, 5);
  { the seconds can be left out }
  if (P <= Length(S)) and (S[P] = ':') then
  begin
    Result := TwoDigits(S, P + 1, 0, 59, 'second', ' of 0-59',
      W.Time.Second);
    if Result <> '' then
      Exit;
    Inc(P, 3);
    if (P <= Length(S)) and (S[P] in ['.', ',']) then
    begin
      Inc(P);
      { the first digit is worth 100,000 microseconds, each further one a
        tenth of that }
      Scale := 100000;
      if (P > Length(S)) or not (S[P] in ['0'..'9']) then
        Exit('second fraction digits missing after `.`');
      while (P <= Length(S)) and (S[P] in ['0'..'9']) do
      begin
        W.Time.Microsecond := W.Time.Microsecond +
          Scale * (Ord(S[P]) - Ord('0'));
        Scale := Scale div 10;
        Inc(P);
      end;
    end;
  end;
  { without a zone }
  if P > Length(S) then
    Exit;
  if S[P] in ['Z', 'z'] then
  begin
    W.HasTz := True;
    Inc(P);
  end
  else if S[P] in ['+', '-'] then
  begin
    Sign := 1;
    if S[P] = '-' then
      Sign := -1;
    { the values are checked below, for they have messages of their own }
    if TwoDigits(S, P + 1, 0, 99, '', '', H) <> '' then
      Exit('invalid timezone hour');
    if H > 23 then
      Exit('timezone offset must be less than 24 hours');
    Inc(P, 3);
    { +01:00 and +0100 are both fine }
    if (P <= Length(S)) and (S[P] = ':') then
      Inc(P);
    if TwoDigits(S, P, 0, 99, '', '', M) <> '' then
      Exit('invalid timezone minute');
    if M > 59 then
      Exit('timezone minute value is outside expected range of 0-59');
    Inc(P, 2);
    W.HasTz := True;
    W.OffsetSeconds := Sign * (H * 3600 + M * 60);
  end
  else
    Exit('invalid timezone sign');
  if P <= Length(S) then
    Result := EXTRA;
end;

function ReadDateTime(const S: string; out W: TDateTimeRec): string;
var
  D: TDateRec;
begin
  W := Default(TDateTimeRec);
  Result := ReadDate(S, D);
  if Result <> '' then
    Exit;
  if (Length(S) > 10) and not (S[11] in ['T', 't', '_', ' ']) then
    Exit('invalid datetime separator, expected `T`, `t`, `_` or space');
  { the time starts behind the separator }
  Result := ReadTime(S, 12, W);
  W.Date := D;
end;

{ seconds, or milliseconds when there are very many, since 1970 }
function FromNumber(Seconds: Double): TDateTimeRec;
begin
  { 2e10 seconds would be after the year 2600, so it must be milliseconds }
  if Abs(Seconds) > 2e10 then
    Seconds := Seconds / 1000;
  Result := DateTimeX.DateTimeUtcFromTimestamp(Seconds);
  Result.HasTz := True;
end;

{ ---- TDataType ---- }

constructor TDataType.Create(AKind: TTypeKind);
begin
  inherited Create;
  FKind := AKind;
  { -1: no limit }
  FMin := -1;
  FMax := -1;
end;

function TDataType.Implementor: TObject;
begin
  Result := Self;
end;

function TDataType.Gt(const Limit: TDataValue): IDataType;
begin
  { each of these changes the type and gives it back, so calls can be chained
    }
  FGt := Limit;
  Result := Self;
end;

function TDataType.Ge(const Limit: TDataValue): IDataType;
begin
  FGe := Limit;
  Result := Self;
end;

function TDataType.Lt(const Limit: TDataValue): IDataType;
begin
  FLt := Limit;
  Result := Self;
end;

function TDataType.Le(const Limit: TDataValue): IDataType;
begin
  FLe := Limit;
  Result := Self;
end;

function TDataType.MultipleOf(const Step: TDataValue): IDataType;
begin
  FStep := Step;
  Result := Self;
end;

function TDataType.MinLength(Limit: Integer): IDataType;
begin
  FMin := Limit;
  Result := Self;
end;

function TDataType.MaxLength(Limit: Integer): IDataType;
begin
  FMax := Limit;
  Result := Self;
end;

function TDataType.Pattern(const Expression: string): IDataType;
begin
  Result := Self;
  { belongs to the cache of Re, which never frees it }
  FCompiled := Re.ReCompile(Expression);
  FPattern := Expression;
end;

procedure AddFunc(var List: TDataFuncs; Func: TDataFunc);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Func;
end;

function TDataType.Before(Func: TDataFunc): IDataType;
begin
  AddFunc(FBefore, Func);
  Result := Self;
end;

function TDataType.After(Func: TDataFunc): IDataType;
begin
  AddFunc(FAfter, Func);
  Result := Self;
end;

function TDataType.Plain(Func: TDataFunc): IDataType;
begin
  FPlain := Func;
  Result := Self;
end;

function TDataType.CheckNumber(const V: TDataValue;
  const Loc: TStringArray; var Errors: TDataErrors;
  const Input: TDataValue): Boolean;
var
  Rest: Double;
begin
  if FStep.Kind <> dkMissing then
  begin
    if (V.Kind = dkInt) and (FStep.Kind = dkInt) then
      { exact for whole numbers }
      Rest := V.AsInt mod FStep.AsInt
    else
    begin
      { floats have small errors, so the rest may be a little more than 0 or
        less than a whole step }
      Rest := Math.FMod(V.AsFloat, FStep.AsFloat);
      { as near as the numbers can be }
      if (Abs(Rest) < Abs(V.AsFloat) / 1e9) or
        (Abs(Abs(Rest) - Abs(FStep.AsFloat)) < Abs(V.AsFloat) / 1e9) then
        Rest := 0;
    end;
    if Rest <> 0 then
      Exit(Fail(Errors, Loc, 'multiple_of',
        'Input should be a multiple of ' + FStep.Repr, Input));
  end;
  { written with NOT and in this order as in pydantic }
  if (FLe.Kind <> dkMissing) and not (CompareValues(V, FLe) <= 0) then
    Exit(Fail(Errors, Loc, 'less_than_equal',
      'Input should be less than or equal to ' + FLe.Repr, Input));
  if (FLt.Kind <> dkMissing) and not (CompareValues(V, FLt) < 0) then
    Exit(Fail(Errors, Loc, 'less_than',
      'Input should be less than ' + FLt.Repr, Input));
  if (FGe.Kind <> dkMissing) and not (CompareValues(V, FGe) >= 0) then
    Exit(Fail(Errors, Loc, 'greater_than_equal',
      'Input should be greater than or equal to ' + FGe.Repr, Input));
  if (FGt.Kind <> dkMissing) and not (CompareValues(V, FGt) > 0) then
    Exit(Fail(Errors, Loc, 'greater_than',
      'Input should be greater than ' + FGt.Repr, Input));
  Result := True;
end;

function TDataType.CheckLength(Count: Integer; const What, Things: string;
  const Loc: TStringArray; var Errors: TDataErrors;
  const Input: TDataValue): Boolean;

  function Limit(const Kind: string; N: Integer): Boolean;
  var
    Text, Name: string;
  begin
    Text := What + ' should have at ' + Kind + ' ' + IntToStr(N) + ' ' +
      Things;
    if N <> 1 then
      Text := Text + 's';
    Name := 'too_short';
    if Kind = 'most' then
      Name := 'too_long';
    { texts have names of their own for the errors }
    if What = 'String' then
      Name := 'string_' + Name
    else
      Text := Text + ' after validation, not ' + IntToStr(Count);
    Result := Fail(Errors, Loc, Name, Text, Input);
  end;

begin
  { -1 is no limit }
  if (FMin >= 0) and (Count < FMin) then
    Exit(Limit('least', FMin));
  if (FMax >= 0) and (Count > FMax) then
    Exit(Limit('most', FMax));
  Result := True;
end;

function TDataType.Convert(const V: TDataValue; const Loc: TStringArray;
  var Errors: TDataErrors; out R: TDataValue): Boolean;

  function Wrong(const ErrorType, Message: string): Boolean;
  begin
    Result := Fail(Errors, Loc, ErrorType, Message, V);
  end;

  function ToInt: Boolean;
  var
    N: Int64;
  begin
    case V.Kind of
      { True is 1 }
      dkInt, dkBool:
        R := V.AsInt;
      dkFloat:
        begin
          if IsNan(V.AsFloat) or IsInfinite(V.AsFloat) then
            Exit(Wrong('finite_number', 'Input should be a finite number'));
          if Frac(V.AsFloat) <> 0 then
            Exit(Wrong('int_from_float', 'Input should be a valid ' +
              'integer, got a number with a fractional part'));
          { near the limit of 64 bits a float is not exact any more }
          if Abs(V.AsFloat) >= 9.2e18 then
            Exit(Wrong('int_parsing_size',
              'Unable to parse input string as an integer, exceeded ' +
              'maximum size'));
          R := Trunc(V.AsFloat);
        end;
      dkStr, dkEnum:
        begin
          if not TextToInt(V.AsStr, N) then
            Exit(Wrong('int_parsing', 'Input should be a valid integer, ' +
              'unable to parse string as an integer'));
          R := N;
        end;
    else
      Exit(Wrong('int_type', 'Input should be a valid integer'));
    end;
    { the limits count for the converted value, the message shows the input }
    Result := CheckNumber(R, Loc, Errors, V);
  end;

  function ToFloat: Boolean;
  var
    F: Double;
  begin
    case V.Kind of
      dkInt, dkBool, dkFloat:
        R := V.AsFloat;
      dkStr, dkEnum:
        begin
          if not TextToFloat(V.AsStr, F) then
            Exit(Wrong('float_parsing', 'Input should be a valid number, ' +
              'unable to parse string as a number'));
          R := F;
        end;
    else
      Exit(Wrong('float_type', 'Input should be a valid number'));
    end;
    Result := CheckNumber(R, Loc, Errors, V);
  end;

  function ToBool: Boolean;
  var
    Known: Boolean;
  begin
    Result := True;
    Known := False;
    case V.Kind of
      dkBool:
        R := V;
      dkInt, dkFloat:
        begin
          { 0 and 1 are taken as False and True }
          if (V.AsFloat = 0) or (V.AsFloat = 1) then
            R := V.AsFloat = 1
          else if IsNan(V.AsFloat) or IsInfinite(V.AsFloat) or
            (Frac(V.AsFloat) <> 0) then
            Exit(Wrong('bool_type', 'Input should be a valid boolean'))
          else
            { a whole number other than 0 and 1: a different message }
            Known := True;
        end;
      dkStr, dkEnum:
        case LowerCase(V.AsStr) of
          '0', 'off', 'f', 'false', 'n', 'no': R := False;
          '1', 'on', 't', 'true', 'y', 'yes': R := True;
        else
          Known := True;
        end;
    else
      Exit(Wrong('bool_type', 'Input should be a valid boolean'));
    end;
    if Known then
      Result := Wrong('bool_parsing', 'Input should be a valid boolean, ' +
        'unable to interpret input');
  end;

  function ToDateTime: Boolean;
  var
    W: TDateTimeRec;
    D: TDateRec;
    F: Double;
    Text: string;
  begin
    Result := True;
    case V.Kind of
      dkDateTime: R := V;
      dkDate: R := DateTimeValue(V.FWhen);
      dkInt, dkFloat: R := DateTimeValue(FromNumber(V.AsFloat));
      dkStr:
        { first a text in the ISO form }
        if ReadDateTime(V.AsStr, W) = '' then
          R := DateTimeValue(W)
        { then a number as text, without blanks around it }
        else if TextToFloat(V.AsStr, F) and (V.AsStr = Trim(V.AsStr)) then
          R := DateTimeValue(FromNumber(F))
        else
        begin
          { then a date alone, which means midnight }
          Text := ReadDate(V.AsStr, D);
          if (Text = '') and (Length(V.AsStr) > 10) then
            Text := EXTRA;
          if Text <> '' then
            Exit(Wrong('datetime_from_date_parsing',
              'Input should be a valid datetime or date, ' + Text));
          W := Default(TDateTimeRec);
          W.Date := D;
          R := DateTimeValue(W);
        end;
    else
      Exit(Wrong('datetime_type', 'Input should be a valid datetime'));
    end;
  end;

  function ToDate: Boolean;
  var
    W: TDateTimeRec;
    F: Double;
    Text: string;
  begin
    Result := True;
    case V.Kind of
      dkDate:
        begin
          R := V;
          Exit;
        end;
      dkDateTime: W := V.AsDateTime;
      dkInt, dkFloat: W := FromNumber(V.AsFloat);
      dkStr:
        begin
          { a plain date is the usual case }
          if (Length(V.AsStr) = 10) and (ReadDate(V.AsStr, W.Date) = '') then
          begin
            R := DateValue(W.Date);
            Exit;
          end;
          Text := ReadDateTime(V.AsStr, W);
          { then a number of seconds as text }
          if (Text <> '') and TextToFloat(V.AsStr, F) and
            (V.AsStr = Trim(V.AsStr)) then
          begin
            W := FromNumber(F);
            Text := '';
          end;
          if Text <> '' then
            Exit(Wrong('date_from_datetime_parsing',
              'Input should be a valid date or datetime, ' + Text));
        end;
    else
      Exit(Wrong('date_type', 'Input should be a valid date'));
    end;
    { a time other than midnight would be lost }
    if DateTimeX.TimeToMicroseconds(W.Time) <> 0 then
      Exit(Wrong('date_from_datetime_inexact', 'Datetimes provided to ' +
        'dates should have zero time - e.g. be exact dates'));
    R := DateValue(W.Date);
  end;

  function ToTime: Boolean;
  var
    W: TDateTimeRec;
    Text: string;
  begin
    Result := True;
    Text := '';
    case V.Kind of
      dkTime:
        begin
          R := V;
          Exit;
        end;
      dkInt, dkFloat:
        { a time of a day has 0 to 86,399 seconds }
        if V.AsFloat < 0 then
          Text := 'time in seconds should be positive'
        else if V.AsFloat >= 86400 then
          Text := 'numeric times may not exceed 86,399 seconds'
        else
          W := FromNumber(V.AsFloat);
      dkStr:
        Text := ReadTime(V.AsStr, 1, W);
    else
      Exit(Wrong('time_type', 'Input should be a valid time'));
    end;
    if Text <> '' then
      Exit(Wrong('time_parsing',
        'Input should be in a valid time format, ' + Text));
    R := MakeValue(dkTime);
    R.FWhen := W;
    { the day that belongs to the number is not kept }
    R.FWhen.Date := Default(TDateRec);
  end;

  function ToOneOf: Boolean;
  var
    I: Integer;
    Text: string;
  begin
    { only texts can be equal to one of the values }
    if V.Kind in [dkStr, dkEnum] then
      for I := 0 to High(FValues) do
        if V.AsStr = FValues[I] then
        begin
          R := FValues[I];
          { a member of an enum knows its name, a literal is a plain text }
          if FKind = tkEnum then
          begin
            R.FKind := dkEnum;
            R.FTypeName := FName;
            R.FMember := FNames[I];
          end;
          Exit(True);
        end;
    { the message lists all values: 'a', 'b' or 'c' }
    Text := '';
    for I := 0 to High(FValues) do
    begin
      if I > 0 then
        if I = High(FValues) then
          Text := Text + ' or '
        else
          Text := Text + ', ';
      Text := Text + TextRepr(FValues[I]);
    end;
    if FKind = tkEnum then
      Result := Wrong('enum', 'Input should be ' + Text)
    else
      Result := Wrong('literal_error', 'Input should be ' + Text);
  end;

  function ToMany: Boolean;
  var
    I: Integer;
    One: TDataValue;
    Step: string;
  begin
    Result := True;
    if FKind = tkList then
    begin
      if V.Kind <> dkList then
        Exit(Wrong('list_type', 'Input should be a valid list'));
      R := MakeValue(dkList);
    end
    else
    begin
      if not (V.Kind in [dkDict, dkModel]) then
        Exit(Wrong('dict_type', 'Input should be a valid dictionary'));
      R := MakeValue(dkDict);
      R.FKeys := Copy(V.FKeys);
    end;
    if (FMax >= 0) and (V.Count > FMax) then
      { too many: the items are not looked at }
      if FKind = tkList then
        Exit(CheckLength(V.Count, 'List', 'item', Loc, Errors, V))
      else
        Exit(CheckLength(V.Count, 'Dictionary', 'item', Loc, Errors, V));
    SetLength(R.FItems, V.Count);
    for I := 0 to V.Count - 1 do
    begin
      if FKind = tkList then
        { the number or the key becomes part of the way in the errors }
        Step := IntToStr(I)
      else
        Step := V.Key(I);
      { all items are checked, so all errors are found in one go }
      if Inside(FItem).Run(V.Item(I), Deeper(Loc, Step), Errors, One) then
        R.FItems[I] := One
      else
        Result := False;
    end;
    { a list that is too short is only reported when its items are right }
    if Result then
      if FKind = tkList then
        Result := CheckLength(V.Count, 'List', 'item', Loc, Errors, V)
      else
        Result := CheckLength(V.Count, 'Dictionary', 'item', Loc, Errors, V);
  end;

var
  M: TReMatch;
begin
  R := V;
  Result := True;
  { types that need no conversion keep the value }
  case FKind of
    tkAny: ;
    tkInt: Result := ToInt;
    tkFloat: Result := ToFloat;
    tkBool: Result := ToBool;
    tkDate:
      Result := ToDate and CheckNumber(R, Loc, Errors, V);
    tkTime:
      Result := ToTime and CheckNumber(R, Loc, Errors, V);
    tkDateTime:
      Result := ToDateTime and CheckNumber(R, Loc, Errors, V);
    tkEnum, tkLiteral: Result := ToOneOf;
    tkList, tkDict: Result := ToMany;
    tkOptional:
      { None is fine and is not looked at further }
      if not V.IsNone then
        Result := Inside(FItem).Run(V, Loc, Errors, R);
    tkStr:
      begin
        if not (V.Kind in [dkStr, dkEnum]) then
          Exit(Wrong('string_type', 'Input should be a valid string'));
        R := V.AsStr;
        { the length in characters, not in bytes }
        if not CheckLength(CharCount(V.AsStr), 'String', 'character', Loc,
          Errors, V) then
          Exit(False);
        if FCompiled <> nil then
        begin
          { the pattern can be anywhere in the text }
          M := FCompiled.Search(V.AsStr);
          if M = nil then
            Exit(Wrong('string_pattern_mismatch',
              'String should match pattern ''' + FPattern + ''''));
          M.Free;
        end;
      end;
  end;
end;

{ one of the functions; what it raises is an error of the value }
function CallFunc(Func: TDataFunc; const V: TDataValue;
  const Loc: TStringArray; var Errors: TDataErrors; const Input: TDataValue;
  out R: TDataValue): Boolean;
begin
  R := V;
  Result := True;
  try
    R := Func(V);
  except
    { only these two are errors of the value; others are faults of the program
      and go on }
    on E: EPyAssertionError do
      Result := Fail(Errors, Loc, 'assertion_error', 'Assertion failed, ' +
        E.Message, Input);
    on E: EPyValueError do
      Result := Fail(Errors, Loc, 'value_error', 'Value error, ' +
        E.Message, Input);
  end;
end;

function TDataType.Run(const V: TDataValue; const Loc: TStringArray;
  var Errors: TDataErrors; out R: TDataValue): Boolean;
var
  I: Integer;
  Now, Next: TDataValue;
begin
  R := V;
  Now := V;
  { the last one that was added runs first, as in pydantic }
  for I := High(FBefore) downto 0 do
  begin
    if not CallFunc(FBefore[I], Now, Loc, Errors, V, Next) then
      Exit(False);
    Now := Next;
  end;
  { a plain function takes the place of the whole conversion }
  if FPlain <> nil then
    Result := CallFunc(FPlain, Now, Loc, Errors, V, Next)
  else
    Result := Convert(Now, Loc, Errors, Next);
  if not Result then
    Exit;
  Now := Next;
  { these run in the order in which they were added }
  for I := 0 to High(FAfter) do
  begin
    if not CallFunc(FAfter[I], Now, Loc, Errors, V, Next) then
      Exit(False);
    Now := Next;
  end;
  R := Now;
end;

{ the names that pydantic shows in its messages }
function TDataType.Title: string;
begin
  case FKind of
    tkStr: Result := 'str';
    tkInt: Result := 'int';
    tkFloat: Result := 'float';
    tkBool: Result := 'bool';
    tkDate: Result := 'date';
    tkTime: Result := 'time';
    tkDateTime: Result := 'datetime';
    tkList: Result := 'list[' + Inside(FItem).Title + ']';
    tkDict: Result := 'dict[str,' + Inside(FItem).Title + ']';
    tkOptional: Result := 'nullable[' + Inside(FItem).Title + ']';
    tkEnum, tkModel: Result := FName;
    tkLiteral: Result := 'literal[''' + String.Join(''',''', FValues) +
      ''']';
  else
    Result := 'any';
  end;
end;

function TDataType.Validate(const Value: TDataValue): TDataValue;
var
  Errors: TDataErrors;
begin
  Errors := nil;
  { all errors together, not only the first one }
  if not Run(Value, nil, Errors, Result) then
    raise EDataValidationError.CreateErrors(Title, Errors);
end;

function TDataType.ValidateJson(const Text: string): TDataValue;
var
  Value: TJsonValue;
  Errors: TDataErrors;
begin
  Value := Json.JsonNull;
  try
    Value := Json.JsonParse(Text);
  except
    on E: EJsonError do
    begin
      Errors := nil;
      { the whole text is the input of this error }
      Fail(Errors, nil, 'json_invalid', 'Invalid JSON: ' + E.Message, Text);
      raise EDataValidationError.CreateErrors(Title, Errors);
    end;
  end;
  Result := Validate(Value);
end;

function TDataType.Settle(const V: TDataValue): TDataValue;
var
  I: Integer;
begin
  Result := V;
  case FKind of
    tkFloat:
      if V.Kind = dkInt then
        { 1 as the default of a float is shown as 1.0 }
        Result := V.AsFloat;
    tkOptional:
      if not V.IsNone then
        Result := Inside(FItem).Settle(V);
    tkList, tkDict:
      begin
        Result.FItems := Copy(V.FItems);
        for I := 0 to High(Result.FItems) do
          Result.FItems[I] := Inside(FItem).Settle(V.FItems[I]);
      end;
  end;
end;

{ ---- the schema ---- }

{ sorted by key, as pydantic writes them }
procedure SetKey(var O: TJsonValue; const Key: string;
  const V: TJsonValue; Sorted: Boolean = True);
var
  I, At: Integer;
begin
  { a new key goes to the end, or to its place when sorted }
  At := Length(O.Keys);
  for I := 0 to High(O.Keys) do
    if O.Keys[I] = Key then
    begin
      O.Values[I] := V;
      Exit;
    end;
  if Sorted then
    while (At > 0) and (CompareStr(O.Keys[At - 1], Key) > 0) do
      Dec(At);
  SetLength(O.Keys, Length(O.Keys) + 1);
  SetLength(O.Values, Length(O.Keys));
  { the keys behind it move up }
  for I := High(O.Keys) downto At + 1 do
  begin
    O.Keys[I] := O.Keys[I - 1];
    O.Values[I] := O.Values[I - 1];
  end;
  O.Keys[At] := Key;
  O.Values[At] := V;
end;

function HasKey(const O: TJsonValue; const Key: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(O.Keys) do
    if O.Keys[I] = Key then
      Exit(True);
  Result := False;
end;

function RefTo(const Name: string): TJsonValue;
begin
  Result := Json.JsonObject(nil, []);
  { each model stands once in $defs, all others point to it }
  SetKey(Result, '$ref', Json.JsonString('#/$defs/' + Name));
end;

function TDataType.Schema(var Defs: TJsonValue): TJsonValue;
var
  Any, Null: TJsonValue;

  procedure Put(const Key, Text: string);
  begin
    SetKey(Result, Key, Json.JsonString(Text));
  end;

  procedure PutLimit(const Key: string; const Limit: TDataValue);
  begin
    { limits for dates have no place in the schema }
    if Limit.Kind in [dkInt, dkFloat] then
      SetKey(Result, Key, Limit.ToJsonValue);
  end;

  procedure PutLengths(const Least, Most: string);
  begin
    if FMin >= 0 then
      SetKey(Result, Least, Json.JsonInt(FMin));
    if FMax >= 0 then
      SetKey(Result, Most, Json.JsonInt(FMax));
  end;

  procedure PutValues;
  var
    List: TDataValue;
    S: string;
  begin
    List := MakeValue(dkList);
    for S in FValues do
    begin
      SetLength(List.FItems, Length(List.FItems) + 1);
      List.FItems[High(List.FItems)] := S;
    end;
    { a single value is a constant, several are an enum }
    if List.Count = 1 then
      SetKey(Result, 'const', List.Item(0).ToJsonValue)
    else
      SetKey(Result, 'enum', List.ToJsonValue);
    Put('type', 'string');
  end;

begin
  Result := Json.JsonObject(nil, []);
  case FKind of
    tkStr:
      begin
        Put('type', 'string');
        PutLengths('minLength', 'maxLength');
        if FCompiled <> nil then
          Put('pattern', FPattern);
      end;
    tkInt: Put('type', 'integer');
    tkFloat: Put('type', 'number');
    tkBool: Put('type', 'boolean');
    tkDate, tkTime, tkDateTime:
      begin
        Put('type', 'string');
        case FKind of
          tkDate: Put('format', 'date');
          tkTime: Put('format', 'time');
        else
          Put('format', 'date-time');
        end;
      end;
    tkLiteral: PutValues;
    tkEnum:
      begin
        PutValues;
        Put('title', FName);
        { the enum itself goes to $defs }
        SetKey(Defs, FName, Result);
        Result := RefTo(FName);
      end;
    tkList:
      begin
        Put('type', 'array');
        SetKey(Result, 'items', Inside(FItem).Schema(Defs));
        PutLengths('minItems', 'maxItems');
      end;
    tkDict:
      begin
        Put('type', 'object');
        Any := Inside(FItem).Schema(Defs);
        { no conditions at all: true, as pydantic writes it }
        if Any.Keys = nil then
          Any := Json.JsonBool(True);
        SetKey(Result, 'additionalProperties', Any);
        PutLengths('minProperties', 'maxProperties');
      end;
    tkOptional:
      begin
        Null := Json.JsonObject(nil, []);
        SetKey(Null, 'type', Json.JsonString('null'));
        { either the type or null }
        Any := Json.JsonArray([Inside(FItem).Schema(Defs), Null]);
        SetKey(Result, 'anyOf', Any);
      end;
  end;
  PutLimit('exclusiveMinimum', FGt);
  PutLimit('minimum', FGe);
  PutLimit('exclusiveMaximum', FLt);
  PutLimit('maximum', FLe);
  PutLimit('multipleOf', FStep);
end;

function TDataType.JsonSchema: TJsonValue;
var
  Defs: TJsonValue;
begin
  Defs := Json.JsonObject(nil, []);
  if Self is TDataModel then
    { a model at the top is written out and not only pointed to }
    Result := TDataModel(Self).OwnSchema(Defs)
  else
    Result := Schema(Defs);
  if Defs.Keys <> nil then
    SetKey(Result, '$defs', Defs);
end;

{ ---- TDataModel ---- }

function TDataModel.Field(const Name: string; const Kind: IDataType):
  IDataModel;
var
  F: TModelField;
begin
  Result := Self;
  F := Default(TModelField);
  F.Name := Name;
  F.Alias := Name;
  F.Kind := Kind;
  SetLength(FFields, Length(FFields) + 1);
  FFields[High(FFields)] := F;
end;

function TDataModel.Field(const Name: string; const Kind: IDataType;
  const Default: TDataValue): IDataModel;
begin
  Result := Field(Name, Kind);
  { the field that was just added }
  FFields[High(FFields)].HasDefault := True;
  FFields[High(FFields)].Default := Inside(Kind).Settle(Default);
end;

function TDataModel.Alias(const Name: string): IDataModel;
begin
  { these four change the field added last }
  FFields[High(FFields)].Alias := Name;
  Result := Self;
end;

function TDataModel.Describe(const Text: string): IDataModel;
begin
  FFields[High(FFields)].Description := Text;
  Result := Self;
end;

function TDataModel.Titled(const Text: string): IDataModel;
begin
  FFields[High(FFields)].Title := Text;
  Result := Self;
end;

function TDataModel.ForbidExtra: IDataModel;
begin
  FForbid := True;
  Result := Self;
end;

function TDataModel.Check(Func: TDataFunc): IDataModel;
begin
  AddFunc(FChecks, Func);
  Result := Self;
end;

function TDataModel.ValidateStrings(const Names, Values: array of string):
  TDataValue;
var
  Row: TDataValue;
  I: Integer;
begin
  if Length(Names) <> Length(Values) then
    raise EPyValueError.Create('as many names as values are needed');
  Row := MakeValue(dkDict);
  for I := 0 to High(Names) do
    { as from a form or a row of a CSV file; the types convert the texts }
    PutKey(Row, Names[I], Values[I]);
  Result := Validate(Row);
end;

function TDataModel.Convert(const V: TDataValue; const Loc: TStringArray;
  var Errors: TDataErrors; out R: TDataValue): Boolean;
var
  I, J: Integer;
  One: TDataValue;
  Known: Boolean;
begin
  R := V;
  Result := True;
  { a model of the same name was checked already }
  if (V.Kind = dkModel) and (V.TypeName = FName) then
    Exit;
  if V.Kind <> dkDict then
    Exit(Fail(Errors, Loc, 'model_type', 'Input should be a valid ' +
      'dictionary or instance of ' + FName, V));
  R := MakeValue(dkModel);
  R.FTypeName := FName;
  for I := 0 to High(FFields) do
    { the input has the alias, the result the name }
    if V.Has(FFields[I].Alias) then
    begin
      if Inside(FFields[I].Kind).Run(V[FFields[I].Alias],
        Deeper(Loc, FFields[I].Alias), Errors, One) then
        PutKey(R, FFields[I].Name, One)
      else
        Result := False;
    end
    else if FFields[I].HasDefault then
      { a default is not checked again }
      PutKey(R, FFields[I].Name, FFields[I].Default)
    else
      Result := Fail(Errors, Deeper(Loc, FFields[I].Alias), 'missing',
        'Field required', V);
  { only when the model asks for it; otherwise keys that are not known are
    dropped }
  if FForbid then
    for J := 0 to V.Count - 1 do
    begin
      Known := False;
      for I := 0 to High(FFields) do
        Known := Known or (FFields[I].Alias = V.Key(J));
      if not Known then
        Result := Fail(Errors, Deeper(Loc, V.Key(J)), 'extra_forbidden',
          'Extra inputs are not permitted', V.Item(J));
    end;
  { the checks see the whole model, so only when all fields are right }
  if Result then
    for I := 0 to High(FChecks) do
    begin
      if not CallFunc(FChecks[I], R, Loc, Errors, V, One) then
        Exit(False);
      { a check can give back a changed model }
      R := One;
    end;
end;

function TDataModel.Schema(var Defs: TJsonValue): TJsonValue;
var
  Own: TJsonValue;
begin
  { a model that is known already, or is being written just now, only needs a
    reference }
  if not HasKey(Defs, FName) then
  begin
    { first a place, for models that hold themselves }
    SetKey(Defs, FName, Json.JsonNull);
    Own := OwnSchema(Defs);
    SetKey(Defs, FName, Own);
  end;
  Result := RefTo(FName);
end;

{ 'high_low' is 'High Low' }
function TitleOf(const Name: string): string;
var
  I: Integer;
  Start: Boolean;
begin
  Result := Name;
  Start := True;
  for I := 1 to Length(Result) do
    { bytes of UTF-8 count as letters, but LowerCase and UpCase leave them
      alone }
    if Result[I] in ['a'..'z', 'A'..'Z', #$80..#$FF] then
    begin
      if Start then
        Result[I] := UpCase(Result[I])
      else
        Result[I] := LowerCase(Result[I]);
      Start := False;
    end
    else
    begin
      Start := True;
      if Result[I] = '_' then
        Result[I] := ' ';
    end;
  Result := Trim(Result);
end;

function TDataModel.OwnSchema(var Defs: TJsonValue): TJsonValue;
var
  I: Integer;
  Properties, Required, One: TJsonValue;
  Kind: TDataType;
begin
  Properties := Json.JsonObject(nil, []);
  Required := Json.JsonArray([]);
  for I := 0 to High(FFields) do
  begin
    Kind := Inside(FFields[I].Kind);
    One := Kind.Schema(Defs);
    if FFields[I].Description <> '' then
      SetKey(One, 'description', Json.JsonString(FFields[I].Description));
    if FFields[I].HasDefault then
      SetKey(One, 'default', FFields[I].Default.ToJsonValue);
    if FFields[I].Title <> '' then
      SetKey(One, 'title', Json.JsonString(FFields[I].Title))
    { enums and models have their title in $defs }
    else if not (Kind.FKind in [tkEnum, tkModel]) and
      not ((Kind.FKind = tkOptional) and
      (Inside(Kind.FItem).FKind in [tkEnum, tkModel])) then
      SetKey(One, 'title', Json.JsonString(TitleOf(FFields[I].Alias)));
    { the fields keep the order of the model }
    SetKey(Properties, FFields[I].Alias, One, False);
    { only a field without a default is required }
    if not FFields[I].HasDefault then
    begin
      SetLength(Required.Items, Length(Required.Items) + 1);
      Required.Items[High(Required.Items)] :=
        Json.JsonString(FFields[I].Alias);
    end;
  end;
  Result := Json.JsonObject(nil, []);
  if FForbid then
    SetKey(Result, 'additionalProperties', Json.JsonBool(False));
  SetKey(Result, 'properties', Properties);
  if Required.Items <> nil then
    SetKey(Result, 'required', Required);
  SetKey(Result, 'title', Json.JsonString(FName));
  SetKey(Result, 'type', Json.JsonString('object'));
end;

{ ---- types ---- }

function StrType: IDataType;
begin
  Result := TDataType.Create(tkStr);
end;

function IntType: IDataType;
begin
  Result := TDataType.Create(tkInt);
end;

function FloatType: IDataType;
begin
  Result := TDataType.Create(tkFloat);
end;

function BoolType: IDataType;
begin
  Result := TDataType.Create(tkBool);
end;

function DateType: IDataType;
begin
  Result := TDataType.Create(tkDate);
end;

function TimeType: IDataType;
begin
  Result := TDataType.Create(tkTime);
end;

function DateTimeType: IDataType;
begin
  Result := TDataType.Create(tkDateTime);
end;

function AnyType: IDataType;
begin
  Result := TDataType.Create(tkAny);
end;

function EnumOf(const Name: string; const Values: array of string):
  IDataType;
begin
  { without names the values are the names of the members }
  Result := EnumOf(Name, Values, Values);
end;

function EnumOf(const Name: string; const Values, Names: array of string):
  IDataType;
var
  T: TDataType;
  I: Integer;
begin
  if Length(Values) <> Length(Names) then
    raise EPyValueError.Create('as many names as values are needed');
  T := TDataType.Create(tkEnum);
  { the interface keeps the object alive }
  Result := T;
  T.FName := Name;
  SetLength(T.FValues, Length(Values));
  SetLength(T.FNames, Length(Values));
  for I := 0 to High(Values) do
  begin
    T.FValues[I] := Values[I];
    T.FNames[I] := Names[I];
  end;
end;

function LiteralOf(const Values: array of string): IDataType;
var
  T: TDataType;
begin
  Result := EnumOf('', Values);
  T := Inside(Result);
  { a literal has the same list of values, only without a name }
  T.FKind := tkLiteral;
end;

function WithItem(Kind: TTypeKind; const Item: IDataType): IDataType;
var
  T: TDataType;
begin
  T := TDataType.Create(Kind);
  T.FItem := Item;
  Result := T;
end;

function ListOf(const Item: IDataType): IDataType;
begin
  Result := WithItem(tkList, Item);
end;

function DictOf(const Item: IDataType): IDataType;
begin
  Result := WithItem(tkDict, Item);
end;

function OptionalOf(const Item: IDataType): IDataType;
begin
  Result := WithItem(tkOptional, Item);
end;

function Model(const Name: string): IDataModel;
var
  M: TDataModel;
begin
  M := TDataModel.Create(tkModel);
  M.FName := Name;
  Result := M;
end;

end.
