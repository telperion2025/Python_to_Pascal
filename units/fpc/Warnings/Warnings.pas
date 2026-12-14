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
  - Message and module filter patterns are matched with
    the Re unit (anchored at start, IGNORECASE), as
    CPython's compiled patterns.
  - The once-registry is a single process-wide key set on
    the registry instance (CPython keys registries per
    module __warningregistry__); ResetFilters does not
    clear it, mirroring CPython where resetwarnings()
    only clears the filter list.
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

  TWarnRegistry = class
  private
    FFilters: array of TWarnFilter;
    FRegistry: TStringArray;
    FRecording: Boolean;
    FRecords: array of TWarningRecord;
    FOutput: TStream;
    procedure LoadDefaultFilters;
    procedure InsertFilter(const F: TWarnFilter;
      AppendIt: Boolean);
    function RegistrySeen(const Key: string): Boolean;
    procedure RegistryAdd(const Key: string);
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

function CategoryDisplayName(Category: TClass): string;
begin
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
  if Category = nil then
    Exit('Warning');
  Result := Category.ClassName;
  if (Length(Result) > 1) and (Result[1] = 'E') and
    (Result[2] >= 'A') and (Result[2] <= 'Z') then
    Result := Copy(Result, 2, Length(Result) - 1);
end;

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

procedure TWarnRegistry.LoadDefaultFilters;
var
  F: TWarnFilter;
begin
  FFilters := nil;
  { ('default', None, DeprecationWarning, '__main__', 0) }
  F.Action := waDefault;
  F.HasMessage := False;
  F.MessagePattern := '';
  F.Category := EDeprecationWarning;
  F.HasModule := True;
  F.ModulePattern := '__main__';
  F.Lineno := 0;
  InsertFilter(F, True);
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

procedure TWarnRegistry.InsertFilter(const F: TWarnFilter;
  AppendIt: Boolean);
var
  I: Integer;
begin
  if AppendIt then
  begin
    SetLength(FFilters, Length(FFilters) + 1);
    FFilters[High(FFilters)] := F;
  end
  else
  begin
    SetLength(FFilters, Length(FFilters) + 1);
    for I := High(FFilters) downto 1 do
      FFilters[I] := FFilters[I - 1];
    FFilters[0] := F;
  end;
end;

procedure TWarnRegistry.ResetFilters;
begin
  FFilters := nil;
end;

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
  if MessagePattern <> '' then
    ReCompile(MessagePattern, RE_IGNORECASE);
  if ModulePattern <> '' then
    ReCompile(ModulePattern, RE_IGNORECASE);
  F.Action := Action;
  F.HasMessage := MessagePattern <> '';
  F.MessagePattern := MessagePattern;
  F.Category := Category;
  F.HasModule := ModulePattern <> '';
  F.ModulePattern := ModulePattern;
  F.Lineno := Lineno;
  InsertFilter(F, AppendIt);
end;

procedure TWarnRegistry.FilterWarningsStr(const Action: string;
  Category: TClass;
  const MessagePattern: string;
  const ModulePattern: string;
  Lineno: Integer; AppendIt: Boolean);
begin
  FilterWarnings(WarnActionFromStr(Action), Category,
    MessagePattern, ModulePattern, Lineno, AppendIt);
end;

function RegexMatchesAtStart(const Pattern,
  S: string): Boolean;
var
  M: TReMatch;
begin
  M := ReMatch(Pattern, S, RE_IGNORECASE);
  Result := M <> nil;
  M.Free;
end;

function TWarnRegistry.MatchAction(const Msg: string;
  Category: TClass; const ModuleName: string;
  Lineno: Integer): TWarnAction;
var
  I: Integer;
  F: TWarnFilter;
begin
  Result := waDefault;
  for I := 0 to High(FFilters) do
  begin
    F := FFilters[I];
    if F.HasMessage and
      (not RegexMatchesAtStart(F.MessagePattern, Msg)) then
      Continue;
    if not IsSubclassOf(Category, F.Category) then
      Continue;
    if F.HasModule and
      (not RegexMatchesAtStart(F.ModulePattern, ModuleName)) then
      Continue;
    if (F.Lineno <> 0) and (F.Lineno <> Lineno) then
      Continue;
    Exit(F.Action);
  end;
