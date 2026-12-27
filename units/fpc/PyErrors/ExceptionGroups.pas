unit ExceptionGroups;

{ ExceptionGroups - Python's ExceptionGroup and BaseExceptionGroup.

  Translated from the class BaseExceptionGroup in Objects/exceptions.c of
  CPython 3.12.13 (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt): the message,
  the exceptions in it, derive, split and subgroup.

  An exception can be in several groups, as split() makes new groups of the
  exceptions of an old one. So each is held in an IExceptionBox, an
  interface that frees the exception when nobody needs it any more.

  Adaptations:
  - One class is both ExceptionGroup and BaseExceptionGroup. PyName is
    'BaseExceptionGroup' when an exception in it is no descendant of
    Python's class Exception, such as KeyboardInterrupt.
  - The groups that Derive, Split and Subgroup give are the caller's to
    free, or to raise. When the whole group matches, Python gives the group
    itself, and these give a copy that holds the same exceptions.
  - An exception has no __cause__, __context__, __traceback__ or __notes__
    here, so derived groups have none to take over.
  - "except*" is Split with the class: Match is what the clause handles, and
    Rest is raised again.

  Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - interfaces -> counted records }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors;

type
  { holds an exception; it belongs to the object }
  IExceptionBox = interface
    function Exc: Exception;
    { raises a copy }
    procedure RaiseIt;
  end;
  TExceptionBoxArray = array of IExceptionBox;

  TExceptionBox = class(TInterfacedObject, IExceptionBox)
  private
    FExc: Exception;
  public
    constructor Create(E: Exception);
    destructor Destroy; override;
    function Exc: Exception;
    procedure RaiseIt;
  end;

  { True for an exception, or a whole group, that matches }
  TExceptionCondition = function(E: Exception): Boolean of object;

  EExceptionGroup = class(EPyError)
  private
    FItems: TExceptionBoxArray;
    FText: string;
    function GetItem(I: Integer): Exception;
    procedure DoSplit(const Classes: array of TClass;
      Condition: TExceptionCondition; WithRest: Boolean;
      out Match, Rest: EExceptionGroup);
  public
    constructor CreateGroup(const Msg: string;
      const Items: TExceptionBoxArray);
    { of exceptions, which belong to the group from here on }
    constructor CreateOf(const Msg: string; const Excs: array of Exception);
    function PyName: string; override;
    { a group with the same message; a subclass makes one of its own }
    function Derive(const Items: TExceptionBoxArray): EExceptionGroup;
      virtual;
    { those of the classes, in a group with the same nesting, and all
      others; nil for None }
    procedure Split(const Classes: array of TClass;
      out Match, Rest: EExceptionGroup); overload;
    procedure Split(Condition: TExceptionCondition;
      out Match, Rest: EExceptionGroup); overload;
    { the first of these two alone }
    function Subgroup(const Classes: array of TClass): EExceptionGroup;
      overload;
    function Subgroup(Condition: TExceptionCondition): EExceptionGroup;
      overload;
    function Count: Integer;
    { the exceptions of the class in it and in the groups in it }
    function CountOf(AClass: TClass): Integer;
    { the message without the number of exceptions }
    property Text: string read FText;
    property Items[I: Integer]: Exception read GetItem; default;
    property Boxes: TExceptionBoxArray read FItems;
  end;

{ is it an exception that Python does not derive from Exception? }
function IsBaseException(E: Exception): Boolean;

var
  { the Python name of an exception that is no EPyError; the unit Asyncio
    sets it to one that knows more classes }
  ExceptionNameHook: function(E: Exception): string = nil;

implementation

function NameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if ExceptionNameHook <> nil then
    Result := ExceptionNameHook(E)
  else
    { without the E of a Pascal class }
    Result := Copy(E.ClassName, 2, MaxInt);
end;

function IsBaseException(E: Exception): Boolean;
begin
  case NameOf(E) of
    'BaseException', 'BaseExceptionGroup', 'CancelledError',
      'GeneratorExit', 'KeyboardInterrupt', 'SystemExit':
      Result := True;
  else
    Result := False;
  end;
end;

{ ---- TExceptionBox ---- }

constructor TExceptionBox.Create(E: Exception);
begin
  inherited Create;
  FExc := E;
end;

destructor TExceptionBox.Destroy;
begin
  FExc.Free;
  inherited Destroy;
end;

function TExceptionBox.Exc: Exception;
begin
  Result := FExc;
end;

procedure TExceptionBox.RaiseIt;
begin
  { a copy is raised, because the handler frees what it catches }
  raise PyErrors.CopyException(FExc);
end;

{ ---- EExceptionGroup ---- }

