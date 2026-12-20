unit Enum;

{ Enum - Pascal port of Python's enum module (subset).

  Translated from CPython 3.12 Lib/enum.py: _EnumDict.__setitem__
  (auto() via _generate_next_value_), _proto_member.__set_name__
  (member creation, aliases, Flag _flag_mask_/_singles_mask_/
  _all_bits_ bookkeeping and the 3.12 rule that only single-bit
  Flag members are listed in _member_names_), EnumType.__new__'s
  choice of _iter_member_by_value_/_iter_member_by_def_,
  Enum.__new__ (lookup by value, then _missing_), Flag._missing_
  (STRICT boundary for Flag, KEEP for IntFlag, pseudo-member
  naming, cached in _value2member_map_), Flag __iter__/
  __contains__/__or__, unique(), and the per-kind str/repr forms.

  Documented gaps and adaptations:
  - There is no metaclass/class-body harvesting: members
    are defined explicitly with Define/DefineAuto (the
    functional API's (name, value) list, one pair per call)
    and looked up with ByName/ByValue. Members are
    TEnumMember objects (aliases return the canonical object).
  - IntEnum/StrEnum members are not Pascal int/string
    subtypes; IntValue/StrValue extract the payload.
  - Values are TJsonValue; int values are Int64 (CPython
    arbitrary precision unsupported).
  - auto() for Enum/IntEnum after a mix of int and str values:
    CPython sorts a copy of the values and, when a comparison
    fails, falls back over the partially sorted list; here the
    fallback scans the values in definition order instead.
    All-int values give max+1 and all-str values give start
    (1), as in CPython. StrEnum auto lowercases ASCII only.
  - The class is never closed: Define may follow lookups.
    A Define whose value matches a cached flag pseudo-member
    replaces that cache entry instead of becoming its alias.
  - Iterating a Flag in definition order (_iter_member_by_def_)
    over a bit with no member, or whose member is a cached
    pseudo-member, raises AttributeError in CPython; here it
    raises EEnumError with the same message.
  - __subclasshook__, mixins, _missing_ overrides, boundary
    overrides (CONFORM/EJECT) and _order_ are not ported. }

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
    FSortOrder: Integer; { -1 for flag pseudo-members }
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
    FOwned: TEnumMemberArray;         { every member object created }
    FMemberNames: TStringArray;       { _member_names_ }
    FMapNames: TStringArray;          { _member_map_ keys }
    FMapMembers: TEnumMemberArray;    { _member_map_ values }
    FValKeys: array of TJsonValue;    { _value2member_map_ keys }
    FValMembers: TEnumMemberArray;    { _value2member_map_ values }
    FLastValues: array of TJsonValue; { _EnumDict._last_values }
    FFlagMask: Int64;
    FSinglesMask: Int64;
    FAllBits: Int64;
    function ValuesEqual(A, B: TJsonValue): Boolean;
    function ValueIndex(const V: TJsonValue): Integer;
    function MapIndex(const MemberName: string): Integer;
    function Own(M: TEnumMember): TEnumMember;
    procedure SetValueEntry(const V: TJsonValue; M: TEnumMember);
    function ClassRepr: string;
    function GenerateNextValue(const MemberName: string): TJsonValue;
    function Missing(const V: TJsonValue): TEnumMember;
    function IterByDef: Boolean;
    function IterMembers(Num: Int64): TEnumMemberArray;
  public
    constructor Create(const AName: string;
      AKind: TEnumKind = enkPlain);
    destructor Destroy; override;
    procedure Define(const MemberName: string;
      const V: TJsonValue);
    procedure DefineAuto(const MemberName: string);
    function ByName(const MemberName: string): TEnumMember;
    function ByValue(const V: TJsonValue): TEnumMember;
    { iteration order (_member_names_) }
    function Members: TEnumMemberArray;
    { __members__ keys, aliases included }
    function MemberNames: TStringArray;
    function ContainsName(const MemberName: string): Boolean;
    function CheckUnique: Boolean;
    function Combine(A, B: TEnumMember): TEnumMember;
    { Flag.__iter__: holds nil where CPython yields None }
    function FlagParts(M: TEnumMember): TEnumMemberArray;
    { Flag.__contains__: Part in Composite }
    function FlagContains(Composite,
      Part: TEnumMember): Boolean;
    function EnumName: string;
    function Kind: TEnumKind;
    function IsFlagKind: Boolean;
  end;

implementation

uses
  StringX;

function BitLength(V: Int64): Integer;
begin
  if V < 0 then
    V := -V;
  Result := 0;
  while V > 0 do
  begin
    Inc(Result);
    V := V shr 1;
  end;
end;

function IsSingleBit(Num: Int64): Boolean;
begin
  if Num = 0 then
    Exit(False);
  Num := Num and (Num - 1);
  Result := Num = 0;
end;

function IsIntValue(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkNumber) and V.IsInt;
end;

{ enum.bin(): binary with a leading sign bit, two's complement
  for negatives, padded with the sign bit to MaxBits digits }
function BinPy(Num: Int64; MaxBits: Integer): string;
var
  Ceiling, X: Int64;
  Digits, Sign: string;
begin
  Ceiling := Int64(1) shl BitLength(Num);
  if Num >= 0 then
    X := Num + Ceiling
  else
    X := (not Num) xor (Ceiling - 1 + Ceiling);
  Digits := '';
  while X > 0 do
  begin
    Digits := Chr(Ord('0') + Integer(X and 1)) + Digits;
    X := X shr 1;
  end;
  if Num >= 0 then
    Digits[1] := '0';
  Sign := '0b' + Digits[1];
  Delete(Digits, 1, 1);
  while Length(Digits) < MaxBits do
    Digits := Sign[3] + Digits;
  Result := Sign + ' ' + Digits;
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
  FSortOrder := -1;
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

function TEnumMember.IsFlagComposite: Boolean;
begin
  Result := FEnumType.IsFlagKind and FHasName and
    (Pos('|', FName) > 0);
end;

function TEnumMember.IntValue: Int64;
begin
  if IsIntValue(FValue) then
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

function TEnumMember.ToStr: string;
begin
  case FEnumType.Kind of
    enkInt, enkIntFlag:
      Result := IntToStr(IntValue);
    enkStr:
      Result := StrValue;
    enkFlag:
      if not FHasName then
        Result := FEnumType.EnumName + '(' +
          PythonReprOf(FValue) + ')'
      else
        Result := FEnumType.EnumName + '.' + FName;
  else
    Result := FEnumType.EnumName + '.' + FName;
  end;
end;

function TEnumMember.ToRepr: string;
begin
  if FEnumType.IsFlagKind and not FHasName then
    Result := '<' + FEnumType.EnumName + ': ' +
      PythonReprOf(FValue) + '>'
  else
    Result := '<' + FEnumType.EnumName + '.' + FName +
      ': ' + PythonReprOf(FValue) + '>';
end;

constructor TEnumType.Create(const AName: string;
  AKind: TEnumKind);
begin
  inherited Create;
  FName := AName;
  FKind := AKind;
  FFlagMask := 0;
  FSinglesMask := 0;
  FAllBits := 0;
end;

destructor TEnumType.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FOwned) do
    FOwned[I].Free;
  inherited Destroy;
