unit SymTable;

{ SymTable - Free Pascal port of Python's symtable module: the symbol tables
  that Python's compiler makes of a program, to look at.

  Translated from CPython Lib/symtable.py (v3.12.13) and its helper
  Modules/symtablemodule.c, per the Python_to_Pascal doctrine. See NOTICE.md
  for attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt). The tables themselves come from the unit SymTables of
  PyCompiler.

  Adaptations:
  - symtable(code, filename, compile_type) is ReadSymbols. Its result owns all
    the tables and symbols that it gives, and the caller frees it.
  - The classes SymbolTable, Function, Class and Symbol are TSymbolView,
    TFunctionView, TClassView and TSymbol.
  - The same table is the same object each time, as with Python's weak
    dictionary. get_id gives the address of the Pascal object.
  - Names that a block only hands on from the blocks inside of it come in the
    order in which they were found; in Python they have the order of their
    hashes. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, SymTables;

type
  TSymbolView = class;
  TSymbolViews = array of TSymbolView;

  { symtable.Symbol }
  TSymbol = class
  private
    FName: string;
    FFlags, FScope: Integer;
    FNamespaces: TSymbolViews;
    FModuleScope: Boolean;
  public
    { the name of the symbol }
    property GetName: string read FName;
    { True if the symbol is used in its block }
    function IsReferenced: Boolean;
    function IsParameter: Boolean;
    function IsGlobal: Boolean;
    function IsNonlocal: Boolean;
    { True if there is a global statement for it }
    function IsDeclaredGlobal: Boolean;
    function IsLocal: Boolean;
    function IsAnnotated: Boolean;
    { True if a referenced symbol is not assigned to }
    function IsFree: Boolean;
    { True if the symbol comes from an import statement }
    function IsImported: Boolean;
    function IsAssigned: Boolean;
    { True if the name is the target of a function or class statement. A name
      can have more than one value, so it may also be bound to other objects
      such as an int }
    function IsNamespace: Boolean;
    { the tables that are bound to this name }
    property GetNamespaces: TSymbolViews read FNamespaces;
    { the only one; ValueError if there are more or none }
    function GetNamespace: TSymbolView;
    { repr() }
    function ToString: string; override;
  end;
  TSymbolArray = array of TSymbol;

  { symtable.SymbolTable }
  TSymbolView = class
  private
    FRoot: TSymbolView;
    FTable: TSymbolBlock;
    FFilename: string;
    FSymbols: TStringList;
    { only for the root: what it owns }
    FOwned: TFPList;
    FSource: TObject;
    function ViewOf(Table: TSymbolBlock): TSymbolView;
    { the names whose flags have one of the bits of Mask }
    function WithFlags(Mask: Integer): TStringArray;
    function WithScope(First, Second: Integer): TStringArray;
  protected
    { the name of the class for repr() }
    function Kind: string; virtual;
  public
    destructor Destroy; override;
    { 'class', 'module', 'function', 'annotation', 'TypeVar bound', 'type
      alias' or 'type parameter' }
    function GetType: string;
    function GetId: PtrUInt;
    { the name of the class or function, or 'top' for a module }
    function GetName: string;
    { the first line of the block }
    function GetLineno: Integer;
    { True if the locals in the table can be optimized }
    function IsOptimized: Boolean;
    { True if the block is a nested class or function }
    function IsNested: Boolean;
    { True if there are blocks inside of this one }
    function HasChildren: Boolean;
    { the names of the symbols }
    function GetIdentifiers: TStringArray;
    { KeyError if there is no such name }
    function Lookup(const Name: string): TSymbol;
    function GetSymbols: TSymbolArray;
    { the tables of the blocks inside of this one }
    function GetChildren: TSymbolViews;
    { repr() }
    function ToString: string; override;
  end;

  { symtable.Function }
  TFunctionView = class(TSymbolView)
  protected
    function Kind: string; override;
  public
    function GetParameters: TStringArray;
    function GetLocals: TStringArray;
    function GetGlobals: TStringArray;
    function GetNonlocals: TStringArray;
    { the free variables }
    function GetFrees: TStringArray;
  end;

  { symtable.Class }
  TClassView = class(TSymbolView)
  protected
    function Kind: string; override;
  public
    { the names of the methods that the class declares }
    function GetMethods: TStringArray;
  end;

{ symtable.symtable(): the table of the whole program. CompileType is the mode
  of compile(). ESyntaxError for a wrong program, and ValueError for a wrong
  mode }
function ReadSymbols(const Source, Filename, CompileType: string):
  TSymbolView;
{ the same for the bytes of a source file, in the encoding that they name }
function ReadSymbolsOfBytes(const Source: RawByteString; const Filename,
  CompileType: string): TSymbolView;

implementation

uses
  Code, PyNodes, SourceText, StringX;

type
  { what a table is made from }
  TProgram = class
    Code: TCodeObject;
    Tree: TSyntaxTree;
    Table: TSymbolTable;
    destructor Destroy; override;
  end;

destructor TProgram.Destroy;
begin
  Table.Free;
  Tree.Free;
  Code.Free;
  inherited Destroy;
end;

{ like PyST_GetScope() }
function ScopeOf(Flags: Integer): Integer;
begin
  Result := (Flags shr SCOPE_OFFSET) and SCOPE_MASK;
end;

procedure Append(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ ---- SymbolTable ---- }

function NewView(Table: TSymbolBlock; const Filename: string): TSymbolView;
begin
  case Table.BlockType of
    btFunction: Result := TFunctionView.Create;
    btClass: Result := TClassView.Create;
  else
    Result := TSymbolView.Create;
  end;
  Result.FTable := Table;
  Result.FFilename := Filename;
  Result.FSymbols := TStringList.Create;
  Result.FSymbols.CaseSensitive := True;
  Result.FSymbols.Sorted := True;
  Result.FSymbols.OwnsObjects := True;
end;

destructor TSymbolView.Destroy;
var
  I: Integer;
begin
  if FOwned <> nil then
    for I := 0 to FOwned.Count - 1 do
      TObject(FOwned[I]).Free;
  FOwned.Free;
  FSymbols.Free;
  FSource.Free;
  inherited Destroy;
end;

function TSymbolView.ViewOf(Table: TSymbolBlock): TSymbolView;
var
  I: Integer;
begin
  for I := 0 to FRoot.FOwned.Count - 1 do
    if TSymbolView(FRoot.FOwned[I]).FTable = Table then
      Exit(TSymbolView(FRoot.FOwned[I]));
  Result := NewView(Table, FFilename);
  Result.FRoot := FRoot;
  FRoot.FOwned.Add(Result);
end;

function TSymbolView.Kind: string;
begin
  Result := '';
end;

function TSymbolView.ToString: string;
begin
  if FTable.Name = 'top' then
    Result := '<' + Kind + 'SymbolTable for module ' + FFilename + '>'
  else
    Result := '<' + Kind + 'SymbolTable for ' + FTable.Name + ' in ' +
      FFilename + '>';
end;

function TSymbolView.GetType: string;
begin
  case FTable.BlockType of
    btModule: Result := 'module';
    btFunction: Result := 'function';
    btClass: Result := 'class';
    btAnnotation: Result := 'annotation';
    btTypeVarBound: Result := 'TypeVar bound';
    btTypeAlias: Result := 'type alias';
  else
    Result := 'type parameter';
  end;
end;

function TSymbolView.GetId: PtrUInt;
begin
  Result := PtrUInt(Pointer(FTable));
end;

function TSymbolView.GetName: string;
begin
  Result := FTable.Name;
end;

function TSymbolView.GetLineno: Integer;
begin
  Result := FTable.LineNo;
end;

function TSymbolView.IsOptimized: Boolean;
begin
  Result := FTable.BlockType = btFunction;
end;

function TSymbolView.IsNested: Boolean;
begin
  Result := FTable.Nested;
end;

function TSymbolView.HasChildren: Boolean;
begin
  Result := Length(FTable.Children) > 0;
end;

function TSymbolView.GetIdentifiers: TStringArray;
begin
  Result := FTable.Symbols.ToArray;
end;

function TSymbolView.Lookup(const Name: string): TSymbol;
var
  I: Integer;
begin
  if FSymbols.Find(Name, I) then
    Exit(TSymbol(FSymbols.Objects[I]));
  if not FTable.Symbols.Has(Name) then
    raise EPyKeyError.Create(StringX.PythonReprStr(Name));
  Result := TSymbol.Create;
  Result.FName := Name;
  Result.FFlags := FTable.Symbols.Get(Name);
  Result.FScope := ScopeOf(Result.FFlags);
  Result.FModuleScope := FTable.Name = 'top';
  FSymbols.AddObject(Name, Result);
  for I := 0 to High(FTable.Children) do
    if FTable.Children[I].Name = Name then
    begin
      SetLength(Result.FNamespaces, Length(Result.FNamespaces) + 1);
      Result.FNamespaces[High(Result.FNamespaces)] :=
        ViewOf(FTable.Children[I]);
    end;
end;

function TSymbolView.GetSymbols: TSymbolArray;
var
  Names: TStringArray;
  I: Integer;
begin
  Names := GetIdentifiers;
  Result := nil;
  SetLength(Result, Length(Names));
  for I := 0 to High(Names) do
    Result[I] := Lookup(Names[I]);
end;

function TSymbolView.GetChildren: TSymbolViews;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FTable.Children));
  for I := 0 to High(Result) do
    Result[I] := ViewOf(FTable.Children[I]);
