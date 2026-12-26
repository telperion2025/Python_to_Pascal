program trials_form;

{ Greenhouse Trials: a complete data entry program, of the kind that Alan D.
  Moore's "Python GUI Programming with Tkinter" builds up over its chapters:

    fields that check what is typed, for the plants in the plots of four labs
    records in a CSV file or in a PostgreSQL database
    a list of the records, opened with a double click to change them
    menus, shortcut keys, themes and fonts, settings kept between runs
    the weather read from a web address, and the records sent to one, by a
    thread that leaves the window usable
    charts of growth and yield

  In three parts: the model knows nothing of windows, the views nothing of
  files, and TTrials connects them.

    fpc -Fu../units/fpc/*/ -Fu../units/extras/*/ trials_form.pas
    ./trials_form                      records in trials.csv
    ./trials_form other.csv
    ./trials_form --database HOST NAME   asks for user and password

  It needs the Tcl/Tk libraries, as Python's tkinter does: see the header
  of the unit TclTk. --picture DIR (Linux with ImageMagick) makes some
  records, saves pictures of the windows and ends. }

{$mode objfpc}{$H+}

uses
  {$ifdef unix}cthreads,{$endif}
  Classes, SysUtils, DateUtils, Math, PyTypes, Csv, Json, HttpClient,
  UrlRequest,
  Tkinter, TkTtk, TkFont, TkForms, TkCharts, TkMessageBox, TkFileDialog,
  TkSimpleDialog, Postgres;

{ ---- the model ---- }

{ the fields of a record; their places are used instead of names }
const
  cFieldCount = 17;
  { captions in the form and headings in the file; columns of the database }
  cCaptions: array[0..cFieldCount - 1] of string = ('Date', 'Time',
    'Technician', 'Lab', 'Plot', 'Seed Sample', 'Humidity', 'Light',
    'Temperature', 'Equipment Fault', 'Plants', 'Blossoms', 'Fruit',
    'Min Height', 'Max Height', 'Med Height', 'Notes');
  cColumns: array[0..cFieldCount - 1] of string = ('day', 'hour',
    'technician', 'lab', 'plot', 'seed_sample', 'humidity', 'light',
    'temperature', 'fault', 'plants', 'blossoms', 'fruit', 'min_height',
    'max_height', 'med_height', 'notes');
  { the places of those fields that the program needs one by one }
  cDate = 0;
  cTime = 1;
  cTechnician = 2;
  cLab = 3;
  cPlot = 4;
  cSeed = 5;
  cHumidity = 6;
  cTemperature = 8;
  cFault = 9;
  cFruit = 12;
  cMedHeight = 15;
  { what the choices in the form offer }
  cPlots = 20;
  cLabs: array[0..3] of string = ('A', 'B', 'C', 'D');
  cTimes: array[0..3] of string = ('08:00', '12:00', '16:00', '20:00');

type
  { a text for each caption }
  TRecordData = array[0..cFieldCount - 1] of string;

  EStoreError = class(Exception);

  { the records, wherever they are kept }
  TStore = class
  protected
    { the records in memory; the descendants store them as well }
    FRecords: array of TRecordData;
    { stores one record outside this program, or raises an error }
    procedure Write(Index: Integer; const Data: TRecordData); virtual;
      abstract;
  public
    { where the records are, for the title of the window }
    function Place: string; virtual; abstract;
    function Count: Integer;
    function Get(Index: Integer): TRecordData;
    { Index -1 adds a record; the result is its number }
    function Save(Index: Integer; const Data: TRecordData): Integer;
    function ToCsv: string;
    { the mean of a field for each day and lab, days counted from the first
      one }
    procedure DailyMeans(const Lab: string; Field: Integer; out Days,
      Means: TDoubleArray);
    { the sum of a field for each lab }
    function LabTotals(Field: Integer): TDoubleArray;
  end;

  { one text file with all records }
  TCsvStore = class(TStore)
  private
    FFileName: string;
  protected
    procedure Write(Index: Integer; const Data: TRecordData); override;
  public
    constructor Create(const FileName: string);
    function Place: string; override;
  end;

  { a table in PostgreSQL }
  TDatabaseStore = class(TStore)
  private
    FDb: TPgConnection;
    FName: string;
  protected
    procedure Write(Index: Integer; const Data: TRecordData); override;
  public
    constructor Create(const Host, Database, User, Password: string);
    destructor Destroy; override;
    function Place: string; override;
  end;

  { settings in a JSON file in the directory for such files }
  TSettings = class
  private
    FFileName: string;
  public
    { what the user can choose in the menus }
    AutoDate, AutoCarry: Boolean;
    FontSize: Integer;
    FontFamily, Theme, WeatherUrl, ReportUrl: string;
    constructor Create(const FileName: string);
    procedure Load;
    procedure Save;
  end;

  { reads or sends something while the window goes on. The window looks now
    and then whether it is Done. }
  TWebJob = class(TThread)
  private
    FUrl, FToSend: string;
    { set last by the thread, read by the window }
    FDone: Boolean;
  protected
    procedure Execute; override;
  public
    { only read these when Done }
    Answer, Fault: string;
    { ToSend '': only reads }
    constructor Create(const Url, ToSend: string);
    property Done: Boolean read FDone;
  end;

{ how many records there are }
function TStore.Count: Integer;
begin
  Result := Length(FRecords);
end;

{ a copy, so that the caller can change it freely }
function TStore.Get(Index: Integer): TRecordData;
begin
  Result := FRecords[Index];
end;

{ checks, stores, and only then changes the list }
function TStore.Save(Index: Integer; const Data: TRecordData): Integer;
var
  I: Integer;
begin
  { one record for a plot at a time }
  { the record itself is left out when it is changed }
  for I := 0 to High(FRecords) do
    if (I <> Index) and (FRecords[I][cDate] = Data[cDate]) and
      (FRecords[I][cTime] = Data[cTime]) and (FRecords[I][cLab] =
      Data[cLab]) and (FRecords[I][cPlot] = Data[cPlot]) then
      raise EStoreError.CreateFmt('There is a record of lab %s, plot %s ' +
        'at that time already: number %d.', [Data[cLab], Data[cPlot],
        I + 1]);
  { raises an error if it can not be stored; the list stays as it is then }
  Write(Index, Data);
  Result := Index;
  { a new one goes to the end }
  if Index < 0 then
  begin
    Result := Length(FRecords);
    SetLength(FRecords, Result + 1);
  end;
  FRecords[Result] := Data;
end;

{ the same text as in the file: headings first }
function TStore.ToCsv: string;
var
  Rows: Csv.TStringsArray;
  I, J: Integer;
begin
  Rows := nil;
  SetLength(Rows, Length(FRecords) + 1, cFieldCount);
  for I := 0 to High(Rows) do
    for J := 0 to cFieldCount - 1 do
      if I = 0 then
        Rows[I][J] := cCaptions[J]
      else
        Rows[I][J] := FRecords[I - 1][J];
  Result := Csv.FormatCsv(Rows, Csv.ExcelDialect);
{ the way Excel writes it }
end;

procedure TStore.DailyMeans(const Lab: string; Field: Integer; out Days,
  Means: TDoubleArray);
