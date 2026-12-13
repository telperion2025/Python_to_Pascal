
unit Weakref;

{ Weakref - Pascal port of Python's weakref module
  (subset, explicit-death model).

  Behaviour port of CPython 3.12 Lib/weakref.py
  documented semantics: weak references with death
  callbacks, proxies, finalize hooks, WeakKeyDictionary
  and WeakSet. CPython objects die by garbage
  collection; Pascal objects die when their owner
  frees them, so death is signalled explicitly through
  WeakRefInvalidate(Obj) (call it from destructors or
  just before freeing the referent). Until then a
  reference is alive and Call returns the object.

  Documented adaptations:
  - Referents are TObject instances only; creating a
    reference to nil raises the CPython TypeError text
    for 'NoneType'.
  - Repr strings omit CPython's hex addresses
    ('<weakref; alive>' / '<weakref; dead>' style).
  - Proxy is explicit: TWeakProxy.GetTarget raises
    WeakRefError text 'weakly-referenced object no
    longer exists' after death; there is no transparent
    attribute forwarding (impossible for arbitrary
    Pascal classes without runtime proxies).
  - Death callbacks fire synchronously inside
    WeakRefInvalidate, in registration order. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes;

type
  EWeakrefError = class(Exception);
  EWeakrefTypeError = class(EWeakrefError);
  EWeakrefKeyError = class(EWeakrefError);

  TWeakRefCallback = procedure(Ref: TObject) of object;
  TFinalizeCallback = procedure of object;

  TWeakRef = class
  private
    FObj: TObject;
    FAlive: Boolean;
    FCallbacks: array of TWeakRefCallback;
    function GetObj: TObject;
  public
    constructor Create(AObj: TObject);
    destructor Destroy; override;
    function Call: TObject;
    property Alive: Boolean read FAlive;
    property Referent: TObject read GetObj;
    procedure AddCallback(CB: TWeakRefCallback);
    function Repr: string;
    function EqualsRef(Other: TWeakRef): Boolean;
    function HashCode: Integer;
    procedure Invalidate;
  end;

  TWeakProxy = class
  private
    FRef: TWeakRef;
  public
    constructor Create(AObj: TObject);
    destructor Destroy; override;
    function GetTarget: TObject;
    function Alive: Boolean;
  end;

  TFinalize = class
  private
    FObj: TObject;
    FCallback: TFinalizeCallback;
    FAlive: Boolean;
    FRef: TWeakRef;
  public
    constructor Create(AObj: TObject; CB: TFinalizeCallback);
    destructor Destroy; override;
    property Alive: Boolean read FAlive;
    function Detach: Boolean;
    procedure Run;
  end;

  TWeakKeyDictionary = class
  private
    FKeys: array of TObject;
    FRefOf: array of TWeakRef;
    FValues: array of Pointer;
    procedure Cleanup;
    function IndexOf(AObj: TObject): Integer;
  public
    destructor Destroy; override;
    procedure SetItem(AObj: TObject; Value: Pointer);
    function GetItem(AObj: TObject): Pointer;
    function HasItem(AObj: TObject): Boolean;
    function Remove(AObj: TObject): Boolean;
    function Count: Integer;
    function KeyAt(I: Integer): TObject;
    function ValueAt(I: Integer): Pointer;
  end;

  TWeakSet = class
  private
    FItems: array of TObject;
    FRefOf: array of TWeakRef;
    procedure Cleanup;
    function IndexOf(AObj: TObject): Integer;
  public
    destructor Destroy; override;
    procedure Add(AObj: TObject);
    function Contains(AObj: TObject): Boolean;
    function Count: Integer;
    function ItemAt(I: Integer): TObject;
  end;

function WeakRefCreate(AObj: TObject): TWeakRef;
function WeakRefCreateCb(AObj: TObject;
  CB: TWeakRefCallback): TWeakRef;
procedure WeakRefInvalidate(AObj: TObject);
function WeakRefIsAlive(AObj: TObject): Boolean;
procedure WeakRefResetAll;

implementation

var
  GRefs: array of TWeakRef;
  GFinalizers: array of TFinalize;
  GDeadObjs: array of TObject;

function TypeNameOfNil: string;
begin
  Result := 'NoneType';
end;

procedure CheckWeakable(AObj: TObject);
begin
  if AObj = nil then
    raise EWeakrefTypeError.Create(Format(
      'cannot create weak reference to ''%s'' object',
      [TypeNameOfNil]));
end;

constructor TWeakRef.Create(AObj: TObject);
begin
  inherited Create;
  CheckWeakable(AObj);
  FObj := AObj;
  FAlive := True;
  FCallbacks := nil;
  SetLength(GRefs, Length(GRefs) + 1);
  GRefs[High(GRefs)] := Self;
end;

destructor TWeakRef.Destroy;
var
  I: Integer;
begin
  for I := High(GRefs) downto 0 do
    if GRefs[I] = Self then
    begin
      if I < High(GRefs) then
        GRefs[I] := GRefs[High(GRefs)];
      SetLength(GRefs, Length(GRefs) - 1);
    end;
  inherited Destroy;
end;

function TWeakRef.GetObj: TObject;
begin
  if FAlive then
    Result := FObj
  else
    Result := nil;
end;

function TWeakRef.Call: TObject;
begin
  Result := GetObj;
end;

procedure TWeakRef.AddCallback(CB: TWeakRefCallback);
begin
  SetLength(FCallbacks, Length(FCallbacks) + 1);
  FCallbacks[High(FCallbacks)] := CB;
end;

function TWeakRef.Repr: string;
begin
  if FAlive then
    Result := Format('<weakref; to %s>', [FObj.ClassName])
  else
    Result := '<weakref; dead>';
end;

function TWeakRef.EqualsRef(Other: TWeakRef): Boolean;
begin
  if Other = nil then
    Exit(False);
  if not FAlive then
    Exit(Self = Other);
  Result := Other.FAlive and (FObj = Other.FObj);
end;

function TWeakRef.HashCode: Integer;
begin
  if FAlive then
    Result := Integer(PtrUInt(FObj) and $7FFFFFFF)
  else
    Result := Integer(PtrUInt(Self) and $7FFFFFFF);
end;

procedure TWeakRef.Invalidate;
var
  I: Integer;
  Cbs: array of TWeakRefCallback;
begin
  if not FAlive then
    Exit;
  FAlive := False;
  FObj := nil;
  Cbs := System.Copy(FCallbacks);
  FCallbacks := nil;
  for I := 0 to High(Cbs) do
    Cbs[I](Self);
end;

function WeakRefCreate(AObj: TObject): TWeakRef;
begin
  Result := TWeakRef.Create(AObj);
end;

function WeakRefCreateCb(AObj: TObject;
  CB: TWeakRefCallback): TWeakRef;
begin
  Result := TWeakRef.Create(AObj);
  Result.AddCallback(CB);
end;

procedure WeakRefInvalidate(AObj: TObject);
var
  I: Integer;
  Refs: array of TWeakRef;
  Fins: array of TFinalize;
begin
  if AObj = nil then
    Exit;
  SetLength(GDeadObjs, Length(GDeadObjs) + 1);
  GDeadObjs[High(GDeadObjs)] := AObj;
  Refs := nil;
  for I := 0 to High(GRefs) do
    if GRefs[I].FAlive and (GRefs[I].FObj = AObj) then
    begin
      SetLength(Refs, Length(Refs) + 1);
      Refs[High(Refs)] := GRefs[I];
    end;
  for I := 0 to High(Refs) do
    Refs[I].Invalidate;
  Fins := nil;
  for I := 0 to High(GFinalizers) do
    if GFinalizers[I].FAlive and
      (GFinalizers[I].FObj = AObj) then
    begin
      SetLength(Fins, Length(Fins) + 1);
      Fins[High(Fins)] := GFinalizers[I];
    end;
  for I := 0 to High(Fins) do
    Fins[I].Run;
end;

function WeakRefIsAlive(AObj: TObject): Boolean;
var
  I: Integer;
begin
  Result := AObj <> nil;
  if not Result then
    Exit;
  for I := 0 to High(GDeadObjs) do
    if GDeadObjs[I] = AObj then
      Exit(False);
end;

procedure WeakRefResetAll;
begin
  GRefs := nil;
  GFinalizers := nil;
  GDeadObjs := nil;
end;

constructor TWeakProxy.Create(AObj: TObject);
begin
  inherited Create;
  FRef := TWeakRef.Create(AObj);
end;

destructor TWeakProxy.Destroy;
begin
  FRef.Free;
  inherited Destroy;
end;

function TWeakProxy.GetTarget: TObject;
begin
  Result := FRef.Call;
  if Result = nil then
    raise EWeakrefError.Create(
      'weakly-referenced object no longer exists');
end;

function TWeakProxy.Alive: Boolean;
begin
  Result := FRef.Alive;
end;

constructor TFinalize.Create(AObj: TObject;
  CB: TFinalizeCallback);
begin
  inherited Create;
  CheckWeakable(AObj);
  FObj := AObj;
  FCallback := CB;
  FAlive := True;
  FRef := TWeakRef.Create(AObj);
  SetLength(GFinalizers, Length(GFinalizers) + 1);
  GFinalizers[High(GFinalizers)] := Self;
end;

destructor TFinalize.Destroy;
var
  I: Integer;
begin
  for I := High(GFinalizers) downto 0 do
    if GFinalizers[I] = Self then
    begin
      if I < High(GFinalizers) then
        GFinalizers[I] := GFinalizers[High(GFinalizers)];
      SetLength(GFinalizers, Length(GFinalizers) - 1);
    end;
  FRef.Free;
  inherited Destroy;
end;

function TFinalize.Detach: Boolean;
begin
  Result := FAlive;
  FAlive := False;
end;

procedure TFinalize.Run;
begin
  if not FAlive then
    Exit;
  FAlive := False;
  if TMethod(FCallback).Code <> nil then
    FCallback();
end;

procedure TWeakKeyDictionary.Cleanup;
var
  I, J: Integer;
begin
  for I := High(FKeys) downto 0 do
    if (FRefOf[I] = nil) or (not FRefOf[I].Alive) then
    begin
      FRefOf[I].Free;
      for J := I to High(FKeys) - 1 do
      begin
        FKeys[J] := FKeys[J + 1];
        FRefOf[J] := FRefOf[J + 1];
        FValues[J] := FValues[J + 1];
      end;
      SetLength(FKeys, Length(FKeys) - 1);
      SetLength(FRefOf, Length(FRefOf) - 1);
      SetLength(FValues, Length(FValues) - 1);
    end;
end;

function TWeakKeyDictionary.IndexOf(AObj: TObject): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FKeys) do
    if FKeys[I] = AObj then
      Exit(I);
