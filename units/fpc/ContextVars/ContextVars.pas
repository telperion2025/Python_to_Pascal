unit ContextVars;

{ ContextVars - Pascal port of Python's contextvars
  module (subset).

  Ported from CPython 3.12 Lib/contextvars.py documented
  behaviour: ContextVar get/set/reset with tokens
  (used-once and cross-context ValueError guards),
  copy_context() snapshots, and Context.run() isolation
  (recursive entry RuntimeError, restore-on-exception).

  Documented gaps and adaptations:
  - A single process-global current context is used
    (no per-thread/per-coroutine contexts; the model is
    single-threaded explicit-context programming).
  - Values are TJsonValue; variable identity is object
    identity.
  - Token/ContextVar reprs omit the CPython hex address
    ('<ContextVar name=''v'' default=''dflt''>').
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
  EContextVarsRuntimeError = class(EContextVarsError);
  EContextVarsValueError = class(EContextVarsError);

  TContextVar = class;
  TContext = class;
  TContextToken = class;

  TContextProc = procedure(Arg: Pointer) of object;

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
  end;

function CurrentContext: TContext;
function CopyCurrentContext: TContext;

implementation

uses
  StringX;

var
  GCurrent: TContext = nil;

function GetCurrent: TContext;
begin
  if GCurrent = nil then
    GCurrent := TContext.Create;
  Result := GCurrent;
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
  if GetCurrent.LookupValue(Self, Val) then
    Exit(Val);
  if FHasDefault then
    Exit(FDefault);
  Result := Fallback;
end;

function TContextVar.SetValue(
  const V: TJsonValue): TContextToken;
var
  Old: TJsonValue;
  Had: Boolean;
begin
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
  if Token.FUsed then
    raise EContextVarsRuntimeError.Create(Format(
      '%s has already been used once',
      [Token.TokenRepr]));
  if Token.FContext <> GetCurrent then
    raise EContextVarsValueError.Create(Format(
      '%s was created in a different Context',
      [Token.TokenRepr]));
  Token.FUsed := True;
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
    Exit;
  for I := Idx to High(FValues) - 1 do
    FValues[I] := FValues[I + 1];
  SetLength(FValues, Length(FValues) - 1);
end;

function TContext.CopyContext: TContext;
var
  I: Integer;
begin
  Result := TContext.Create;
  SetLength(Result.FValues, Length(FValues));
  for I := 0 to High(FValues) do
    Result.FValues[I] := FValues[I];
end;

procedure TContext.Run(Proc: TContextProc; Arg: Pointer);
var
  Prev: TContext;
begin
  if FEntered then
    raise EContextVarsRuntimeError.Create(
      'cannot enter context: <Context> is already entered');
  Prev := GetCurrent;
  FEntered := True;
  GCurrent := Self;
  try
    Proc(Arg);
  finally
    GCurrent := Prev;
    FEntered := False;
  end;
end;

initialization
  GCurrent := TContext.Create;

finalization
  GCurrent.Free;

end.