end;

function TSymbolView.WithFlags(Mask: Integer): TStringArray;
var
  Name: string;
begin
  Result := nil;
  for Name in GetIdentifiers do
    if FTable.Symbols.Get(Name) and Mask <> 0 then
      Append(Result, Name);
end;

function TSymbolView.WithScope(First, Second: Integer): TStringArray;
var
  Name: string;
  Scope: Integer;
begin
  Result := nil;
  for Name in GetIdentifiers do
  begin
    Scope := ScopeOf(FTable.Symbols.Get(Name));
    if (Scope = First) or (Scope = Second) then
      Append(Result, Name);
  end;
end;

{ ---- Function ---- }

function TFunctionView.Kind: string;
begin
  Result := 'Function ';
end;

function TFunctionView.GetParameters: TStringArray;
begin
  Result := WithFlags(DEF_PARAM);
end;

function TFunctionView.GetLocals: TStringArray;
begin
  Result := WithScope(SCOPE_LOCAL, SCOPE_CELL);
end;

function TFunctionView.GetGlobals: TStringArray;
begin
  Result := WithScope(SCOPE_GLOBAL_IMPLICIT, SCOPE_GLOBAL_EXPLICIT);
end;

function TFunctionView.GetNonlocals: TStringArray;
begin
  Result := WithFlags(DEF_NONLOCAL);