var
  First, Day, Last, I, Number: Integer;
  Sum: Double;
  Dates: array of Integer;
begin
  { without records nothing is returned }
  Days := nil;
  Means := nil;
  Dates := nil;
  SetLength(Dates, Length(FRecords));
  { the first and the last day that occur }
  First := MaxInt;
  Last := 0;
  for I := 0 to High(FRecords) do
  begin
    Dates[I] := Trunc(ScanDateTime('yyyy-mm-dd', FRecords[I][cDate]));
    First := Min(First, Dates[I]);
    Last := Max(Last, Dates[I]);
  end;
  { a day without a value for this lab has no point }
  for Day := First to Last do
  begin
    Number := 0;
    Sum := 0;
    for I := 0 to High(FRecords) do
      { empty where the station was broken }
      if (Dates[I] = Day) and (FRecords[I][cLab] = Lab) and
        (FRecords[I][Field] <> '') then
      begin
        Inc(Number);
        Sum := Sum + StrToFloat(FRecords[I][Field]);
      end;
    if Number = 0 then
      Continue;
    { the number of the day, counted from the first }
    Insert(Day - First, Days, Length(Days));
    Insert(Sum / Number, Means, Length(Means));
  end;
end;

function TStore.LabTotals(Field: Integer): TDoubleArray;
var
  I, Lab: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cLabs));
  for Lab := 0 to High(cLabs) do
    for I := 0 to High(FRecords) do
      { empty values count as 0 }
      if (FRecords[I][cLab] = cLabs[Lab]) and (FRecords[I][Field] <> '') then
        Result[Lab] := Result[Lab] + StrToFloat(FRecords[I][Field]);
end;

{ a whole file as a text }
function ReadFile(const FileName: string): string;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ A new file takes the place of the old one only when it is complete }
procedure WriteFile(const FileName, Text: string);
var
  F: TFileStream;
begin
  { under another name first }
  F := TFileStream.Create(FileName + '.new', fmCreate);
  try
    if Text <> '' then
      F.WriteBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
  {$ifdef windows}
  { Windows does not rename over a file that is there }
  DeleteFile(FileName);
  {$endif}
  if not RenameFile(FileName + '.new', FileName) then
    raise EStoreError.CreateFmt('%s can not be written.', [FileName]);
end;

constructor TCsvStore.Create(const FileName: string);
var
  Rows: Csv.TStringsArray;
  I, J: Integer;
begin
  inherited Create;
  FFileName := FileName;
  { a new file comes with the first record }
  if not FileExists(FileName) then
    Exit;
  Csv.ParseCsv(ReadFile(FileName), Csv.ExcelDialect, Rows);
  { the first row holds the headings }
  for I := 0 to High(Rows) do
  begin
    { better to stop than to lose something }
    if Length(Rows[I]) <> cFieldCount then
      raise EStoreError.CreateFmt('%s: record %d has %d fields, not %d.',
        [FileName, I, Length(Rows[I]), cFieldCount]);
    { all rows but the first }
    if I = 0 then
      SetLength(FRecords, High(Rows));
    for J := 0 to cFieldCount - 1 do
      if I > 0 then
        { a heading that is not ours: the file belongs to something else }
        FRecords[I - 1][J] := Rows[I][J]
      else if Rows[0][J] <> cCaptions[J] then
        raise EStoreError.CreateFmt('%s is not a file of this program: ' +
          'it has a column %s in the place of %s.', [FileName, Rows[0][J],
          cCaptions[J]]);
  end;
end;

{ without the folder }
function TCsvStore.Place: string;
begin
  Result := ExtractFileName(FFileName);
end;

procedure TCsvStore.Write(Index: Integer; const Data: TRecordData);
var
  Before: TRecordData;
begin
  { all records are written; if that fails, those here stay as they were }
  if Index < 0 then
    SetLength(FRecords, Length(FRecords) + 1)
  else
    Before := FRecords[Index];
  { for a moment the list is as it will be, because ToCsv writes the list }
  try
    if Index < 0 then
      FRecords[High(FRecords)] := Data
    else
      FRecords[Index] := Data;
    WriteFile(FFileName, ToCsv);
  { Save changes the list itself when all went well }
  finally
    if Index < 0 then
      SetLength(FRecords, Length(FRecords) - 1)
    else
      FRecords[Index] := Before;
  end;
end;

constructor TDatabaseStore.Create(const Host, Database, User,
  Password: string);
const
  { the database checks the same rules as the form }
  cTable = 'CREATE TABLE IF NOT EXISTS trials (day date NOT NULL, ' +
    'hour time NOT NULL, technician text NOT NULL, lab char(1) NOT NULL, ' +
    'plot smallint NOT NULL CHECK (plot BETWEEN 1 AND 20), ' +
    'seed_sample text NOT NULL, humidity numeric(4,2), light ' +
    'numeric(5,2), temperature numeric(4,2), fault boolean NOT NULL, ' +
    'plants smallint NOT NULL, blossoms smallint NOT NULL, fruit smallint ' +
    'NOT NULL, min_height numeric(6,2) NOT NULL, max_height numeric(6,2) ' +
    'NOT NULL, med_height numeric(6,2) NOT NULL, notes text, ' +
    'PRIMARY KEY (day, hour, lab, plot), ' +
    'CHECK (min_height <= med_height AND med_height <= max_height))';
var
  Found: TPgResult;
  I, J: Integer;
begin
  inherited Create;
  FName := Database + ' on ' + Host;
  { encrypted if the server can do it, and not longer than 10 seconds }
  FDb := TPgConnection.Create(Host, Database, User, Password,
    Postgres.PG_PORT, psPrefer, 10);
  { nothing happens if it is there already }
  FDb.Execute(cTable);
  { the same texts as in the form: hours without seconds, True and False }
  Found := FDb.Execute('SELECT day, to_char(hour, ''HH24:MI'') AS hour, ' +
    'technician, lab, plot, seed_sample, humidity, light, temperature, ' +
    'CASE WHEN fault THEN ''True'' ELSE ''False'' END AS fault, plants, ' +
    'blossoms, fruit, min_height, max_height, med_height, notes ' +
    'FROM trials ORDER BY day, hour, lab, plot');
  SetLength(FRecords, Length(Found.Rows));
  for I := 0 to High(FRecords) do
    for J := 0 to cFieldCount - 1 do
      FRecords[I][J] := Found.At(I, J).Text;
end;

{ also ends the connection }
destructor TDatabaseStore.Destroy;
begin
  FDb.Free;
  inherited Destroy;
end;

function TDatabaseStore.Place: string;
begin
  Result := FName;
end;

{ the values are sent apart from the statement, so nothing in them can be
  taken for SQL }
procedure TDatabaseStore.Write(Index: Integer; const Data: TRecordData);
var
  Values: TPgRow;
  Statement, Marks: string;
  I: Integer;
