program test_ExceptionGroups;

{ Console test runner for ExceptionGroups, and for suppress of ContextLib
  with groups. The cases of exception_group_goldens.inc are from real CPython
  3.12 (src/exception_group_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, ExceptionGroups, ContextLib;

{$I exception_group_goldens.inc}

type
  EPyErrorClass = class of EPyError;

  EKeyboardInterrupt = class(EPyError)
    function PyName: string; override;
  end;

  TConditions = class
    function IsTwo(E: Exception): Boolean;
    procedure Fail(Arg, Entered: Pointer);
  end;

function EKeyboardInterrupt.PyName: string;
begin
  Result := 'KeyboardInterrupt';
end;

function TConditions.IsTwo(E: Exception): Boolean;
begin
  Result := E.Message = '2';
end;

{ raises the exception Arg }
procedure TConditions.Fail(Arg, Entered: Pointer);
begin
  raise Exception(Arg);
end;

function ClassOfLetter(C: Char): EPyErrorClass;
begin
  case C of
    'V': Result := EPyValueError;
    'T': Result := EPyTypeError;
    'K': Result := EPyKeyError;
    'L': Result := EPyLookupError;
    'I': Result := EPyIndexError;
    'O': Result := EPyOSError;
    'B': Result := EKeyboardInterrupt;
  else
    Result := EExceptionGroup;
  end;
end;

{ the group that begins at P of the tree }
function Build(const Tree: string; var P, Number: Integer): Exception;
var
  Items: array of Exception;
  Text: string;
begin
  Items := nil;
  Text := IntToStr(Number);
  Inc(P);
  Inc(Number);
  while Tree[P] <> ')' do
  begin
    SetLength(Items, Length(Items) + 1);
    if Tree[P] = '(' then
      Items[High(Items)] := Build(Tree, P, Number)
    else
    begin
      Items[High(Items)] := ClassOfLetter(Tree[P]).Create(IntToStr(Number));
      Inc(P);
      Inc(Number);
    end;
  end;
  Inc(P);
  Inc(Number);
  Result := EExceptionGroup.CreateOf(Text, Items);
end;

function BuildTree(const Tree: string): EExceptionGroup;
var
  P, Number: Integer;
begin
  P := 1;
  Number := 0;
  Result := EExceptionGroup(Build(Tree, P, Number));
end;

function Show(E: Exception): string;
var
  I: Integer;
begin
  if E = nil then
    Exit('None');
  Result := EPyError(E).PyName + ' ' + E.Message;
  if E is EExceptionGroup then
  begin
    for I := 0 to EExceptionGroup(E).Count - 1 do
    begin
      if I = 0 then
        Result := Result + ' ['
      else
        Result := Result + ', ';
      Result := Result + Show(EExceptionGroup(E)[I]);
    end;
    Result := Result + ']';
  end;
end;

function Run(const Tree, Op, Letters: string): string;
var
  Classes: array of TClass;
  I: Integer;
  Group, Match, Rest: EExceptionGroup;
  Conditions: TConditions;
  Manager: TSuppress;
begin
  Classes := nil;
  SetLength(Classes, Length(Letters));
  for I := 1 to Length(Letters) do
    Classes[I - 1] := ClassOfLetter(Letters[I]);
  Group := BuildTree(Tree);
  Match := nil;
  Rest := nil;
  case Op of
    'show': Result := Show(Group);
    'split':
      begin
        Group.Split(Classes, Match, Rest);
        { the parts live longer than the whole }
        FreeAndNil(Group);
        Result := Show(Match) + ' + ' + Show(Rest);
      end;
    'subgroup':
      begin
        Match := Group.Subgroup(Classes);
        Result := Show(Match);
      end;
  else
    { suppress }
    Conditions := TConditions.Create;
    Manager := TSuppress.Create(Classes);
    Result := 'None';
    try
      ContextLib.RunContext(Manager, @Conditions.Fail, Group);
    except
      on E: Exception do
        Result := Show(E);
    end;
    { the handler has freed it }
    Group := nil;
    Manager.Free;
    Conditions.Free;
  end;
  Group.Free;
  Match.Free;
  Rest.Free;
end;

procedure TestCases;
var
  I: Integer;
  A: TStringArray;
begin
  for I := 0 to High(CASES) do
  begin
    A := CASES[I].Split(['|']);
    CheckStr(A[3], Run(A[0], A[1], A[2]), IntToStr(I) + ' ' + A[1]);
  end;
end;

procedure TestOthers;
var
  Group, Match, Rest: EExceptionGroup;
  Conditions: TConditions;
begin
  Conditions := TConditions.Create;
  Group := BuildTree('(VT(K)T)');
  Group.Split(@Conditions.IsTwo, Match, Rest);
  CheckStr('ExceptionGroup 0 (1 sub-exception) [TypeError 2]', Show(Match),
    'split by a function');
  CheckInt(3, Rest.Count, 'the rest');
  CheckInt(1, Rest.CountOf(EPyTypeError), 'CountOf');
  Match.Free;
  Rest.Free;
  Match := Group.Subgroup(@Conditions.IsTwo);
  CheckInt(1, Match.Count, 'subgroup by a function');
  CheckStr('0', Match.Text, 'its message');
  try
    Match.Boxes[0].RaiseIt;
  except
    on E: EPyTypeError do
      CheckStr('2', E.Message, 'RaiseIt');
  end;
  Match.Free;
  Group.Free;
  Conditions.Free;
  try
    EExceptionGroup.CreateGroup('empty', nil);
    Check(False, 'an empty group');
  except
    on E: EPyValueError do
      CheckStr('second argument (exceptions) must be a non-empty sequence',
        E.Message, 'an empty group');
  end;
end;

begin
  TestCases;
  TestOthers;
  Halt(TestFinish);
end.