end;

function TFunctionView.GetFrees: TStringArray;
begin
  Result := WithScope(SCOPE_FREE, SCOPE_FREE);
end;

{ ---- Class ---- }

function TClassView.Kind: string;
begin
  Result := 'Class ';
end;

function TClassView.GetMethods: TStringArray;
var
  Child, Inner: TSymbolBlock;

  { a dict keeps a name once }
  procedure Add(const Name: string);
  var
    S: string;
  begin
    for S in Result do
      if S = Name then
        Exit;
    Append(Result, Name);
  end;

  { generators are functions with a parameter ".0", which makes them
    different from a function named "genexpr" }
  function IsGenerator(T: TSymbolBlock): Boolean;
  var
    S: string;
  begin
    Result := False;
    if T.Name = 'genexpr' then
      for S in T.VarNames do
        if S = '.0' then
          Exit(True);
  end;

begin
  Result := nil;
  for Child in FTable.Children do
    { pick the function-like symbols that are local identifiers }
    if ScopeOf(FTable.Symbols.Get(Child.Name)) = SCOPE_LOCAL then
      case Child.BlockType of
        btFunction:
          if not IsGenerator(Child) then
            Add(Child.Name);
        btTypeParam:
          { the function of this name in the scope of its type parameters, if
            there is one }
          for Inner in Child.Children do
            if (Inner.Name = Child.Name) and
              (Inner.BlockType = btFunction) then
            begin
              Add(Child.Name);
              Break;
            end;
      end;
