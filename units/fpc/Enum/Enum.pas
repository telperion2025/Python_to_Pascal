unit Enum;

{ Enum - Pascal port of Python's enum module (subset).

  Modelled on CPython 3.12 Lib/enum.py documented
  behaviour: TEnumType with named members (canonical
  members plus aliases for duplicate values), plain Enum,
  IntEnum, StrEnum, Flag and IntFlag kinds, auto() value
  assignment (sequential ints for Enum/IntEnum, powers of
  two for Flag/IntFlag, lowercased names for StrEnum),
  lookup by name and by value with CPython error messages,
  unique() duplicate detection, and flag composition
  (pseudo-members cached by value, unknown-bit handling:
  plain Flag rejects unknown bits with CPython's binary
  diagnostic, IntFlag allows them).

  Documented gaps and adaptations:
  - There is no metaclass/class-body harvesting: members
    are defined explicitly with Define/DefineAuto and
    looked up with ByName/ByValue. Members are TEnumMember
    objects (singletons per type; aliases return the
    canonical object).
  - IntEnum/StrEnum members are not Pascal int/string
    subtypes; IntValue/StrValue extract the payload.
    Composite flags return a JsonArray stand-in nowhere -
    multi-key results are TEnumMember objects only.
  - Values are TJsonValue: mixed-type enums are supported
    (int/float/str/bool/None), int member values are
    Int64 (CPython arbitrary precision unsupported).
  - auto() counters: Enum/IntEnum auto takes max-so-far
    int value + 1 (monotonic); Flag auto takes the next
    power of two above the max-so-far int value.
  - Functional API (Enum(...)/IntEnum(...) functional
    syntax) and __members__ mapping views are represented
    by Members/MemberNames arrays. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  EEnumError = class(Exception);
  EEnumValueError = class(EEnumError);
  EEnumKeyError = class(EEnumError);
  EEnumTypeError = class(EEnumError);

  TEnumKind = (enkPlain, enkInt, enkStr, enkFlag, enkIntFlag);

  TEnumType = class;

  TEnumMember = class
  private
    FName: string;
    FHasName: Boolean;
    FValue: TJsonValue;
    FEnumType: TEnumType;
  public
    constructor Create(AType: TEnumType;
      const AName: string; HasName: Boolean;
      const AValue: TJsonValue);
    function Name: string;
    function HasName: Boolean;
    function Value: TJsonValue;
    function IntValue: Int64;
    function StrValue: string;
    function EnumType: TEnumType;
    function ToStr: string;
    function ToRepr: string;
    function IsFlagComposite: Boolean;
  end;

  TEnumMemberArray = array of TEnumMember;

  TEnumType = class
  private
    FName: string;
    FKind: TEnumKind;
    FCanonical: TEnumMemberArray;
    FAllNames: TStringArray;
    FAllMembers: TEnumMemberArray;
    FAliases: TStringArray;
    FAliasTargets: TEnumMemberArray;
    FPseudo: TEnumMemberArray;
    FNextAuto: Int64;
    FNextFlagPow: Int64;
    function ValuesEqual(A, B: TJsonValue): Boolean;
    function FindCanonicalByValue(
      const V: TJsonValue): TEnumMember;
    function AllowedMask: Int64;
    function FlagInvalidError(V: Int64): string;
    function CompositeName(V: Int64): string;
    function GetOrMakePseudo(V: Int64): TEnumMember;
    procedure NoteDefinedValue(const V: TJsonValue);
  public
    constructor Create(const AName: string;
      AKind: TEnumKind = enkPlain);
    destructor Destroy; override;
    procedure Define(const MemberName: string;
      const V: TJsonValue);
    procedure DefineAuto(const MemberName: string);
    function ByName(const MemberName: string): TEnumMember;
    function ByValue(const V: TJsonValue): TEnumMember;
    function Members: TEnumMemberArray;
    function MemberNames: TStringArray;
    function ContainsName(const MemberName: string): Boolean;
    function CheckUnique: Boolean;
    function Combine(A, B: TEnumMember): TEnumMember;
    function FlagParts(M: TEnumMember): TEnumMemberArray;
    function FlagContains(Composite,
      Part: TEnumMember): Boolean;
    function EnumName: string;
    function Kind: TEnumKind;
    function IsFlagKind: Boolean;
  end;

implementation

uses
  StringX;

function JsonTypeNameOf(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray: Result := 'list';
    jkObject: Result := 'dict';
  else
    Result := 'object';
  end;
end;

function TEnumMember.IsFlagComposite: Boolean;
begin
  Result := FEnumType.IsFlagKind and FHasName and
    (Pos('|', FName) > 0);
end;

constructor TEnumType.Create(const AName: string;
  AKind: TEnumKind);
begin
  inherited Create;
  FName := AName;
  FKind := AKind;
  FCanonical := nil;
  FAllNames := nil;
  FAllMembers := nil;
  FAliases := nil;
  FAliasTargets := nil;
  FPseudo := nil;
  FNextAuto := 1;
  FNextFlagPow := 1;
end;

destructor TEnumType.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FCanonical) do
    FCanonical[I].Free;
  for I := 0 to High(FPseudo) do
    FPseudo[I].Free;
  inherited Destroy;
end;

function TEnumType.EnumName: string;
begin
  Result := FName;
end;

function TEnumType.Kind: TEnumKind;
begin
  Result := FKind;
end;

function TEnumType.IsFlagKind: Boolean;
begin
  Result := (FKind = enkFlag) or (FKind = enkIntFlag);
end;

function TEnumType.ValuesEqual(A, B: TJsonValue): Boolean;
begin
  case A.Kind of
    jkNull:
      Result := B.Kind = jkNull;
    jkBool:
      if B.Kind = jkBool then
        Result := A.BoolValue = B.BoolValue
      else if (B.Kind = jkNumber) and B.IsInt then
        Result := Ord(A.BoolValue) = B.IntValue
      else if B.Kind = jkNumber then
        Result := Double(Ord(A.BoolValue)) = B.NumberValue
      else
        Result := False;
    jkNumber:
      if A.IsInt then
      begin
        if B.Kind = jkBool then
          Result := A.IntValue = Ord(B.BoolValue)
        else if (B.Kind = jkNumber) and B.IsInt then
          Result := A.IntValue = B.IntValue
        else if B.Kind = jkNumber then
          Result := Double(A.IntValue) = B.NumberValue
        else
          Result := False;
      end
      else
      begin
        if B.Kind = jkNumber then
          if B.IsInt then
            Result := A.NumberValue = Double(B.IntValue)
          else
            Result := A.NumberValue = B.NumberValue
        else
          Result := False;
      end;
    jkString:
      Result := (B.Kind = jkString) and
        (A.StringValue = B.StringValue);
  else
    Result := False;
  end;
end;

procedure TEnumType.NoteDefinedValue(const V: TJsonValue);
var
  IV: Int64;
begin
  if (V.Kind = jkNumber) and V.IsInt then
  begin
    IV := V.IntValue;
    if IV >= FNextAuto then
      FNextAuto := IV + 1;
    while (FNextFlagPow >= 0) and (FNextFlagPow <= IV) do
    begin
      if FNextFlagPow = 0 then
        Break;
      if FNextFlagPow > High(Int64) div 2 then
      begin
        FNextFlagPow := 0;
        Break;
      end;
      FNextFlagPow := FNextFlagPow * 2;
    end;
  end
  else if V.Kind = jkBool then
  begin
    IV := Ord(V.BoolValue);
    if IV >= FNextAuto then
      FNextAuto := IV + 1;
  end;
end;

procedure TEnumType.Define(const MemberName: string;
  const V: TJsonValue);
var
  Existing: TEnumMember;
  I: Integer;
begin
  for I := 0 to High(FAllNames) do
    if FAllNames[I] = MemberName then
      raise EEnumValueError.Create(Format(
        'duplicate member name: %s in %s',
        [MemberName, FName]));
  Existing := FindCanonicalByValue(V);
  SetLength(FAllNames, Length(FAllNames) + 1);
  SetLength(FAllMembers, Length(FAllMembers) + 1);
  FAllNames[High(FAllNames)] := MemberName;
  if Existing <> nil then
  begin
    FAllMembers[High(FAllMembers)] := Existing;
    SetLength(FAliases, Length(FAliases) + 1);
    SetLength(FAliasTargets, Length(FAliasTargets) + 1);
    FAliases[High(FAliases)] := MemberName;
    FAliasTargets[High(FAliasTargets)] := Existing;
  end
  else
  begin
    Existing := TEnumMember.Create(Self, MemberName, True, V);
    FAllMembers[High(FAllMembers)] := Existing;
    SetLength(FCanonical, Length(FCanonical) + 1);
    FCanonical[High(FCanonical)] := Existing;
    NoteDefinedValue(V);
  end;
end;

procedure TEnumType.DefineAuto(const MemberName: string);
var
  V: TJsonValue;
begin
  case FKind of
    enkStr:
      Define(MemberName, JsonString(LowerCase(MemberName)));
    enkFlag, enkIntFlag:
      begin
        if FNextFlagPow = 0 then
          raise EEnumValueError.Create(
            'auto() flag value space exhausted in ' + FName);
        V := JsonInt(FNextFlagPow);
        Define(MemberName, V);
        { NoteDefinedValue advances FNextFlagPow }
      end;
  else
    begin
      V := JsonInt(FNextAuto);
      Define(MemberName, V);
      { NoteDefinedValue advances FNextAuto }
    end;
  end;
end;

function TEnumType.FindCanonicalByValue(
  const V: TJsonValue): TEnumMember;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FCanonical) do
    if ValuesEqual(FCanonical[I].Value, V) then
      Exit(FCanonical[I]);