end;

function TEnumType.Own(M: TEnumMember): TEnumMember;
begin
  SetLength(FOwned, Length(FOwned) + 1);
  FOwned[High(FOwned)] := M;
  Result := M;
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

function TEnumType.ClassRepr: string;
begin
  if IsFlagKind then
    Result := '<flag ' + PythonReprStr(FName) + '>'
  else
    Result := '<enum ' + PythonReprStr(FName) + '>';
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


function TEnumType.ValueIndex(const V: TJsonValue): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FValKeys) do
    if ValuesEqual(FValKeys[I], V) then
      Exit(I);
  Result := -1;
end;

procedure TEnumType.SetValueEntry(const V: TJsonValue;
  M: TEnumMember);
var
  Idx: Integer;
begin
  Idx := ValueIndex(V);
  if Idx >= 0 then
    FValMembers[Idx] := M
  else
  begin
    SetLength(FValKeys, Length(FValKeys) + 1);
    SetLength(FValMembers, Length(FValMembers) + 1);
    FValKeys[High(FValKeys)] := V;
    FValMembers[High(FValMembers)] := M;
  end;
end;

function TEnumType.MapIndex(const MemberName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FMapNames) do
    if FMapNames[I] = MemberName then
      Exit(I);
  Result := -1;
end;

{ _generate_next_value_(name, 1, len(_member_names), _last_values[:])
  for the kind }
function TEnumType.GenerateNextValue(
  const MemberName: string): TJsonValue;
var
  I: Integer;
  AllInt, AllStr: Boolean;
  MaxV: Int64;
