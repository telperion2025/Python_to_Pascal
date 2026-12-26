unit TkFileDialog;

{ TkFileDialog - Free Pascal port of Python's tkinter.filedialog: the file
  dialogs of the system, and dialogs that are drawn with Tk widgets.

  Translated from CPython 3.12, Lib/tkinter/filedialog.py.

    Name := AskOpenFileName(['title', 'Open', 'filetypes', TkTuple([
      TkTuple(['Text', '*.txt']), TkTuple(['All files', '*'])])]);
    if Name <> '' then ...

  Adaptations:
  - A canceled dialog gives '' for a name, and an empty array for names.
    Python gives '' or an empty tuple.
  - askopenfile and its kin return streams, which the caller frees, or
    nil. Mode is that of TFileStream.
  - FileDialog.go returns '' for None. A FileDialog belongs to its window
    and is freed with it. The attributes top, files, dirs and so on are
    properties with the same names, except DirsList, FilesList and Filter
    and Selection, which end in Entry. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Classes, PyTypes, Tkinter, TkCommonDialog;

type
  { tkinter.filedialog.FileDialog: the standard file selection dialog, no
    checks on selected file. }
  TFileDialog = class(TTkObject)
  private
    FMaster: TMisc;
    FTop: TToplevel;
    FDirectory, FHow: string;
    FBotFrame, FMidFrame: TFrame;
    FSelection, FFilter: TEntry;
    FFilesBar, FDirsBar: TScrollbar;
    FFiles, FDirs: TListbox;
    FOkButton, FFilterButton, FCancelButton: TButton;
    procedure FilesSelectEvent(Event: TTkEvent);
    procedure DirsSelectEvent(Event: TTkEvent);
  protected
    { the class attribute title }
    function DefaultTitle: string; virtual;
  public
    constructor Create(AMaster: TMisc; const ATitle: string = '');
    destructor Destroy; override;
    function TclName: string; override;
    { shows the dialog; the result is a file name, or '' if the user
      cancels. Key: the directory and the pattern are those that the last
      dialog with this key had. }
    function Go(const DirOrFile: string = '.'; const Pattern: string = '*';
      const Default: string = ''; const Key: string = ''): string;
    procedure Quit(const How: string = '');
    procedure OkCommand; virtual;
    procedure FilterCommand; virtual;
    procedure CancelCommand; virtual;
    procedure GetFilter(out Dir, Pat: string);
    procedure SetFilter(const Dir, Pat: string);
    function GetSelection: string;
    procedure SetSelection(const FileName: string);
    property Master: TMisc read FMaster;
    property Top: TToplevel read FTop;
    property Directory: string read FDirectory;
    property BotFrame: TFrame read FBotFrame;
    property MidFrame: TFrame read FMidFrame;
    property SelectionEntry: TEntry read FSelection;
    property FilterEntry: TEntry read FFilter;
    property FilesList: TListbox read FFiles;
    property DirsList: TListbox read FDirs;
    property OkButton: TButton read FOkButton;
    property FilterButton: TButton read FFilterButton;
    property CancelButton: TButton read FCancelButton;
  end;

  { File selection dialog which checks that the file exists. }
  TLoadFileDialog = class(TFileDialog)
  protected
    function DefaultTitle: string; override;
  public
    procedure OkCommand; override;
  end;

  { File selection dialog which checks that the file may be created. }
  TSaveFileDialog = class(TFileDialog)
  protected
    function DefaultTitle: string; override;
  public
    procedure OkCommand; override;
  end;

  { _Dialog: options defaultextension, filetypes, initialdir, initialfile,
    parent, title, typevariable }
  TSystemFileDialog = class(TCommonDialog)
  private
    FFileName: TTkValue;
  protected
    function FixResult(Widget: TMisc;
      const Value: TTkValue): TTkValue; override;
  public
    { the last result }
    property FileName: TTkValue read FFileName;
  end;

  { tkinter.filedialog.Open: also the option multiple }
  TOpenDialog = class(TSystemFileDialog)
  protected
    function Command: string; override;
    function FixResult(Widget: TMisc;
      const Value: TTkValue): TTkValue; override;
  end;

  { tkinter.filedialog.SaveAs }
  TSaveAsDialog = class(TSystemFileDialog)
  protected
    function Command: string; override;
  end;

  { tkinter.filedialog.Directory: options initialdir, mustexist, parent and
    title }
  TDirectoryDialog = class(TCommonDialog)
  private
    FDirectory: string;
  protected
    function Command: string; override;
    function FixResult(Widget: TMisc;
      const Value: TTkValue): TTkValue; override;
  public
    property Directory: string read FDirectory;
  end;

  TStreamArray = array of TFileStream;

{ Ask for a filename to open. }
function AskOpenFileName(const Pairs: array of TTkValue): string;
{ Ask for a filename to save as. }
function AskSaveAsFileName(const Pairs: array of TTkValue): string;
{ Ask for multiple filenames to open. }
function AskOpenFileNames(const Pairs: array of TTkValue): TStringArray;
{ Ask for a filename to open, and return the opened file. }
function AskOpenFile(const Pairs: array of TTkValue;
  Mode: Word = fmOpenRead): TFileStream;
function AskOpenFiles(const Pairs: array of TTkValue;
  Mode: Word = fmOpenRead): TStreamArray;
{ Ask for a filename to save as, and return the opened file. }
function AskSaveAsFile(const Pairs: array of TTkValue;
  Mode: Word = fmCreate): TFileStream;
{ Ask for a directory, and return the file name. }
function AskDirectory(const Pairs: array of TTkValue): string;

implementation

uses
  SysUtils, Csv, OsPath, FnMatch, TkSimpleDialog, TkDialog;

type
  { where a dialog with a key was when it was last used }
  TDialogState = record
    Key, Directory, Pattern: string;
  end;

var
  DialogStates: array of TDialogState;
  { os.path }
  PathLib: TPathLib;

{ -1 if the key is new }
function FindState(const Key: string): Integer;
begin
  Result := High(DialogStates);
  while (Result >= 0) and (DialogStates[Result].Key <> Key) do
    Dec(Result);
end;

{ ---- FileDialog ---- }

{ The bindings of the class come before those of the widget, so that these
  find the new selection. }
procedure ClassFirst(W: TMisc);
var
  Tags: TStringArray;
  First: string;
  N: Integer;
begin
  { the first tag is the widget itself; it goes to the end }
  Tags := W.BindTags;
  First := Tags[0];
  for N := 0 to High(Tags) - 1 do
    Tags[N] := Tags[N + 1];
  Tags[High(Tags)] := First;
  W.BindTags(Tags);
end;

{ builds the window; Go shows it }
constructor TFileDialog.Create(AMaster: TMisc; const ATitle: string);
var
  S: string;
begin
  inherited Create;
  S := ATitle;
  if S = '' then
    S := DefaultTitle;
  { any window will do if none is given }
  if AMaster = nil then
    AMaster := GetDefaultRoot;
  FMaster := AMaster;
  FTop := TToplevel.Create(AMaster);
  SetOwner(FTop);
  FTop.Title(S);
  FTop.IconName(S);
  SetupDialogWindow(FTop);

  { the buttons at the bottom }
  FBotFrame := TFrame.Create(FTop);
  FBotFrame.Pack(['side', 'bottom', 'fill', 'x']);

  { the name of the file }
  FSelection := TEntry.Create(FTop);
  FSelection.Pack(['side', 'bottom', 'fill', 'x']);
  FSelection.Bind('<Return>', @OkCommand);

  { the folder and the pattern }
  FFilter := TEntry.Create(FTop);
  FFilter.Pack(['side', 'top', 'fill', 'x']);
  FFilter.Bind('<Return>', @FilterCommand);

  { the two lists beside each other }
  FMidFrame := TFrame.Create(FTop);
  FMidFrame.Pack(['expand', 1, 'fill', 'both']);

  { the files, with a scroll bar }
  FFilesBar := TScrollbar.Create(FMidFrame);
  FFilesBar.Pack(['side', 'right', 'fill', 'y']);
  FFiles := TListbox.Create(FMidFrame, ['exportselection', 0,
    'yscrollcommand', TkTuple([FFilesBar, 'set'])]);
  FFiles.Pack(['side', 'right', 'expand', 1, 'fill', 'both']);
  ClassFirst(FFiles);
  FFiles.Bind('<ButtonRelease-1>', @FilesSelectEvent);
  FFiles.Bind('<Double-ButtonRelease-1>', @OkCommand);
  FFilesBar.Config(['command', TkTuple([FFiles, 'yview'])]);

  { the folders in the same way }
  FDirsBar := TScrollbar.Create(FMidFrame);
  FDirsBar.Pack(['side', 'left', 'fill', 'y']);
  FDirs := TListbox.Create(FMidFrame, ['exportselection', 0,
    'yscrollcommand', TkTuple([FDirsBar, 'set'])]);
  FDirs.Pack(['side', 'left', 'expand', 1, 'fill', 'both']);
  FDirsBar.Config(['command', TkTuple([FDirs, 'yview'])]);
  ClassFirst(FDirs);
  FDirs.Bind('<ButtonRelease-1>', @DirsSelectEvent);
  FDirs.Bind('<Double-ButtonRelease-1>', @FilterCommand);

  { the three buttons }
  FOkButton := TButton.Create(FBotFrame, ['text', 'OK', 'command',
    @OkCommand]);
  FOkButton.Pack(['side', 'left']);
  FFilterButton := TButton.Create(FBotFrame, ['text', 'Filter', 'command',
    @FilterCommand]);
  FFilterButton.Pack(['side', 'left', 'expand', 1]);
  FCancelButton := TButton.Create(FBotFrame, ['text', 'Cancel', 'command',
    @CancelCommand]);
  FCancelButton.Pack(['side', 'right']);

  { closing the window is the same as Cancel }
  FTop.Protocol('WM_DELETE_WINDOW', @CancelCommand);
  FTop.Bind('<Alt-w>', @CancelCommand);
  FTop.Bind('<Alt-W>', @CancelCommand);
end;

destructor TFileDialog.Destroy;
begin
  if (FTop <> nil) and FTop.Alive then
    FTop.DestroyWidget;
  inherited Destroy;
end;

function TFileDialog.TclName: string;
begin
  Result := FTop.TclName;
end;

function TFileDialog.DefaultTitle: string;
begin
  Result := 'File Selection Dialog';
end;

{ shows the dialog and waits; the result is empty after Cancel }
function TFileDialog.Go(const DirOrFile, Pattern, Default,
  Key: string): string;
var
  N: Integer;
  Pat, Sel, Path, Dir: string;
  Parts: TStringPair;
begin
  Pat := Pattern;
  Sel := Default;
  N := -1;
  { go on where the last dialog with this key was }
  if Key <> '' then
    N := FindState(Key);
  if N >= 0 then
  begin
    FDirectory := DialogStates[N].Directory;
    Pat := DialogStates[N].Pattern;
  end
  else
  begin
    { the name of a folder, or a file in a folder }
    Path := PathLib.ExpandUser(DirOrFile);
    if PathLib.IsDir(Path) then
      FDirectory := Path
    else
    begin
      Parts := PathLib.Split(Path);
      FDirectory := Parts.Head;
      Sel := Parts.Tail;
    end;
  end;
  SetFilter(FDirectory, Pat);
  SetSelection(Sel);
  { fills the lists }
  FilterCommand;
  FSelection.FocusSet;
  FTop.WaitVisibility; { window needs to be visible for the grab }
  FTop.GrabSet;
  FHow := '';
  FMaster.MainLoop; { exited by Quit }
  { remember the folder and the pattern for the next time }
  if Key <> '' then
  begin
    GetFilter(Dir, Pat);
    if FHow <> '' then
      Dir := PathLib.DirName(FHow);
    N := FindState(Key);
    if N < 0 then
    begin
      N := Length(DialogStates);
      SetLength(DialogStates, N + 1);
      DialogStates[N].Key := Key;
    end;
    DialogStates[N].Directory := Dir;
    DialogStates[N].Pattern := Pat;
  end;
  { the object stays until it is freed }
  FTop.DestroyWidget;
  Result := FHow;
end;

{ ends the waiting in Go }
procedure TFileDialog.Quit(const How: string);
begin
  FHow := How;
  FMaster.Quit; { exit MainLoop }
end;

{ a click on a folder puts it into the filter }
procedure TFileDialog.DirsSelectEvent(Event: TTkEvent);
var
  Dir, Pat: string;
begin
  GetFilter(Dir, Pat);
  Dir := PathLib.NormPath(PathLib.Join([FDirectory, FDirs.Get('active')]));
  SetFilter(Dir, Pat);
end;

{ a click on a file puts it into the field }
procedure TFileDialog.FilesSelectEvent(Event: TTkEvent);
begin
  SetSelection(FFiles.Get('active'));
end;

procedure TFileDialog.OkCommand;
begin
  Quit(GetSelection);
end;

{ by their bytes, as Python sorts them }
procedure SortStrings(var A: TStringArray);
var
  N, M: Integer;
  S: string;
begin
  { the names of a directory are few }
  for N := 1 to High(A) do
  begin
    S := A[N];
    M := N - 1;
    while (M >= 0) and (CompareStr(A[M], S) > 0) do
    begin
      A[M + 1] := A[M];
      Dec(M);
    end;
    A[M + 1] := S;
  end;
end;

{ os.listdir; False if the directory can't be read }
function ListDir(const Dir: string; out Names: TStringArray): Boolean;
var
  Rec: TSearchRec;
begin
  Names := nil;
  if not PathLib.IsDir(Dir) then
    Exit(False);
  { also hidden files and links to nothing }
  {$PUSH}{$WARN SYMBOL_PLATFORM OFF}
  if FindFirst(PathLib.Join([Dir, '*']), faAnyFile or faSymLink,
    Rec) = 0 then
  {$POP}
    repeat
      if (Rec.Name <> '.') and (Rec.Name <> '..') then
      begin
        SetLength(Names, Length(Names) + 1);
        Names[High(Names)] := Rec.Name;
      end;
    until FindNext(Rec) <> 0;
  FindClose(Rec);
  Result := True;
end;

{ reads the folder of the filter and fills the lists }
procedure TFileDialog.FilterCommand;
var
  Dir, Pat, Name, Tail: string;
  Names, SubDirs, Matching: TStringArray;

  procedure Add(var A: TStringArray; const S: string);
  begin
    SetLength(A, Length(A) + 1);
    A[High(A)] := S;
  end;

begin
  GetFilter(Dir, Pat);
  { not a folder that can be read }
  if not ListDir(Dir, Names) then
  begin
    FMaster.Bell;
    Exit;
  end;
  FDirectory := Dir;
  SetFilter(Dir, Pat);
  SortStrings(Names);
  SubDirs := nil;
  Matching := nil;
  { the way up }
  Add(SubDirs, '..');
  for Name in Names do
    if PathLib.IsDir(PathLib.Join([Dir, Name])) then
      Add(SubDirs, Name)
    { a folder is always shown, a file only if it fits }
    else if FnMatch.FnMatch(Name, Pat, PathLib.Flavor) then
      Add(Matching, Name);
  FDirs.Delete(0, 'end');
  for Name in SubDirs do
    FDirs.Insert('end', [Name]);
  FFiles.Delete(0, 'end');
  for Name in Matching do
    FFiles.Insert('end', [Name]);
  { keep the name of the file in the field }
  Tail := PathLib.Split(GetSelection).Tail;
  if Tail = '.' then
    Tail := '';
  SetSelection(Tail);
end;

{ the folder and the pattern from the field }
procedure TFileDialog.GetFilter(out Dir, Pat: string);
var
  S: string;
  Parts: TStringPair;
begin
  S := PathLib.ExpandUser(FFilter.Get);
  { a folder alone gets the pattern for all files }
  if ((S <> '') and (S[Length(S)] = PathLib.Sep)) or PathLib.IsDir(S) then
    S := PathLib.Join([S, '*']);
  Parts := PathLib.Split(S);
  Dir := Parts.Head;
  Pat := Parts.Tail;
end;

function TFileDialog.GetSelection: string;
begin
  Result := PathLib.ExpandUser(FSelection.Get);
end;

procedure TFileDialog.CancelCommand;
begin
  Quit;
end;

{ writes both into the field, with the full path }
procedure TFileDialog.SetFilter(const Dir, Pat: string);
var
  D, P, Pwd: string;
begin
  D := Dir;
  P := Pat;
  if not PathLib.IsAbs(D) then
  begin
    Pwd := GetCurrentDir;
    if Pwd <> '' then
      D := PathLib.NormPath(PathLib.Join([Pwd, D]));
  end;
  if D = '' then
    D := '.';
  if P = '' then
    P := '*';
  FFilter.Delete(0, 'end');
  FFilter.Insert('end', PathLib.Join([D, P]));
end;

{ the folder is that of the lists }
procedure TFileDialog.SetSelection(const FileName: string);
begin
  FSelection.Delete(0, 'end');
  FSelection.Insert('end', PathLib.Join([FDirectory, FileName]));
end;

{ ---- LoadFileDialog, SaveFileDialog ---- }

function TLoadFileDialog.DefaultTitle: string;
begin
  Result := 'Load File Selection Dialog';
end;

{ only a file that exists }
procedure TLoadFileDialog.OkCommand;
var
  Name: string;
begin
  Name := GetSelection;
  if not PathLib.IsFile(Name) then
    FMaster.Bell
  else
    Quit(Name);
end;

function TSaveFileDialog.DefaultTitle: string;
begin
  Result := 'Save File Selection Dialog';
end;

{ asks before a file is overwritten }
procedure TSaveFileDialog.OkCommand;
var
  Name: string;
  D: TTkDialog;
begin
  Name := GetSelection;
  if PathLib.Exists(Name) then
  begin
    { a folder cannot be a file }
    if PathLib.IsDir(Name) then
    begin
      FMaster.Bell;
      Exit;
    end;
    D := TTkDialog.Create(FTop, ['title', 'Overwrite Existing File Question',
      'text', 'Overwrite existing file ' + PyStrRepr(Name) + '?',
      'bitmap', 'questhead', 'default', 1,
      'strings', TkTuple(['Yes', 'Cancel'])]);
    { 0 is the button Yes }
    if D.Num <> 0 then
      Exit;
  end
  { the folder of the new file must exist }
  else if not PathLib.IsDir(PathLib.Split(Name).Head) then
  begin
    FMaster.Bell;
    Exit;
  end;
  Quit(Name);
end;

{ ---- The dialogs of the system ---- }

{ the name of the file, or empty }
function TSystemFileDialog.FixResult(Widget: TMisc;
  const Value: TTkValue): TTkValue;
var
  Parts: TStringPair;
begin
  Result := Value;
  if (Value.Kind <> tvTuple) and (Value.AsStr <> '') then
  begin
    { keep directory and filename until next time }
    Result := Value.AsStr;
    Parts := PathLib.Split(Result.S);
    FOptions.Put('initialdir', Parts.Head);
    FOptions.Put('initialfile', Parts.Tail);
  end;
  FFileName := Result;
end;

function TOpenDialog.Command: string;
begin
  Result := 'tk_getOpenFile';
end;

{ several names are a tuple }
function TOpenDialog.FixResult(Widget: TMisc;
  const Value: TTkValue): TTkValue;
var
  N: Integer;
begin
  if Value.Kind = tvTuple then
  begin
    { multiple results }
    Result := TkTuple(Value.Items);
    for N := 0 to High(Result.Items) do
      Result.Items[N] := Result.Items[N].AsStr;
    { the next dialog starts in the same folder }
    if Result.Items <> nil then
      FOptions.Put('initialdir', PathLib.Split(Result.Items[0].S).Head);
    Exit;
  end;
  if FOptions.HasKey('multiple') and not Widget.Tk.WantObjects then
    { Need to split result explicitly }
    Exit(FixResult(Widget, Widget.Tk.SplitList(Value)));
  Result := inherited FixResult(Widget, Value);
end;

function TSaveAsDialog.Command: string;
begin
  Result := 'tk_getSaveFile';
end;

{ chooses a folder }
function TDirectoryDialog.Command: string;
begin
  Result := 'tk_chooseDirectory';
end;

function TDirectoryDialog.FixResult(Widget: TMisc;
  const Value: TTkValue): TTkValue;
begin
  if (Value.Kind <> tvTuple) and (Value.AsStr <> '') then
    { keep directory until next time }
    FOptions.Put('initialdir', Value.AsStr);
  FDirectory := Value.AsStr;
  Result := FDirectory;
end;

{ ---- Convenience stuff ---- }

{ shows a dialog and frees it }
function ShowAndFree(Dialog: TCommonDialog): TTkValue;
begin
  try
    Result := Dialog.Show;
  finally
    Dialog.Free;
  end;
end;

{ an empty tuple also means that nothing was chosen }
function NameOf(const V: TTkValue): string;
begin
  if V.Kind = tvTuple then
    Result := ''
  else
    Result := V.AsStr;
end;

{ the short forms: one call shows a dialog and gives the result }
function AskOpenFileName(const Pairs: array of TTkValue): string;
begin
  Result := NameOf(ShowAndFree(TOpenDialog.Create(Pairs)));
end;

function AskSaveAsFileName(const Pairs: array of TTkValue): string;
begin
  Result := NameOf(ShowAndFree(TSaveAsDialog.Create(Pairs)));
end;

function AskOpenFileNames(const Pairs: array of TTkValue): TStringArray;
var
  Options, Res: TTkValue;
  N: Integer;
begin
  Options := TkCnfMerge(Pairs);
  Options.Put('multiple', 1);
  Res := ShowAndFree(TOpenDialog.Create([Options]));
  Result := nil;
  { one name, or none }
  if Res.Kind <> tvTuple then
  begin
    if Res.AsStr <> '' then
    begin
      SetLength(Result, 1);
      Result[0] := Res.AsStr;
    end;
    Exit;
  end;
  SetLength(Result, Length(Res.Items));
  for N := 0 to High(Result) do
    Result[N] := Res.Items[N].AsStr;
end;

{ nil if the user has cancelled }
function AskOpenFile(const Pairs: array of TTkValue;
  Mode: Word): TFileStream;
var
  Name: string;
begin
  Name := AskOpenFileName(Pairs);
  if Name = '' then
    Result := nil
  else
    Result := TFileStream.Create(Name, Mode);
end;

function AskOpenFiles(const Pairs: array of TTkValue;
  Mode: Word): TStreamArray;
var
  Names: TStringArray;
  N: Integer;
begin
  Names := AskOpenFileNames(Pairs);
  Result := nil;
  SetLength(Result, Length(Names));
  try
    for N := 0 to High(Names) do
      Result[N] := TFileStream.Create(Names[N], Mode);
  { close the files that are open already }
  except
    for N := 0 to High(Result) do
      Result[N].Free;
    raise;
  end;
end;

function AskSaveAsFile(const Pairs: array of TTkValue;
  Mode: Word): TFileStream;
var
  Name: string;
begin
  Name := AskSaveAsFileName(Pairs);
  if Name = '' then
    Result := nil
  else
    Result := TFileStream.Create(Name, Mode);
end;

function AskDirectory(const Pairs: array of TTkValue): string;
begin
  Result := NameOf(ShowAndFree(TDirectoryDialog.Create(Pairs)));
end;

initialization
  {$ifdef windows}
  PathLib := NtPathLib;
  {$else}
  PathLib := PosixPathLib;
  {$endif}

finalization
  PathLib.Free;
end.