begin
  Values := nil;
  SetLength(Values, cFieldCount);
  Statement := '';
  Marks := '';
  for I := 0 to cFieldCount - 1 do
  begin
    { an empty field is no value }
    if Data[I] = '' then
      Values[I] := Postgres.PgNull
    else
      Values[I] := Data[I];
    if I > 0 then
    begin
      Statement := Statement + ', ';
      Marks := Marks + ', ';
    end;
    Statement := Statement + cColumns[I];
    { a place for each value }
    Marks := Marks + '%s';
  end;
  Statement := '(' + Statement + ')';
  Marks := '(' + Marks + ')';
  if Index < 0 then
    Statement := 'INSERT INTO trials ' + Statement + ' VALUES ' + Marks
  else
  begin
    { the key that the record had }
    Statement := 'UPDATE trials SET ' + Statement + ' = ' + Marks +
      ' WHERE day = %s AND hour = %s AND lab = %s AND plot = %s';
    { four more values, for the search }
    SetLength(Values, cFieldCount + 4);
    Values[cFieldCount] := FRecords[Index][cDate];
    Values[cFieldCount + 1] := FRecords[Index][cTime];
    Values[cFieldCount + 2] := FRecords[Index][cLab];
    Values[cFieldCount + 3] := FRecords[Index][cPlot];
  end;
  FDb.Execute(Statement, Values);
end;

{ what holds until a file says something else }
constructor TSettings.Create(const FileName: string);
begin
  inherited Create;
  FFileName := FileName;
  AutoDate := True;
  AutoCarry := True;
  FontSize := 10;
  FontFamily := '';
  Theme := '';
  WeatherUrl := '';
  ReportUrl := '';
end;

{ a text of the file; Default if it is missing or not a text }
function TextSetting(const V: TJsonValue; const Key, Default: string):
  string;
var
  I: Integer;
begin
  Result := Default;
  for I := 0 to High(V.Keys) do
    if (V.Keys[I] = Key) and (V.Values[I].Kind = jkString) then
      Result := V.Values[I].StringValue;
end;

procedure TSettings.Load;
var
  V: TJsonValue;
begin
  { the first run }
  if not FileExists(FFileName) then
    Exit;
  V := Json.JsonParse(ReadFile(FFileName));
  { all settings are stored as texts }
  AutoDate := TextSetting(V, 'auto_date', 'yes') = 'yes';
  AutoCarry := TextSetting(V, 'auto_carry', 'yes') = 'yes';
  { a size that nobody can read is not taken over }
  FontSize := EnsureRange(StrToIntDef(TextSetting(V, 'font_size', ''),
    FontSize), 6, 24);
  FontFamily := TextSetting(V, 'font_family', FontFamily);
  Theme := TextSetting(V, 'theme', Theme);
  WeatherUrl := TextSetting(V, 'weather_url', WeatherUrl);
  ReportUrl := TextSetting(V, 'report_url', ReportUrl);
end;

procedure TSettings.Save;
const
  cYesNo: array[Boolean] of string = ('no', 'yes');
begin
  { without a name nothing is stored }
  if FFileName = '' then
    Exit;
  { the folder may not be there yet }
  ForceDirectories(ExtractFilePath(FFileName));
  WriteFile(FFileName, Json.JsonDump(Json.JsonObject(PyTypes.TStringArray(
    TStringArray.Create('auto_date', 'auto_carry', 'font_size',
    'font_family', 'theme', 'weather_url', 'report_url')), [
    Json.JsonString(cYesNo[AutoDate]), Json.JsonString(cYesNo[AutoCarry]),
    Json.JsonString(IntToStr(FontSize)), Json.JsonString(FontFamily),
    Json.JsonString(Theme), Json.JsonString(WeatherUrl),
    Json.JsonString(ReportUrl)]), 2));
end;

{ the thread starts at once, so its data come first }
constructor TWebJob.Create(const Url, ToSend: string);
begin
  FUrl := Url;
  FToSend := ToSend;
  inherited Create(False);
end;

{ in the thread: no widget may be touched here }
procedure TWebJob.Execute;
var
  Request: TUrlRequest;
  Response: TUrlResponse;
begin
  try
    { with something to send it becomes a POST }
    if FToSend = '' then
      Request := TUrlRequest.Create(FUrl)
    else
      Request := TUrlRequest.Create(FUrl, HttpClient.BytesBody(FToSend));
    try
      if FToSend <> '' then
        Request.AddHeader('Content-Type', 'text/csv; charset=utf-8');
      { gives up after 15 seconds }
      Response := UrlRequest.UrlOpen(Request, 15);
      try
        Answer := Response.ReadText('replace');
      finally
        Response.Free;
      end;
    finally
      Request.Free;
    end;
  { an error must not leave the thread; the window shows it }
  except
    on E: Exception do
      Fault := E.Message;
  end;
  { whatever happened, the job has ended }
  FDone := True;
end;

{ ---- the views ---- }

type
  { a method that gets the number of a record }
  TIndexMethod = procedure(Index: Integer) of object;

  { the form for one record }
  TRecordForm = class(TEntryForm)
  private
    FHeading: TkTtk.TLabel;
    { the record shown; -1: a new one }
    FIndex: Integer;
    FOnSave, FOnClear: TTkCommandMethod;
    function Section(const Title: string): TkTtk.TLabelFrame;
    function Field(Parent: TMisc; Number, Row, Column: Integer;
      const Spec: TFieldSpec; Span: Integer = 1): TLabelInput;
  public
    constructor Create(AMaster: TMisc; OnSave, OnClear: TTkCommandMethod);
    procedure ShowRecord(Index: Integer; const Data: TRecordData);
    { an empty form. After Last a record of the next plot is likely }
    procedure ShowNew(AutoDate: Boolean; const Last: TRecordData);
    function Data: TRecordData;
    property Index: Integer read FIndex;
  end;

  { the list of all records }
  TRecordList = class(TkTtk.TFrame)
  private
    FTable: TTreeview;
    { called for a row that was opened }
    FOnOpen: TIndexMethod;
    procedure Opened(Event: TTkEvent);
  public
    constructor Create(AMaster: TMisc; OnOpen: TIndexMethod);
    procedure Fill(Store: TStore);
    { Look: 'added' or 'changed', or '' }
    procedure Mark(Index: Integer; const Data: TRecordData;
      { empty means without colour }
      const Look: string);
    procedure FocusFirst;
  end;

  { asks for a user and a password }
  TLoginDialog = class(TDialog)
  private
    { what the two fields hold }
    FUser, FPassword: TStringVar;
    FPlace, FFault: string;
  protected
    function Body(AMaster: Tkinter.TFrame): TMisc; override;
    function Validate: Boolean; override;
  { what was typed, for the caller }
  public
    User, Password: string;
    Accepted: Boolean;
    constructor Create(AParent: TMisc; const Place, Fault, AUser: string);
    destructor Destroy; override;
  end;

{ a frame with a title and three columns of the same width }
function TRecordForm.Section(const Title: string): TkTtk.TLabelFrame;
var
  I: Integer;
begin
  Result := TkTtk.TLabelFrame.Create(Self, ['text', Title, 'padding', 6]);
  Result.Pack(['fill', 'x', 'padx', 8, 'pady', 4]);
  for I := 0 to 2 do
    Result.ColumnConfigure(I, ['weight', 1, 'uniform', 'field']);
end;

{ a field at its place, with the caption that belongs to its number }
function TRecordForm.Field(Parent: TMisc; Number, Row, Column: Integer;
  const Spec: TFieldSpec; Span: Integer): TLabelInput;
