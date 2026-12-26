unit Warnings;

{ Warnings - Pascal port of Python's warnings module
  (subset).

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
    registry (__warningregistry__) per TWarnRegistry,
    WarnExplicit is registry=None; the module registry and
    the once-registry are cleared whenever the filters have
    changed since they were filled (_filters_version);
    'once' and 'module' remember (text, category); equal
    filters are deduplicated as _add_filter does.
  - Output goes to the registry OutputStream (default:
    raw fd 2). Source lines for formatwarning are read
    from the named file when readable (no linecache
    caching or encoding handling).
  - Invalid action strings raise EWarningsError with
    CPython's AssertionError text ('invalid action: ...'
    ); 'debug' is not a valid filter action in 3.12.
  - filterwarnings() PYTHONWARNINGS environment handling
    and warn() stacklevel frame walking are not ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, ContextLib;

type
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
  end;

  { warnings.showwarning replacement (logging.captureWarnings) }
  TShowWarningHook = procedure(const Rec: TWarningRecord) of object;

  TWarnRegistry = class
  private
    FFilters: array of TWarnFilter;
    FRegistry: TStringArray;      { the module __warningregistry__ }
    FRegistryVersion: Int64;
    FOnceRegistry: TStringArray;  { warnings.onceregistry }
    FOnceVersion: Int64;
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
      const ModuleName: string; HasReg: Boolean): Boolean;
    procedure WriteOut(const S: string);
    function SourceLine(const Filename: string;
      Lineno: Integer): string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ResetFilters;
    procedure SimpleFilter(Action: TWarnAction);
    procedure SimpleFilterStr(const Action: string);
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
      Lineno: Integer; const ModuleName: string): Boolean;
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
  end;

  { catch_warnings as a ContextLib context manager }
  TCatchWarnings = class(TAbstractContextManager)
  private
    FRegistry: TWarnRegistry;
    FRecord: Boolean;
    FSavedFilters: array of TWarnFilter;
    FSavedRecording: Boolean;
  public
    constructor Create(Reg: TWarnRegistry;
      RecordIt: Boolean = False);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

function DefaultWarnings: TWarnRegistry;
function CategoryDisplayName(Category: TClass): string;
function WarnActionFromStr(const S: string): TWarnAction;
function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer): string;

{ Module-level functions over the default registry. }
procedure ResetWarnings;
procedure SimpleFilter(Action: TWarnAction);
procedure FilterWarnings(Action: TWarnAction;
  Category: TClass = nil;
  const MessagePattern: string = '';
  const ModulePattern: string = '');
function Warn(const Msg: string;
  Category: TClass = nil;
  const Filename: string = '';
  Lineno: Integer = 0;
  const ModuleName: string = ''): Boolean;
function WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string = ''): Boolean;

implementation