end;

function TWarnRegistry.RegistrySeen(const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FRegistry) do
    if FRegistry[I] = Key then
      Exit(True);
end;

procedure TWarnRegistry.RegistryAdd(const Key: string);
begin
  SetLength(FRegistry, Length(FRegistry) + 1);
  FRegistry[High(FRegistry)] := Key;
end;

function TWarnRegistry.SourceLine(const Filename: string;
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
  if CurLine = Lineno then
    Result := Copy(Content, Start, Length(Content) - Start + 1);
end;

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

function TWarnRegistry.FormatWarningText(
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

procedure TWarnRegistry.ShowWarning(const Rec: TWarningRecord);
begin
  if FRecording then
  begin
    SetLength(FRecords, Length(FRecords) + 1);
    FRecords[High(FRecords)] := Rec;
  end
  else
    WriteOut(FormatWarningText(Rec));
end;

function TWarnRegistry.Warn(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string): Boolean;
var
  Action: TWarnAction;
  Rec: TWarningRecord;
  Key: string;
begin
  Result := False;
  if Category = nil then
    Category := EUserWarning;
  Action := MatchAction(Msg, Category, ModuleName, Lineno);
  Rec.Message := Msg;
  Rec.Category := Category;
  Rec.CategoryName := CategoryDisplayName(Category);
  Rec.Filename := Filename;
  Rec.Lineno := Lineno;
  Rec.ModuleName := ModuleName;
  case Action of
    waIgnore:
      ;
    waAlways:
      begin
        ShowWarning(Rec);
        Result := True;
      end;
    waDefault, waModule, waOnce:
      begin
        case Action of
          waDefault:
            Key := Msg + #0 + Rec.CategoryName + #0 +
              ModuleName + #0 + IntToStr(Lineno);
          waModule:
            Key := Msg + #0 + Rec.CategoryName + #0 + ModuleName;
        else
          Key := Msg + #0 + Rec.CategoryName;
        end;
        if not RegistrySeen(Key) then
        begin
          RegistryAdd(Key);
          ShowWarning(Rec);
          Result := True;
        end;
      end;
    waError:
      raise TExceptionClass(Category).Create(Msg);
  end;
end;

function TWarnRegistry.WarnExplicit(const Msg: string;
  Category: TClass; const Filename: string;
  Lineno: Integer; const ModuleName: string): Boolean;
var
  Action: TWarnAction;
  Rec: TWarningRecord;
begin
  Result := False;
  if Category = nil then
    Category := EUserWarning;
  Action := MatchAction(Msg, Category, ModuleName, Lineno);
  Rec.Message := Msg;
  Rec.Category := Category;
  Rec.CategoryName := CategoryDisplayName(Category);
  Rec.Filename := Filename;
  Rec.Lineno := Lineno;
  Rec.ModuleName := ModuleName;
  case Action of
    waIgnore:
      ;
    waError:
      raise TExceptionClass(Category).Create(Msg);
  else
    ShowWarning(Rec);
    Result := True;
  end;
end;

function TWarnRegistry.FilterCount: Integer;
begin
  Result := Length(FFilters);
end;

function TWarnRegistry.GetFilter(I: Integer): TWarnFilter;
begin
  Result := FFilters[I];
end;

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

function TCatchWarnings.Enter: Pointer;
begin
  FSavedFilters := System.Copy(FRegistry.FFilters);
  FSavedRecording := FRegistry.FRecording;
  if FRecord then
  begin
    FRegistry.FRecording := True;
    FRegistry.SimpleFilter(waAlways);
  end;
  Result := Pointer(FRegistry);
end;

function TCatchWarnings.Exit(const Exc: TContextExcInfo): Boolean;
begin
  FRegistry.FFilters := FSavedFilters;
  FRegistry.FRecording := FSavedRecording;
  Result := False;
end;

{ ---- module-level default registry ---- }

var
  GDefault: TWarnRegistry = nil;

function DefaultWarnings: TWarnRegistry;
begin
  if GDefault = nil then
    GDefault := TWarnRegistry.Create;
  Result := GDefault;
end;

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