end;

{ ---- Symbol ---- }

function TSymbol.ToString: string;
begin
  Result := '<symbol ' + StringX.PythonReprStr(FName) + '>';
end;

function TSymbol.IsReferenced: Boolean;
begin
  Result := FFlags and DEF_USE <> 0;
end;

function TSymbol.IsParameter: Boolean;
begin
  Result := FFlags and DEF_PARAM <> 0;
end;

function TSymbol.IsGlobal: Boolean;
begin
  Result := (FScope = SCOPE_GLOBAL_IMPLICIT) or
    (FScope = SCOPE_GLOBAL_EXPLICIT) or
    (FModuleScope and (FFlags and DEF_BOUND <> 0));
end;

function TSymbol.IsNonlocal: Boolean;
begin
  Result := FFlags and DEF_NONLOCAL <> 0;
end;

function TSymbol.IsDeclaredGlobal: Boolean;
begin
  Result := FScope = SCOPE_GLOBAL_EXPLICIT;
end;

function TSymbol.IsLocal: Boolean;
begin
  Result := (FScope = SCOPE_LOCAL) or (FScope = SCOPE_CELL) or
    (FModuleScope and (FFlags and DEF_BOUND <> 0));
end;

function TSymbol.IsAnnotated: Boolean;
begin
  Result := FFlags and DEF_ANNOT <> 0;
end;

function TSymbol.IsFree: Boolean;
begin
  Result := FScope = SCOPE_FREE;
end;

function TSymbol.IsImported: Boolean;
begin
  Result := FFlags and DEF_IMPORT <> 0;
end;

function TSymbol.IsAssigned: Boolean;
begin
  Result := FFlags and DEF_LOCAL <> 0;
end;

function TSymbol.IsNamespace: Boolean;
begin
  Result := Length(FNamespaces) > 0;
end;

function TSymbol.GetNamespace: TSymbolView;
begin
  if Length(FNamespaces) = 0 then
    raise EPyValueError.Create('name is not bound to any namespaces')
  else if Length(FNamespaces) > 1 then
    raise EPyValueError.Create('name is bound to multiple namespaces');
  Result := FNamespaces[0];
end;

{ ---- symtable() ---- }

function ReadSymbols(const Source, Filename, CompileType: string):
  TSymbolView;
var
  P: TProgram;
begin
  P := TProgram.Create;
  try
    P.Code := Code.CheckSymbols(Source, Filename, CompileType);
    P.Tree := TSyntaxTree.Create(P.Code.Tree);
    P.Table := TSymbolTable.Create(P.Tree,
      (P.Code.Flags and CO_FUTURE_ANNOTATIONS) <> 0);
  except
    P.Free;
    raise;
  end;
  Result := NewView(P.Table.Top, Filename);
  Result.FRoot := Result;
  Result.FOwned := TFPList.Create;
  Result.FSource := P;
end;

function ReadSymbolsOfBytes(const Source: RawByteString; const Filename,
  CompileType: string): TSymbolView;
begin
  Result := ReadSymbols(SourceText.ReadSource(Source, Filename, CompileType),
    Filename, CompileType);
end;

end.
