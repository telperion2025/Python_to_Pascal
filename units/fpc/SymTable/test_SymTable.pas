program test_SymTable;

{ Console test runner for SymTable. The answers in symtable_goldens.inc are
  those of CPython 3.12 (src/symtable_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, Ast, Code, SymTable, Warnings,
  TestKit;

{$I symtable_goldens.inc}

function Sorted(const A: TStringArray): string;
var
  L: TStringList;
  S: string;
begin
  L := TStringList.Create;
  L.UseLocale := False;
  L.CaseSensitive := True;
  for S in A do
    L.Add(S);
  L.Sort;
  Result := '';
  for S in L do
    Result := Result + '|' + S;
  Delete(Result, 1, 1);
  L.Free;
end;

function Bits(const A: array of Boolean): string;
var
  B: Boolean;
begin
  Result := '';
  for B in A do
    Result := Result + IntToStr(Ord(B));
end;

procedure TableText(T: TSymbolView; Depth: Integer; Lines: TStringList);
var
  Names: TStringList;
  Name, Space: string;
  S: TSymbol;
  F: TFunctionView;
  Child: TSymbolView;
begin
  Lines.Add('%s%s %s %s %d %s', [StringOfChar('.', Depth), T.ToString,
    T.GetType, T.GetName, T.GetLineno, Bits([T.IsOptimized, T.IsNested,
    T.HasChildren])]);
  Names := TStringList.Create;
  Names.UseLocale := False;
  Names.CaseSensitive := True;
  for S in T.GetSymbols do
    Names.Add(S.GetName);
  Names.Sort;
  for Name in Names do
  begin
    S := T.Lookup(Name);
    try
      Space := S.GetNamespace.ToString;
    except
      on E: EPyValueError do
        Space := E.Message;
    end;
    Lines.Add('%s %s %s %d %s', [S.ToString, S.GetName,
      Bits([S.IsReferenced, S.IsParameter, S.IsGlobal, S.IsNonlocal,
      S.IsDeclaredGlobal, S.IsLocal, S.IsAnnotated, S.IsFree, S.IsImported,
      S.IsAssigned, S.IsNamespace]), Length(S.GetNamespaces), Space]);
  end;
  Names.Free;
  if T is TFunctionView then
  begin
    F := TFunctionView(T);
    Lines.Add(Sorted(F.GetParameters));
    Lines.Add(Sorted(F.GetLocals));
    Lines.Add(Sorted(F.GetGlobals));
    Lines.Add(Sorted(F.GetNonlocals));
    Lines.Add(Sorted(F.GetFrees));
  end;
  if T is TClassView then
    Lines.Add(string.Join('|', TClassView(T).GetMethods));
  for Child in T.GetChildren do
    TableText(Child, Depth + 1, Lines);
end;

procedure TestTables;
var
  I: Integer;
  Top: TSymbolView;
  Lines: TStringList;
begin
  for I := 0 to High(TABLES) do
  begin
    Lines := TStringList.Create;
    Lines.LineBreak := #10;
    Lines.SkipLastLineBreak := True;
    Top := SymTable.ReadSymbols(TABLES[I, 0], 'dir/f.py', 'exec');
    TableText(Top, 0, Lines);
    TestKit.CheckStr(TABLES[I, 1], Lines.Text, TABLES[I, 0]);
    Top.Free;
    Lines.Free;
  end;
end;

procedure TestErrors;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to High(BAD) do
  begin
    Got := '';
    try
      SymTable.ReadSymbols(BAD[I, 0], '<c>', BAD[I, 1]).Free;
    except
      on E: ESyntaxError do
        Got := Format('%s: %s %d %d', [Copy(E.ClassName, 2, MaxInt),
          Code.SyntaxErrorStr(E), E.Lineno, E.Offset]);
      on E: EPyValueError do
        Got := 'ValueError: ' + E.Message;
    end;
    TestKit.CheckStr(BAD[I, 2], Got, 'the error of ' + BAD[I, 0]);
  end;
end;

procedure TestObjects;
var
  Top: TSymbolView;
  Got: string;
begin
  Top := SymTable.ReadSymbolsOfBytes('# coding: latin-1'#10'def '#$E9'(): x',
    'f', 'exec');
  TestKit.CheckStr('é', Top.GetChildren[0].GetName, 'a source as bytes');
  TestKit.CheckBool(True, Top.GetChildren[0] =
    Top.Lookup('é').GetNamespace, 'the same table is the same object');
  TestKit.CheckBool(True, Top.Lookup('é') = Top.GetSymbols[0],
    'the same symbol too');
  TestKit.CheckBool(True, Top.GetId <> Top.GetChildren[0].GetId, 'get_id');
  Got := '';
  try
    Top.Lookup('nothing');
  except
    on E: EPyKeyError do
      Got := E.Message;
  end;
  TestKit.CheckStr('''nothing''', Got, 'a name that is not there');
  Top.Free;
end;

begin
  Warnings.DefaultWarnings.SimpleFilter(waIgnore);
  TestTables;
  TestErrors;
  TestObjects;
  Halt(TestKit.TestFinish);
end.