end;

destructor TWeakKeyDictionary.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FRefOf) do
    FRefOf[I].Free;
  inherited Destroy;
end;

procedure TWeakKeyDictionary.SetItem(AObj: TObject;
  Value: Pointer);
var
  I: Integer;
begin
  CheckWeakable(AObj);
  Cleanup;
  I := IndexOf(AObj);
  if I >= 0 then
  begin
    FValues[I] := Value;
    Exit;
  end;
  SetLength(FKeys, Length(FKeys) + 1);
  SetLength(FRefOf, Length(FRefOf) + 1);
  SetLength(FValues, Length(FValues) + 1);
  FKeys[High(FKeys)] := AObj;
  FRefOf[High(FRefOf)] := TWeakRef.Create(AObj);
  FValues[High(FValues)] := Value;
end;

function TWeakKeyDictionary.GetItem(AObj: TObject): Pointer;
var
  I: Integer;
begin
  Cleanup;
  I := IndexOf(AObj);
  if I < 0 then
    raise EWeakrefKeyError.Create('KeyError: ' +
      AObj.ClassName);
  Result := FValues[I];
end;

function TWeakKeyDictionary.HasItem(AObj: TObject): Boolean;
begin
  Cleanup;
  Result := IndexOf(AObj) >= 0;
end;