begin
  Result := AddField(cCaptions[Number], Spec, Parent);
  Result.Grid(['row', Row, 'column', Column, 'columnspan', Span, 'sticky',
    'nwe', 'padx', 6, 'pady', 2]);
end;

constructor TRecordForm.Create(AMaster: TMisc; OnSave, OnClear:
  TTkCommandMethod);
var
  Box: TkTtk.TLabelFrame;
  Row: TkTtk.TFrame;
  Plots: PyTypes.TStringArray;
  Fault, Low, High_, Middle: TLabelInput;
  I: Integer;
begin
  inherited Create(AMaster);
  { the form starts with a new record }
  FIndex := -1;
  FOnSave := OnSave;
  FOnClear := OnClear;
  { the numbers of the plots as texts }
  Plots := nil;
  SetLength(Plots, cPlots);
  for I := 1 to cPlots do
    Plots[I - 1] := IntToStr(I);
  { says which record this is }
  FHeading := TkTtk.TLabel.Create(Self, ['text', '', 'style',
    'Heading.TLabel']);
  FHeading.Pack(['anchor', 'w', 'padx', 8, 'pady', 6]);

  { row and column in the frame }
  Box := Section('Record');
  Field(Box, 0, 0, 0, TkForms.DateField);
  Field(Box, 1, 0, 1, TkForms.ChoiceField(cTimes));
  Field(Box, 2, 0, 2, TkForms.TextField);
  Field(Box, 3, 1, 0, TkForms.ButtonsField(cLabs));
  Field(Box, 4, 1, 1, TkForms.ChoiceField(Plots));
  Field(Box, 5, 1, 2, TkForms.TextField);

  Box := Section('Environment');
  { when the station is broken, its three values can not be entered }
  Fault := Field(Box, cFault, 1, 0, TkForms.CheckField, 3);
  Field(Box, 6, 0, 0, TkForms.DecimalField('0.5', '52.0', '0.01')).
    DisableBy(Fault);
  Field(Box, 7, 0, 1, TkForms.DecimalField('0', '100', '0.01')).
    DisableBy(Fault);
  Field(Box, 8, 0, 2, TkForms.DecimalField('4', '40', '0.01')).
    DisableBy(Fault);

  { whole numbers and heights }
  Box := Section('Plants');
  Field(Box, 10, 0, 0, TkForms.WholeField('0', '20'));
  Field(Box, 11, 0, 1, TkForms.WholeField('0', '1000'));
  Field(Box, 12, 0, 2, TkForms.WholeField('0', '1000'));
  Low := Field(Box, 13, 1, 0, TkForms.DecimalField('0', '1000', '0.01'));
  High_ := Field(Box, 14, 1, 1, TkForms.DecimalField('0', '1000', '0.01'));
  Middle := Field(Box, 15, 1, 2, TkForms.DecimalField('0', '1000',
    '0.01'));
  { the heights limit each other }
  Low.Spin.UpperLimitOf(High_.Spin);
  High_.Spin.LowerLimitOf(Low.Spin);
  Middle.Spin.LowerLimitOf(Low.Spin);
  Middle.Spin.UpperLimitOf(High_.Spin);

  { the only field that may stay empty }
  Box := Section('Notes');
  Field(Box, 16, 0, 0, TkForms.LongTextField(60, 4).AsOptional, 3);

  { Save is drawn as the main button }
  Row := TkTtk.TFrame.Create(Self);
  Row.Pack(['fill', 'x', 'padx', 8, 'pady', 6]);
  TkTtk.TButton.Create(Row, ['text', 'Save', 'command', FOnSave,
    'default', 'active']).Pack(['side', 'right']);
  TkTtk.TButton.Create(Row, ['text', 'Clear', 'command', FOnClear]).Pack(
    ['side', 'right', 'padx', 6]);
end;

{ fills the form with a record }
procedure TRecordForm.ShowRecord(Index: Integer; const Data: TRecordData);
var
  I: Integer;
begin
  Reset;
  { the check box first: it decides whether others are open }
  Self[cCaptions[cFault]] := Data[cFault];
  for I := 0 to cFieldCount - 1 do
    if I <> cFault then
      Self[cCaptions[I]] := Data[I];
  FIndex := Index;
  FHeading.Configure(['text', Format('Record %d: lab %s, plot %s', [
    Index + 1, Data[cLab], Data[cPlot]])]);
end;

{ an empty form, or one that goes on after the last record }
procedure TRecordForm.ShowNew(AutoDate: Boolean; const Last: TRecordData);
var
  I, Plot: Integer;
begin
  Reset;
  FIndex := -1;
  FHeading.Configure(['text', 'New record']);
  { today }
  if AutoDate then
    Self[cCaptions[cDate]] := FormatDateTime('yyyy"-"mm"-"dd', Date);
  { the round through a lab goes on at the next plot }
  { 0 when there is no last one; after the last plot of a lab there is no next
    }
  Plot := StrToIntDef(Last[cPlot], 0);
  if (Plot < 1) or (Plot >= cPlots) then
    Exit;
  { date, time, technician and lab stay the same }
  for I := cDate to cLab do
    Self[cCaptions[I]] := Last[I];
  Self[cCaptions[cPlot]] := IntToStr(Plot + 1);
  { the first field that is still empty }
  Fields[cCaptions[cSeed]].Input.FocusSet;
end;

{ the texts of all fields }
function TRecordForm.Data: TRecordData;
var
  I: Integer;
begin
  for I := 0 to cFieldCount - 1 do
    Result[I] := Self[cCaptions[I]];
  if Result[cFault] = 'True' then
    { what a broken station shows is not kept }
    for I := cHumidity to cTemperature do
      Result[I] := '';
end;

{ the columns of the list, and their widths }
const
  cListed: array[0..6] of Integer = (cDate, cTime, cLab, cPlot,
    cTechnician, cSeed, cMedHeight);
  cWidths: array[0..6] of Integer = (100, 70, 50, 50, 140, 110, 100);

constructor TRecordList.Create(AMaster: TMisc; OnOpen: TIndexMethod);
var
  Names: PyTypes.TStringArray;
  Bar: TkTtk.TScrollbar;
  I: Integer;
begin
  inherited Create(AMaster);
  FOnOpen := OnOpen;
  Names := nil;
  { the headings are those of the form }
  for I := 0 to High(cListed) do
    Insert(cCaptions[cListed[I]], Names, I);
  { the bar and the table move each other }
  Bar := TkTtk.TScrollbar.Create(Self, ['orient', 'vertical']);
  FTable := TTreeview.Create(Self, ['columns', Names, 'selectmode',
    'browse', 'yscrollcommand', @Bar.SetArgs]);
  Bar['command'] := @FTable.YViewArgs;
  Bar.Pack(['side', 'right', 'fill', 'y']);
  FTable.Pack(['side', 'left', 'fill', 'both', 'expand', True]);
  { the first column holds the number of the record }
  FTable.Heading('#0', ['text', 'Record']);
  FTable.Column('#0', ['width', 70, 'stretch', False]);
  for I := 0 to High(Names) do
  begin
    FTable.Heading(Names[I], ['text', Names[I]]);
    FTable.Column(Names[I], ['width', cWidths[I]]);
  end;
  { green for new records, blue for changed ones }
  FTable.TagConfigure('added', ['background', '#d8f0d8']);
  FTable.TagConfigure('changed', ['background', '#d8e6f8']);
  { a double click or the Enter key opens a record }
  FTable.Bind('<Double-1>', @Opened);
  FTable.Bind('<Return>', @Opened);