begin
  case FKind of
    enkStr:
      Exit(JsonString(LowerCase(MemberName)));
    enkFlag, enkIntFlag:
      begin
        if Length(FMapNames) = 0 then
          Exit(JsonInt(1));
        MaxV := 0;
        for I := 0 to High(FLastValues) do
        begin
          if not IsIntValue(FLastValues[I]) then
            raise EEnumTypeError.Create('invalid flag value ' +
              PythonReprOf(FLastValues[I]));
          if (I = 0) or (FLastValues[I].IntValue > MaxV) then
            MaxV := FLastValues[I].IntValue;
        end;
        { 2 ** (_high_bit(last_value) + 1) }
        Exit(JsonInt(Int64(1) shl BitLength(MaxV)));
      end;
  end;
  if Length(FLastValues) = 0 then
    Exit(JsonInt(1));
  AllInt := True;
  AllStr := True;
  MaxV := 0;
  for I := 0 to High(FLastValues) do
  begin
    if IsIntValue(FLastValues[I]) then
    begin
      if AllInt and ((I = 0) or (FLastValues[I].IntValue > MaxV)) then
        MaxV := FLastValues[I].IntValue;
      AllStr := False;
    end
    else
    begin
      AllInt := False;
      if FLastValues[I].Kind <> jkString then
        AllStr := False;
    end;
  end;
  { all ints: last + 1 when last is the max; otherwise the
    deprecated fallback walks the sorted copy from the top,
    giving max + 1 as well }
  if AllInt then
    Exit(JsonInt(MaxV + 1));
  { all strs: nothing supports + 1, so start }
  if AllStr then
    Exit(JsonInt(1));
  { mixed (the sort fails): adaptation, see the header }
  for I := High(FLastValues) downto 0 do
    if IsIntValue(FLastValues[I]) then
      Exit(JsonInt(FLastValues[I].IntValue + 1));
  Result := JsonInt(1);
end;

procedure TEnumType.Define(const MemberName: string;
  const V: TJsonValue);
var
  Member, Existing: TEnumMember;
  I, Idx: Integer;
  IV: Int64;
begin
  Idx := MapIndex(MemberName);
  if Idx >= 0 then
    raise EEnumTypeError.Create(PythonReprStr(MemberName) +
      ' already defined as ' + PythonReprOf(FMapMembers[Idx].Value));
  if (MemberName = '') or (MemberName = 'mro') then
    raise EEnumValueError.Create('invalid enum member name(s) ' +
      PythonReprStr(MemberName));
  if (FKind = enkStr) and (V.Kind <> jkString) then
    raise EEnumTypeError.Create(PythonReprOf(V) + ' is not a string');
  SetLength(FLastValues, Length(FLastValues) + 1);
  FLastValues[High(FLastValues)] := V;
  Member := Own(TEnumMember.Create(Self, MemberName, True, V));
  Member.FSortOrder := Length(FMemberNames);
  if IsFlagKind and IsIntValue(V) then
  begin
    IV := V.IntValue;
    FFlagMask := FFlagMask or IV;
    if IsSingleBit(IV) then
      FSinglesMask := FSinglesMask or IV;
    FAllBits := (Int64(1) shl BitLength(FFlagMask)) - 1;
  end;
  { an earlier member with the same value makes this an alias }
  Existing := nil;
  for I := 0 to High(FMapMembers) do
    if ValuesEqual(FMapMembers[I].Value, V) then
    begin
      Existing := FMapMembers[I];
      Break;
    end;
  if Existing <> nil then
    Member := Existing
  else if (not IsFlagKind) or
    (IsIntValue(V) and IsSingleBit(V.IntValue)) then
  begin
    SetLength(FMemberNames, Length(FMemberNames) + 1);
    FMemberNames[High(FMemberNames)] := MemberName;
  end;
  SetLength(FMapNames, Length(FMapNames) + 1);
  SetLength(FMapMembers, Length(FMapMembers) + 1);
  FMapNames[High(FMapNames)] := MemberName;
  FMapMembers[High(FMapMembers)] := Member;
  { _value2member_map_.setdefault(value, member); a cached
    pseudo-member is replaced (adaptation, see the header) }
  Idx := ValueIndex(V);
  if (Idx < 0) or (FValMembers[Idx].FSortOrder < 0) then
    SetValueEntry(V, Member);
end;

procedure TEnumType.DefineAuto(const MemberName: string);
var
  Idx: Integer;
