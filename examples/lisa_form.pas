program lisa_form;

{ Data entry form: a program with windows, menus, checks and a file, without
  Lazarus. It is of the kind that books on Tkinter build up: fields of many
  types, a table of the records, and a CSV file.

    fpc -Fu../units/fpc/*/ -Fu../units/extras/*/ lisa_form.pas
    ./lisa_form             with the look of the Apple Lisa
    ./lisa_form --plain     with the look of the system

  It needs the Tcl/Tk libraries, as Python's tkinter does: see the header
  of the unit TclTk. --picture FILE (Linux with ImageMagick) fills in some
  records, saves a picture of the screen and ends. }

{$mode objfpc}{$H+}

uses
  {$ifdef unix}cthreads,{$endif}
  Classes, SysUtils, Tkinter, TkTtk, TkMessageBox, TkFileDialog, LisaLook;

type
  { one record as text, for the samples below }
  TSample = record
    Plot, Crop, Weather, Height, Notes: string;
    Watered: Boolean;
  end;

  { the program }
  TGardenLog = class
  private
    FRoot: TTk;
    { only with the look of the Lisa; nil otherwise }
    FDesktop: TLisaDesktop;
    FFormWindow, FTableWindow: TLisaWindow;
    { what the fields hold; a change on the screen changes these and the other
      way round }
    FPlot, FCrop, FWeather, FHeight, FStatus: TStringVar;
    FWatered: TBooleanVar;
    FNotes: TText;
    FPlotBox: TCombobox;
    FTable: TTreeview;
    { the size of one Lisa pixel on this screen; all measures are multiples of
      it }
    FUnit: Integer;
    procedure BuildMenus;
    procedure BuildForm(Parent: TMisc);
    procedure BuildTable(Parent: TMisc);
    function Field(Parent: TMisc; const Text: string;
      Row: Integer): TkTtk.TLabel;
    procedure Save;
    procedure Clear;
    procedure About;
    procedure Export;
    procedure RemoveRow;
    procedure CloseForm;
  public
    constructor Create(Lisa: Boolean);
    destructor Destroy; override;
    procedure Enter(const S: TSample);
    procedure Picture(const FileName: string);
    procedure Run;
  end;

constructor TGardenLog.Create(Lisa: Boolean);
var
  Left, Right: TMisc;
begin
  inherited Create;
  FRoot := TTk.Create;
  FRoot.Title('Garden Log');
  { for the look of the system 1 is right }
  FUnit := 1;
  if Lisa then
  begin
    { colours, fonts and the shapes of the widgets }
    LisaLook.UseLisaLook(FRoot);
    FUnit := LisaLook.LisaScale(FRoot);
    { the grey surface with the menu bar on top }
    FDesktop := TLisaDesktop.Create(FRoot);
    FDesktop.Pack(['fill', 'both', 'expand', True]);
    FDesktop.Surface.Configure(['width', 760 * FUnit, 'height',
      440 * FUnit]);
    { the windows lie on the desktop, not on the screen }
    FTableWindow := TLisaWindow.Create(FDesktop, 'Records', 350, 60, 385,
      300);
    FTableWindow.AddGrowBox;
    FFormWindow := TLisaWindow.Create(FDesktop, 'New Record', 24, 24);
    { the icon in the title bar closes it }
    FFormWindow.OnClose := @CloseForm;
    { both looks have a place for the form and one for the table }
    Left := FFormWindow.Body;
    Right := FTableWindow.Body;
  end
  else
  begin
    { plain: two frames side by side }
    Left := TkTtk.TFrame.Create(FRoot);
    TkTtk.TFrame(Left).Pack(['side', 'left', 'fill', 'y']);
    Right := TkTtk.TFrame.Create(FRoot);
    TkTtk.TFrame(Right).Pack(['side', 'left', 'fill', 'both', 'expand',
      True]);
  end;
  BuildMenus;
  BuildTable(Right);
  BuildForm(Left);
  if FFormWindow <> nil then
    FFormWindow.Activate;
end;

destructor TGardenLog.Destroy;
begin
  { Tk frees all widgets with their window }
  FRoot.Free;
  inherited Destroy;
end;

procedure TGardenLog.BuildMenus;
var
  { the same commands for both looks; only the bars differ }
  Bar, Files, Edit: TMenu;