end;

constructor TEnumMember.Create(AType: TEnumType;
  const AName: string; HasName: Boolean;
  const AValue: TJsonValue);
begin
  inherited Create;
  FEnumType := AType;
  FName := AName;
  FHasName := HasName;
  FValue := AValue;
end;

function TEnumMember.Name: string;
begin
  Result := FName;
end;

function TEnumMember.HasName: Boolean;
begin
  Result := FHasName;
end;

function TEnumMember.Value: TJsonValue;
begin
  Result := FValue;
end;

function TEnumMember.EnumType: TEnumType;
begin
  Result := FEnumType;
end;

function TEnumMember.IntValue: Int64;
begin
  if (FValue.Kind = jkNumber) and FValue.IsInt then
    Exit(FValue.IntValue);
  if FValue.Kind = jkBool then
    Exit(Ord(FValue.BoolValue));
  raise EEnumTypeError.Create(Format(
    '''%s'' object cannot be interpreted as an integer',
    [FEnumType.EnumName]));
end;

function TEnumMember.StrValue: string;
begin
  if FValue.Kind = jkString then
    Exit(FValue.StringValue);
  raise EEnumTypeError.Create(Format(
    '''%s'' object cannot be interpreted as a string',
    [FEnumType.EnumName]));
end;

function TEnumType.ByName(const MemberName: string): TEnumMember;
var
  I: Integer;