end;

{ the name of a row is the number of its record }
procedure TRecordList.Opened(Event: TTkEvent);
begin
  if FTable.FocusItem <> '' then
    FOnOpen(StrToInt(FTable.FocusItem));
end;

{ shows a record, in its row or in a new one }
procedure TRecordList.Mark(Index: Integer; const Data: TRecordData;
  const Look: string);
var
  Values: PyTypes.TStringArray;
  I: Integer;
begin
  Values := nil;
  for I := 0 to High(cListed) do
    Insert(Data[cListed[I]], Values, I);
  if FTable.Exists(IntToStr(Index)) then
    FTable.Item(IntToStr(Index), ['values', Values, 'tags', Look])
  else
    FTable.Insert('', 'end', IntToStr(Index), ['text', IntToStr(Index + 1),
      'values', Values, 'tags', Look]);
end;

{ empties the list and fills it from the store }
procedure TRecordList.Fill(Store: TStore);
var
  I: Integer;
  Row: string;
begin
  for Row in FTable.GetChildren do
    FTable.Delete([Row]);
  for I := 0 to Store.Count - 1 do
    Mark(I, Store.Get(I), '');
end;

{ the keys work at once, without a click }
procedure TRecordList.FocusFirst;
var
  Names: PyTypes.TStringArray;
begin
  FTable.FocusSet;
  Names := FTable.GetChildren;
  { a row that was chosen before stays chosen }
  if (Names <> nil) and (FTable.FocusItem = '') then
  begin
    FTable.FocusItem(Names[0]);
    FTable.SelectionSet([Names[0]]);
  end;
end;

constructor TLoginDialog.Create(AParent: TMisc; const Place, Fault, AUser:
  string);
begin
  { set first, because the dialog is built inside the inherited constructor }
  FPlace := Place;
  FFault := Fault;
  User := AUser;
  { shows the dialog and comes back when it is closed }
  inherited Create(AParent, 'Log in');
end;

destructor TLoginDialog.Destroy;
begin
  FUser.Free;
  FPassword.Free;
  inherited Destroy;
end;

{ the content of the dialog; the result is the field that gets the keys }
function TLoginDialog.Body(AMaster: Tkinter.TFrame): TMisc;
var
  Login, Secret: TkTtk.TEntry;
begin
  FUser := TStringVar.Create(AMaster, User);
  FPassword := TStringVar.Create(AMaster);
  TkTtk.TLabel.Create(AMaster, ['text', 'Database ' + FPlace]).Grid(['row',
    0, 'columnspan', 2, 'pady', 6]);
  { why the last try has failed }
  if FFault <> '' then
    TkTtk.TLabel.Create(AMaster, ['text', FFault, 'foreground', 'dark red',
      'wraplength', 320]).Grid(['row', 1, 'columnspan', 2, 'pady', 6]);
  TkTtk.TLabel.Create(AMaster, ['text', 'User']).Grid(['row', 2, 'sticky',
    'w']);
  TkTtk.TLabel.Create(AMaster, ['text', 'Password']).Grid(['row', 3,
    'sticky', 'w']);
  Login := TkTtk.TEntry.Create(AMaster, ['textvariable', FUser]);
  Login.Grid(['row', 2, 'column', 1, 'padx', 6, 'pady', 2]);
  { stars instead of the letters }
  Secret := TkTtk.TEntry.Create(AMaster, ['textvariable', FPassword, 'show',
    '*']);
  Secret.Grid(['row', 3, 'column', 1, 'padx', 6, 'pady', 2]);
  Result := Login;
  { the name is known already, so the password comes next }
  if User <> '' then
    Result := Secret;
end;

{ called for OK; without a name the dialog stays open }
function TLoginDialog.Validate: Boolean;
begin
  User := FUser.Get;
  Password := FPassword.Get;
  Accepted := User <> '';
  Result := Accepted;
end;

{ ---- the program ---- }

type
  { connects the store, the settings and the views }
  TTrials = class
  private
    { the window and its look }
    FRoot: TTk;
    FStyle: TStyle;
    { where the records come from }
    FStore: TStore;
    FSettings: TSettings;
    { the two pages }
    FBook: TNotebook;
    FForm: TRecordForm;
    FList: TRecordList;
    FStatus: TStringVar;
    { what the menus show and change }
    FAutoDate, FAutoCarry: TBooleanVar;
    FTheme, FFamily: TStringVar;
    FSize: TIntVar;
    { the job that is under way, or nil }
    FJob: TWebJob;
    { what to do with its answer }
    FJobDone: TTkCommandMethod;
    FProgress: TProgressbar;
    { copied into the next new record }
    FLast: TRecordData;
    procedure BuildMenus;
    procedure SetFonts;
    procedure Tell(const Text: string);
    procedure UseStore(Store: TStore);
    procedure Save;
    procedure NewRecord;
    procedure OpenRecord(Index: Integer);
    procedure ShowList;
    procedure SelectFile;
    procedure SettingsChanged;
    procedure ReadWeather;
    procedure WeatherCame;
    procedure SendReport;
    procedure ReportSent;
    procedure StartJob(const Url, ToSend, Doing: string;
      WhenDone: TTkCommandMethod);
    procedure LookAtJob;
    function GrowthChart: TToplevel;
    function YieldChart: TToplevel;
    procedure ShowGrowth;
    procedure ShowYield;
    procedure About;
    procedure Quit;
    { the shortcut keys: Tk passes the event, which is not needed }
    procedure SaveKey(Event: TTkEvent);
    procedure NewKey(Event: TTkEvent);
    procedure ListKey(Event: TTkEvent);
    procedure QuitKey(Event: TTkEvent);
    function LogIn(const Host, Database: string): TStore;
  public
    constructor Create(const SettingsFile: string);
    destructor Destroy; override;
    { False if the user gives up }
    function OpenDatabase(const Host, Database: string): Boolean;
    procedure OpenFile(const FileName: string);
    procedure Pictures(const Directory: string);
    procedure Run;
  end;

{ the settings come first, because the look depends on them }
constructor TTrials.Create(const SettingsFile: string);
var
  Bottom: TkTtk.TFrame;
  Theme: string;