begin
  if FDesktop <> nil then
  begin
    Files := FDesktop.AddMenu('File/Print');
    Edit := FDesktop.AddMenu('Edit');
  end
  else
  begin
    { a normal menu bar; tearoff would let menus be torn off as windows }
    Bar := TMenu.Create(FRoot);
    Files := TMenu.Create(Bar, ['tearoff', False]);
    Edit := TMenu.Create(Bar, ['tearoff', False]);
    Bar.AddCascade(['label', 'File', 'menu', Files]);
    Bar.AddCascade(['label', 'Edit', 'menu', Edit]);
    { now the window shows it }
    FRoot['menu'] := Bar;
  end;
  Files.AddCommand(['label', 'About Garden Log...', 'command', @About]);
  Files.AddSeparator;
  Files.AddCommand(['label', 'Save as CSV...', 'command', @Export]);
  Files.AddSeparator;
  Files.AddCommand(['label', 'Quit', 'command', @FRoot.Quit]);
  Edit.AddCommand(['label', 'Clear Form', 'command', @Clear]);
  Edit.AddCommand(['label', 'Remove Selected Record', 'command',
    @RemoveRow]);
end;

{ a label in the first column }
function TGardenLog.Field(Parent: TMisc; const Text: string;
  Row: Integer): TkTtk.TLabel;
begin
  Result := TkTtk.TLabel.Create(Parent, ['text', Text]);
  Result.Grid(['row', Row, 'column', 0, 'sticky', 'w', 'padx',
    Tkinter.TkTuple([12 * FUnit, 8 * FUnit]), 'pady', 4 * FUnit]);
end;

procedure TGardenLog.BuildForm(Parent: TMisc);
const
  Kinds: array[0..2] of string = ('Sunny', 'Cloudy', 'Rain');
var
  F, Row: TkTtk.TFrame;
  Kind: string;
  Wide: TTkValue;
begin
  { one variable for each field }
  FPlot := TStringVar.Create(FRoot);
  FCrop := TStringVar.Create(FRoot);
  FWeather := TStringVar.Create(FRoot);
  FHeight := TStringVar.Create(FRoot);
  FStatus := TStringVar.Create(FRoot);
  FWatered := TBooleanVar.Create(FRoot);
  { options that all fields share, given once }
  Wide := Tkinter.TkDict(['column', 1, 'sticky', 'we', 'pady', 4 * FUnit,
    'padx', Tkinter.TkTuple([0, 12 * FUnit])]);

  { the second column takes what is left of the width }
  F := TkTtk.TFrame.Create(Parent);
  F.Pack(['fill', 'both', 'expand', True, 'pady', 8 * FUnit]);
  F.ColumnConfigure(1, ['weight', 1]);

  Field(F, 'Plot', 0);
  { one of these only, nothing can be typed }
  FPlotBox := TCombobox.Create(F, ['textvariable', FPlot, 'state',
    'readonly', 'values', Tkinter.TkTuple(['North 1', 'North 2', 'South 1',
    'Greenhouse'])]);
  FPlotBox.Grid([Wide, 'row', 0]);
  Field(F, 'Crop', 1);
  TkTtk.TEntry.Create(F, ['textvariable', FCrop]).Grid([Wide, 'row', 1]);
  Field(F, 'Height (cm)', 2);
  { from is a word of Python, hence from_ as in tkinter }
  TkTtk.TSpinbox.Create(F, ['textvariable', FHeight, 'from_', 0, 'to', 300,
    'increment', 0.5]).Grid([Wide, 'row', 2]);
  Field(F, 'Weather', 3);
  Row := TkTtk.TFrame.Create(F);
  Row.Grid([Wide, 'row', 3]);
  { three buttons on one variable: only one can be on }
  for Kind in Kinds do
    TkTtk.TRadiobutton.Create(Row, ['text', Kind, 'value', Kind,
      'variable', FWeather]).Pack(['side', 'left', 'padx',
      Tkinter.TkTuple([0, 10 * FUnit])]);
  TkTtk.TCheckbutton.Create(F, ['text', 'Watered today', 'variable',
    FWatered]).Grid([Wide, 'row', 4]);
  Field(F, 'Notes', 5);
  { a text of several lines has no variable }
  FNotes := TText.Create(F, ['width', 28, 'height', 4, 'wrap', 'word',
    'font', 'TkTextFont']);
  FNotes.Grid([Wide, 'row', 5]);

  { the buttons below, to the right }
  Row := TkTtk.TFrame.Create(F);
  Row.Grid(['row', 6, 'column', 0, 'columnspan', 2, 'sticky', 'e', 'padx',
    9 * FUnit, 'pady', Tkinter.TkTuple([8 * FUnit, 0])]);
  TkTtk.TButton.Create(Row, ['text', 'Clear', 'command', @Clear]).Pack(
    ['side', 'left', 'padx', 6 * FUnit]);
  TkTtk.TButton.Create(Row, ['text', 'Save', 'command', @Save, 'default',
    'active']).Pack(['side', 'left']);
  { the values at the start }
  Clear;