begin
  for I := 0 to High(FAllNames) do
    if FAllNames[I] = MemberName then
      Exit(FAllMembers[I]);
  raise EEnumKeyError.Create(PythonReprStr(MemberName));
end;

function TEnumType.AllowedMask: Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FCanonical) do
    if (FCanonical[I].Value.Kind = jkNumber) and
      FCanonical[I].Value.IsInt then
      Result := Result or FCanonical[I].Value.IntValue;
end;

function BinaryGrouped(V, Width: Int64): string;
var
  Digits: string;
  I, Rem: Integer;
begin
  if V = 0 then
    Digits := '0'
  else
  begin
    Digits := '';
    while V > 0 do
    begin
      Digits := Chr(Ord('0') + Integer(V and 1)) + Digits;
      V := V shr 1;
    end;
  end;
  while Length(Digits) < Width do
    Digits := '0' + Digits;
  Result := '';
  Rem := Length(Digits) mod 4;
  I := 1;
  if Rem > 0 then
  begin
    Result := Copy(Digits, 1, Rem);
    I := Rem + 1;
  end;
  while I <= Length(Digits) do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + Copy(Digits, I, 4);
    Inc(I, 4);
  end;
  Result := '0b0 ' + Result;
end;

function TEnumType.FlagInvalidError(V: Int64): string;
var
  Allowed, Width, X: Int64;
  Bits: Integer;
begin
  Allowed := AllowedMask;
  X := V or Allowed;
  Bits := 0;
  while X > 0 do
  begin
    Inc(Bits);
    X := X shr 1;
  end;
  Width := ((Bits + 3) div 4) * 4;
  if Width = 0 then
    Width := 4;
  Result := Format('<flag ''%s''> invalid value %d',
    [FName, V]) + #10 +
    '    given ' + BinaryGrouped(V, Width) + #10 +
    '  allowed ' + BinaryGrouped(Allowed, Width);
end;

function TEnumType.CompositeName(V: Int64): string;
var
  I: Integer;
  MV: Int64;
  Named: TEnumMember;
begin
  Result := '';
  for I := 0 to High(FCanonical) do
  begin
    if (FCanonical[I].Value.Kind = jkNumber) and
      FCanonical[I].Value.IsInt then
    begin
      MV := FCanonical[I].Value.IntValue;
      if (MV <> 0) and ((V and MV) = MV) then
      begin
        if Result <> '' then
          Result := Result + '|';
        Result := Result + FCanonical[I].Name;
      end;
    end;
  end;
  Named := FindCanonicalByValue(JsonInt(V));
  if (Named <> nil) and (Result = Named.Name) then
    Exit(Named.Name);
  if (Named <> nil) and (Result = '') then
    Exit(Named.Name);
end;

function TEnumType.GetOrMakePseudo(V: Int64): TEnumMember;
var
  I: Integer;
  CN: string;
  Named: TEnumMember;
