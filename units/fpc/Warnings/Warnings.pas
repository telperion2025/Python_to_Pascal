unit Warnings;

{ Warnings - Pascal port of Python's warnings module.

  Ported from CPython 3.12 Lib/warnings.py and the
  _warnings.c filter machinery semantics: the filter list
  (action/message/category/module/lineno tuples, prepend
  insertion, first-match wins), the default interpreter
  filters, the once-per-location registries for the
  default/module/once actions, the error action raising
  the warning category as an exception, showwarning
  formatting with source-line lookup, and catch_warnings
  (recording) as a ContextLib context manager.

  Documented gaps and adaptations:
  - Call sites are explicit: Warn/WarnExplicit take
    Filename, Lineno and ModuleName parameters instead of
    deriving them from the Python call stack (./lineno
    keys and module regex matching use the given values).
  - Message patterns are matched with the Re unit anchored
    at the start with IGNORECASE, module patterns without
    it, as filterwarnings() compiles them.
  - Registries follow _warnings.c: Warn uses one module
    registry (__warningregistry__) per TWarnRegistry, and
    WarnExplicit the TWarnMemory of its caller, or none
    (registry=None); the module registry and
    the once-registry are cleared whenever the filters have
    changed since they were filled (_filters_version);
    'once' and 'module' remember (text, category); equal
    filters are deduplicated as _add_filter does.
  - Output goes to the registry OutputStream, or else to
    sys.stderr, or to standard error in a program without the
    unit Sys. Source lines for formatwarning come from the unit
    LineCache if the program has it, and otherwise from the
    named file.
  - Invalid action strings raise EWarningsError with
    CPython's AssertionError text ('invalid action: ...'
    ); 'debug' is not a valid filter action in 3.12.
  - The option -W and PYTHONWARNINGS are not read by
    themselves: call ProcessOptions with the texts, or with
    EnvironmentOptions. A category is found by the name of a
    class of this unit or of RegisterCategory.
  - warnings.showwarning and warnings.formatwarning are
    OnShowWarning and OnFormatWarning. The log of
    catch_warnings(record=True) belongs to TCatchWarnings; the
    registry keeps the records of all logs, too.
  - stacklevel and skip_file_prefixes choose a call site, so
    they are left out, and so is tracemalloc, except for the
    line that asks for it if a warning has a source. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, ContextLib;

