unit Copy;

{ Copy - Pascal port of Python's copy module (subset).

  Ported from CPython 3.12 Lib/copy.py: shallow copy()
  (_copy_dispatch semantics: atomic types returned as-is,
  list/dict shallow-copied) and deepcopy() with a memo
  (_deepcopy_dispatch: atomic types, list and dict
  transliterations, memo check/store with caller-supplied
  memo support).

  Documented gaps and adaptations:
  - Values are TJsonValue trees. There is no tuple/set/
    bytes/custom-object kind, so the __copy__/__deepcopy__/
    __reduce_ex__ hook paths and _reconstruct are not
    representable and never trigger here; every TJsonValue
    kind is copyable. ECopyError exists for parity with
    CPython's Error type (message 'un(shallow)copyable
    object of type ...' / 'un(deep)copyable ...').
  - Memo identity is the storage pointer of the source
    container's element array (record assignment aliases
    share storage, matching Python object identity for
    shared subtrees). Empty containers have no storage to
    key on, so a shared empty list/dict is copied twice
    instead of once (CPython memoizes it by id).
  - Cyclic structures are unrepresentable in the tree
    model, so memoisation happens after the recursive copy
    completes (CPython stores before recursing for cycles).
  - Shallow copies share nested container storage exactly
    as Python shares element objects. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  ECopyError = class(Exception);
  { backward-compat alias mirroring CPython's error = Error }
  ECopyErrorAlias = ECopyError;

  TCopyMemo = class
  private
    FKeys: array of Pointer;
    FSrcs: array of TJsonValue;
    FVals: array of TJsonValue;
  public
    constructor Create;
    function Count: Integer;
    procedure Clear;
    function Lookup(KeyPtr: Pointer;
      out V: TJsonValue): Boolean;
    procedure Store(KeyPtr: Pointer;
      const Src, Val: TJsonValue);
  end;

function CopyValue(const V: TJsonValue): TJsonValue;
function DeepCopyValue(const V: TJsonValue;
  Memo: TCopyMemo = nil): TJsonValue;

implementation

constructor TCopyMemo.Create;
begin
  inherited Create;
  FKeys := nil;
  FSrcs := nil;
  FVals := nil;
end;

function TCopyMemo.Count: Integer;
begin
  Result := Length(FKeys);
end;

procedure TCopyMemo.Clear;
begin
  FKeys := nil;
  FSrcs := nil;
  FVals := nil;
end;

function TCopyMemo.Lookup(KeyPtr: Pointer;
  out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := JsonNull;
  if KeyPtr = nil then
    Exit;
  for I := 0 to High(FKeys) do
    if FKeys[I] = KeyPtr then
    begin
      V := FVals[I];
      Result := True;
      Exit;
    end;
end;

procedure TCopyMemo.Store(KeyPtr: Pointer;
  const Src, Val: TJsonValue);
begin
  if KeyPtr = nil then
    Exit;
  SetLength(FKeys, Length(FKeys) + 1);
  SetLength(FSrcs, Length(FSrcs) + 1);
  SetLength(FVals, Length(FVals) + 1);
  FKeys[High(FKeys)] := KeyPtr;
  FSrcs[High(FSrcs)] := Src;
  FVals[High(FVals)] := Val;
end;

function ArrayIdentityPtr(const V: TJsonValue): Pointer;
begin
  Result := nil;
  if V.Kind = jkArray then
  begin
    if Length(V.Items) > 0 then
      Result := @V.Items[0];
  end
  else if V.Kind = jkObject then
  begin
    if Length(V.Values) > 0 then
      Result := @V.Values[0];
  end;
end;

function CopyValue(const V: TJsonValue): TJsonValue;
begin
  case V.Kind of
    jkArray:
      begin
        Result := V;
        Result.Items := System.Copy(V.Items);
      end;
    jkObject:
      begin
        Result := V;
        Result.Keys := System.Copy(V.Keys);
        Result.Values := System.Copy(V.Values);
      end;
  else
    Result := V;
  end;
end;

function DeepCopyInternal(const V: TJsonValue;
  Memo: TCopyMemo): TJsonValue;
var
  Ptr: Pointer;
  Found: TJsonValue;
  I: Integer;
begin
  case V.Kind of
    jkArray:
      begin
        Ptr := ArrayIdentityPtr(V);
        if Memo.Lookup(Ptr, Found) then
          Exit(Found);
        Result := JsonArray([]);
        for I := 0 to High(V.Items) do
        begin
          SetLength(Result.Items, Length(Result.Items) + 1);
          Result.Items[High(Result.Items)] :=
            DeepCopyInternal(V.Items[I], Memo);
        end;
        Memo.Store(Ptr, V, Result);
      end;
    jkObject:
      begin
        Ptr := ArrayIdentityPtr(V);
        if Memo.Lookup(Ptr, Found) then
          Exit(Found);
        Result := JsonObject([], []);
        for I := 0 to High(V.Keys) do
        begin
          SetLength(Result.Keys, Length(Result.Keys) + 1);
          SetLength(Result.Values, Length(Result.Values) + 1);
          Result.Keys[High(Result.Keys)] := V.Keys[I];
          Result.Values[High(Result.Values)] :=
            DeepCopyInternal(V.Values[I], Memo);
        end;
        Memo.Store(Ptr, V, Result);
      end;
  else
    { atomic: NoneType/bool/int/float/str (_deepcopy_atomic) }
    Result := V;
  end;
end;

function DeepCopyValue(const V: TJsonValue;
  Memo: TCopyMemo): TJsonValue;
var
  Owned: TCopyMemo;
begin
  if Memo = nil then
  begin
    Owned := TCopyMemo.Create;
    try
      Result := DeepCopyInternal(V, Owned);
    finally
      Owned.Free;
    end;
  end
  else
    Result := DeepCopyInternal(V, Memo);
end;

end.