begin
  Idx := MapIndex(MemberName);
  if Idx >= 0 then
    raise EEnumTypeError.Create(PythonReprStr(MemberName) +
      ' already defined as ' + PythonReprOf(FMapMembers[Idx].Value));
  Define(MemberName, GenerateNextValue(MemberName));
end;

function TEnumType.ByName(const MemberName: string): TEnumMember;
var
  Idx: Integer;
begin
  Idx := MapIndex(MemberName);
  if Idx < 0 then
    raise EEnumKeyError.Create(PythonReprStr(MemberName));
  Result := FMapMembers[Idx];
end;

{ EnumType.__new__: member_list != sorted(member_list) selects
  _iter_member_by_def_ }
function TEnumType.IterByDef: Boolean;
var
  I: Integer;
  Prev, Cur: Int64;
begin
  Result := False;
  Prev := 0;
  for I := 0 to High(FMemberNames) do
  begin
    Cur := ByName(FMemberNames[I]).IntValue;
    if (I > 0) and (Cur < Prev) then
      Exit(True);
    Prev := Cur;
  end;
end;

{ _iter_member_(value) }
function TEnumType.IterMembers(Num: Int64): TEnumMemberArray;
var
  B: Int64;
  Idx, I, J: Integer;
  T: TEnumMember;
begin
  Result := nil;
  { _iter_member_by_value_: _iter_bits_lsb(value & _flag_mask_) }
  Num := Num and FFlagMask;
  while Num <> 0 do
  begin
    B := Num and ((not Num) + 1);
    SetLength(Result, Length(Result) + 1);
    Idx := ValueIndex(JsonInt(B));
    if Idx >= 0 then
      Result[High(Result)] := FValMembers[Idx]
    else
      Result[High(Result)] := nil;
    Num := Num xor B;
  end;
  if not IterByDef then
    Exit;
  { _iter_member_by_def_: sorted(..., key=_sort_order_) }
  for I := 0 to High(Result) do
  begin
    if Result[I] = nil then
      raise EEnumError.Create(
        '''NoneType'' object has no attribute ''_sort_order_''');
    if Result[I].FSortOrder < 0 then
      raise EEnumError.Create(PythonReprStr(FName) +
        ' object has no attribute ''_sort_order_''');
  end;
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J].FSortOrder > T.FSortOrder) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

{ Flag._missing_ (boundary STRICT for Flag, KEEP for IntFlag) }
function TEnumType.Missing(const V: TJsonValue): TEnumMember;
var
  Value, NegValue, Unknown, Aliases, MemberValue,
    Combined: Int64;
  MaxBits, I, J, Idx: Integer;
  HasNeg, Named, Seen: Boolean;
  Found, Parts: TEnumMemberArray;
  PName: string;
  PM: TEnumMember;
