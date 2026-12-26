unit ContextVars;

{ ContextVars - Pascal port of Python's contextvars
  module (subset).

  Ported from CPython 3.12 Lib/contextvars.py documented
  behaviour (Python/context.c): ContextVar get/set/reset
  with tokens (used-once RuntimeError, different-ContextVar
  and different-Context ValueErrors, in CPython's order),
  Token.var/old_value (Token.MISSING), copy_context()
  snapshots, Context() and its mapping API (ctx[var],
  get, in, len, keys/values), and Context.run() isolation
  (recursive entry RuntimeError, restore-on-exception).
  Checked against 1500 scripted goldens recorded from
  CPython 3.12.13 (src/contextvars_goldens.py).

  Documented gaps and adaptations:
  - Each thread has a current context of its own, as in
    CPython. That of a thread other than the main one is
    made at its first use and freed when the program ends.
  - Values are TJsonValue; variable identity is object
    identity.
  - Token/ContextVar/Context reprs omit the CPython hex
    address ('<ContextVar name=''v'' default=''dflt''>').
  - Keys/Values return insertion order; CPython's Context is
    a hash array mapped trie iterated in hash order.
  - Hamcrest-style generators/coroutines are not in
    scope: Run takes an explicit TContextProc callback.

  Adaptations are documented in NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  EContextVarsError = class(Exception);
  EContextVarsLookupError = class(EContextVarsError);
  { CPython's KeyError (a LookupError) from ctx[var] }
  EContextVarsKeyError = class(EContextVarsLookupError);
  EContextVarsRuntimeError = class(EContextVarsError);
  EContextVarsValueError = class(EContextVarsError);

  TContextVar = class;
  TContext = class;
  TContextToken = class;

  TContextProc = procedure(Arg: Pointer) of object;
  TContextVarArray = array of TContextVar;
  TJsonValueArrayCV = array of TJsonValue;

  TContextVar = class
  private
    FName: string;
    FHasDefault: Boolean;
    FDefault: TJsonValue;
  public
    constructor Create(const AName: string);
    constructor CreateWithDefault(const AName: string;
      const ADefault: TJsonValue);
    function Get: TJsonValue;
    function GetOr(const Fallback: TJsonValue): TJsonValue;
    function SetValue(const V: TJsonValue): TContextToken;
    procedure Reset(Token: TContextToken);
    function VarRepr: string;
    property Name: string read FName;
    property HasDefault: Boolean read FHasDefault;
  end;

  TContextToken = class
  private
    FVar: TContextVar;
    FOldValue: TJsonValue;
    FHadValue: Boolean;
    FUsed: Boolean;
    FContext: TContext;
  public
    constructor Create(AVar: TContextVar;
      const AOldValue: TJsonValue; HadValue: Boolean;
      AContext: TContext);
    function TokenRepr: string;
    { Token.old_value: HasOldValue is False for Token.MISSING }
    function HasOldValue: Boolean;
    function OldValue: TJsonValue;
    property VarRef: TContextVar read FVar;
    property Used: Boolean read FUsed;
  end;

  TContextEntry = record
    VarRef: TContextVar;
    Value: TJsonValue;
  end;

  TContext = class
  private
    FValues: array of TContextEntry;
    FEntered: Boolean;
    function FindEntry(V: TContextVar): Integer;
    procedure StoreValue(V: TContextVar;
      const Val: TJsonValue);
    procedure RemoveValue(V: TContextVar);
  public
    constructor Create;
    destructor Destroy; override;
    function CopyContext: TContext;
    procedure Run(Proc: TContextProc; Arg: Pointer);
    function LookupValue(V: TContextVar;
      out Val: TJsonValue): Boolean;
    { the Mapping API: ctx[var] (EContextVarsKeyError), get,
      in, len, keys, values }
    function GetItem(V: TContextVar): TJsonValue;
    function GetOr(V: TContextVar; const Default: TJsonValue): TJsonValue;
    function Contains(V: TContextVar): Boolean;
    function Count: Integer;
    function Keys: TContextVarArray;
    function Values: TJsonValueArrayCV;
  end;

function CurrentContext: TContext;
function CopyCurrentContext: TContext;

implementation

uses
  StringX;

{ every thread has its own current context }
threadvar
  GCurrent: TContext;

var
  { the first contexts of all threads }
  GFirst: array of TContext;
  GLock: TRTLCriticalSection;

function GetCurrent: TContext;
begin
  Result := GCurrent;
  if Result <> nil then
    Exit;
  { the first use in this thread }
  Result := TContext.Create;
  { remember it in the list too, because nobody else frees it }
  GCurrent := Result;
  EnterCriticalSection(GLock);
  try
    SetLength(GFirst, Length(GFirst) + 1);
    GFirst[High(GFirst)] := Result;
  finally
    LeaveCriticalSection(GLock);
  end;
end;

procedure FreeFirst;
var
  I: Integer;
begin
  for I := 0 to High(GFirst) do
    GFirst[I].Free;
  GFirst := nil;
end;

function CurrentContext: TContext;
begin
  Result := GetCurrent;
end;

function CopyCurrentContext: TContext;
begin
  Result := GetCurrent.CopyContext;
end;

{ ---- variable ---- }

constructor TContextVar.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FHasDefault := False;
  FDefault := JsonNull;
end;

constructor TContextVar.CreateWithDefault(
  const AName: string;
  const ADefault: TJsonValue);
begin
  Create(AName);
  FHasDefault := True;
  FDefault := ADefault;
end;

function TContextVar.VarRepr: string;
begin
  if FHasDefault then
    Result := Format('<ContextVar name=%s default=%s>',
      [PythonReprStr(FName), PythonReprOf(FDefault)])
  else
    Result := Format('<ContextVar name=%s>',
      [PythonReprStr(FName)]);
end;

function TContextVar.Get: TJsonValue;
var
  Val: TJsonValue;
begin
  { the value in the current context, then the default, then an error }
  if GetCurrent.LookupValue(Self, Val) then
    Exit(Val);
  if FHasDefault then
    Exit(FDefault);
  raise EContextVarsLookupError.Create(VarRepr);
end;

function TContextVar.GetOr(const Fallback: TJsonValue): TJsonValue;
var
  Val: TJsonValue;
begin
  { ContextVar.get(default): an explicit default wins over the
    variable's own default (context.c contextvar_get) }
  if GetCurrent.LookupValue(Self, Val) then
    Exit(Val);
  Result := Fallback;
end;

function TContextVar.SetValue(
  const V: TJsonValue): TContextToken;
var
  Old: TJsonValue;
  Had: Boolean;
begin
  { the token remembers the old value, or that there was none }
  Had := GetCurrent.LookupValue(Self, Old);
  Result := TContextToken.Create(Self, Old, Had,
    GetCurrent);
  GetCurrent.StoreValue(Self, V);
end;

procedure TContextVar.Reset(Token: TContextToken);
begin
  if Token = nil then
    raise EContextVarsValueError.Create(
      'Token is None or not a Token');
  { a token works only once }
  if Token.FUsed then
    raise EContextVarsRuntimeError.Create(Format(
      '%s has already been used once',
      [Token.TokenRepr]));
  { and only for its own variable and context }
  if Token.FVar <> Self then
    raise EContextVarsValueError.Create(Format(
      '%s was created by a different ContextVar',
      [Token.TokenRepr]));
  if Token.FContext <> GetCurrent then
    raise EContextVarsValueError.Create(Format(
      '%s was created in a different Context',
      [Token.TokenRepr]));
  Token.FUsed := True;
  { back to the old value, or to none at all }
  if Token.FHadValue then
    GetCurrent.StoreValue(Self, Token.FOldValue)
  else
    GetCurrent.RemoveValue(Self);
end;

{ ---- token ---- }

constructor TContextToken.Create(AVar: TContextVar;
  const AOldValue: TJsonValue; HadValue: Boolean;
  AContext: TContext);
begin
  inherited Create;
  FVar := AVar;
  FOldValue := AOldValue;
  FHadValue := HadValue;
  FUsed := False;
  FContext := AContext;
end;

function TContextToken.TokenRepr: string;
begin
  if FUsed then
    Result := Format('<Token used var=%s>', [FVar.VarRepr])
  else
    Result := Format('<Token var=%s>', [FVar.VarRepr]);
end;

{ ---- context ---- }

constructor TContext.Create;
begin
  inherited Create;
  FValues := nil;
  FEntered := False;
end;

destructor TContext.Destroy;
begin
  inherited Destroy;
end;

function TContext.FindEntry(V: TContextVar): Integer;
var
  I: Integer;
begin
  Result := -1;
  { a simple search; a context holds only a few variables }
  for I := 0 to High(FValues) do
    if FValues[I].VarRef = V then
      Exit(I);
end;

function TContext.LookupValue(V: TContextVar;
  out Val: TJsonValue): Boolean;
var
  Idx: Integer;
begin
  Idx := FindEntry(V);
  Result := Idx >= 0;
  if Result then
    Val := FValues[Idx].Value
  else
    Val := JsonNull;
end;

procedure TContext.StoreValue(V: TContextVar;
  const Val: TJsonValue);
var
  Idx: Integer;
begin
  Idx := FindEntry(V);
  if Idx >= 0 then
    FValues[Idx].Value := Val
  else
  begin
    SetLength(FValues, Length(FValues) + 1);
    FValues[High(FValues)].VarRef := V;
    FValues[High(FValues)].Value := Val;
  end;
end;

procedure TContext.RemoveValue(V: TContextVar);
var
  Idx, I: Integer;
begin
  Idx := FindEntry(V);
  if Idx < 0 then
    { nothing to remove }
    Exit;
  { move the later entries down }
  for I := Idx to High(FValues) - 1 do
    FValues[I] := FValues[I + 1];
  SetLength(FValues, Length(FValues) - 1);
end;

function TContext.GetItem(V: TContextVar): TJsonValue;
begin
  { no default here, as with a dictionary in Python }
  if not LookupValue(V, Result) then
    raise EContextVarsKeyError.Create(V.VarRepr);
end;

function TContext.GetOr(V: TContextVar;
  const Default: TJsonValue): TJsonValue;
begin
  if not LookupValue(V, Result) then
    Result := Default;
end;

function TContext.Contains(V: TContextVar): Boolean;
begin
  Result := FindEntry(V) >= 0;
end;

function TContext.Count: Integer;
begin
  Result := Length(FValues);
end;

function TContext.Keys: TContextVarArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FValues));
  for I := 0 to High(FValues) do
    Result[I] := FValues[I].VarRef;
end;

function TContext.Values: TJsonValueArrayCV;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FValues));
  for I := 0 to High(FValues) do
    Result[I] := FValues[I].Value;
end;

function TContextToken.HasOldValue: Boolean;
begin
  Result := FHadValue;
end;

function TContextToken.OldValue: TJsonValue;
begin
  Result := FOldValue;
end;

function TContext.CopyContext: TContext;
var
  I: Integer;
begin
  { a copy of the list; later changes in one are not seen in the other }
  Result := TContext.Create;
  SetLength(Result.FValues, Length(FValues));
  for I := 0 to High(FValues) do
    Result.FValues[I] := FValues[I];
end;

procedure TContext.Run(Proc: TContextProc; Arg: Pointer);
var
  Prev: TContext;
begin
  { a context cannot run inside itself }
  if FEntered then
    raise EContextVarsRuntimeError.Create(
      'cannot enter context: <_contextvars.Context object> is already entered');
  Prev := GetCurrent;
  FEntered := True;
  { the changes of Proc go into this context }
  GCurrent := Self;
  try
    Proc(Arg);
  finally
    { also after an exception }
    GCurrent := Prev;
    FEntered := False;
  end;
end;

initialization
  InitCriticalSection(GLock);

finalization
  FreeFirst;
  DoneCriticalSection(GLock);

end.