end;

{ the list of the records }
procedure TGardenLog.BuildTable(Parent: TMisc);
const
  Columns: array[0..4] of string = ('Plot', 'Crop', 'cm', 'Weather',
    'Watered');
  { the width of each column for one unit }
  Widths: array[0..4] of Integer = (85, 85, 45, 70, 70);
var
  Bar: TkTtk.TScrollbar;
  N: Integer;
begin
  { the bar and the table move each other }
  Bar := TkTtk.TScrollbar.Create(Parent, ['orient', 'vertical']);
  FTable := TTreeview.Create(Parent, ['columns', Tkinter.TkTuple(['Plot',
    'Crop', 'cm', 'Weather', 'Watered']), 'show', 'headings',
    'yscrollcommand', @Bar.SetArgs]);
  Bar['command'] := @FTable.YViewArgs;
  if FDesktop <> nil then
  begin
    { above the box that changes the size }
    Bar.Pack(['side', 'right', 'fill', 'y', 'pady',
      Tkinter.TkTuple([0, 15 * FUnit])]);
    { without the lines of the normal style }
    FTable['style'] := 'Plain.Treeview';
  end
  else
    Bar.Pack(['side', 'right', 'fill', 'y']);
  FTable.Pack(['side', 'left', 'fill', 'both', 'expand', True]);
  { headings and widths }
  for N := 0 to High(Columns) do
  begin
    FTable.Heading(Columns[N], ['text', Columns[N]]);
    FTable.Column(Columns[N], ['width', Widths[N] * FUnit, 'minwidth',
      30 * FUnit]);
  end;
end;

{ checks the form and adds a row }
procedure TGardenLog.Save;
var
  Height: Double;
  Watered: string;
begin
  if (FPlot.Get = '') or (Trim(FCrop.Get) = '') then
  begin
    TkMessageBox.ShowWarning('Garden Log',
      'A record needs a plot and a crop.', ['parent', FRoot]);
    Exit;
  end;
  if not TryStrToFloat(FHeight.Get, Height, DefaultFormatSettings) or
    { a height below 0 makes no sense }
    (Height < 0) then
  begin
    TkMessageBox.ShowWarning('Garden Log', 'The height is not a number.',
      ['parent', FRoot, 'detail', 'Enter it in centimeters.']);
    Exit;
  end;
  Watered := 'no';
  if FWatered.Get then
    Watered := 'yes';
  { the new row is scrolled into view }
  FTable.See(FTable.Insert('', 'end', ['values', Tkinter.TkTuple([FPlot.Get,
    Trim(FCrop.Get), FHeight.Get, FWeather.Get, Watered])]));
  Clear;
end;

{ the values of an empty form }
procedure TGardenLog.Clear;
begin
  FPlot.SetValue('');
  FCrop.SetValue('');
  FHeight.SetValue('0');
  FWeather.SetValue('Sunny');
  FWatered.SetValue(False);
  FNotes.Delete('1.0', 'end');
end;

{ a box with a few words }
procedure TGardenLog.About;
begin
  TkMessageBox.ShowInfo('Garden Log', 'Garden Log', ['parent', FRoot,
    'detail', 'Written in Free Pascal with the unit Tkinter.']);
end;

{ writes the table as a CSV file }
procedure TGardenLog.Export;
var
  Name, Id, Line: string;
  Lines: TStringList;
  V: TTkValue;
  N: Integer;
begin
  Name := TkFileDialog.AskSaveAsFileName(['parent', FRoot,
    'defaultextension', '.csv', 'initialfile', 'garden.csv']);
  { cancelled }
  if Name = '' then
    Exit;
  Lines := TStringList.Create;
  try
    Lines.Add('plot,crop,height,weather,watered');
    { row by row in the order of the screen }
    for Id in FTable.GetChildren do
    begin
      V := FTable.Item(Id, ['values']);
      Line := '';
      for N := 0 to V.Count - 1 do
      begin
        if N > 0 then
          Line := Line + ',';
        { every value in quotes, those inside it doubled }
        Line := Line + AnsiQuotedStr(V[N].AsStr, '"');
      end;
      Lines.Add(Line);
    end;
    Lines.SaveToFile(Name);
  finally
    Lines.Free;
  end;