begin
  if not IsIntValue(V) then
    raise EEnumValueError.Create(PythonReprOf(V) +
      ' is not a valid ' + FName);
  Value := V.IntValue;
  HasNeg := False;
  NegValue := 0;
  if (not ((not FAllBits <= Value) and (Value <= FAllBits))) or
    ((Value and (FAllBits xor FFlagMask)) <> 0) then
  begin
    if FKind = enkFlag then
    begin
      MaxBits := BitLength(Value);
      if BitLength(FFlagMask) > MaxBits then
        MaxBits := BitLength(FFlagMask);
      raise EEnumValueError.Create(ClassRepr + ' invalid value ' +
        IntToStr(Value) + #10 +
        '    given ' + BinPy(Value, MaxBits) + #10 +
        '  allowed ' + BinPy(FFlagMask, MaxBits));
    end
    else if Value < 0 then
    begin
      { max(all_bits+1, 2**(value.bit_length())) + value }
      if FAllBits + 1 > (Int64(1) shl BitLength(Value)) then
        Value := FAllBits + 1 + Value
      else
        Value := (Int64(1) shl BitLength(Value)) + Value;
    end;
  end;
  if Value < 0 then
  begin
    HasNeg := True;
    NegValue := Value;
    Value := FAllBits + 1 + Value;
  end;
  Unknown := Value and not FFlagMask;
  Aliases := Value and not FSinglesMask;
  MemberValue := Value and FSinglesMask;
  if (Unknown <> 0) and (FKind <> enkIntFlag) then
    raise EEnumValueError.Create(FName + '(' + IntToStr(Value) +
      ') -->  unknown values ' + IntToStr(Unknown) +
      ' [' + BinPy(Unknown, 0) + ']');
  PName := '';
  Named := False;
  if (MemberValue <> 0) or (Aliases <> 0) then
  begin
    Found := nil;
    Combined := 0;
    Parts := IterMembers(MemberValue);
    for I := 0 to High(Parts) do
    begin
      if Parts[I] = nil then
        raise EEnumError.Create(
          '''NoneType'' object has no attribute ''_value_''');
      SetLength(Found, Length(Found) + 1);
      Found[High(Found)] := Parts[I];
      Combined := Combined or Parts[I].IntValue;
    end;
    if Aliases <> 0 then
    begin
      Value := MemberValue or Aliases;
      for I := 0 to High(FMapMembers) do
      begin
        PM := FMapMembers[I];
        Seen := False;
        for J := 0 to High(Found) do
          if Found[J] = PM then
            Seen := True;
        if (not Seen) and (PM.IntValue <> 0) and
          ((PM.IntValue and Value) = PM.IntValue) then
        begin
          SetLength(Found, Length(Found) + 1);
          Found[High(Found)] := PM;
          Combined := Combined or PM.IntValue;
        end;
      end;
    end;
    Unknown := Value xor Combined;
    for I := 0 to High(Found) do
    begin
      if I > 0 then
        PName := PName + '|';
      PName := PName + Found[I].Name;
    end;
    Named := Combined <> 0;
    if Named and (Unknown <> 0) then
    begin
      if FKind = enkFlag then
        raise EEnumValueError.Create(ClassRepr +
          ': no members with value ' + IntToStr(Unknown));
      PName := PName + '|' + IntToStr(Unknown);
    end;
  end;
  if not Named then
    PName := '';
  { _value2member_map_.setdefault(value, pseudo_member) }
  Idx := ValueIndex(JsonInt(Value));
  if Idx >= 0 then
    Result := FValMembers[Idx]
  else
  begin
    Result := Own(TEnumMember.Create(Self, PName, Named,
      JsonInt(Value)));
    SetValueEntry(JsonInt(Value), Result);
  end;
  if HasNeg then
    SetValueEntry(JsonInt(NegValue), Result);
end;

{ EnumType.__call__ -> Enum.__new__ }
function TEnumType.ByValue(const V: TJsonValue): TEnumMember;
var
  Idx: Integer;
begin
  Idx := ValueIndex(V);
  if Idx >= 0 then
    Exit(FValMembers[Idx]);
  if Length(FMapNames) = 0 then
    raise EEnumTypeError.Create(ClassRepr + ' has no members defined');
  if IsFlagKind then
    Exit(Missing(V));
  raise EEnumValueError.Create(PythonReprOf(V) +
    ' is not a valid ' + FName);
end;

function TEnumType.Members: TEnumMemberArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FMemberNames));
  for I := 0 to High(FMemberNames) do
    Result[I] := ByName(FMemberNames[I]);
end;

function TEnumType.MemberNames: TStringArray;
begin
  Result := System.Copy(FMapNames);
end;

function TEnumType.ContainsName(const MemberName: string): Boolean;
begin
  Result := MapIndex(MemberName) >= 0;
end;

{ unique() }
function TEnumType.CheckUnique: Boolean;
var
  Msg: string;
  I: Integer;
begin
  Result := True;
  Msg := '';
  for I := 0 to High(FMapNames) do
    if FMapNames[I] <> FMapMembers[I].Name then
    begin
      if Msg <> '' then
        Msg := Msg + ', ';
      Msg := Msg + FMapNames[I] + ' -> ' + FMapMembers[I].Name;
    end;
  if Msg <> '' then
    raise EEnumValueError.Create('duplicate values found in ' +
      ClassRepr + ': ' + Msg);
end;

{ Flag.__or__ }
function TEnumType.Combine(A, B: TEnumMember): TEnumMember;
begin
  if not IsFlagKind then
    raise EEnumTypeError.Create(Format(
      '''%s'' members cannot be combined with |',
      [FName]));
  Result := ByValue(JsonInt(A.IntValue or B.IntValue));
end;

{ Flag.__iter__ }
function TEnumType.FlagParts(M: TEnumMember): TEnumMemberArray;
begin
  Result := nil;
  if IsFlagKind then
    Result := IterMembers(M.IntValue);
end;

{ Flag.__contains__ }
function TEnumType.FlagContains(Composite,
  Part: TEnumMember): Boolean;
begin
  if not IsFlagKind then
    Exit(False);
  Result := (Part.IntValue and Composite.IntValue) = Part.IntValue;
end;

end.
