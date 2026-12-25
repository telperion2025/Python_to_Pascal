program tides_demo;

{ A program of tasks, after the Modern Python Cookbook: "tides show" reads
  the table of a web page, "tides check" compares data with a JSON Schema,
  and "--help" tells about both. Without arguments it runs them all. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, PyErrors, Json, DateTimeX, SoupX, DataModels,
  JsonSchemaX, InvokeX;

const
  PAGE =
    '<html><head><title>Tide predictions</title></head><body>'#10 +
    '<h1>Norfolk &amp; Hampton</h1>'#10 +
    '<table class="nav"><tr><td>Home<td>Help</table>'#10 +
    '<table class="tides wide">'#10 +
    '<tr><th>Date</th><th>Time</th><th>Height</th><th>High/Low</th></tr>'#10 +
    '<tr><td>2024/04/01<td>04:30<td>-0.19<td>L</tr>'#10 +
    '<tr><td>2024/04/01<td>10:36<td> 2.93 <td>H</tr>'#10 +
    '<tr><td>2024/04/01<td>16:52<td>about 0<td>L</tr>'#10 +
    '<tr><td>2024/04/01<td>22:54<td>3.29<td>X</tr>'#10 +
    '</table></body></html>';

function SlashDate(const V: TDataValue): TDataValue;
begin
  Result := DataModels.DateValue(
    DateTimeX.DateTimeParse(V.AsStr, '%Y/%m/%d').Date);
end;

function TideModel: IDataModel;
begin
  Result := DataModels.Model('Tide').ForbidExtra
    .Field('date', DataModels.DateType.Plain(@SlashDate)).Alias('Date')
    .Field('time', DataModels.TimeType).Alias('Time')
    .Field('height', DataModels.FloatType).Alias('Height')
      .Describe('In feet')
    .Field('kind', DataModels.EnumOf('HighLow', ['H', 'L'],
      ['high', 'low'])).Alias('High/Low');
end;

procedure Show(C: TTaskContext);
var
  Soup: TBeautifulSoup;
  Row: TSoupNode;
  Head: TStringArray;
  Tide: TDataValue;
begin
  Soup := SoupX.Parse(PAGE);
  try
    WriteLn(Soup.Tag('h1').GetText);
    Head := Soup.SelectOne('table.tides tr:has(th)').StrippedStrings;
    for Row in Soup.Select('table.tides tr:not(:has(th))') do
      try
        Tide := TideModel.ValidateStrings(Head, Row.StrippedStrings);
        if C.Bool('only_high') and (Tide['kind'].MemberName <> 'high') then
          Continue;
        if C.Bool('json') then
          WriteLn(Tide.ToJson)
        else
          WriteLn(Format('%s %s %6.2f %s', [
            DateTimeX.DateIsoFormat(Tide['date'].AsDate),
            DateTimeX.TimeIsoFormat(Tide['time'].AsTime),
            Tide['height'].AsFloat, Tide['kind'].MemberName]));
      except
        on E: EDataValidationError do
          WriteLn(E.Message);
      end;
  finally
    Soup.Free;
  end;
end;

procedure Check(C: TTaskContext);
var
  Checker: TSchemaValidator;
  Error: TSchemaError;
begin
  Checker := TSchemaValidator.Create('{"type": "object", ' +
    '"required": ["time", "height"], "properties": {' +
    '"height": {"type": "number", "maximum": 10}, ' +
    '"time": {"type": "string", "pattern": "^\\d\\d:\\d\\d$"}}}');
  try
    if Checker.IsValid(Json.JsonParse(C.Str('text'))) then
      WriteLn('fits');
    for Error in Checker.Errors(Json.JsonParse(C.Str('text'))) do
      WriteLn(Error.JsonPath, ': ', Error.Message);
  finally
    Checker.Free;
  end;
end;

procedure Weather(C: TTaskContext);
var
  R: TCommandResult;
begin
  C.PushPrefix('STATION=8638610');
  R := C.Run('echo station $STATION');
  WriteLn(Length(R.Stdout), ' characters, exit code ', R.Exited);
  C.PopPrefix;
end;

var
  Tasks: TTaskProgram;

procedure Try_(const Args: array of string);
var
  I, Code: Integer;
begin
  Write('$ tides');
  for I := 0 to High(Args) do
    Write(' ', Args[I]);
  WriteLn;
  Code := Tasks.Run(Args);
  WriteLn('(exit code ', Code, ')');
  WriteLn;
end;

begin
  Tasks := TTaskProgram.Create('tides', '1.0');
  Tasks.Add('show', @Show, 'Show the tides of a web page.')
    .Opt('only_high', False, 'Only high tides').Opt('json', False, 'As JSON');
  Tasks.Add('check', @Check, 'Compare a tide with the JSON Schema.')
    .Arg('text', 'The tide as JSON');
  Tasks.Add('weather', @Weather, 'Run another program.');
  if ParamCount > 0 then
    ExitCode := Tasks.Run
  else
  begin
    Tasks.Columns := 72;
    Try_(['--list']);
    Try_(['show', '--help']);
    Try_(['show']);
    Try_(['show', '-oj']);
    Try_(['show', '--only-high']);
    Try_(['check', '{"time": "04:30", "height": 1}', 'check',
      '--text={"time": "4.30", "height": 12}']);
    Try_(['weather']);
    WriteLn(Json.JsonDump(TideModel.JsonSchema, 2));
  end;
  Tasks.Free;
end.