end;

procedure TGardenLog.RemoveRow;
begin
  { nothing happens when no row is chosen }
  if Length(FTable.Selection) > 0 then
    FTable.Delete([TTkValue(FTable.Selection)]);
end;

{ the form is the program, so closing it ends it }
procedure TGardenLog.CloseForm;
begin
  if TkMessageBox.AskYesNo('Garden Log', 'Quit Garden Log?',
    ['parent', FRoot]) then
    FRoot.Quit;
end;

{ fills in the form as if somebody had typed }
procedure TGardenLog.Enter(const S: TSample);
begin
  FPlot.SetValue(S.Plot);
  FCrop.SetValue(S.Crop);
  FHeight.SetValue(S.Height);
  FWeather.SetValue(S.Weather);
  FWatered.SetValue(S.Watered);
  FNotes.Insert('1.0', S.Notes);
end;

{ for the picture in the documentation: twelve records, one more in the form }
procedure TGardenLog.Picture(const FileName: string);
const
  Samples: array[0..11] of TSample = (
    (Plot: 'North 1'; Crop: 'Beans'; Weather: 'Sunny'; Height: '31.5';
      Notes: ''; Watered: True),
    (Plot: 'North 1'; Crop: 'Peas'; Weather: 'Sunny'; Height: '44';
      Notes: ''; Watered: True),
    (Plot: 'North 2'; Crop: 'Maize'; Weather: 'Cloudy'; Height: '120';
      Notes: ''; Watered: False),
    (Plot: 'South 1'; Crop: 'Pumpkin'; Weather: 'Rain'; Height: '27.5';
      Notes: ''; Watered: False),
    (Plot: 'South 1'; Crop: 'Carrots'; Weather: 'Rain'; Height: '18';
      Notes: ''; Watered: False),
    (Plot: 'Greenhouse'; Crop: 'Tomatoes'; Weather: 'Sunny'; Height: '96';
      Notes: ''; Watered: True),
    (Plot: 'Greenhouse'; Crop: 'Basil'; Weather: 'Sunny'; Height: '22';
      Notes: ''; Watered: True),
    (Plot: 'North 2'; Crop: 'Onions'; Weather: 'Cloudy'; Height: '35';
      Notes: ''; Watered: True),
    (Plot: 'South 1'; Crop: 'Spinach'; Weather: 'Sunny'; Height: '14.5';
      Notes: ''; Watered: True),
    (Plot: 'North 1'; Crop: 'Leeks'; Weather: 'Rain'; Height: '41';
      Notes: ''; Watered: False),
    (Plot: 'North 2'; Crop: 'Lettuce'; Weather: 'Rain'; Height: '12';
      Notes: ''; Watered: False),
    (Plot: 'South 1'; Crop: 'Potatoes'; Weather: 'Cloudy'; Height: '55';
      Notes: ''; Watered: True));
  Last: TSample = (Plot: 'Greenhouse'; Crop: 'Peppers'; Weather: 'Cloudy';
    Height: '38.5'; Notes: 'First flowers. Move the pots closer to the ' +
      'south window.'; Watered: True);
var
  S: TSample;
begin
  { the corner of the screen }
  FRoot.Geometry('+0+0');
  FRoot.Update;
  for S in Samples do
  begin
    Enter(S);
    Save;
  end;
  { the ninth row is chosen }
  FTable.SelectionSet([FTable.GetChildren[8]]);
  Enter(Last);
  { gives the system time to draw everything }
  FRoot.Update;
  FRoot.After(200);
  FRoot.Update;
  { the program import belongs to ImageMagick }
  ExecuteProcess(FileSearch('import', GetEnvironmentVariable('PATH')),
    ['-window', 'root', FileName]);
end;

{ from here on Tk calls the methods above }
procedure TGardenLog.Run;
begin
  FRoot.MainLoop;
end;

var
  Log: TGardenLog;
begin
  { any other argument leaves the look of the Lisa }
  Log := TGardenLog.Create(ParamStr(1) <> '--plain');
  try
    { the last two arguments }
    if ParamStr(ParamCount - 1) = '--picture' then
      Log.Picture(ParamStr(ParamCount))
    else
      Log.Run;
  finally
    Log.Free;
  end;
end.
