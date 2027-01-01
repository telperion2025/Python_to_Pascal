unit ImportKit;

{ ImportKit - what the tests of Importlib and ZipImport share: the verbs of
  src/importlib_goldens.py, its loaders and finders, and RunCode, an
  interpreter for the few statements that the modules in the goldens consist
  of. Not a part of the port. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ServerKit, Importlib;

var
  { the directory <T> }
  Temp: string;
  { performs the verbs that this unit does not know, and 'closed' after
    CloseAll }
  ExtraVerbs: TKitHandler = nil;

procedure RunSteps(const Steps: array of TKitStep);
{ the state in which a script begins }
procedure CloseAll;
{ sets the hooks of Importlib, and makes the temporary directory }
procedure StartImportKit;
procedure EndImportKit;

{ the hooks }
function Compile(const Source: TByteArray; const Filename: string): ICode;
procedure Execute(const Code: ICode; const Module: IModule);

procedure SetVar(const Name: string; const Value: IUnknown);
function GetVar(const Name: string): IUnknown;
{ a file below Temp }
procedure WriteTempFile(const Path: string; const Data: RawByteString);
function Tree(const Dir: string): string;
{ the contents of a .pyc file, from the arguments of the verb 'pyc' }
function PycData(const A: TStringArray): RawByteString;
{ repr() of the spec in a variable, and some attributes }
function ShowSpec(const Name: string): string;
function Neutral(const S: string): string;
function ErrorText(E: Exception): string;
function ReprOf(const V: TModuleValue): string;
function Bytes(const S: RawByteString): TByteArray;
function Raw(const B: TByteArray): RawByteString;

implementation

uses
  Classes, PyErrors, StringX, Os, Tempfile, Warnings, TestKit;

type
  { ---- the loaders of the generator ---- }

  TExecLoader = class(TLoader)
    procedure ExecModule(const Module: IModule); override;
  end;

  TBoomLoader = class(TLoader)
    procedure ExecModule(const Module: IModule); override;
  end;

  TNoneLoader = class(TLoader)
  end;

  TSwapLoader = class(TLoader)
    procedure ExecModule(const Module: IModule); override;
  end;

  TLossLoader = class(TLoader)
    procedure ExecModule(const Module: IModule); override;
  end;

  { these do not descend from importlib.abc.Loader in Python }
  TBareLoader = class(TLoader)
    function Has(Method: TLoaderMethod): Boolean; override;
    procedure ExecModule(const Module: IModule); override;
  end;

  TOldLoader = class(TLoader)
    function Has(Method: TLoaderMethod): Boolean; override;
    function LoadModule(const Fullname: string): IModule; override;
  end;

  TOldBoomLoader = class(TOldLoader)
    function LoadModule(const Fullname: string): IModule; override;
  end;

  TMemoryLoader = class(TSourceLoader)
    function GetFilename(const Fullname: string): string; override;
    function GetData(const APath: string): TByteArray; override;
    function EqualTo(const Other: ILoader): Boolean; override;
  end;

  TSizelessLoader = class(TMemoryLoader)
    function PathMtime(const APath: string): Double; override;
    function GetData(const APath: string): TByteArray; override;
  end;

  TCustomFinder = class(TInterfacedObject, IMetaPathFinder)
    { the one module that this finder knows }
    Name: string;
    Loader: ILoader;
    function FindSpec(const Fullname: string; const Path: ISearchPath;
      const Target: IModule): IModuleSpec;
    procedure InvalidateCaches;
  end;

  TEntryFinder = class(TInterfacedObject, IPathEntryFinder)
    { one entry of sys.path }
    Path: string;
    function FindSpec(const Fullname: string; const Target: IModule):
      IModuleSpec;
    procedure InvalidateCaches;
    function Repr: string;
  end;

  TMemoryHook = class(TInterfacedObject, IPathHook)
    function Hook(const Path: string): IPathEntryFinder;
  end;

  TListener = class
    procedure Show(const Rec: TWarningRecord);
  end;

var
  { the files of the memory loader, with their texts }
  MemNames, MemTexts: TStringArray;
  { the variables of the steps, by name }
  VarNames: TStringArray;
  VarValues: array of IUnknown;
  Listener: TListener;

function Bytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Raw(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

procedure TListener.Show(const Rec: TWarningRecord);
begin
  KitPrint('warning ' + CategoryDisplayName(Rec.Category) + ': ' +
    Rec.Message);
end;

{ ---- an interpreter for a handful of statements ---- }

function StrOf(const V: TModuleValue): string;
var
  M: IModule;
  I: Integer;
begin
  { str() of a value, for print }
  case V.Kind of
    mvStr:
      Result := V.Str;
    mvInt:
      Result := IntToStr(V.Int);
    mvList:
      begin
        Result := '[';
        for I := 0 to High(V.List) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprStr(V.List[I]);
        end;
        Result := Result + ']';
      end;
    mvObject:
      begin
        { the only objects that a step prints are modules }
        Supports(V.Obj, IModule, M);
        Result := M.Repr;
      end;
  else
    Result := 'None';
  end;
end;

{ removes what is before Sep from S }
function Cut(var S: string; const Sep: string): string;
var
  P: Integer;
begin
  P := Pos(Sep, S);
  { without a separator the whole text is taken }
  if P = 0 then
    P := Length(S) + 1;
  Result := Trim(Copy(S, 1, P - 1));
  S := Trim(Copy(S, P + Length(Sep), MaxInt));
end;

function Unquote(const S: string): string;
begin
  { only the first and the last character go }
  Result := Copy(S, 2, Length(S) - 2);
end;

function Eval(S: string; const M: IModule): TModuleValue;
var
  Sub: IModule;
  L: TStringArray;
begin
  { the few kinds of values that the test programs use }
  if S = 'None' then
    Exit(ModuleNone);
  if S = 'True' then
    Exit(ModuleInt(1));
  if S[1] = '''' then
    Exit(ModuleStr(Unquote(S)));
  if S[1] in ['0'..'9'] then
    Exit(ModuleInt(StrToInt(S)));
  if S[1] = '[' then
  begin
    { cut off the brackets the same way }
    S := Unquote(S);
    L := nil;
    while S <> '' do
      Insert(Unquote(Cut(S, ',')), L, Length(L));
    Exit(ModuleList(L));
  end;
  { a name, and then attributes of it }
  Result := M.GetAttr(Cut(S, '.'));
  while S <> '' do
  begin
    Supports(Result.Obj, IModule, Sub);
    Result := Sub.GetAttr(Cut(S, '.'));
  end;
end;

procedure ImportStar(const Source, M: IModule);
var
  V: TModuleValue;
  L: TStringArray;
  I: Integer;
begin
  { the module can tell what a star stands for }
  if Source.TryGetAttr('__all__', V) then
    L := V.List
  else
    L := Source.Names;
  for I := 0 to High(L) do
    { otherwise names that begin with an underscore stay out }
    if (V.Kind = mvList) or (L[I][1] <> '_') then
      M.SetAttr(L[I], Source.GetAttr(L[I]));
end;

procedure RunLine(S: string; const M: IModule);
var
  Name, Item, Alias: string;
  Level: Integer;
  List, Aliases: TStringArray;
  Source: IModule;
  V: TModuleValue;
begin
  { an empty line or a comment }
  if (S = '') or (S[1] = '#') then
    Exit;
  if Copy(S, 1, 7) = 'import ' then
  begin
    Delete(S, 1, 7);
    { one round for each module of the line }
    while S <> '' do
    begin
      Item := Cut(S, ',');
      Name := Cut(Item, ' as ');
      Source := ImportName(Name, M, nil, 0);
      Alias := Name;
      V := ModuleObj(Source);
      { without "as" the first part of the name is bound }
      Alias := Cut(Name, '.');
      if Item <> '' then
      begin
        Alias := Item;
        while Name <> '' do
        begin
          { with "as" it is the last part, so go down to it }
          V := ImportFrom(Source, Cut(Name, '.'));
          Supports(V.Obj, IModule, Source);
        end;
      end;
      M.SetAttr(Alias, V);
    end;
  end
  else if Copy(S, 1, 5) = 'from ' then
  begin
    Delete(S, 1, 5);
    Name := Cut(S, ' import ');
    Level := 0;
    { each dot goes up one package }
    while (Name <> '') and (Name[1] = '.') do
    begin
      Delete(Name, 1, 1);
      Inc(Level);
    end;
    List := nil;
    Aliases := nil;
    while S <> '' do
    begin
      Item := Cut(S, ',');
      Alias := Cut(Item, ' as ');
      Insert(Alias, List, Length(List));
      if Item <> '' then
        Alias := Item;
      Insert(Alias, Aliases, Length(Aliases));
    end;
    Source := ImportName(Name, M, List, Level);
    if List[0] = '*' then
      ImportStar(Source, M)
    else
      for Level := 0 to High(List) do
        M.SetAttr(Aliases[Level], ImportFrom(Source, List[Level]));
  end
  else if Copy(S, 1, 4) = 'del ' then
  begin
    Delete(S, 1, 4);
    { an entry of the table, not a name }
    if Copy(S, 1, 13) = 'sys.modules[''' then
      SysModules.Pop(Copy(S, 14, Length(S) - 15))
    else
      M.DelAttr(S);
  end
  else if Copy(S, 1, 6) = 'raise ' then
  begin
    Delete(S, 1, 6);
    Name := Cut(S, '(');
    { cut off the closing parenthesis }
    S := Copy(S, 1, Length(S) - 1);
    if Name = 'ValueError' then
      raise EPyValueError.Create(Unquote(S));
    if Name = 'KeyError' then
      raise EPyKeyError.Create(S);
    raise EPyImportError.Create(Unquote(S));
  end
  else if Copy(S, 1, 6) = 'print(' then
    KitPrint(StrOf(Eval(Copy(S, 7, Length(S) - 7), M)))
  else
  begin
    Name := Cut(S, '=');
    { None in the table stops an import of this name }
    if Copy(Name, 1, 13) = 'sys.modules[''' then
      SysModules.SetItem(Copy(Name, 14, Length(Name) - 15), nil)
    else
      M.SetAttr(Name, Eval(S, M));
  end;
end;

procedure RunCode(const Source: string; const M: IModule);
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := Source.Split([#10]);
  I := 0;
  while I <= High(Lines) do
  begin
    { only this one form of try is known }
    if Copy(Lines[I], 1, 5) = 'try: ' then
    begin
      try
        RunLine(Copy(Lines[I], 6, MaxInt), M);
      except
        on E: EPyImportError do
          KitPrint(E.Message);
      end;
      Inc(I);                { 'except ImportError as e: print(e)' }
    end
    else
      RunLine(Lines[I], M);
    Inc(I);
  end;
end;

{ marshal.dumps() is 'c' and the source }
function Compile(const Source: TByteArray; const Filename: string): ICode;
begin
  { the form stands for real bytecode, which is not made here }
  Result := TPyCode.Create(Filename, Source, Bytes('c' + Raw(Source)));
end;

procedure Execute(const Code: ICode; const Module: IModule);
begin
  if Code.Source <> nil then
    { a module from source, else one from a .pyc file }
    RunCode(DecodeSource(Code.Source), Module)
  else
    { the source stands after the c }
    RunCode(Copy(Raw(Code.Marshalled), 2, MaxInt), Module);
end;

function CreateDynamic(const Spec: IModuleSpec): IModule;
begin
  Result := TModule.Create(Spec.Name);
end;

procedure ExecDynamic(const Module: IModule);
begin
  Module.SetAttr('E', ModuleInt(1));
end;

procedure FillErrno(const Module: IModule);
begin
  Module.SetAttr('ENOENT', ModuleInt(2));
end;

procedure PrintVerbose(const Line: string);
begin
  KitPrint(Line);
end;

{ ---- loaders and finders ---- }

procedure TExecLoader.ExecModule(const Module: IModule);
begin
  Module.SetAttr('X', ModuleStr('custom'));
end;

procedure TBoomLoader.ExecModule(const Module: IModule);
begin
  raise EPyValueError.Create('boom');
end;

procedure TSwapLoader.ExecModule(const Module: IModule);
var
  Other: IModule;
begin
  { a module may put another one in its own place }
  Other := TModule.Create('swapped');
  Other.SetAttr('X', ModuleStr('other'));
  SysModules.SetItem(Module.Name, Other);
end;

procedure TLossLoader.ExecModule(const Module: IModule);
begin
  { this one takes itself out of the table }
  SysModules.Pop(Module.Name);
end;

function TBareLoader.Has(Method: TLoaderMethod): Boolean;
begin
  Result := Method = lmExecModule;
end;

procedure TBareLoader.ExecModule(const Module: IModule);
begin
  Module.SetAttr('X', ModuleStr('bare'));
end;

function TOldLoader.Has(Method: TLoaderMethod): Boolean;
begin
  Result := Method = lmLoadModule;
end;

function TOldLoader.LoadModule(const Fullname: string): IModule;
begin
  if not SysModules.TryGet(Fullname, Result) then
  begin
    Result := TModule.Create(Fullname);
    SysModules.SetItem(Fullname, Result);
  end;
  Result.SetAttr('Y', ModuleStr('old'));
end;

function TOldBoomLoader.LoadModule(const Fullname: string): IModule;
begin
  if not SysModules.TryGet(Fullname, Result) then
    { leaves a broken module in the table, as old loaders did }
    SysModules.SetItem(Fullname, TModule.Create(Fullname));
  raise EPyValueError.Create('old boom');
end;

function MemIndex(const Path: string): Integer;
begin
  for Result := 0 to High(MemNames) do
    if MemNames[Result] = Path then
      Exit;
  Result := -1;
end;

function TMemoryLoader.GetFilename(const Fullname: string): string;
var
  Base: string;
begin
  Base := 'mem/' + StringReplace(Fullname, '.', '/', [rfReplaceAll]);
  Result := Base + '.py';
  { the file of a module, or else of a package }
  if MemIndex(Result) >= 0 then
    Exit;
  Result := Base + '/__init__.py';
  if MemIndex(Result) < 0 then
    raise NewImportError('not in memory', Fullname);
end;

function TMemoryLoader.GetData(const APath: string): TByteArray;
begin
  if MemIndex(APath) < 0 then
    raise EPyOSError.Create('no data');
  Result := Bytes(MemTexts[MemIndex(APath)]);
end;

function TMemoryLoader.EqualTo(const Other: ILoader): Boolean;
begin
  { only the same object is equal }
  Result := Pointer(Other) = Pointer(ILoader(Self));
end;

function TSizelessLoader.PathMtime(const APath: string): Double;
begin
  Result := 1000;
end;

function TSizelessLoader.GetData(const APath: string): TByteArray;
begin
  if ExtractFileExt(APath) <> '.pyc' then
    Exit(inherited GetData(APath));
  Result := MagicNumber;
  { the magic number and zeros: a time stamp but no real size }
  SetLength(Result, 24);
end;

function TCustomFinder.FindSpec(const Fullname: string;
  const Path: ISearchPath; const Target: IModule): IModuleSpec;
begin
  if Fullname <> Name then
    { a spec without a loader, for the error message of it }
    Result := nil
  else if Loader = nil then
    Result := TModuleSpec.Create(Fullname, nil)
  else
    Result := SpecFromLoader(Fullname, Loader);
end;

procedure TCustomFinder.InvalidateCaches;
begin
end;

function TEntryFinder.FindSpec(const Fullname: string;
  const Target: IModule): IModuleSpec;
var
  Loader: ILoader;
begin
  if Path = 'mem:bad' then
    { a finder that breaks the rules }
    Exit(TModuleSpec.Create(Fullname, nil));
  Loader := TMemoryLoader.Create('', '');
  try
    Loader.GetFilename(Fullname);
  except
    on EPyImportError do
      Exit(nil);
  end;
  Result := SpecFromLoader(Fullname, Loader);
end;

procedure TEntryFinder.InvalidateCaches;
begin
  KitPrint('invalidate ' + Path);
end;

function TEntryFinder.Repr: string;
begin
  Result := 'EntryFinder(' + PythonReprStr(Path) + ')';
end;

function TMemoryHook.Hook(const Path: string): IPathEntryFinder;
var
  Finder: TEntryFinder;
begin
  if Copy(Path, 1, 3) <> 'mem' then
    raise EPyImportError.Create('not in memory');
  Finder := TEntryFinder.Create;
  Finder.Path := Path;
  Result := Finder;
end;

{ shutil.rmtree }
procedure RemoveTree(const Dir: string);
var
  L: TOsDirEntryArray;
  I: Integer;
begin
  L := Os.OsScandir(Dir);
  for I := 0 to High(L) do
    if Os.OsEntryIsDir(L[I]) then
      RemoveTree(Dir + '/' + L[I].Name)
    else
      { a folder must be empty before it can go }
      Os.OsRemove(Dir + '/' + L[I].Name);
  Os.OsRmdir(Dir);
end;

{ ---- the verbs ---- }

procedure SetVar(const Name: string; const Value: IUnknown);
var
  I: Integer;
begin
  I := 0;
  while (I < Length(VarNames)) and (VarNames[I] <> Name) do
    Inc(I);
  if I = Length(VarNames) then
  begin
    SetLength(VarNames, I + 1);
    SetLength(VarValues, I + 1);
  end;
  VarNames[I] := Name;
  VarValues[I] := Value;
end;

function GetVar(const Name: string): IUnknown;
var
  I: Integer;
{ a variable that exists gets the new value }
begin
  Result := nil;
  for I := 0 to High(VarNames) do
    if VarNames[I] = Name then
      Exit(VarValues[I]);
end;

function VarLoader(const Name: string): ILoader;
begin
  if not Supports(GetVar(Name), ILoader, Result) then
    Result := nil;
end;

function VarSpec(const Name: string): IModuleSpec;
begin
  if not Supports(GetVar(Name), IModuleSpec, Result) then
    Result := nil;
end;

{ a module of a variable or of sys.modules }
function Mod_(const Name: string): IModule;
begin
  if Supports(GetVar(Name), IModule, Result) then
    Exit;
  { no variable, so it is a name in sys.modules }
  if not SysModules.TryGet(Name, Result) then
    raise EPyKeyError.Create(PythonReprStr(Name));
end;

function ReprOf(const V: TModuleValue): string;
var
  M: IModule;
  S: IModuleSpec;
  L: ILoader;
  P: ISearchPath;
begin
  if V.Kind = mvStr then
    Exit(PythonReprStr(V.Str));
  if V.Kind <> mvObject then
    Exit(StrOf(V));
  if Supports(V.Obj, IModule, M) then
    Exit(M.Repr);
  if Supports(V.Obj, IModuleSpec, S) then
    Exit(S.Repr);
  if Supports(V.Obj, ILoader, L) then
    Exit(L.Repr);
  Supports(V.Obj, ISearchPath, P);
  Result := P.Repr;
end;

function Attrs(const M: IModule): string;
var
  L: TStringArray;
  I: Integer;
begin
  Result := '';
  L := M.Names;
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + L[I] + '=' + ReprOf(M.GetAttr(L[I]));
  end;
end;

function ShowSpec(const Name: string): string;
var
  S: IModuleSpec;
begin
  S := VarSpec(Name);
  if S = nil then
    Exit('None');
  Result := S.Repr + #10'cached=';
  if S.HasCached then
    Result := Result + PythonReprStr(S.Cached)
  else
    Result := Result + 'None';
  Result := Result + ' parent=' + PythonReprStr(S.Parent) +
    ' has_location=' + KitBool(S.HasLocation);
  { the flag is printed as a number, as in the goldens }
  Result := StringReplace(Result, '=False', '=0', []);
  Result := StringReplace(Result, 'has_location=True', 'has_location=1', []);
end;

procedure WriteTempFile(const Path: string; const Data: RawByteString);
var
  Full: string;
  Fd, Flags, Done: Integer;
  Rest: TByteArray;
begin
  Full := Temp + '/' + Path;
  { make the folders on the way too. By the unit Os, which takes names of
    all scripts on Windows }
  Os.OsMakedirs(ExtractFileDir(Full), $1FF, True);
  Flags := O_WRONLY or O_CREAT or O_TRUNC;
  {$IFDEF WINDOWS}
  Flags := Flags or O_BINARY;
  {$ENDIF}
  Fd := Os.OsOpen(Full, Flags, $1B6);
  try
    Rest := Bytes(Data);
    while Length(Rest) > 0 do
    begin
      Done := Os.OsWrite(Fd, Rest);
      Rest := Copy(Rest, Done, MaxInt);
    end;
  finally
    Os.OsClose(Fd);
  end;
end;

function ReadBytes(const Path: string; Count: Integer): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmOpenRead);
  Result := '';
  SetLength(Result, Count);
  F.ReadBuffer(Result[1], Count);
  F.Free;
end;

function LE32(V: Int64): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to 3 do
    { the low byte first }
    Result := Result + Chr((V shr (8 * I)) and $FF);
end;

function HexOf(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function PycData(const A: TStringArray): RawByteString;
begin
  Result := Raw(MagicNumber) + LE32(StrToInt(A[2]));
  { bit 0 tells that a hash follows, else time and size }
  if (A[2] = '1') or (A[2] = '3') then
    Result := Result + Raw(SourceHash(Bytes(KitArg(A, 3, '0'))))
  else
    Result := Result + LE32(StrToInt64(KitArg(A, 3, '0'))) +
      LE32(StrToInt64(KitArg(A, 4, '0')));
  if KitArg(A, 5) <> '' then
    { broken bytecode, for the errors }
    Result := Result + A[5]
  else
    Result := Result + 'c' + A[1];
end;

procedure Walk(const Dir: string; Found: TStringList);
var
  L: TStringArray;
  I: Integer;
  Path: string;
begin
  L := OsListdir(Temp + '/' + Dir);
  for I := 0 to High(L) do
  begin
    Path := L[I];
    if Dir <> '' then
      Path := Dir + '/' + L[I];
    if DirectoryExists(Temp + '/' + Path) then
      Walk(Path, Found)
    else
      Found.Add(Path);
  end;
end;

function Tree(const Dir: string): string;
var
  Found: TStringList;
begin
  Found := TStringList.Create;
  { the same order on every system }
  Found.UseLocale := False;
  Found.CaseSensitive := True;
  Walk(Dir, Found);
  Found.Sort;
  Found.LineBreak := #10;
  Result := TrimRight(Found.Text);
  Found.Free;
end;

procedure SetFlag(const Name, Value: string);
var
  Details: TLoaderDetailsArray;
begin
  case Name of
    'dwb': SysDontWriteBytecode := Value = '1';
    'prefix': SysPycachePrefix := Value;
    'tag': SysCacheTag := Value;
    'stdlib': SysStdlibDir := Value;
    'check': CheckHashBasedPycs := Value;
    { no finders, for the warning about it }
    'nofinders': SysMetaPath := nil;
    'nohooks': SysPathHooks := nil;
    'memhook': Insert(TMemoryHook.Create as IPathHook, SysPathHooks, 0);
    'lazyhook':
      begin
        Details := nil;
        SetLength(Details, 1);
        Details[0].LoaderClass := TSourceFileLoader;
        Details[0].Lazy := True;
        Details[0].Suffixes := ['.py'];
        SysPathHooks := nil;
        Insert(TFileFinderHook.Create(Details) as IPathHook, SysPathHooks,
          0);
      end;
    'optimize': SysOptimize := StrToInt(Value);
    'verbose': SysVerbose := StrToInt(Value);
  end;
end;

procedure CloseAll;
begin
  { give up all objects before the import system starts again }
  VarNames := nil;
  VarValues := nil;
  FinalizeModules;
  SysPathImporterCache.Clear;
  ResetImportSystem;
  { a folder that is in use cannot be removed on Windows }
  OsChdir(ExtractFileDir(Temp));
  if DirectoryExists(Temp) then
    RemoveTree(Temp);
  ForceDirectories(Temp + '/cwd');
  OsChdir(Temp + '/cwd');
  SetVar('builtin', BuiltinImporter as ILoader);
  SetVar('frozen', FrozenImporter as ILoader);
  SetVar('none', nil);
  { back to the settings that each test begins with }
  SysPath := nil;
  SysDontWriteBytecode := True;
  SysPycachePrefix := '';
  SysCacheTag := 'cpython-312';
  SysStdlibDir := '';
  SysOptimize := 0;
  SysVerbose := 0;
  CheckHashBasedPycs := 'default';
  MemNames := nil;
  MemTexts := nil;
  ImportModule('sys');
  if Assigned(ExtraVerbs) then
    ExtraVerbs('closed', nil);
end;

function MakeLoader(const Kind, Name, Path: string): ILoader;
begin
  case Kind of
    'source': Result := TSourceFileLoader.Create(Name, Path);
    'sourceless': Result := TSourcelessFileLoader.Create(Name, Path);
    'ext': Result := TExtensionFileLoader.Create(Name, Path);
    'of': Result := Mod_(Name).Loader;
    'lazy': Result := TLazyLoader.Create(VarLoader(Name));
    'ExecLoader': Result := TExecLoader.Create;
    'BoomLoader': Result := TBoomLoader.Create;
    'NoneLoader': Result := TNoneLoader.Create;
    'SwapLoader': Result := TSwapLoader.Create;
    'LossLoader': Result := TLossLoader.Create;
    { any other name gives no loader }
    'BareLoader': Result := TBareLoader.Create;
    'OldLoader': Result := TOldLoader.Create;
    'OldBoomLoader': Result := TOldBoomLoader.Create;
    'MemoryLoader': Result := TMemoryLoader.Create('', '');
    'SizelessLoader': Result := TSizelessLoader.Create('', '');
  else
    Result := nil;
  end;
end;

function CallLoader(const A: TStringArray): string;
const
  METHODS: array[TLoaderMethod] of string = ('create_module',
    'exec_module', 'load_module', 'is_package', 'get_filename', 'get_code',
    'get_source', 'get_data');
var
  L: ILoader;
  M: TLoaderMethod;
  Arg: string;
  Code: ICode;
begin
  L := VarLoader(A[0]);
  Arg := KitArg(A, 2);
  Result := '';
  case A[1] of
    'has':
      begin
        for M := Low(M) to High(M) do
          if L.Has(M) then
            Result := Result + ' ' + METHODS[M];
        Delete(Result, 1, 1);
      end;
    'get_code':
      begin
        Code := L.GetCode(Arg);
        if Code = nil then
          Result := 'None'
        else
          Result := Code.Filename;
      end;
    'get_source':
      if not L.GetSource(Arg, Result) then
        Result := 'None';
    'get_data':
      Result := PythonReprBytes(Raw(L.GetData(Arg)));
    'set_data':
      (L as TSourceLoader).SetData(Arg, Bytes(A[3]));
    'size':
      Result := IntToStr((L as TSourceLoader).PathStats(Arg).Size);
    'load_module':
      Result := L.LoadModule(Arg).Repr;
    'is_package':
      Result := IntToStr(Ord(L.IsPackage(Arg)));
    'get_filename':
      Result := L.GetFilename(Arg);
  end;
end;

function DoFromFile(const A: TStringArray): IModuleSpec;
var
  Locations: ISearchPath;
  Locs: string;
begin
  Locs := KitArg(A, 4, '-');
  if Length(A) = 3 then
    Exit(SpecFromFileLocation(A[1], A[2]));
  { the minus sign stands for no fourth argument }
  if Locs = '-' then
    Exit(SpecFromFileLocation(A[1], A[2], VarLoader(A[3])));
  if Locs = '' then
    Locations := TPathList.Create([])
  else if Locs <> 'none' then
    Locations := TPathList.Create(Locs.Split([' ']));
  Result := SpecFromFileLocation(A[1], A[2], VarLoader(A[3]), Locations);
end;

function DoImport(const A: TStringArray): string;
var
  List: TStringArray;
  Globals: IModule;
begin
  List := nil;
  if KitArg(A, 1) <> '' then
    List := A[1].Split([',']);
  if (KitArg(A, 2) <> '') and (A[2] <> '-') then
    Globals := Mod_(A[2]);
  Result := ImportName(KitArg(A, 0), Globals, List,
    StrToInt(KitArg(A, 3, '0'))).Name;
end;

function ListModules: string;
var
  L: TStringArray;
  I: Integer;
begin
  Result := '';
  L := SysModules.Names;
  for I := 0 to High(L) do
  begin
    { sys is always there, so it is left out }
    if L[I] = 'sys' then
      Continue;
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + L[I];
    if SysModules.Get(L[I]) = nil then
      Result := Result + '=None';
  end;
end;

function ListCache: string;
var
  L: TStringArray;
  I: Integer;
  F: IPathEntryFinder;
begin
  Result := '';
  L := SysPathImporterCache.Paths;
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + PythonReprStr(L[I]) + ': ';
    SysPathImporterCache.TryGet(L[I], F);
    if F = nil then
      Result := Result + 'None'
    else
      Result := Result + F.Repr;
  end;
end;

function DoFixUp(const A: TStringArray): string;
var
  M: IModule;
begin
  M := TModule.Create(A[0]);
  M.DelAttr('__spec__');
  { now it is a module as an old extension makes it }
  M.DelAttr('__loader__');
  FixUpModule(M, A[0], A[1], KitArg(A, 2));
  Result := Attrs(M);
end;

function DoEq(const A, B: string): Boolean;
var
  S: IModuleSpec;
begin
  S := VarSpec(A);
  if S <> nil then
    Result := S.EqualTo(VarSpec(B))
  else
    Result := VarLoader(A).EqualTo(VarLoader(B));
end;

function DoFromLoader(const A: TStringArray): IModuleSpec;
begin
  if KitArg(A, 4) = '' then
    Result := SpecFromLoader(A[1], VarLoader(A[2]), KitArg(A, 3))
  else
    Result := SpecFromLoader(A[1], VarLoader(A[2]), A[3], A[4] = '1');
end;

function Perform(const Verb: string; const A: TStringArray): string;
var
  M: IModule;
  Finder: TCustomFinder;
begin
  Result := '';
  case Verb of
    '': CloseAll;
    'file':
      if KitArg(A, 2) = 'latin-1' then
        { one byte that is no UTF-8 }
        WriteTempFile(A[0], StringReplace(A[1], 'é', #$E9, [rfReplaceAll]))
      else
        WriteTempFile(A[0], KitArg(A, 1));
    'pyc': WriteTempFile(A[0], PycData(A));
    'pycinfo':
      { the 12 bytes after the magic number }
      Result := HexOf(Copy(ReadBytes(Temp + '/' + A[0], 16), 5, 12));
    'mtime': OsUtime(Temp + '/' + A[0], StrToInt(A[1]), StrToInt(A[1]));
    'rm':
      if DirectoryExists(Temp + '/' + A[0]) then
        RemoveTree(Temp + '/' + A[0])
      else
        OsRemove(Temp + '/' + A[0]);
    'dir': ForceDirectories(Temp + '/' + A[0]);
    'tree': Result := Tree(KitArg(A, 0));
    'memory':
      begin
        Insert(A[0], MemNames, Length(MemNames));
        Insert(A[1], MemTexts, Length(MemTexts));
      end;
    'path': SysPath := Copy(A);
    'modules': Result := ListModules;
    'setmod': SysModules.SetItem(A[0], nil);
    'delmod': SysModules.Pop(A[0]);
    'flag': SetFlag(A[0], A[1]);
    'cache': Result := ListCache;
    'invalidate': InvalidateCaches;
    'import': Result := DoImport(A);
    'module': Result := ImportModule(KitArg(A, 0), KitArg(A, 1)).Name;
    'modulevar': SetVar(A[0], ImportModule(A[1]));
    'code': RunCode(A[1], Mod_(A[0]));
    'newmod': SysModules.SetItem(A[0], TModule.Create(A[0]));
    'reload': Result := ReloadModule(Mod_(A[0])).Repr;
    'attrs': Result := Attrs(Mod_(A[0]));
    'get':
      begin
        M := Mod_(A[0]);
        if M = nil then
          raise EPyAttributeError.Create('''NoneType'' object has no ' +
            'attribute ''' + A[1] + '''');
        Result := ReprOf(M.GetAttr(A[1]));
      end;
    'set':
      if KitArg(A, 2) = 'None' then
        Mod_(A[0]).SetAttr(A[1], ModuleNone)
      else
        Mod_(A[0]).SetAttr(A[1], ModuleStr(KitArg(A, 2)));
    'del': Mod_(A[0]).DelAttr(A[1]);
    'repr': Result := Mod_(A[0]).Repr;
    'find':
      begin
        SetVar('spec', FindSpec(A[0], KitArg(A, 1)));
        Result := ShowSpec('spec');
      end;
    'specof':
      begin
        SetVar('spec', Mod_(A[0]).Spec);
        Result := ShowSpec('spec');
      end;
    'fromfile':
      begin
        SetVar(A[0], DoFromFile(A));
        Result := ShowSpec(A[0]);
      end;
    'fromfileloader':
      begin
        SetVar(A[0], SpecFromFileLocation(A[1], VarLoader(A[2])));
        Result := ShowSpec(A[0]);
      end;
    'fromloader':
      begin
        SetVar(A[0], DoFromLoader(A));
        Result := ShowSpec(A[0]);
      end;
    'frommod':
      begin
        M := ModuleFromSpec(VarSpec(A[1]));
        SetVar(A[0], M);
        Result := M.Repr;
      end;
    'load': Result := LoadSpec(VarSpec(A[0])).Repr;
    'fixup': Result := DoFixUp(A);
    'eq': Result := IntToStr(Ord(DoEq(A[0], A[1])));
    'loader':
      begin
        SetVar(A[0], MakeLoader(A[1], KitArg(A, 2), KitArg(A, 3)));
        Result := VarLoader(A[0]).Repr;
      end;
    'call': Result := CallLoader(A);
    'finder':
      begin
        Finder := TCustomFinder.Create;
        Finder.Name := A[0];
        Finder.Loader := VarLoader(A[1]);
        Insert(Finder as IMetaPathFinder, SysMetaPath, 0);
      end;
    'resolve': Result := ResolveName(A[0], KitArg(A, 1));
    'cfs':
      if Length(A) = 1 then
        Result := CacheFromSource(A[0])
      else
        Result := CacheFromSource(A[0], A[1]);
    'cfsdebug': Result := CacheFromSourceDebug(A[0], A[1] = '1');
    'sfc': Result := SourceFromCache(A[0]);
    'decode': Result := DecodeSource(Bytes(KitArg(A, 0)));
    'hash': Result := HexOf(Raw(SourceHash(Bytes(KitArg(A, 0)))));
  else
    Result := ExtraVerbs(Verb, A);
  end;
end;

{ paths and addresses as in the goldens }
function Neutral(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  {$IFDEF WINDOWS}
  { a backslash is doubled inside a repr() }
  Result := StringReplace(Result, '\\', '/', [rfReplaceAll]);
  Result := StringReplace(Result, '\', '/', [rfReplaceAll]);
  { Wine has other words than Windows }
  I := Pos('[WinError 2] ', Result);
  if I > 0 then
    Result := Copy(Result, 1, I - 1) +
      '[Errno 2] No such file or directory' +
      Copy(Result, Pos(': ''', Result, I), MaxInt);
  {$ENDIF}
  Result := StringReplace(Result, Temp, '<T>', [rfReplaceAll]);
  {$IFDEF WINDOWS}
  Result := StringReplace(Result, Copy(Temp, 3, MaxInt), '<T>',
    [rfReplaceAll]);
  {$ENDIF}
  { addresses differ in each run, so only 0x stays }
  I := Pos('0x', Result);
  while I > 0 do
  begin
    while (I + 2 <= Length(Result)) and
      (Result[I + 2] in ['0'..'9', 'a'..'f']) do
      Delete(Result, I + 2, 1);
    I := Pos('0x', Result, I + 2);
  end;
end;

function ErrorText(E: Exception): string;

  function OrNone(const S: string): string;
  begin
    if S = '' then
      Result := 'None'
    else
      Result := S;
  end;

begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := Copy(E.ClassName, 8, 100) + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
  if E is EPyImportError then
    Result := Result + ' [' + OrNone(EPyImportError(E).ImportName) + ', ' +
      OrNone(EPyImportError(E).ImportPath) + ']';
end;

{ whether a step changes files }
function IsWriting(const Step: string): Boolean;
begin
  case Copy(Step, 1, Pos('|', Step + '|') - 1) of
    'file', 'pyc', 'rm', 'dir', 'write': Result := True;
  else
    Result := False;
  end;
end;

procedure RunSteps(const Steps: array of TKitStep);
var
  I: Integer;
  Title, Got: string;
  Writes, Wrote: Boolean;
begin
  Title := '';
  Wrote := False;
  for I := 0 to High(Steps) do
  begin
    { a step without a command is the title of the next ones }
    if Steps[I].C = '' then
    begin
      Title := Steps[I].R;
      Continue;
    end;
    {$IFDEF WINDOWS}
    { these depend on things that Windows does not have }
    if Pos('(Unix)', Title) > 0 then
      Continue;
    {$ENDIF}
    { A finder keeps the names in a directory until the time stamp of the
      directory changes, and clocks of file systems have ticks of up to
      16 ms. So a file that is made after a search waits for a tick. }
    Writes := IsWriting(Steps[I].C);
    if Writes and not Wrote then
      Sleep(20);
    Wrote := Writes;
    Got := Neutral(KitRunStep(StringReplace(Steps[I].C, '<T>', Temp,
      [rfReplaceAll]), @Perform, @ErrorText));
    CheckStr(Steps[I].R, Got, Title + ': ' + Steps[I].C);
  end;
end;

procedure StartImportKit;
begin
  Temp := StringReplace(Mkdtemp, '\', '/', [rfReplaceAll]);
  { a list of all warnings, in the order of the output }
  Listener := TListener.Create;
  SimpleFilter(waAlways);
  DefaultWarnings.OnShowWarning := @Listener.Show;
  { the same suffix on all systems, as the goldens have it }
  ExtensionSuffixes := ['.so'];
  ImportCompile := @Compile;
  ImportExec := @Execute;
  ImportCreateDynamic := @CreateDynamic;
  ImportExecDynamic := @ExecDynamic;
  ImportVerbose := @PrintVerbose;
  AddBuiltinModule('sys', nil);
  AddBuiltinModule('errno', @FillErrno);
  AddBuiltinModule('gc', nil);
  { the frozen modules of CPython that its own tests use }
  AddFrozenModule('__hello__', 'initialized = True', False, '__hello__');
  AddFrozenModule('__hello_alias__', 'initialized = True', False,
    '__hello__');
  AddFrozenModule('__hello_only__', 'initialized = True'#10 +
    'print(''Hello world!'')', False, '');
  AddFrozenModule('__phello__', 'initialized = True', True, '__phello__');
  AddFrozenModule('__phello__.__init__', 'initialized = True', False,
    { the mark tells that the file is the __init__ of a package }
    '<__phello__');
  AddFrozenModule('__phello__.spam', 'initialized = True', False,
    '__phello__.spam');
  AddFrozenModule('__phello__.ham', '', True, '__phello__.ham');
  AddFrozenModule('__phello__.ham.eggs', '', False, '__phello__.ham.eggs');
  AddFrozenModule('__phello_alias__', 'initialized = True', True,
    '__hello__');
  AddFrozenModule('__phello_alias__.spam', 'initialized = True', False,
    '__hello__');
  { start from the same state as after each test }
  CloseAll;
end;

procedure EndImportKit;
begin
  CloseAll;
  OsChdir(ExtractFileDir(Temp));
  RemoveTree(Temp);
  VarNames := nil;
  VarValues := nil;
  DefaultWarnings.OnShowWarning := nil;
  Listener.Free;
end;

end.