begin
  inherited Create;
  FRoot := TTk.Create;
  FRoot.Title('Greenhouse Trials');
  { the button that closes the window asks this program }
  FRoot.Protocol('WM_DELETE_WINDOW', @Quit);
  FSettings := TSettings.Create(SettingsFile);
  FStatus := TStringVar.Create(FRoot);
  try
    FSettings.Load;
  except
    { a broken file of settings is no reason not to start }
    on E: Exception do
      Tell('The settings can not be read: ' + E.Message);
  end;
  FStyle := TStyle.Create(FRoot);
  { a theme that this system does not have is left out }
  for Theme in FStyle.ThemeNames do
    if Theme = FSettings.Theme then
      FStyle.ThemeUse(Theme);
  FTheme := TStringVar.Create(FRoot, FStyle.ThemeUse);
  FAutoDate := TBooleanVar.Create(FRoot, FSettings.AutoDate);
  FAutoCarry := TBooleanVar.Create(FRoot, FSettings.AutoCarry);
  FSize := TIntVar.Create(FRoot, FSettings.FontSize);
  FFamily := TStringVar.Create(FRoot, FSettings.FontFamily);
  SetFonts;
  BuildMenus;

  { the line at the bottom: what has just happened }
  Bottom := TkTtk.TFrame.Create(FRoot);
  Bottom.Pack(['side', 'bottom', 'fill', 'x']);
  TkTtk.TLabel.Create(Bottom, ['textvariable', FStatus]).Pack(['side',
    'left', 'padx', 8, 'pady', 4]);
  { only shown while a job is under way }
  FProgress := TProgressbar.Create(Bottom, ['mode', 'indeterminate',
    'length', 120]);

  { the two pages, which Ctrl+Tab goes through }
  FBook := TNotebook.Create(FRoot);
  FBook.EnableTraversal;
  FBook.Pack(['fill', 'both', 'expand', True, 'padx', 6, 'pady', 6]);
  FForm := TRecordForm.Create(FBook, @Save, @NewRecord);
  FList := TRecordList.Create(FBook, @OpenRecord);
  FBook.Add(FForm, ['text', 'Record']);
  FBook.Add(FList, ['text', 'All Records']);
end;

destructor TTrials.Destroy;
begin
  { the thread must have ended before anything is freed }
  if FJob <> nil then
    FJob.WaitFor;
  FJob.Free;
  FStore.Free;
  FSettings.Free;
  FAutoDate.Free;
  FAutoCarry.Free;
  FTheme.Free;
  FFamily.Free;
  FSize.Free;
  FStatus.Free;
  FStyle.Free;
  { the window last, since the variables belong to it }
  FRoot.Free;
  inherited Destroy;
end;

{ all menus, and the keys for the most frequent commands }
procedure TTrials.BuildMenus;
var
  Bar, Files, Options, Go, Tools, Help, Sizes, Families, Themes: TMenu;
  Key, Shown, Name: string;
  Size: Integer;

  { a menu inside another one }
  function Menu(Parent: TMenu; const Text: string): TMenu;
  begin
    Result := TMenu.Create(Parent, ['tearoff', False]);
    Parent.AddCascade(['label', Text, 'menu', Result]);
  end;

begin
  { the keys that the system uses }
  Key := 'Control';
  Shown := 'Ctrl+';
  { aqua is the window system of macOS }
  if FRoot.Tk.Call(['tk', 'windowingsystem']).AsStr = 'aqua' then
  begin
    Key := 'Command';
    Shown := 'Command-';
  end;
  { the bar and its menus, in the order of the screen }
  Bar := TMenu.Create(FRoot, ['tearoff', False]);
  Files := Menu(Bar, 'File');
  Options := Menu(Bar, 'Options');
  Go := Menu(Bar, 'Go');
  Tools := Menu(Bar, 'Tools');
  Help := Menu(Bar, 'Help');
  { now the window shows the bar }
  FRoot['menu'] := Bar;

  Files.AddCommand(['label', 'Select File...', 'command', @SelectFile]);
  Files.AddCommand(['label', 'Save Record', 'command', @Save,
    'accelerator', Shown + 'S']);
  Files.AddSeparator;
  Files.AddCommand(['label', 'Quit', 'command', @Quit, 'accelerator',
    Shown + 'Q']);
  Go.AddCommand(['label', 'New Record', 'command', @NewRecord,
    'accelerator', Shown + 'N']);
  Go.AddCommand(['label', 'All Records', 'command', @ShowList,
    'accelerator', Shown + 'L']);
  Tools.AddCommand(['label', 'Read Weather...', 'command', @ReadWeather]);
  Tools.AddCommand(['label', 'Send Records...', 'command', @SendReport]);
  Tools.AddSeparator;
  Tools.AddCommand(['label', 'Growth Chart', 'command', @ShowGrowth]);
  Tools.AddCommand(['label', 'Yield Chart', 'command', @ShowYield]);
  Help.AddCommand(['label', 'About Greenhouse Trials...', 'command',
    @About]);

  { a check mark changes the variable, and the command stores it }
  Options.AddCheckbutton(['label', 'Fill In Today''s Date', 'variable',
    FAutoDate, 'command', @SettingsChanged]);
  Options.AddCheckbutton(['label', 'Go On With the Next Plot', 'variable',
    FAutoCarry, 'command', @SettingsChanged]);
  Options.AddSeparator;
  { sizes from 6 to 24 in steps of two }
  Sizes := Menu(Options, 'Font Size');
  Size := 6;
  while Size <= 24 do
  begin
    Sizes.AddRadiobutton(['label', IntToStr(Size), 'value', Size,
      'variable', FSize, 'command', @SettingsChanged]);
    Inc(Size, 2);
  end;
  Families := Menu(Options, 'Font');
  Families.AddRadiobutton(['label', 'As the System', 'value', '',
    'variable', FFamily, 'command', @SettingsChanged]);
  for Name in TStringArray.Create('Helvetica', 'Times', 'Courier') do
    Families.AddRadiobutton(['label', Name, 'value', Name, 'variable',
      FFamily, 'command', @SettingsChanged]);
  { whatever themes this system has }
  Themes := Menu(Options, 'Theme');
  for Name in FStyle.ThemeNames do
    Themes.AddRadiobutton(['label', Name, 'value', Name, 'variable',
      FTheme, 'command', @SettingsChanged]);

  { the text beside a menu entry is only a hint; this makes the key work }
  FRoot.Bind('<' + Key + '-s>', @SaveKey);
  FRoot.Bind('<' + Key + '-n>', @NewKey);
  FRoot.Bind('<' + Key + '-l>', @ListKey);
  FRoot.Bind('<' + Key + '-q>', @QuitKey);
end;

procedure TTrials.SaveKey(Event: TTkEvent);
begin
  Save;
end;

procedure TTrials.NewKey(Event: TTkEvent);
begin
  NewRecord;
end;

procedure TTrials.ListKey(Event: TTkEvent);
begin
  ShowList;
end;

procedure TTrials.QuitKey(Event: TTkEvent);
begin
  Quit;
end;

{ changes the named fonts, and with them all widgets that use them }
procedure TTrials.SetFonts;
var
  Name: string;
  F: TFont;
begin
  for Name in TStringArray.Create('TkDefaultFont', 'TkTextFont',
    'TkMenuFont', 'TkHeadingFont') do
  begin
    { the font belongs to Tk; the object is only a handle to it }
    F := TkFont.NameToFont(Name, FRoot);
    try
      F['size'] := FSettings.FontSize;
      if FSettings.FontFamily <> '' then
        F['family'] := FSettings.FontFamily;
    finally
      F.Free;
    end;
  end;
  { the heading above the form }
  FStyle.Configure('Heading.TLabel', ['font', Tkinter.TkTuple([
    'TkDefaultFont', FSettings.FontSize + 4, 'bold'])]);
  { rows as high as their text }
  FStyle.Configure('Treeview', ['rowheight', 2 * FSettings.FontSize + 6]);
end;