type
  { AssertionError }
  EWarningsError = class(Exception);

  EWarning = class(Exception);
  EUserWarning = class(EWarning);
  EDeprecationWarning = class(EWarning);
  EPendingDeprecationWarning = class(EWarning);
  ESyntaxWarning = class(EWarning);
  ERuntimeWarning = class(EWarning);
  EFutureWarning = class(EWarning);
  EImportWarning = class(EWarning);
  EUnicodeWarning = class(EWarning);
  EEncodingWarning = class(EWarning);
  EBytesWarning = class(EWarning);
  EResourceWarning = class(EWarning);

  TWarnAction = (waDefault, waIgnore, waAlways, waModule,
    waOnce, waError);

  TWarnFilter = record
    Action: TWarnAction;
    HasMessage: Boolean;
    MessagePattern: string;
    Category: TClass;
    HasModule: Boolean;
    ModulePattern: string;
    Lineno: Integer;
  end;

  TWarningRecord = record
    Message: string;
    Category: TClass;
    CategoryName: string;
    Filename: string;
    Lineno: Integer;
    ModuleName: string;
    { the source line, if it does not come from the file }
    HasLine: Boolean;
    Line: string;
    { the warning has a source object }
    HasSource: Boolean;
  end;

  { __warningregistry__: what a module has shown already }
  TWarnMemory = class
  private
    FKeys: TStringList;
    FVersion: Int64;
    { already_warned() }
    function Known(FiltersVersion: Int64; const Key: string;
      ShouldSet: Boolean): Boolean;
    procedure Add(const Key: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
  end;

  TCatchWarnings = class;

  { warnings.formatwarning replacement }
  TFormatWarningHook = function(const Rec: TWarningRecord): string of object;

  { warnings.showwarning replacement (logging.captureWarnings) }
  TShowWarningHook = procedure(const Rec: TWarningRecord) of object;

  TWarnRegistry = class
  private
    FFilters: array of TWarnFilter;
    FRegistry: TWarnMemory;       { the module __warningregistry__ }
    FOnceRegistry: TWarnMemory;   { warnings.onceregistry }
    FLog: TCatchWarnings;         { the one that records now }
    FFiltersVersion: Int64;       { _filters_version }
    FRecording: Boolean;
    FRecords: array of TWarningRecord;
    FOutput: TStream;
    procedure LoadDefaultFilters;
    procedure InsertFilter(const F: TWarnFilter;
      AppendIt: Boolean);
    procedure FiltersMutated;
    function WarnCore(const Msg: string; Category: TClass;
      const Filename: string; Lineno: Integer;
      const ModuleName: string; Memory: TWarnMemory;
      HasSource: Boolean): Boolean;
    procedure WriteOut(const S: string);
    function SourceLine(const Filename: string;
      Lineno: Integer): string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ResetFilters;
    { Category nil: all }
    procedure SimpleFilter(Action: TWarnAction; Category: TClass = nil;
      Lineno: Integer = 0; AppendIt: Boolean = False);
    procedure SimpleFilterStr(const Action: string; Category: TClass = nil;
      Lineno: Integer = 0; AppendIt: Boolean = False);
    { _processoptions: filters from the texts that -W and PYTHONWARNINGS
      have, action:message:category:module:line. A wrong one is told on
      standard error and left out. }
    procedure ProcessOptions(const Args: array of string);
    procedure FilterWarnings(Action: TWarnAction;
      Category: TClass = nil;
      const MessagePattern: string = '';
      const ModulePattern: string = '';
      Lineno: Integer = 0; AppendIt: Boolean = False);
    procedure FilterWarningsStr(const Action: string;
      Category: TClass = nil;
      const MessagePattern: string = '';
      const ModulePattern: string = '';
      Lineno: Integer = 0; AppendIt: Boolean = False);
    function MatchAction(const Msg: string;
      Category: TClass; const ModuleName: string;
      Lineno: Integer): TWarnAction;
    function Warn(const Msg: string;
      Category: TClass; const Filename: string;
      Lineno: Integer; const ModuleName: string): Boolean;
    function WarnExplicit(const Msg: string;
      Category: TClass; const Filename: string;
      Lineno: Integer; const ModuleName: string;
      Memory: TWarnMemory = nil; HasSource: Boolean = False): Boolean;
    function FormatWarningText(
      const Rec: TWarningRecord): string;
    procedure ShowWarning(const Rec: TWarningRecord);
    function FilterCount: Integer;
    function GetFilter(I: Integer): TWarnFilter;
    function RecordCount: Integer;
    function GetRecord(I: Integer): TWarningRecord;
    property Recording: Boolean read FRecording write FRecording;
    property OutputStream: TStream read FOutput write FOutput;
  public
    { when assigned, ShowWarning calls it instead of writing (the way
      assigning warnings.showwarning replaces the default) }
    OnShowWarning: TShowWarningHook;
    { when assigned, it makes the text that ShowWarning writes }
    OnFormatWarning: TFormatWarningHook;
  end;

  { catch_warnings as a ContextLib context manager }
  TCatchWarnings = class(TAbstractContextManager)
  private
    FRegistry: TWarnRegistry;
    FRecord: Boolean;
    FSavedFilters: array of TWarnFilter;
    FSavedRecording: Boolean;
    FSavedLog: TCatchWarnings;
    FSavedShow: TShowWarningHook;
    FEntered: Boolean;
    FHasFilter: Boolean;
    FFilter: TWarnFilter;
    FFilterAppend: Boolean;
    FRecords: array of TWarningRecord;
  public
    constructor Create(Reg: TWarnRegistry;
      RecordIt: Boolean = False);
    { with a filter as of SimpleFilter, set on entering }
    constructor CreateFilter(Reg: TWarnRegistry; RecordIt: Boolean;
      Action: TWarnAction; Category: TClass = nil; Lineno: Integer = 0;
      AppendIt: Boolean = False);
    function Repr: string;
    { the log of this block }
    function RecordCount: Integer;
    function GetRecord(I: Integer): TWarningRecord;
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

function DefaultWarnings: TWarnRegistry;
function CategoryDisplayName(Category: TClass): string;
function WarnActionFromStr(const S: string): TWarnAction;
function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer): string;
{ with the text of the source line }
function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const Line: string): string;
{ str() of a WarningMessage }
function WarningMessageStr(const Rec: TWarningRecord): string;
{ makes a class known to ProcessOptions; Name has a module in front,
  'package.module.Name', unless Python has it among its builtins }
procedure RegisterCategory(const Name: string; Category: TClass);
{ PYTHONWARNINGS, split at the commas }
function EnvironmentOptions: TStringArray;

{ Module-level functions over the default registry. }
procedure ResetWarnings;
procedure SimpleFilter(Action: TWarnAction; Category: TClass = nil;
  Lineno: Integer = 0; AppendIt: Boolean = False);
procedure FilterWarnings(Action: TWarnAction;
  Category: TClass = nil;
  const MessagePattern: string = '';
  const ModulePattern: string = '';
  Lineno: Integer = 0; AppendIt: Boolean = False);
function Warn(const Msg: string;
  Category: TClass = nil;
  const Filename: string = '';
  Lineno: Integer = 0;
  const ModuleName: string = ''): Boolean;
function WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string = '';
  Memory: TWarnMemory = nil; HasSource: Boolean = False): Boolean;

var
  { linecache.getline, set by the unit LineCache }
  GetLineHook: function(const Filename: string; Lineno: Integer): string =
    nil;

implementation

uses
  PyErrors, Re, StringX{$IFDEF UNIX}, BaseUnix{$ENDIF};

type
  { _OptionError }
  EOptionError = class(Exception);