uses
  PyTypes, Re{$IFDEF UNIX}, BaseUnix{$ENDIF};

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
      'invalid action: ''' + S + '''');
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
  FRegistry := nil;
  FRecording := False;
  FRecords := nil;
  FOutput := nil;
  LoadDefaultFilters;
end;

destructor TWarnRegistry.Destroy;
begin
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

{ a filter for all warnings, whatever their text, module or line }
procedure TWarnRegistry.SimpleFilter(Action: TWarnAction);
var
  F: TWarnFilter;
begin
  F.Action := Action;
  F.HasMessage := False;
  F.MessagePattern := '';
  F.Category := EWarning;
  F.HasModule := False;
  F.ModulePattern := '';
  F.Lineno := 0;
  InsertFilter(F, False);
end;

procedure TWarnRegistry.SimpleFilterStr(const Action: string);
begin
  SimpleFilter(WarnActionFromStr(Action));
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

{ one line of a source file with its line end, as linecache.getline; }
function TWarnRegistry.SourceLine(const Filename: string;
  { empty when the file or the line is not there }
  Lineno: Integer): string;
var
  FS: TFileStream;
  Content: string;
  I, CurLine: Integer;
  Start: Integer;
begin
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

{ strip: without blanks and control characters at both ends }
function StripLineWs(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] <= ' ') do
    Inc(A);
  while (B >= A) and (S[B] <= ' ') do
    Dec(B);
  if A > B then
    Exit('');
  Result := Copy(S, A, B - A + 1);
end;

{ the text of formatwarning: place, category and message, then the }
function TWarnRegistry.FormatWarningText(
  { source line indented by two blanks }
  const Rec: TWarningRecord): string;
var
  Line: string;
begin
  Result := Rec.Filename + ':' + IntToStr(Rec.Lineno) +
    ': ' + Rec.CategoryName + ': ' + Rec.Message + #10;
  Line := StripLineWs(SourceLine(Rec.Filename, Rec.Lineno));
  if Line <> '' then
    Result := Result + '  ' + Line + #10;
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

{ the hook of the user, the list of catch_warnings, or the output }
procedure TWarnRegistry.ShowWarning(const Rec: TWarningRecord);
begin
  if Assigned(OnShowWarning) and not FRecording then
    OnShowWarning(Rec)
  else if FRecording then
  begin
    SetLength(FRecords, Length(FRecords) + 1);
    FRecords[High(FRecords)] := Rec;
  end
  else
    WriteOut(FormatWarningText(Rec));
end;

{ whether the list holds the text }
function StrListHas(const L: TStringArray; const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(L) do
    if L[I] = Key then
      Exit(True);
end;

{ adds the text unless it is there already }
procedure StrListAdd(var L: TStringArray; const Key: string);
begin
  if StrListHas(L, Key) then
    Exit;
  SetLength(L, Length(L) + 1);
  L[High(L)] := Key;
end;

{ _warnings.c already_warned(): a registry remembers the filters
  version it was filled under and is cleared when the filters changed
  since (this applies to the once-registry too). }
function AlreadyWarned(var Reg: TStringArray; var RegVersion: Int64;
  FiltersVersion: Int64; const Key: string; ShouldSet: Boolean): Boolean;
begin
  Result := False;
  { the filters changed: what was shown before no longer counts }
  if RegVersion <> FiltersVersion then
  begin
    Reg := nil;
    RegVersion := FiltersVersion;
  end
  else if StrListHas(Reg, Key) then
    Exit(True);
  if ShouldSet then
    StrListAdd(Reg, Key);
end;

{ warn_explicit as _warnings.c implements it. HasReg selects the module
  registry (__warningregistry__); without it (registry=None) there is no
  per-location memory, 'once' falls back to the once-registry and
  'module' does not deduplicate. }
function TWarnRegistry.WarnCore(const Msg: string; Category: TClass;
  const Filename: string; Lineno: Integer; const ModuleName: string;
  HasReg: Boolean): Boolean;
var
  Action: TWarnAction;
  Rec: TWarningRecord;
  Module, CatKey, Key, AltKey: string;
begin
  Result := False;
  { the default category of warn }
  if Category = nil then
    Category := EUserWarning;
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
  if HasReg and AlreadyWarned(FRegistry, FRegistryVersion, FFiltersVersion,
    Key, False) then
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
    if HasReg then
      StrListAdd(FRegistry, Key);
    { 'default' needs only the key with the line, noted above }
    case Action of
      waOnce:
        { once for the whole program: the line does not count }
        if HasReg then
        begin
          if AlreadyWarned(FRegistry, FRegistryVersion, FFiltersVersion,
            AltKey, True) then
            Exit;
        end
        else if AlreadyWarned(FOnceRegistry, FOnceVersion, FFiltersVersion,
          AltKey, True) then
          Exit;
      { once in each module }
      waModule:
        if HasReg and AlreadyWarned(FRegistry, FRegistryVersion,
          FFiltersVersion, AltKey, True) then
          Exit;
    end;
  end;
  { it is to be shown: collect what the output needs }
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
  Result := WarnCore(Msg, Category, Filename, Lineno, ModuleName, True);
end;

{ warn_explicit with registry=None. }
function TWarnRegistry.WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string): Boolean;
begin
  Result := WarnCore(Msg, Category, Filename, Lineno, ModuleName, False);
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

{ ---- catch_warnings ---- }

constructor TCatchWarnings.Create(Reg: TWarnRegistry;
  RecordIt: Boolean);
begin
  inherited Create;
  FRegistry := Reg;
  FRecord := RecordIt;
end;

{ __enter__: keep a copy of the filters and of the recording state }
function TCatchWarnings.Enter: Pointer;
begin
  FSavedFilters := System.Copy(FRegistry.FFilters);
  FSavedRecording := FRegistry.FRecording;
  { inside the block, warnings shown before may show again }
  FRegistry.FiltersMutated;
  { record=True only redirects output into the log; it does not add
    an 'always' filter (catch_warnings.__enter__) }
  if FRecord then
    FRegistry.FRecording := True;
  Result := Pointer(FRegistry);
end;

{ __exit__: put back what Enter found; an exception goes on }
function TCatchWarnings.Exit(const Exc: TContextExcInfo): Boolean;
begin
  FRegistry.FFilters := FSavedFilters;
  FRegistry.FRecording := FSavedRecording;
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
function FormatWarning(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer): string;
var
  Rec: TWarningRecord;
begin
  if Category = nil then
    Category := EUserWarning;
  Rec.Message := Msg;
  Rec.Category := Category;
  Rec.CategoryName := CategoryDisplayName(Category);
  Rec.Filename := Filename;
  Rec.Lineno := Lineno;
  Rec.ModuleName := '';
  Result := DefaultWarnings.FormatWarningText(Rec);
end;

{ the routines below pass everything on to the default registry }
procedure ResetWarnings;
begin
  DefaultWarnings.ResetFilters;
end;

procedure SimpleFilter(Action: TWarnAction);
begin
  DefaultWarnings.SimpleFilter(Action);
end;

procedure FilterWarnings(Action: TWarnAction;
  Category: TClass;
  const MessagePattern: string;
  const ModulePattern: string);
begin
  DefaultWarnings.FilterWarnings(Action, Category,
    MessagePattern, ModulePattern);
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
  Lineno: Integer; const ModuleName: string): Boolean;
begin
  Result := DefaultWarnings.WarnExplicit(Msg, Category,
    Filename, Lineno, ModuleName);
end;

initialization
  GDefault := TWarnRegistry.Create;

finalization
  GDefault.Free;

end.