{ one procedure for all options: takes over all, shows and stores them }
procedure TTrials.SettingsChanged;
begin
  FSettings.AutoDate := FAutoDate.Get;
  FSettings.AutoCarry := FAutoCarry.Get;
  FSettings.FontSize := FSize.Get;
  FSettings.FontFamily := FFamily.Get;
  FSettings.Theme := FTheme.Get;
  { setting a theme again would only flicker }
  if FStyle.ThemeUse <> FSettings.Theme then
    FStyle.ThemeUse(FSettings.Theme);
  SetFonts;
  try
    FSettings.Save;
  except
    { the change holds all the same, until the program ends }
    on E: Exception do
      Tell('The settings are not stored: ' + E.Message);
  end;
end;

{ the line at the bottom of the window }
procedure TTrials.Tell(const Text: string);
begin
  FStatus.SetValue(Text);
end;

{ from here on the records come from this store, which is freed later }
procedure TTrials.UseStore(Store: TStore);
begin
  FStore.Free;
  FStore := Store;
  FRoot.Title('Greenhouse Trials: ' + Store.Place);
  FList.Fill(Store);
  { nothing of the old store goes into the new form }
  FLast := Default(TRecordData);
  NewRecord;
  Tell(Format('%d records', [Store.Count]));
end;

procedure TTrials.OpenFile(const FileName: string);
begin
  UseStore(TCsvStore.Create(FileName));
end;

{ asks until it works or the user gives up; nil if so }
function TTrials.LogIn(const Host, Database: string): TStore;
var
  Dialog: TLoginDialog;
  Fault, User: string;
begin
  Result := nil;
  Fault := '';
  User := '';
  repeat
    Dialog := TLoginDialog.Create(FRoot, Database + ' on ' + Host, Fault,
      User);
    { the dialog has already been closed here }
    try
      if not Dialog.Accepted then
        Exit;
      User := Dialog.User;
      try
        Result := TDatabaseStore.Create(Host, Database, User,
          Dialog.Password);
      { wrong password, no server: the dialog comes again and says why }
      except
        on E: Exception do
          Fault := E.Message;
      end;
    finally
      Dialog.Free;
    end;
  until Result <> nil;
end;

function TTrials.OpenDatabase(const Host, Database: string): Boolean;
var
  Store: TStore;
begin
  { the window should be there before the dialog }
  FRoot.Update;
  Store := LogIn(Host, Database);
  Result := Store <> nil;
  if Result then
    UseStore(Store);
end;

procedure TTrials.SelectFile;
var
  Name: string;
begin
  { a name that does not exist yet is a new file, and an old one is not
    overwritten }
  Name := TkFileDialog.AskSaveAsFileName(['title', 'File for the records',
    'defaultextension', '.csv', 'confirmoverwrite', False, 'filetypes',
    Tkinter.TkTuple([Tkinter.TkTuple(['CSV files', '*.csv'])])]);
  if Name = '' then
    Exit;
  { if the file is not ours, the old store stays }
  try
    OpenFile(Name);
  except
    on E: Exception do
      TkMessageBox.ShowError('Greenhouse Trials', E.Message);
  end;
end;

{ checks the form, stores the record and goes on with the next }
procedure TTrials.Save;
var
  Data: TRecordData;
  Index: Integer;
begin
  if not FForm.Check then
  begin
    Tell(Format('Not saved. Please look at the fields marked in red: %d',
      [Length(FForm.Faults)]));
    Exit;
  end;
  Data := FForm.Data;
  { the fields keep their content when it does not work }
  try
    Index := FStore.Save(FForm.Index, Data);
  except
    on E: Exception do
    begin
      Tell('Not saved.');
      TkMessageBox.ShowError('Greenhouse Trials',
        'The record is not saved.', ['detail', E.Message]);
      Exit;
    end;
  end;
  { colours show what has changed since the start }
  if FForm.Index < 0 then
    FList.Mark(Index, Data, 'added')
  else
    FList.Mark(Index, Data, 'changed');
  FLast := Data;
  NewRecord;
  Tell(Format('Record %d is saved, %d in all.', [Index + 1,
    FStore.Count]));
end;

{ an empty form, which may go on with the next plot }
procedure TTrials.NewRecord;
begin
  if not FSettings.AutoCarry then
    FLast := Default(TRecordData);
  FForm.ShowNew(FSettings.AutoDate, FLast);
  FBook.Select(FForm);
end;

{ a record from the list }
procedure TTrials.OpenRecord(Index: Integer);
begin
  FForm.ShowRecord(Index, FStore.Get(Index));
  FBook.Select(FForm);
  Tell('');
end;

{ the list, ready for the keys }
procedure TTrials.ShowList;
begin
  FBook.Select(FList);
  FList.FocusFirst;
end;

{ ---- over the net }

{ the text that is there already can be changed or kept }
{ asks for an address; False if the user gives up }
function AskAddress(const Title, Prompt: string; var Url: string): Boolean;
var
  Given: TTkValue;
begin
  Given := TkSimpleDialog.AskString(Title, Prompt, ['initialvalue', Url]);
  Result := not Given.IsNone and (Trim(Given.AsStr) <> '');
  if Result then
    Url := Trim(Given.AsStr);
end;

{ starts a job in a thread, and looks at it ten times a second }
procedure TTrials.StartJob(const Url, ToSend, Doing: string;
  WhenDone: TTkCommandMethod);
begin
  { the address was changed, so it is stored }
  SettingsChanged;
  FJobDone := WhenDone;
  FJob := TWebJob.Create(Url, ToSend);
  Tell(Doing);
  FProgress.Pack(['side', 'right', 'padx', 8]);
  FProgress.Start;
  FRoot.After(100, @LookAtJob);
end;

procedure TTrials.LookAtJob;
begin
  { only the thread of the window may touch widgets, so the job does not
    report but is looked at }
  if not FJob.Done then
  begin
    FRoot.After(100, @LookAtJob);
    Exit;
  end;
  { the thread has ended, or will do so at once }
  FJob.WaitFor;
  FProgress.Stop;
  FProgress.PackForget;
  { nothing is done with an answer that did not come }
  try
    if FJob.Fault <> '' then
      Tell('It did not work: ' + FJob.Fault)
    else
      FJobDone();
  finally
    FreeAndNil(FJob);
  end;
end;

{ only one job at a time }
procedure TTrials.ReadWeather;
begin
  if (FJob = nil) and AskAddress('Read weather', 'Address of a weather ' +
    'station that answers in JSON'#10'with humidity, light and temperature',
    FSettings.WeatherUrl) then
    StartJob(FSettings.WeatherUrl, '', 'Reading the weather ...',
      @WeatherCame);
end;

{ puts the values of the answer into the form }
procedure TTrials.WeatherCame;
var
  V: TJsonValue;
  I, J, Found: Integer;
begin
  Found := 0;
  try
    V := Json.JsonParse(FJob.Answer);
  except
    on E: EJsonError do
    begin
      Tell('The weather station does not answer in JSON.');
      Exit;
    end;
  end;
  { names as in the database; anything else in the answer is ignored }
  for I := 0 to High(V.Keys) do
    for J := cHumidity to cTemperature do
      if (V.Keys[I] = cColumns[J]) and (V.Values[I].Kind = jkNumber) then
      begin
        FForm[cCaptions[J]] := Format('%.2f', [V.Values[I].NumberValue]);
        Inc(Found);
      end;
  Tell(Format('%d values of the weather station are filled in.', [Found]));