{ str.strip() }
function PyStrip(const S: string): string;

  { the length of a space at P, or 0; Back: of one that ends there }
  function SpaceAt(P: Integer; Back: Boolean): Integer;
  var
    C: string;
  begin
    if S[P] in [#9..#13, #28..#32] then
      Exit(1);
    for Result := 2 to 3 do
    begin
      if Back then
        C := Copy(S, P - Result + 1, Result)
      else
        C := Copy(S, P, Result);
      case C of
        #$C2#$85, #$C2#$A0, #$E1#$9A#$80, #$E2#$80#$80, #$E2#$80#$81,
        #$E2#$80#$82, #$E2#$80#$83, #$E2#$80#$84, #$E2#$80#$85,
        #$E2#$80#$86, #$E2#$80#$87, #$E2#$80#$88, #$E2#$80#$89,
        #$E2#$80#$8A, #$E2#$80#$A8, #$E2#$80#$A9, #$E2#$80#$AF,
        #$E2#$81#$9F, #$E3#$80#$80: Exit;
      end;
    end;
    Result := 0;
  end;

var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while (First <= Last) and (SpaceAt(First, False) > 0) do
    Inc(First, SpaceAt(First, False));
  while (Last >= First) and (SpaceAt(Last, True) > 0) do
    Dec(Last, SpaceAt(Last, True));
  Result := Copy(S, First, Last - First + 1);
end;

{ Python's name of a warning class: the class name without the E in front }
function CategoryDisplayName(Category: TClass): string;
begin
  { the classes of this unit have fixed names }
  if Category = EWarning then
    Exit('Warning');
  if Category = EUserWarning then
    Exit('UserWarning');
  if Category = EDeprecationWarning then
    Exit('DeprecationWarning');
  if Category = EPendingDeprecationWarning then
    Exit('PendingDeprecationWarning');
  if Category = ESyntaxWarning then
    Exit('SyntaxWarning');
  if Category = ERuntimeWarning then
    Exit('RuntimeWarning');
  if Category = EFutureWarning then
    Exit('FutureWarning');
  if Category = EImportWarning then
    Exit('ImportWarning');
  if Category = EUnicodeWarning then
    Exit('UnicodeWarning');
  if Category = EEncodingWarning then
    Exit('EncodingWarning');
  if Category = EBytesWarning then
    Exit('BytesWarning');
  if Category = EResourceWarning then
    Exit('ResourceWarning');
  { no category stands for the base class }
  if Category = nil then
    Exit('Warning');
  Result := Category.ClassName;
  { a class of the user: drop the E only when a capital letter follows }
  if (Length(Result) > 1) and (Result[1] = 'E') and
    (Result[2] >= 'A') and (Result[2] <= 'Z') then
    Result := Copy(Result, 2, Length(Result) - 1);
end;

{ the action that a Python text names; any other text is an error }
function WarnActionFromStr(const S: string): TWarnAction;
begin
  if S = 'default' then
    Result := waDefault
  else if S = 'ignore' then
    Result := waIgnore
  else if S = 'always' then
    Result := waAlways
  else if S = 'module' then
    Result := waModule
  else if S = 'once' then
    Result := waOnce
  else if S = 'error' then
    Result := waError
  else
    raise EWarningsError.Create(
      'invalid action: ' + StringX.PythonReprStr(S));
end;

{ issubclass: walks up from C to see whether Sup is among its ancestors }
function IsSubclassOf(C, Sup: TClass): Boolean;
var
  P: TClass;
begin
  Result := False;
  P := C;
  while P <> nil do
  begin
    if P = Sup then
      Exit(True);
    P := P.ClassParent;
  end;
end;

constructor TWarnRegistry.Create;
begin
  inherited Create;
  FFilters := nil;
  FRegistry := TWarnMemory.Create;
  FOnceRegistry := TWarnMemory.Create;
  FRecording := False;
  FRecords := nil;
  FOutput := nil;
  LoadDefaultFilters;
end;

destructor TWarnRegistry.Destroy;
begin
  FRegistry.Free;
  FOnceRegistry.Free;
  inherited Destroy;
end;

{ the filters that Python starts with in a normal build, in their order. }
procedure TWarnRegistry.LoadDefaultFilters;
var
  F: TWarnFilter;
begin
  FFilters := nil;
  { A deprecation is shown only when it comes from the main program. }
  { ('default', None, DeprecationWarning, '__main__', 0) }
  F.Action := waDefault;
  F.HasMessage := False;
  F.MessagePattern := '';
  F.Category := EDeprecationWarning;
  F.HasModule := True;
  F.ModulePattern := '__main__';
  F.Lineno := 0;
  InsertFilter(F, True);
  { the four categories that are ignored everywhere else }
  F.Action := waIgnore;
  F.Category := EDeprecationWarning;
  F.HasModule := False;
  F.ModulePattern := '';
  InsertFilter(F, True);
  F.Category := EPendingDeprecationWarning;
  InsertFilter(F, True);
  F.Category := EImportWarning;
  InsertFilter(F, True);
  F.Category := EResourceWarning;
  InsertFilter(F, True);
end;

{ two filters are equal when all their parts are }
function SameFilter(const A, B: TWarnFilter): Boolean;
begin
  Result := (A.Action = B.Action) and (A.HasMessage = B.HasMessage) and
    (A.MessagePattern = B.MessagePattern) and (A.Category = B.Category) and
    (A.HasModule = B.HasModule) and (A.ModulePattern = B.ModulePattern) and
    (A.Lineno = B.Lineno);
end;

{ a new version makes every registry of shown warnings out of date }
procedure TWarnRegistry.FiltersMutated;
begin
  Inc(FFiltersVersion);
end;

{ _add_filter: without append, an equal filter is removed and the new
  one goes first; with append, it is added only if absent. }
procedure TWarnRegistry.InsertFilter(const F: TWarnFilter;
  AppendIt: Boolean);
var
  I, K: Integer;
  Present: Boolean;
begin
  if AppendIt then
  begin
    Present := False;
    { look for an equal filter; only an absent one is added }
    for I := 0 to High(FFilters) do
      if SameFilter(FFilters[I], F) then
        Present := True;
    if not Present then
    begin
      SetLength(FFilters, Length(FFilters) + 1);
      FFilters[High(FFilters)] := F;
    end;
  end
  else
  begin
    { take the equal filter out, wherever it stands }
    for I := 0 to High(FFilters) do
      if SameFilter(FFilters[I], F) then
      begin
        for K := I to High(FFilters) - 1 do
          FFilters[K] := FFilters[K + 1];
        SetLength(FFilters, Length(FFilters) - 1);
        Break;
      end;
    { make room at the front, since the first filter that matches wins }
    SetLength(FFilters, Length(FFilters) + 1);
    for I := High(FFilters) downto 1 do
      FFilters[I] := FFilters[I - 1];
    FFilters[0] := F;
  end;
  FiltersMutated;
end;

{ no filters at all: every warning then gets the default action }
procedure TWarnRegistry.ResetFilters;
begin
  FFilters := nil;
  FiltersMutated;
end;

{ the conditions that Python asserts for a filter }
procedure CheckFilter(Lineno: Integer);
begin
  if Lineno < 0 then
    raise EWarningsError.Create('lineno must be an int >= 0');
end;

{ a filter for all texts and modules }
function PlainFilter(Action: TWarnAction; Category: TClass;
  Lineno: Integer): TWarnFilter;
begin
  CheckFilter(Lineno);
  if Category = nil then
    Category := EWarning;
  Result := Default(TWarnFilter);
  Result.Action := Action;
  Result.Category := Category;
  Result.Lineno := Lineno;
end;

procedure TWarnRegistry.SimpleFilter(Action: TWarnAction; Category: TClass;
  Lineno: Integer; AppendIt: Boolean);
begin
  InsertFilter(PlainFilter(Action, Category, Lineno), AppendIt);
end;

procedure TWarnRegistry.SimpleFilterStr(const Action: string;
  Category: TClass; Lineno: Integer; AppendIt: Boolean);
begin
  SimpleFilter(WarnActionFromStr(Action), Category, Lineno, AppendIt);
end;

{ a filter with conditions; an empty pattern or line 0 matches anything }
procedure TWarnRegistry.FilterWarnings(Action: TWarnAction;
  Category: TClass;
  const MessagePattern: string;
  const ModulePattern: string;
  Lineno: Integer; AppendIt: Boolean);
var
  F: TWarnFilter;
begin
  if Category = nil then
    Category := EWarning;
  if not IsSubclassOf(Category, EWarning) then
    raise EWarningsError.Create('category must be a Warning subclass');
  CheckFilter(Lineno);
  { NB: ReCompile returns cache-owned patterns - do not Free. }
  { compiled here only so that a bad pattern is reported at once }
  if MessagePattern <> '' then
    ReCompile(MessagePattern, RE_IGNORECASE);
  if ModulePattern <> '' then
    ReCompile(ModulePattern, 0);
  F.Action := Action;
  F.HasMessage := MessagePattern <> '';
  F.MessagePattern := MessagePattern;
  F.Category := Category;
  F.HasModule := ModulePattern <> '';
  F.ModulePattern := ModulePattern;
  F.Lineno := Lineno;
  InsertFilter(F, AppendIt);
end;

{ the same with the action given as text }
procedure TWarnRegistry.FilterWarningsStr(const Action: string;
  Category: TClass;
  const MessagePattern: string;
  const ModulePattern: string;
  Lineno: Integer; AppendIt: Boolean);
begin
  FilterWarnings(WarnActionFromStr(Action), Category,
    MessagePattern, ModulePattern, Lineno, AppendIt);
end;

{ the message pattern must match at the start, in either case }
function RegexMatchesAtStart(const Pattern,
  S: string): Boolean;
var
  M: TReMatch;
begin
  M := ReMatch(Pattern, S, RE_IGNORECASE);
  Result := M <> nil;
  M.Free;
end;

{ filterwarnings compiles the module pattern without re.I }
function ModuleMatchesAtStart(const Pattern, S: string): Boolean;
var
  M: TReMatch;
begin
  M := ReMatch(Pattern, S, 0);
  Result := M <> nil;
  M.Free;
end;

{ the action of the first filter whose conditions all hold }
function TWarnRegistry.MatchAction(const Msg: string;
  Category: TClass; const ModuleName: string;
  Lineno: Integer): TWarnAction;
var
  I: Integer;
  F: TWarnFilter;
begin
  { defaultaction, for when no filter matches }
  Result := waDefault;
  for I := 0 to High(FFilters) do
  begin
    F := FFilters[I];
    { each condition that fails goes on to the next filter }
    if F.HasMessage and
      (not RegexMatchesAtStart(F.MessagePattern, Msg)) then
      Continue;
    if not IsSubclassOf(Category, F.Category) then
      Continue;
    if F.HasModule and
      (not ModuleMatchesAtStart(F.ModulePattern, ModuleName)) then
      Continue;
    if (F.Lineno <> 0) and (F.Lineno <> Lineno) then
      Continue;
    Exit(F.Action);
  end;
end;

{ one line of a source file with its line end, as linecache.getline;
  empty when the file or the line is not there }
function TWarnRegistry.SourceLine(const Filename: string;
  Lineno: Integer): string;
var
  FS: TFileStream;
  Content: string;
  I, CurLine: Integer;
  Start: Integer;
begin
  if Assigned(GetLineHook) then
    Exit(GetLineHook(Filename, Lineno));
  Result := '';
  if (Filename = '') or (Lineno <= 0) then
    Exit;
  if not FileExists(Filename) then
    Exit;
  { a file that can't be read is no error: the line is just left out }
  try
    FS := TFileStream.Create(Filename, fmOpenRead);
    try
      SetLength(Content, FS.Size);
      if FS.Size > 0 then
        FS.Read(Content[1], FS.Size);
    finally
      FS.Free;
    end;
  except
    Exit('');
  end;
  { count line feeds until the wanted line has been passed }
  CurLine := 1;
  Start := 1;
  for I := 1 to Length(Content) do
  begin
    if Content[I] = #10 then
    begin
      if CurLine = Lineno then
        Exit(Copy(Content, Start, I - Start + 1));
      Inc(CurLine);
      Start := I + 1;
    end;
  end;
  { the last line may have no line feed }
  if CurLine = Lineno then
    Result := Copy(Content, Start, Length(Content) - Start + 1);
end;

{ the text of formatwarning: place, category and message, then the
  source line indented by two blanks }
function TWarnRegistry.FormatWarningText(
  const Rec: TWarningRecord): string;
var
  Line: string;
begin
  Result := Rec.Filename + ':' + IntToStr(Rec.Lineno) +
    ': ' + Rec.CategoryName + ': ' + Rec.Message + #10;
  if Rec.HasLine then
    Line := Rec.Line
  else if Rec.Filename <> 'sys' then
    Line := SourceLine(Rec.Filename, Rec.Lineno)
  else
    { a made-up name, for a warning from no file }
    Line := '';
  if Line <> '' then
    Result := Result + '  ' + PyStrip(Line) + #10;
  if Rec.HasSource then
    Result := Result + Rec.CategoryName + ': Enable tracemalloc to get ' +
      'the object allocation traceback'#10;
end;

{ writes to Output, or else straight to standard error }
procedure TWarnRegistry.WriteOut(const S: string);
var
  Off, N: Integer;
begin
  if Length(S) = 0 then
    Exit;
  if FOutput <> nil then
  begin
    FOutput.Write(S[1], Length(S));
    Exit;
  end;
  if Assigned(PyErrors.StderrHook) then
  begin
    PyErrors.StderrHook(S);
    Exit;
  end;
  { a write to the system can take less than it was given }
  Off := 1;
  while Off <= Length(S) do
  begin
    {$IFDEF UNIX}
    N := FpWrite(2, S[Off], Length(S) - Off + 1);
    {$ELSE}
    N := FileWrite(StdErrorHandle, S[Off], Length(S) - Off + 1);
    {$ENDIF}
    if N <= 0 then
      Break;
    Inc(Off, N);
  end;
end;

{ the hook of the user, the log of catch_warnings, or the output }
procedure TWarnRegistry.ShowWarning(const Rec: TWarningRecord);
begin
  if Assigned(OnShowWarning) then
    OnShowWarning(Rec)
  else if FRecording then
  begin
    Insert(Rec, FRecords, Length(FRecords));
    if FLog <> nil then
      Insert(Rec, FLog.FRecords, Length(FLog.FRecords));
  end
  else if Assigned(OnFormatWarning) then
    WriteOut(OnFormatWarning(Rec))
  else
    WriteOut(FormatWarningText(Rec));
end;

{ ---- __warningregistry__ ---- }

constructor TWarnMemory.Create;
begin
  inherited Create;
  FKeys := TStringList.Create;
  FKeys.CaseSensitive := True;
  FKeys.UseLocale := False;
  FKeys.Sorted := True;
end;

destructor TWarnMemory.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

procedure TWarnMemory.Clear;
begin
  FKeys.Clear;
end;

procedure TWarnMemory.Add(const Key: string);
begin
  { a sorted list leaves out what it has }
  FKeys.Add(Key);
end;

{ A registry remembers the filters version it was filled under and is
  cleared when the filters changed since (this applies to the once-registry
  too). }
function TWarnMemory.Known(FiltersVersion: Int64; const Key: string;
  ShouldSet: Boolean): Boolean;
begin
  Result := False;
  { the filters changed: what was shown before no longer counts }
  if FVersion <> FiltersVersion then
  begin
    FKeys.Clear;
    FVersion := FiltersVersion;
  end
  else if FKeys.IndexOf(Key) >= 0 then
    Exit(True);
  if ShouldSet then
    Add(Key);
end;

{ warn_explicit as _warnings.c implements it. Memory is the module
  registry (__warningregistry__); without it (registry=None) there is no
  per-location memory, 'once' falls back to the once-registry and
  'module' does not deduplicate. }
function TWarnRegistry.WarnCore(const Msg: string; Category: TClass;
  const Filename: string; Lineno: Integer; const ModuleName: string;
  Memory: TWarnMemory; HasSource: Boolean): Boolean;
var
  Action: TWarnAction;
  Rec: TWarningRecord;
  Module, CatKey, Key, AltKey: string;
begin
  Result := False;
  { the default category of warn }
  if Category = nil then
    Category := EUserWarning;
  if not IsSubclassOf(Category, EWarning) then
    raise EPyTypeError.Create('category must be a Warning subclass, not ' +
      '''type''');
  { module omitted: normalize_module(filename) - '<unknown>' when
    empty, a trailing lowercase '.py' stripped }
  Module := ModuleName;
  if Module = '' then
  begin
    Module := Filename;
    if Module = '' then
      Module := '<unknown>';
    if (Length(Module) >= 3) and
       (Copy(Module, Length(Module) - 2, 3) = '.py') then
      Module := Copy(Module, 1, Length(Module) - 3);
  end;
  { the key holds text, category and line; #0 can't be part of them }
  CatKey := Category.ClassName;
  Key := Msg + #0 + CatKey + #0 + IntToStr(Lineno);
  { update_registry(..., add_zero=0): 'once' and 'module' both use the
    2-tuple (text, category) key }
  AltKey := Msg + #0 + CatKey;
  { this warning was already shown for this line }
  if (Memory <> nil) and Memory.Known(FFiltersVersion, Key, False) then
    Exit;
  Action := MatchAction(Msg, Category, Module, Lineno);
  { an error raises the warning itself as an exception }
  if Action = waError then
    raise TExceptionClass(Category).Create(Msg);
  if Action = waIgnore then
    Exit;
  { 'always' keeps no memory; the others note what they have shown }
  if Action <> waAlways then
  begin
    if Memory <> nil then
      Memory.Add(Key);
    { 'default' needs only the key with the line, noted above }
    case Action of
      waOnce:
        { once for the whole program: the line does not count }
        if Memory <> nil then
        begin
          if Memory.Known(FFiltersVersion, AltKey, True) then
            Exit;
        end
        else if FOnceRegistry.Known(FFiltersVersion, AltKey, True) then
          Exit;
      { once in each module }
      waModule:
        if (Memory <> nil) and
          Memory.Known(FFiltersVersion, AltKey, True) then
          Exit;
    end;
  end;
  { it is to be shown: collect what the output needs }
  Rec := Default(TWarningRecord);
  Rec.HasSource := HasSource;
  Rec.Message := Msg;
  Rec.Category := Category;
  Rec.CategoryName := CategoryDisplayName(Category);
  Rec.Filename := Filename;
  Rec.Lineno := Lineno;
  Rec.ModuleName := Module;
  ShowWarning(Rec);
  Result := True;
end;

{ warn_explicit with the module registry (__warningregistry__). }
function TWarnRegistry.Warn(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string): Boolean;
begin
  Result := WarnCore(Msg, Category, Filename, Lineno, ModuleName, FRegistry,
    False);
end;

{ warn_explicit }
function TWarnRegistry.WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string; Memory: TWarnMemory;
  HasSource: Boolean): Boolean;
begin
  Result := WarnCore(Msg, Category, Filename, Lineno, ModuleName, Memory,
    HasSource);
end;

{ access to the filters, by number from 0 }
function TWarnRegistry.FilterCount: Integer;
begin
  Result := Length(FFilters);
end;

function TWarnRegistry.GetFilter(I: Integer): TWarnFilter;
begin
  Result := FFilters[I];
end;

{ access to what catch_warnings has recorded }
function TWarnRegistry.RecordCount: Integer;
begin
  Result := Length(FRecords);
end;

function TWarnRegistry.GetRecord(I: Integer): TWarningRecord;
begin
  Result := FRecords[I];
end;

{ ---- options ---- }

var
  { the names of RegisterCategory }
  CategoryNames: TStringArray = nil;
  Categories: array of TClass = nil;

procedure RegisterCategory(const Name: string; Category: TClass);
begin
  if not IsSubclassOf(Category, EWarning) then
    raise EWarningsError.Create('category must be a Warning subclass');
  Insert(Name, CategoryNames, 0);
  Insert(Category, Categories, 0);
end;

function EnvironmentOptions: TStringArray;
var
  Text: string;
begin
  Text := GetEnvironmentVariable('PYTHONWARNINGS');
  { without an empty text, as wcstok gives them }
  Result := Text.Split([','], TStringSplitOptions.ExcludeEmpty);
end;

{ _getaction }
function OptionAction(const Action: string): TWarnAction;
const
  { in the order in which a shortened one is looked for }
  NAMES: array[0..5] of string = ('default', 'always', 'ignore', 'module',
    'once', 'error');
var
  A: string;
begin
  if Action = '' then
    Exit(waDefault);
  { Alias }
  if Action = 'all' then
    Exit(waAlways);
  for A in NAMES do
    if Copy(A, 1, Length(Action)) = Action then
      Exit(WarnActionFromStr(A));
  raise EOptionError.Create('invalid action: ' +
    StringX.PythonReprStr(Action));
end;

{ _getcategory }
function OptionCategory(const Name: string): TClass;
const
  BUILTINS: array[0..11] of TClass = (EWarning, EUserWarning,
    EDeprecationWarning, EPendingDeprecationWarning, ESyntaxWarning,
    ERuntimeWarning, EFutureWarning, EImportWarning, EUnicodeWarning,
    EEncodingWarning, EBytesWarning, EResourceWarning);
var
  C: TClass;
  I, Dot: Integer;
  Module: string;
  Found: Boolean;
begin
  if Name = '' then
    Exit(EWarning);
  for I := 0 to High(CategoryNames) do
    if CategoryNames[I] = Name then
      Exit(Categories[I]);
  Dot := LastDelimiter('.', Name);
  Module := Copy(Name, 1, Dot - 1);
  if (Dot = 0) or (Module = 'builtins') then
    for C in BUILTINS do
      if CategoryDisplayName(C) = Copy(Name, Dot + 1, MaxInt) then
        Exit(C);
  { a module is known if it has another class }
  Found := (Dot = 0) or (Module = 'builtins');
  for I := 0 to High(CategoryNames) do
    if Copy(CategoryNames[I], 1, Dot) = Module + '.' then
      Found := True;
  if not Found then
    raise EOptionError.Create('invalid module name: ' +
      StringX.PythonReprStr(Module));
  raise EOptionError.Create('unknown warning category: ' +
    StringX.PythonReprStr(Name));
end;

{ int() of a line number }
function OptionLine(const Text: string): Integer;
var
  I: Integer;
  Value: Int64 = 0;
  Good: Boolean;
  Before: Char = '_';
begin
  Result := 0;
  if Text = '' then
    Exit;
  I := 1;
  if Text[1] in ['+', '-'] then
    I := 2;
  { digits, and between two of them an underscore }
  Good := (I <= Length(Text)) and (Text[Length(Text)] <> '_');
  while Good and (I <= Length(Text)) do
  begin
    if Text[I] in ['0'..'9'] then
      Value := Value * 10 + Ord(Text[I]) - Ord('0')
    else
      Good := (Text[I] = '_') and (Before <> '_');
    { more than a line number can be }
    if Value > High(Integer) then
      Good := False;
    Before := Text[I];
    Inc(I);
  end;
  if not Good then
    raise EOptionError.Create('invalid lineno ' +
      StringX.PythonReprStr(Text));
  if (Text[1] = '-') and (Value > 0) then
    raise EOptionError.Create('invalid lineno -' + IntToStr(Value));
  Result := Value;
end;

{ _setoption }
procedure SetOption(Registry: TWarnRegistry; const Arg: string);
var
  Parts: TStringArray;
  I: Integer;
  Action: TWarnAction;
  Category: TClass;
begin
  Parts := Arg.Split([':']);
  if Length(Parts) > 5 then
    raise EOptionError.Create('too many fields (max 5): ' +
      StringX.PythonReprStr(Arg));
  SetLength(Parts, 5);
  for I := 0 to High(Parts) do
    Parts[I] := PyStrip(Parts[I]);
  Action := OptionAction(Parts[0]);
  Category := OptionCategory(Parts[2]);
  { the texts are no patterns here, and the module is a whole name }
  if Parts[1] <> '' then
    Parts[1] := Re.ReEscape(Parts[1]);
  if Parts[3] <> '' then
    Parts[3] := Re.ReEscape(Parts[3]) + '\Z';
  Registry.FilterWarnings(Action, Category, Parts[1], Parts[3],
    OptionLine(Parts[4]));
end;

procedure TWarnRegistry.ProcessOptions(const Args: array of string);
var
  Arg: string;
begin
  for Arg in Args do
    try
      SetOption(Self, Arg);
    except
      on E: EOptionError do
        WriteOut('Invalid -W option ignored: ' + E.Message + #10);
    end;
end;

{ ---- catch_warnings ---- }

constructor TCatchWarnings.Create(Reg: TWarnRegistry;
  RecordIt: Boolean);
begin
  inherited Create;
  FRegistry := Reg;
  FRecord := RecordIt;
end;

constructor TCatchWarnings.CreateFilter(Reg: TWarnRegistry;
  RecordIt: Boolean; Action: TWarnAction; Category: TClass;
  Lineno: Integer; AppendIt: Boolean);
begin
  Create(Reg, RecordIt);
  FFilter := PlainFilter(Action, Category, Lineno);
  FFilterAppend := AppendIt;
  FHasFilter := True;
end;

function TCatchWarnings.Repr: string;
begin
  Result := 'catch_warnings()';
  if FRecord then
    Result := 'catch_warnings(record=True)';
end;

function TCatchWarnings.RecordCount: Integer;
begin
  Result := Length(FRecords);
end;

function TCatchWarnings.GetRecord(I: Integer): TWarningRecord;
begin
  Result := FRecords[I];
end;

{ __enter__: keep a copy of the filters and of the recording state }
function TCatchWarnings.Enter: Pointer;
begin
  if FEntered then
    raise EPyRuntimeError.Create('Cannot enter ' + Repr + ' twice');
  FEntered := True;
  FSavedFilters := System.Copy(FRegistry.FFilters);
  FSavedRecording := FRegistry.FRecording;
  FSavedLog := FRegistry.FLog;
  FSavedShow := FRegistry.OnShowWarning;
  { inside the block, warnings shown before may show again }
  FRegistry.FiltersMutated;
  if FHasFilter then
    FRegistry.InsertFilter(FFilter, FFilterAppend);
  { record=True only redirects output into the log; it does not add
    an 'always' filter (catch_warnings.__enter__) }
  if FRecord then
  begin
    FRegistry.FRecording := True;
    FRegistry.FLog := Self;
    FRegistry.OnShowWarning := nil;
  end;
  Result := Pointer(FRegistry);
end;

{ __exit__: put back what Enter found; an exception goes on }
function TCatchWarnings.Exit(const Exc: TContextExcInfo): Boolean;
begin
  if not FEntered then
    raise EPyRuntimeError.Create('Cannot exit ' + Repr +
      ' without entering first');
  FRegistry.FFilters := FSavedFilters;
  FRegistry.FRecording := FSavedRecording;
  FRegistry.FLog := FSavedLog;
  FRegistry.OnShowWarning := FSavedShow;
  FRegistry.FiltersMutated;
  Result := False;
end;

{ ---- module-level default registry ---- }

var
  GDefault: TWarnRegistry = nil;

{ the registry that the plain routines use, made when first needed }
function DefaultWarnings: TWarnRegistry;
begin
  if GDefault = nil then
    GDefault := TWarnRegistry.Create;
  Result := GDefault;
end;

{ the text of a warning that is not shown }
function FormatRecord(const Msg: string; Category: TClass;
  const Filename: string; Lineno: Integer; HasLine: Boolean;
  const Line: string): string;
var
  Rec: TWarningRecord;
begin
  if Category = nil then
    Category := EUserWarning;
  Rec := Default(TWarningRecord);
  Rec.Message := Msg;
  Rec.Category := Category;
  Rec.CategoryName := CategoryDisplayName(Category);
  Rec.Filename := Filename;
  Rec.Lineno := Lineno;
  Rec.HasLine := HasLine;
  Rec.Line := Line;
  Result := DefaultWarnings.FormatWarningText(Rec);
end;

function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer): string;
begin
  Result := FormatRecord(Msg, Category, Filename, Lineno, False, '');
end;

function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const Line: string): string;
begin
  Result := FormatRecord(Msg, Category, Filename, Lineno, True, Line);
end;

function WarningMessageStr(const Rec: TWarningRecord): string;
var
  Line: string;
begin
  Line := 'None';
  if Rec.HasLine then
    Line := StringX.PythonReprStr(Rec.Line);
  { the message is a warning object, whose repr has its class }
  Result := '{message : ' + Rec.CategoryName + '(' +
    StringX.PythonReprStr(Rec.Message) + '), category : ' +
    StringX.PythonReprStr(Rec.CategoryName) + ', filename : ' +
    StringX.PythonReprStr(Rec.Filename) + ', lineno : ' +
    IntToStr(Rec.Lineno) + ', line : ' + Line + '}';
end;

{ the routines below pass everything on to the default registry }
procedure ResetWarnings;
begin
  DefaultWarnings.ResetFilters;
end;

procedure SimpleFilter(Action: TWarnAction; Category: TClass;
  Lineno: Integer; AppendIt: Boolean);
begin
  DefaultWarnings.SimpleFilter(Action, Category, Lineno, AppendIt);
end;

procedure FilterWarnings(Action: TWarnAction;
  Category: TClass;
  const MessagePattern: string;
  const ModulePattern: string; Lineno: Integer; AppendIt: Boolean);
begin
  DefaultWarnings.FilterWarnings(Action, Category,
    MessagePattern, ModulePattern, Lineno, AppendIt);
end;

function Warn(const Msg: string;
  Category: TClass;
  const Filename: string;
  Lineno: Integer;
  const ModuleName: string): Boolean;
begin
  Result := DefaultWarnings.Warn(Msg, Category, Filename,
    Lineno, ModuleName);
end;

function WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string; Memory: TWarnMemory;
  HasSource: Boolean): Boolean;
begin
  Result := DefaultWarnings.WarnExplicit(Msg, Category,
    Filename, Lineno, ModuleName, Memory, HasSource);
end;

initialization
  GDefault := TWarnRegistry.Create;

finalization
  GDefault.Free;

end.
