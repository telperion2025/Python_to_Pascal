unit CopyReg;

{ CopyReg - Pascal port of Python's copyreg module
  (subset).

  Ported from CPython 3.12 Lib/copyreg.py: the dispatch
  table for pickle reduction functions
  (pickle()/dispatch_table), constructor validation, and
  the extension-code registry (add_extension/
  remove_extension/clear_extension_cache with CPython
  error messages).

  Documented gaps and adaptations:
  - Reduction functions are method pointers taking and
    returning TJsonValue (the reduce tuple encoded as a
    JsonArray [callable-name, args, state?]); the
    constructor_ob argument of pickle() is represented by
    RegisterConstructor(Ok) validation only.
  - _reconstructor, _reduce_ex, __newobj__/__newobj_ex__
    and _slotnames are not ported (no __new__/__slots__
    instantiation protocol in the value model); the
    built-in complex/union registrations have no value
    kinds to attach to.
  - The extension cache populated by CPython's pickle
    module is modelled with CacheExtensionObject /
    GetExtensionCached helpers (documented additions);
    extension codes resolve to (module, name) pairs.
  - add_extension's int(code) conversion is mirrored by
    AddExtensionStr: ASCII whitespace, sign, digits with
    single underscores, CPython's invalid-literal ValueError
    text (Unicode digits and whitespace are not accepted).
  - ClearExtensionRegistry empties the registry (a
    Pascal-ergonomic addition; CPython code clears the
    module dicts directly).
  The extension registry is checked against 1500 scripted
  goldens recorded from CPython 3.12.13
  (src/copyreg_goldens.py). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  ECopyRegError = class(Exception);
  ECopyRegTypeError = class(ECopyRegError);
  ECopyRegValueError = class(ECopyRegError);

  TReducerFunc = function(const V: TJsonValue): TJsonValue
    of object;

  TExtensionKey = record
    ModuleName: string;
    ObjName: string;
  end;

procedure RegisterPickleReducer(ClassType: TClass;
  Func: TReducerFunc);
procedure RegisterConstructor(Callable: Boolean);
function LookupReducer(ClassType: TClass): TReducerFunc;
function DispatchCount: Integer;
procedure ClearDispatchTable;

procedure AddExtension(const ModuleName, ObjName: string;
  Code: Int64);
procedure AddExtensionStr(const ModuleName, ObjName,
  CodeStr: string);
procedure RemoveExtension(const ModuleName, ObjName: string;
  Code: Int64);
procedure ClearExtensionCache;
{ _extension_registry.clear(); _inverted_registry.clear() - a
  Pascal-ergonomic addition for tests and embedders (CPython code
  reaches the module dicts directly) }
procedure ClearExtensionRegistry;
function ExtensionCount: Integer;
function ExtensionCodeFor(const ModuleName,
  ObjName: string; out Code: Int64): Boolean;
function ExtensionKeyFor(Code: Int64;
  out Key: TExtensionKey): Boolean;
function ExtensionCacheCount: Integer;
procedure CacheExtensionObject(Code: Int64;
  const V: TJsonValue);
function GetExtensionCached(Code: Int64;
  out V: TJsonValue): Boolean;

implementation

uses
  StringX;

type
  TDispatchEntry = record
    ClassType: TClass;
    Func: TReducerFunc;
  end;

  TExtensionEntry = record
    Key: TExtensionKey;
    Code: Int64;
  end;

  TCacheEntry = record
    Code: Int64;
    Value: TJsonValue;
  end;

var
  GDispatch: array of TDispatchEntry;
  GExtensions: array of TExtensionEntry;
  GCache: array of TCacheEntry;

function KeyRepr(const Key: TExtensionKey): string;
begin
  Result := '(' + PythonReprStr(Key.ModuleName) + ', ' +
    PythonReprStr(Key.ObjName) + ')';
end;

procedure RegisterPickleReducer(ClassType: TClass;
  Func: TReducerFunc);
var
  I: Integer;
begin
  if TMethod(Func).Code = nil then
    raise ECopyRegTypeError.Create(
      'reduction functions must be callable');
  for I := 0 to High(GDispatch) do
    if GDispatch[I].ClassType = ClassType then
    begin
      GDispatch[I].Func := Func;
      Exit;
    end;
  SetLength(GDispatch, Length(GDispatch) + 1);
  GDispatch[High(GDispatch)].ClassType := ClassType;
  GDispatch[High(GDispatch)].Func := Func;
end;

procedure RegisterConstructor(Callable: Boolean);
begin
  if not Callable then
    raise ECopyRegTypeError.Create(
      'constructors must be callable');
end;

function LookupReducer(ClassType: TClass): TReducerFunc;
var
  I: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  for I := 0 to High(GDispatch) do
    if GDispatch[I].ClassType = ClassType then
      Exit(GDispatch[I].Func);
end;

function DispatchCount: Integer;
begin
  Result := Length(GDispatch);
end;

procedure ClearDispatchTable;
begin
  GDispatch := nil;
end;

function FindExtensionByKey(const ModuleName,
  ObjName: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GExtensions) do
    if (GExtensions[I].Key.ModuleName = ModuleName) and
      (GExtensions[I].Key.ObjName = ObjName) then
      Exit(I);
end;

function FindExtensionByCode(Code: Int64): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GExtensions) do
    if GExtensions[I].Code = Code then
      Exit(I);
end;

procedure AddExtension(const ModuleName, ObjName: string;
  Code: Int64);
var
  Key: TExtensionKey;
  IdxKey, IdxCode: Integer;