constructor EExceptionGroup.CreateGroup(const Msg: string;
  const Items: TExceptionBoxArray);
var
  Shown: string;
begin
  { DOWNPORT: raise -> error code }
  if Length(Items) = 0 then
    raise EPyValueError.Create(
      'second argument (exceptions) must be a non-empty sequence');
  Shown := Msg + ' (' + IntToStr(Length(Items)) + ' sub-exception';
  if Length(Items) > 1 then
    Shown := Shown + 's';
  inherited Create(Shown + ')');
  FText := Msg;
  { a copy, so that later changes of the caller's array have no effect }
  FItems := Copy(Items);
end;

constructor EExceptionGroup.CreateOf(const Msg: string;
  const Excs: array of Exception);
var
  Boxed: TExceptionBoxArray;
  I: Integer;
begin
  Boxed := nil;
  SetLength(Boxed, Length(Excs));
  for I := 0 to High(Excs) do
    Boxed[I] := TExceptionBox.Create(Excs[I]);
  CreateGroup(Msg, Boxed);
end;

function EExceptionGroup.GetItem(I: Integer): Exception;
begin
  Result := FItems[I].Exc;
end;

function EExceptionGroup.PyName: string;
var
  I: Integer;
begin
  { one exception that is no ordinary one changes the name of the group }
  for I := 0 to High(FItems) do
    if IsBaseException(FItems[I].Exc) then
      Exit('BaseExceptionGroup');
  Result := 'ExceptionGroup';
end;

function EExceptionGroup.Derive(const Items: TExceptionBoxArray):
  EExceptionGroup;
begin
  Result := EExceptionGroup.CreateGroup(FText, Items);
end;

{ exceptiongroup_split_recursive }
procedure EExceptionGroup.DoSplit(const Classes: array of TClass;
  Condition: TExceptionCondition; WithRest: Boolean;
  out Match, Rest: EExceptionGroup);
var
  Matching, Others: TExceptionBoxArray;
  Inner, InnerRest: EExceptionGroup;
  I: Integer;

  { exceptiongroup_split_check_match }
  function Matches(E: Exception): Boolean;
  var
    J: Integer;
  begin
    if Assigned(Condition) then
      Exit(Condition(E));
    for J := 0 to High(Classes) do
      if E.InheritsFrom(Classes[J]) then
        Exit(True);
    Result := False;
  end;

  procedure Add(var List: TExceptionBoxArray; const Box: IExceptionBox);
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := Box;
  end;

begin
  Match := nil;
  Rest := nil;
  { Full match }
  if Matches(Self) then
  begin
    Match := EExceptionGroup(PyErrors.CopyException(Self));
    Exit;
  end;
  { Partial match }
  Matching := nil;
  Others := nil;
  for I := 0 to High(FItems) do
    if FItems[I].Exc is EExceptionGroup then
    begin
      EExceptionGroup(FItems[I].Exc).DoSplit(Classes, Condition, WithRest,
        Inner, InnerRest);
      if Inner <> nil then
        Add(Matching, TExceptionBox.Create(Inner));
      if InnerRest <> nil then
        Add(Others, TExceptionBox.Create(InnerRest));
    end
    else if Matches(FItems[I].Exc) then
      Add(Matching, FItems[I])
    else if WithRest then
      Add(Others, FItems[I]);
  { exceptiongroup_subset }
  if Matching <> nil then
    Match := Derive(Matching);
  if Others <> nil then
    Rest := Derive(Others);
end;

procedure EExceptionGroup.Split(const Classes: array of TClass;
  out Match, Rest: EExceptionGroup);
begin
  DoSplit(Classes, nil, True, Match, Rest);
end;

procedure EExceptionGroup.Split(Condition: TExceptionCondition;
  out Match, Rest: EExceptionGroup);
begin
  DoSplit([], Condition, True, Match, Rest);
end;

function EExceptionGroup.Subgroup(const Classes: array of TClass):
  EExceptionGroup;
var
  Rest: EExceptionGroup;
begin
  DoSplit(Classes, nil, False, Result, Rest);
end;

function EExceptionGroup.Subgroup(Condition: TExceptionCondition):
  EExceptionGroup;
var
  Rest: EExceptionGroup;
begin
  DoSplit([], Condition, False, Result, Rest);
end;

function EExceptionGroup.Count: Integer;
begin
  Result := Length(FItems);
end;

function EExceptionGroup.CountOf(AClass: TClass): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FItems) do
    { count the exceptions of the class here and in the groups inside }
    if FItems[I].Exc.InheritsFrom(AClass) then
      Inc(Result)
    else if FItems[I].Exc is EExceptionGroup then
      Inc(Result, EExceptionGroup(FItems[I].Exc).CountOf(AClass));
end;

end.