function TWeakKeyDictionary.Remove(AObj: TObject): Boolean;
var
  I, J: Integer;
begin
  Cleanup;
  I := IndexOf(AObj);
  Result := I >= 0;
  if not Result then
    Exit;
  FRefOf[I].Free;
  for J := I to High(FKeys) - 1 do
  begin
    FKeys[J] := FKeys[J + 1];
    FRefOf[J] := FRefOf[J + 1];
    FValues[J] := FValues[J + 1];
  end;
  SetLength(FKeys, Length(FKeys) - 1);
  SetLength(FRefOf, Length(FRefOf) - 1);
  SetLength(FValues, Length(FValues) - 1);
end;

function TWeakKeyDictionary.Count: Integer;
begin
  Cleanup;
  Result := Length(FKeys);
end;

function TWeakKeyDictionary.KeyAt(I: Integer): TObject;
begin
  Cleanup;
  Result := FKeys[I];
end;

function TWeakKeyDictionary.ValueAt(I: Integer): Pointer;
begin
  Cleanup;
  Result := FValues[I];
end;

procedure TWeakSet.Cleanup;
var
  I, J: Integer;
begin
  for I := High(FItems) downto 0 do
    if (FRefOf[I] = nil) or (not FRefOf[I].Alive) then
    begin
      FRefOf[I].Free;
      for J := I to High(FItems) - 1 do
      begin
        FItems[J] := FItems[J + 1];
        FRefOf[J] := FRefOf[J + 1];
      end;
      SetLength(FItems, Length(FItems) - 1);
      SetLength(FRefOf, Length(FRefOf) - 1);
    end;
end;

function TWeakSet.IndexOf(AObj: TObject): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FItems) do
    if FItems[I] = AObj then
      Exit(I);
end;

destructor TWeakSet.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FRefOf) do
    FRefOf[I].Free;
  inherited Destroy;
end;

procedure TWeakSet.Add(AObj: TObject);
begin
  CheckWeakable(AObj);
  Cleanup;
  if IndexOf(AObj) >= 0 then
    Exit;
  SetLength(FItems, Length(FItems) + 1);
  SetLength(FRefOf, Length(FRefOf) + 1);
  FItems[High(FItems)] := AObj;
  FRefOf[High(FRefOf)] := TWeakRef.Create(AObj);
end;

function TWeakSet.Contains(AObj: TObject): Boolean;
begin
  Cleanup;
  Result := IndexOf(AObj) >= 0;
end;

function TWeakSet.Count: Integer;
begin
  Cleanup;
  Result := Length(FItems);
end;

function TWeakSet.ItemAt(I: Integer): TObject;
begin
  Cleanup;
  Result := FItems[I];
end;

procedure RunAllFinalizers;
var
  I: Integer;
begin
  for I := 0 to High(GFinalizers) do
    GFinalizers[I].Run;
end;

initialization

finalization
  RunAllFinalizers;
  WeakRefResetAll;

end.