begin
  Named := FindCanonicalByValue(JsonInt(V));
  if Named <> nil then
    Exit(Named);
  for I := 0 to High(FPseudo) do
  begin
    if (FPseudo[I].Value.Kind = jkNumber) and
      FPseudo[I].Value.IsInt and
      (FPseudo[I].Value.IntValue = V) then
      Exit(FPseudo[I]);
  end;
  CN := CompositeName(V);
  Result := TEnumMember.Create(Self, CN, CN <> '',
    JsonInt(V));
  SetLength(FPseudo, Length(FPseudo) + 1);
  FPseudo[High(FPseudo)] := Result;
end;

function TEnumType.ByValue(const V: TJsonValue): TEnumMember;
var
  IV: Int64;
begin
  if IsFlagKind and (V.Kind = jkNumber) and V.IsInt then
  begin
    IV := V.IntValue;
    if FKind = enkFlag then
    begin
      if IV < 0 then
        raise EEnumValueError.Create(FlagInvalidError(IV));
      if (IV and not AllowedMask) <> 0 then
        raise EEnumValueError.Create(FlagInvalidError(IV));
    end;
    Exit(GetOrMakePseudo(IV));
  end;
  Result := FindCanonicalByValue(V);
  if Result = nil then
    raise EEnumValueError.Create(Format(
      '%s is not a valid %s',
      [PythonReprOf(V), FName]));
end;

function TEnumType.Members: TEnumMemberArray;
begin
  Result := System.Copy(FCanonical);
end;

function TEnumType.MemberNames: TStringArray;
begin
  Result := System.Copy(FAllNames);
end;

function TEnumType.ContainsName(const MemberName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FAllNames) do
    if FAllNames[I] = MemberName then
      Exit(True);
end;

function TEnumType.CheckUnique: Boolean;
var
  Msg: string;
  I: Integer;
begin
  Result := True;
  if Length(FAliases) = 0 then
    Exit;
  Msg := '';
  for I := 0 to High(FAliases) do
  begin
    if I > 0 then
      Msg := Msg + ', ';
    Msg := Msg + FAliases[I] + ' -> ' +
      FAliasTargets[I].Name;
  end;
  raise EEnumValueError.Create(Format(
    'duplicate values found in <enum ''%s''>: %s',
    [FName, Msg]));
end;

function TEnumType.Combine(A, B: TEnumMember): TEnumMember;
var
  V: Int64;
begin
  if not IsFlagKind then
    raise EEnumTypeError.Create(Format(
      '''%s'' members cannot be combined with |',
      [FName]));
  V := A.IntValue or B.IntValue;
  if FKind = enkFlag then
    if (V and not AllowedMask) <> 0 then
      raise EEnumValueError.Create(FlagInvalidError(V));
  Result := GetOrMakePseudo(V);
end;

function TEnumType.FlagParts(M: TEnumMember): TEnumMemberArray;
var
  I: Integer;
  MV: Int64;
begin
  Result := nil;
  if not IsFlagKind then
    Exit;
  for I := 0 to High(FCanonical) do
  begin
    if (FCanonical[I].Value.Kind = jkNumber) and
      FCanonical[I].Value.IsInt then
    begin
      MV := FCanonical[I].Value.IntValue;
      if (MV <> 0) and ((M.IntValue and MV) = MV) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := FCanonical[I];
      end;
    end;
  end;
end;

function TEnumType.FlagContains(Composite,
  Part: TEnumMember): Boolean;
begin
  if not IsFlagKind then
    Exit(False);
  Result := (Part.IntValue <> 0) and
    ((Composite.IntValue and Part.IntValue) = Part.IntValue);
end;

function TEnumMember.ToStr: string;
begin
  case FEnumType.Kind of
    enkInt, enkIntFlag:
      Result := IntToStr(IntValue);
    enkStr:
      Result := StrValue;
    enkFlag:
      begin
        if not FHasName then
        begin
          if IntValue = 0 then
            Result := FEnumType.EnumName + '(0)'
          else
            Result := FEnumType.EnumName + '.' +
              IntToStr(IntValue);
        end
        else
          Result := FEnumType.EnumName + '.' + FName;
      end;
  else
    Result := FEnumType.EnumName + '.' + FName;
  end;
end;

function TEnumMember.ToRepr: string;
var
  VRep: string;
begin
  VRep := PythonReprOf(FValue);
  if (FEnumType.Kind = enkFlag) or
    (FEnumType.Kind = enkIntFlag) then
  begin
    if FHasName then
      Result := '<' + FEnumType.EnumName + '.' + FName +
        ': ' + VRep + '>'
    else
      Result := '<' + FEnumType.EnumName + ': ' + VRep + '>';
  end
  else
    Result := '<' + FEnumType.EnumName + '.' + FName +
      ': ' + VRep + '>';
end;

end.