end;

{ all records as one CSV text }
procedure TTrials.SendReport;
begin
  if (FJob = nil) and AskAddress('Send records', 'Address that takes the ' +
    'records as a CSV file', FSettings.ReportUrl) then
    StartJob(FSettings.ReportUrl, FStore.ToCsv, 'Sending the records ...',
      @ReportSent);
end;

{ the answer itself does not matter }
procedure TTrials.ReportSent;
begin
  Tell(Format('%d records are sent.', [FStore.Count]));
end;

{ ---- charts }

{ a window with a line for each lab }
function TTrials.GrowthChart: TToplevel;
var
  View: TChartView;
  Lab: string;
  Days, Means: TDoubleArray;
begin
  Result := TToplevel.Create(FRoot);
  Result.Title('Growth');
  View := TChartView.Create(Result, 640, 400);
  View.Pack(['fill', 'both', 'expand', True]);
  View.Title := 'Median height of the plants';
  View.XTitle := 'Days since the first record';
  View.YTitle := 'Height in cm';
  for Lab in cLabs do
  begin
    FStore.DailyMeans(Lab, cMedHeight, Days, Means);
    { a lab without records has no line }
    if Days <> nil then
      View.AddLine('Lab ' + Lab, Days, Means);
  end;
end;

{ a window with a bar for each lab }
function TTrials.YieldChart: TToplevel;
var
  View: TChartView;
begin
  Result := TToplevel.Create(FRoot);
  Result.Title('Yield');
  View := TChartView.Create(Result, 640, 400);
  View.Pack(['fill', 'both', 'expand', True]);
  View.Title := 'Fruit counted';
  View.XTitle := 'Lab';
  View.YTitle := 'Fruit';
  { a word below each bar instead of a number }
  View.SetCategories(cLabs);
  View.AddBars('Fruit', TDoubleArray.Create(0, 1, 2, 3),
    FStore.LabTotals(cFruit));
end;

{ an empty chart would not help }
procedure TTrials.ShowGrowth;
begin
  if FStore.Count = 0 then
    Tell('There are no records yet.')
  else
    GrowthChart;
end;

procedure TTrials.ShowYield;
begin
  if FStore.Count = 0 then
    Tell('There are no records yet.')
  else
    YieldChart;
end;

procedure TTrials.About;
begin
  TkMessageBox.ShowInfo('Greenhouse Trials', 'Greenhouse Trials', [
    'detail', 'Data entry with the Tkinter units of this library.']);
end;

{ ends the main loop, and Run comes back }
procedure TTrials.Quit;
begin
  FRoot.Quit;
end;

{ from here on Tk calls the methods above }
procedure TTrials.Run;
begin
  FRoot.MainLoop;
end;

{ makes records through the form, as a user would, and saves pictures }
procedure TTrials.Pictures(const Directory: string);
var
  Data: TRecordData;
  Day, Lab, Plot: Integer;
  Window: TToplevel;

  { one picture of the whole screen }
  procedure Picture(const Name: string);
  begin
    FRoot.Update;
    FRoot.After(300);
    FRoot.Update;
    { the program import belongs to ImageMagick }
    ExecuteProcess(FileSearch('import', GetEnvironmentVariable('PATH')),
      ['-window', 'root', IncludeTrailingPathDelimiter(Directory) + Name +
      '.png']);
  end;

  { whole numbers of tenths become a text with one decimal place }
  function Tenths(Value: Integer): string;
  begin
    Result := Format('%d.%d', [Value div 10, Value mod 10]);
  end;

begin
  { the corner of the screen }
  FRoot.Geometry('+0+0');
  { eight visits, three days apart, with two plots in each lab }
  for Day := 0 to 7 do
    for Lab := 0 to High(cLabs) do
      for Plot := 1 to 2 do
      begin
        Data := Default(TRecordData);
        Data[0] := FormatDateTime('yyyy"-"mm"-"dd', EncodeDate(2024, 5, 1) +
          3 * Day);
        Data[1] := cTimes[Plot];
        Data[2] := 'J. Simms';
        Data[3] := cLabs[Lab];
        Data[4] := IntToStr(Plot);
        Data[5] := Format('AX4%d%d', [Lab, Plot]);
        { values within the limits of the form; the heights grow at another
          pace in each lab }
        Data[6] := Tenths(240 + 3 * Day + Lab);
        Data[7] := Tenths(700 - 10 * Lab);
        Data[8] := Tenths(215 + Day);
        Data[9] := 'False';
        Data[10] := '12';
        Data[11] := IntToStr(3 * Day + Lab);
        Data[12] := IntToStr(Day * (Lab + 1));
        Data[13] := Tenths(40 + (18 + 3 * Lab) * Day);
        Data[14] := Tenths(75 + (31 + 4 * Lab) * Day);
        Data[15] := Tenths(60 + (24 + 4 * Lab) * Day + Plot);
        { -1: a new record }
        FForm.ShowRecord(-1, Data);
        Save;
        { day by day two records for each of the four labs }
        if FStore.Count <> 8 * Day + 2 * Lab + Plot then
          raise Exception.Create('a record is not saved: ' + FStatus.Get);
      end;
  FForm[cCaptions[cSeed]] := 'AX500';
  FForm[cCaptions[cHumidity]] := '26.1';
  { the fields after the humidity are empty: Save complains }
  Save;
  Picture('form');
  { changes the fourth record }
  OpenRecord(3);
  FForm[cCaptions[cFruit]] := '7';
  Save;
  ShowList;
  Picture('list');
  Window := GrowthChart;
  Window.Geometry('+300+200');
  Picture('growth');
  Window.DestroyWidget;
  Window := YieldChart;
  Window.Geometry('+300+200');
  Picture('yield');
end;

var
  Trials: TTrials;
  FileName, Pictures: string;
begin
  { the same decimal point everywhere, because the values are stored as texts
    }
  DefaultFormatSettings.DecimalSeparator := '.';
  Pictures := '';
  { the settings of the user stay out of the pictures }
  if ParamStr(1) = '--picture' then
    Pictures := IncludeTrailingPathDelimiter(ParamStr(2));
  if Pictures <> '' then
    Trials := TTrials.Create(Pictures + 'settings.json')
  else
    { the folder that the system has for the settings of programs }
    Trials := TTrials.Create(GetAppConfigDir(False) + 'settings.json');
  try
    if Pictures <> '' then
    begin
      Trials.OpenFile(Pictures + 'trials.csv');
      Trials.Pictures(Pictures);
    end
    else if ParamStr(1) = '--database' then
    begin
      { nothing to do when the user gives up }
      if Trials.OpenDatabase(ParamStr(2), ParamStr(3)) then
        Trials.Run;
    end
    else
    begin
      FileName := ParamStr(1);
      { in the folder the program was started from }
      if FileName = '' then
        FileName := 'trials.csv';
      Trials.OpenFile(FileName);
      Trials.Run;
    end;
  finally
    Trials.Free;
  end;
end.
