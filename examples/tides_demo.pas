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
  { a page as it is found on the net: two tables, end tags left out, a height
    in words and a letter that is not allowed }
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

{ dates come with slashes, which no standard form has }
function SlashDate(const V: TDataValue): TDataValue;
begin
  Result := DataModels.DateValue(
    DateTimeX.DateTimeParse(V.AsStr, '%Y/%m/%d').Date);
end;

{ what a row has to look like. The alias is the heading of the column }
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

{ the task show }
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
    { the right table by its class, and the row with headings }
    Head := Soup.SelectOne('table.tides tr:has(th)').StrippedStrings;
    { every other row }
    for Row in Soup.Select('table.tides tr:not(:has(th))') do
      try
        { checks the texts and turns them into dates, times and numbers }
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
      { a bad row is reported, and the others are shown all the same }
      except
        on E: EDataValidationError do
          WriteLn(E.Message);
      end;
  finally
    Soup.Free;
  end;
end;

{ the task check }
procedure Check(C: TTaskContext);
var
  Checker: TSchemaValidator;
  Error: TSchemaError;
begin
  { what the text has to be; the pattern wants two digits, a colon and two
    digits }
  Checker := TSchemaValidator.Create('{"type": "object", ' +
    '"required": ["time", "height"], "properties": {' +
    '"height": {"type": "number", "maximum": 10}, ' +
    '"time": {"type": "string", "pattern": "^\\d\\d:\\d\\d$"}}}');
  try
    if Checker.IsValid(Json.JsonParse(C.Str('text'))) then
      WriteLn('fits');
    { Errors tells all that is wrong, not only the first }
    for Error in Checker.Errors(Json.JsonParse(C.Str('text'))) do
      WriteLn(Error.JsonPath, ': ', Error.Message);
  finally
    Checker.Free;
  end;
end;

{ the task weather }
procedure Weather(C: TTaskContext);
var
  R: TCommandResult;
begin
  { goes in front of each command until PopPrefix }
  C.PushPrefix('STATION=8638610');
  R := C.Run('echo station $STATION');
  WriteLn(Length(R.Stdout), ' characters, exit code ', R.Exited);
  C.PopPrefix;
end;

var
  Tasks: TTaskProgram;

{ runs the tasks as if they had been typed, and shows what was typed }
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
  { the name, the procedure and the help; then the options with what they are
    without being given }
  Tasks.Add('show', @Show, 'Show the tides of a web page.')
    .Opt('only_high', False, 'Only high tides').Opt('json', False, 'As JSON');
  Tasks.Add('check', @Check, 'Compare a tide with the JSON Schema.')
    .Arg('text', 'The tide as JSON');
  Tasks.Add('weather', @Weather, 'Run another program.');
  { with arguments it is a normal program }
  if ParamCount > 0 then
    ExitCode := Tasks.Run
  else
  { without, it shows what it can do }
  begin
    { the same width everywhere, whatever the window }
    Tasks.Columns := 72;
    Try_(['--list']);
    Try_(['show', '--help']);
    Try_(['show']);
    { two short options in one }
    Try_(['show', '-oj']);
    Try_(['show', '--only-high']);
    { two tasks in one call }
    Try_(['check', '{"time": "04:30", "height": 1}', 'check',
      '--text={"time": "4.30", "height": 12}']);
    Try_(['weather']);
    { the model can tell its own JSON Schema }
    WriteLn(Json.JsonDump(TideModel.JsonSchema, 2));
  end;
  Tasks.Free;
end.