begin
  if (Code < 1) or (Code > $7FFFFFFF) then
    raise ECopyRegValueError.Create('code out of range');
  Key.ModuleName := ModuleName;
  Key.ObjName := ObjName;
  IdxKey := FindExtensionByKey(ModuleName, ObjName);
  IdxCode := FindExtensionByCode(Code);
  if (IdxKey >= 0) and (IdxCode >= 0) and
    (GExtensions[IdxKey].Code = Code) and
    (GExtensions[IdxCode].Key.ModuleName = ModuleName) and
    (GExtensions[IdxCode].Key.ObjName = ObjName) then
    Exit; { redundant registration is benign }
  if IdxKey >= 0 then
    raise ECopyRegValueError.Create(Format(
      'key %s is already registered with code %d',
      [KeyRepr(Key), GExtensions[IdxKey].Code]));
  if IdxCode >= 0 then
    raise ECopyRegValueError.Create(Format(
      'code %d is already in use for key %s',
      [Code, KeyRepr(GExtensions[IdxCode].Key)]));
  SetLength(GExtensions, Length(GExtensions) + 1);
  GExtensions[High(GExtensions)].Key := Key;
  GExtensions[High(GExtensions)].Code := Code;
end;

procedure AddExtensionStr(const ModuleName, ObjName,
  CodeStr: string);
{ add_extension's int(code) for a str: surrounding whitespace, an
  optional sign, decimal digits with single underscores between them
  (leading zeros allowed); anything else is CPython's ValueError.
  Values beyond Int64 are clamped - they are out of range either way. }
var
  Code: Int64;
  I, A, B: Integer;
  Neg, PrevDigit: Boolean;
  S: string;

  procedure Invalid;
  begin
    raise ECopyRegValueError.Create(Format(
      'invalid literal for int() with base 10: %s',
      [PythonReprStr(CodeStr)]));
  end;

  function IsWs(C: Char): Boolean;
  begin
    Result := (C = ' ') or ((C >= #9) and (C <= #13)) or
      ((C >= #28) and (C <= #31));
  end;

begin
  S := CodeStr;
  A := 1;
  B := Length(S);
  while (A <= B) and IsWs(S[A]) do
    Inc(A);
  while (B >= A) and IsWs(S[B]) do
    Dec(B);
  Neg := False;
  Code := 0;
  I := A;
  if (I <= B) and ((S[I] = '-') or (S[I] = '+')) then
  begin
    Neg := S[I] = '-';
    Inc(I);
  end;
  if I > B then
    Invalid;
  PrevDigit := False;
  while I <= B do
  begin
    if S[I] = '_' then
    begin
      if (not PrevDigit) or (I = B) then
        Invalid;
      PrevDigit := False;
    end
    else if (S[I] >= '0') and (S[I] <= '9') then
    begin
      if Code < 1000000000000 then
        Code := Code * 10 + (Ord(S[I]) - Ord('0'));
      PrevDigit := True;
    end
    else
      Invalid;
    Inc(I);
  end;
  if Neg then
    Code := -Code;
  AddExtension(ModuleName, ObjName, Code);
end;

procedure RemoveExtension(const ModuleName, ObjName: string;
  Code: Int64);
var
  IdxKey, IdxCode, I: Integer;
  Key: TExtensionKey;
begin
  Key.ModuleName := ModuleName;
  Key.ObjName := ObjName;
  IdxKey := FindExtensionByKey(ModuleName, ObjName);
  IdxCode := FindExtensionByCode(Code);
  if (IdxKey < 0) or (IdxCode < 0) or (IdxKey <> IdxCode) then
    raise ECopyRegValueError.Create(Format(
      'key %s is not registered with code %d',
      [KeyRepr(Key), Code]));
  for I := IdxKey to High(GExtensions) - 1 do
    GExtensions[I] := GExtensions[I + 1];
  SetLength(GExtensions, Length(GExtensions) - 1);
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      GCache[I] := GCache[High(GCache)];
      SetLength(GCache, Length(GCache) - 1);
      Break;
    end;
end;

procedure ClearExtensionRegistry;
begin
  GExtensions := nil;
end;

procedure ClearExtensionCache;
begin
  GCache := nil;
end;

function ExtensionCount: Integer;
begin
  Result := Length(GExtensions);
end;

function ExtensionCodeFor(const ModuleName,
  ObjName: string; out Code: Int64): Boolean;
var
  Idx: Integer;
begin
  Idx := FindExtensionByKey(ModuleName, ObjName);
  Result := Idx >= 0;
  if Result then
    Code := GExtensions[Idx].Code
  else
    Code := 0;
end;

function ExtensionKeyFor(Code: Int64;
  out Key: TExtensionKey): Boolean;
var
  Idx: Integer;
begin
  Idx := FindExtensionByCode(Code);
  Result := Idx >= 0;
  if Result then
    Key := GExtensions[Idx].Key
  else
  begin
    Key.ModuleName := '';
    Key.ObjName := '';
  end;
end;

function ExtensionCacheCount: Integer;
begin
  Result := Length(GCache);
end;

procedure CacheExtensionObject(Code: Int64;
  const V: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      GCache[I].Value := V;
      Exit;
    end;
  SetLength(GCache, Length(GCache) + 1);
  GCache[High(GCache)].Code := Code;
  GCache[High(GCache)].Value := V;
end;

function GetExtensionCached(Code: Int64;
  out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := JsonNull;
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      V := GCache[I].Value;
      Exit(True);
    end;
end;

end.
