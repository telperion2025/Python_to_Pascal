unit Enum;

{ Enum - Pascal port of Python's enum module.

  Translated from CPython 3.12 Lib/enum.py: _EnumDict.__setitem__
  (which names are members, auto() via _generate_next_value_),
  _proto_member.__set_name__ (member creation, aliases, Flag
  _flag_mask_/_singles_mask_/_all_bits_ bookkeeping and the 3.12 rule
  that only single-bit Flag members are listed in _member_names_),
  EnumType.__new__'s choice of _iter_member_by_value_ or
  _iter_member_by_def_ and its check of _order_, the functional API,
  Enum.__new__ (lookup by value, then _missing_), Flag._missing_ with
  the boundaries STRICT, CONFORM, EJECT and KEEP, Flag's |, &, ^, ~,
  len(), in, iteration and truth, unique(), verify(), global_enum(),
  show_flag_values(), enum.bin(), and the per-kind str, repr and format
  forms.

  How it is used here:
  - Python reads the members out of a class body. Here Define,
    DefineAuto and DefineNames add them, and ByName and ByValue find
    them. Members are TEnumMember objects that belong to their
    TEnumType; an alias gives the object of the first name.
  - A name that would not make a member in a class body makes none
    here: Define ignores __dunder__ and _Class__private names, and
    refuses other _sunder_ names as Python does.
  - _missing_ and _generate_next_value_ are the virtual methods Missing
    and GenerateNextValue of a descendant of TEnumType.
  - An enum with a data type (class E(int, Enum)) is made by
    CreateMixed; the kinds enkInt, enkStr and enkIntFlag are IntEnum,
    StrEnum and IntFlag. Values are turned into the data type by
    Python's int(), str() or float(). The members are no Pascal numbers
    or strings: IntValue, BigValue and StrValue give the payload.
  - Where Python answers with a plain int instead of a member (a value
    that the boundary EJECT gives back, or an operator on IntEnum
    members), EEnumPlainValue is raised, and its Value is that number.
    ByValueOrPlain gives both without an exception.
  - Values are TJsonValue: None, bool, int of any size, float, str,
    list and dict. A tuple is a list, and is not taken apart into
    arguments for __new__ and __init__; a program keeps the attributes
    of its members itself, in an array that SortOrder indexes, say.
  - The class is never closed: Define may follow lookups. A Define
    whose value matches a cached flag pseudo-member replaces that cache
    entry instead of becoming its alias.
  - auto() after values that cannot be compared walks the partly
    sorted list, as CPython does, for up to 63 values; for more, the
    order in which CPython leaves the list may differ. No
    DeprecationWarning is given.
  - StrEnum's auto() makes lower case letters of any alphabet.
  - AttributeErrors that CPython runs into with flags without a member
    for a bit are EEnumError with the same message.
  - Without a counterpart: the attributes of Python classes (dir(),
    __signature__, the property, member and nonmember decorators,
    _ignore_), pickling, and _simple_enum. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, BigNum;

type
  EEnumError = class(Exception);
  EEnumValueError = class(EEnumError);
  EEnumKeyError = class(EEnumError);
  EEnumTypeError = class(EEnumError);
  EEnumOverflowError = class(EEnumError);

  { the answer is a plain number and no member }
  EEnumPlainValue = class(EEnumError)
  private
    FValue: TJsonValue;
  public
    constructor Create(const AValue: TJsonValue);
    property Value: TJsonValue read FValue;
  end;

  TEnumKind = (enkPlain, enkInt, enkStr, enkFlag, enkIntFlag);

  { the class that an enum is mixed with; edObject is none }
  TEnumDataType = (edObject, edInt, edStr, edFloat);

  { FlagBoundary: what happens to bits that no flag has. An error, they
    are left out, a plain number is the answer, or they are kept }
  TFlagBoundary = (fbStrict, fbConform, fbEject, fbKeep);

  { EnumCheck, for Verify }
  TEnumCheck = (ecContinuous, ecNamedFlags, ecUnique);

  TEnumValueArray = array of TJsonValue;
  TStringArray = Json.TStringArray;

  TEnumType = class;
  TEnumMember = class;
  TEnumMemberArray = array of TEnumMember;

  TEnumMember = class
  private
    FName: string;
    FHasName: Boolean;
    FValue: TJsonValue;
    FEnumType: TEnumType;
    FSortOrder: Integer;    { -1 for flag pseudo-members }
    FInverted: TEnumMember; { ~ of this one, once it was asked for }
    function BitOp(Op: Char; Other: TEnumMember;
      const Plain: TJsonValue): TEnumMember;
  public
    constructor Create(AType: TEnumType;
      const AName: string; HasName: Boolean;
      const AValue: TJsonValue);
    function Name: string;
    { False for a flag value without a name, where Python has None }
    function HasName: Boolean;
    function Value: TJsonValue;
    { the value as a number; an error if it does not fit }
    function IntValue: Int64;
    function BigValue: TBigNum;
    function StrValue: string;
    function EnumType: TEnumType;
    { _sort_order_: the place among the members, or -1 }
    function SortOrder: Integer;
    function ToStr: string;
    function ToRepr: string;
    { format(member, spec) }
    function ToFormat(const Spec: string): string;
    function IsFlagComposite: Boolean;

    { Flag: |, & and ^ with another member, or with a plain value if the
      flag is mixed with int }
    function BitOr(Other: TEnumMember): TEnumMember; overload;
    function BitOr(const Plain: TJsonValue): TEnumMember; overload;
    function BitAnd(Other: TEnumMember): TEnumMember; overload;
    function BitAnd(const Plain: TJsonValue): TEnumMember; overload;
    function BitXor(Other: TEnumMember): TEnumMember; overload;
    function BitXor(const Plain: TJsonValue): TEnumMember; overload;
    { ~ }
    function Invert: TEnumMember;
    { Flag.__iter__: holds nil where CPython yields None }
    function Parts: TEnumMemberArray;
    { Part in Self }
    function Contains(Part: TEnumMember): Boolean;
    { len(): the number of bits }
    function BitCount: Integer;
    { bool() }
    function Truth: Boolean;
  end;

  TEnumType = class
  private
    FName: string;
    FKind: TEnumKind;
    FDataType: TEnumDataType;
    FBoundary: TFlagBoundary;
    FOwned: TEnumMemberArray;         { every member object created }
    FMemberNames: TStringArray;       { _member_names_ }
    FMapNames: TStringArray;          { _member_map_ keys }
    FMapMembers: TEnumMemberArray;    { _member_map_ values }
    FValKeys: TEnumValueArray;        { _value2member_map_ keys }
    FValMembers: TEnumMemberArray;    { _value2member_map_ values }
    FLastValues: TEnumValueArray;     { _EnumDict._last_values }
    FFlagMask: TBigNum;
    FSinglesMask: TBigNum;
    FAllBits: TBigNum;
    FGlobalModule: string;            { set by GlobalEnum }
    FGlobalRepr, FGlobalStr: Boolean;
    function ValueIndex(const V: TJsonValue): Integer;
    function MapIndex(const MemberName: string): Integer;
    function Own(M: TEnumMember): TEnumMember;
    procedure SetValueEntry(const V: TJsonValue; M: TEnumMember);
    function ClassRepr: string;
    function IsMemberName(const MemberName: string): Boolean;
    procedure CheckNewName(const MemberName: string);
    function ToDataType(const V: TJsonValue): TJsonValue;
    function IterByDef: Boolean;
    function IterMembers(Num: TBigNum): TEnumMemberArray;
    function FlagMissing(const V: TJsonValue): TEnumMember;
    function AliasDetails: string;
    procedure VerifyContinuous;
    procedure VerifyNamedFlags;
  public
    { an enum of one of Python's own classes; a Flag has the boundary
      fbStrict and an IntFlag fbKeep unless another one is given }
    constructor Create(const AName: string;
      AKind: TEnumKind = enkPlain); overload;
    constructor Create(const AName: string; AKind: TEnumKind;
      ABoundary: TFlagBoundary); overload;
    { class AName(DataType, Enum) or class AName(DataType, Flag). Unlike
      IntEnum and the like, str() of its members is Type.MEMBER }
    constructor CreateMixed(const AName: string;
      ADataType: TEnumDataType; IsFlag: Boolean = False;
      ABoundary: TFlagBoundary = fbStrict);
    destructor Destroy; override;

    procedure Define(const MemberName: string;
      const V: TJsonValue);
    { MemberName = auto() }
    procedure DefineAuto(const MemberName: string);
    { the functional API, Enum(name, 'RED GREEN BLUE', start=1): names
      divided by blanks or commas, or an array of them }
    procedure DefineNames(const Names: string;
      Start: Int64 = 1); overload;
    procedure DefineNames(const Names: array of string;
      Start: Int64 = 1); overload;
    { _generate_next_value_: the value of auto() for a new member. Defined
      is the number of names so far, and LastValues has their values }
    function GenerateNextValue(const MemberName: string;
      const Start: TJsonValue; Defined: Integer;
      const LastValues: TEnumValueArray): TJsonValue; virtual;
    { _missing_: the member for a value that no member has. nil, Python's
      None, leads to the usual error. The one of a Flag makes the member
      for a mix of flags }
    function Missing(const V: TJsonValue): TEnumMember; virtual;

    function ByName(const MemberName: string): TEnumMember;
    function ByValue(const V: TJsonValue): TEnumMember;
    { the same, but nil for a plain number, which is then in Plain }
    function ByValueOrPlain(const V: TJsonValue;
      out Plain: TJsonValue): TEnumMember;
    { V in the enum: is it the value of a member or a mix of flags? }
    function ContainsValue(const V: TJsonValue): Boolean;
    { iteration order (_member_names_) }
    function Members: TEnumMemberArray;
    { len(): the number of members without aliases }
    function Count: Integer;
    { __members__ keys, aliases included }
    function MemberNames: TStringArray;
    function ContainsName(const MemberName: string): Boolean;

    { unique(): True, or an error that names the aliases }
    function CheckUnique: Boolean;
    { verify(): nothing, or an error for the first check that fails }
    procedure Verify(const Checks: array of TEnumCheck);
    { _order_ = Order in the class body: an error if the members stand in
      another order }
    procedure CheckOrder(const Order: string);
    { global_enum(): repr() shows the last part of the module's name in
      place of the class, and str() only the name; str() of IntEnum and
      the like changes only with UpdateStr }
    procedure GlobalEnum(const ModuleName: string;
      UpdateStr: Boolean = False);

    { Flag.__or__ of the first member }
    function Combine(A, B: TEnumMember): TEnumMember;
    { TEnumMember.Parts and Contains }
    function FlagParts(M: TEnumMember): TEnumMemberArray;
    function FlagContains(Composite,
      Part: TEnumMember): Boolean;

    function EnumName: string;
    function Kind: TEnumKind;
    function DataType: TEnumDataType;
    function Boundary: TFlagBoundary;
    function IsFlagKind: Boolean;
    { _flag_mask_: the bits of all flags together }
    function FlagMask: TBigNum;
  end;

{ show_flag_values(): the single bits of a number, the lowest first }
function ShowFlagValues(const V: TJsonValue): TEnumValueArray;

{ enum.bin(): binary with a leading sign bit, two's complement for
  negatives, padded with the sign bit to MaxBits digits }
function EnumBin(const Num: TBigNum; MaxBits: Integer = 0): string;

implementation

uses
  Math, StringX, HtmlParser;

{ ---- values ---- }

{ Python's int, and bool, which is one }
function IsIntValue(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or
    ((V.Kind = jkNumber) and (V.IsInt or (V.IntText <> '')));
end;

function BigOf(const V: TJsonValue): TBigNum;
begin
  if V.Kind = jkBool then
    Result := BigNum.BigFromInt64(Ord(V.BoolValue))
  else if V.IsInt then
    Result := BigNum.BigFromInt64(V.IntValue)
  else
    Result := BigNum.BigFromString(V.IntText);
end;

function JsonOf(const B: TBigNum): TJsonValue;
begin
  Result := Json.JsonBigInt(BigNum.BigToString(B));
end;

{ 2 to the power of N }
function PowerOfTwo(N: Integer): TBigNum;
begin
  Result := BigNum.BigShl(BigNum.BigFromInt64(1), N);
end;

{ A < B }
function Below(const A, B: TBigNum): Boolean;
begin
  Result := BigNum.BigCompare(A, B) < 0;
end;

function PyTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkString: Result := 'str';
    jkArray: Result := 'list';
    jkObject: Result := 'dict';
  else
    if IsIntValue(V) then
      Result := 'int'
    else
      Result := 'float';
  end;
end;

{ -1, 0 or 1 for two numbers of any kind; 2 if one of them is not a
  number (NaN). An int and a float are compared exactly }
function CompareNumbers(const A, B: TJsonValue): Integer;
var
  F: Double;
begin
  if IsIntValue(A) and IsIntValue(B) then
    Exit(BigNum.BigCompare(BigOf(A), BigOf(B)));
  if IsIntValue(B) then
  begin
    { the other way round, the int first }
    Result := CompareNumbers(B, A);
    if Result <> 2 then
      Result := -Result;
    Exit;
  end;
  if Math.IsNan(B.NumberValue) then
    Exit(2);
  F := B.NumberValue;
  if not IsIntValue(A) then
  begin
    if Math.IsNan(A.NumberValue) then
      Exit(2);
    Exit(Ord(A.NumberValue > F) - Ord(A.NumberValue < F));
  end;
  if Math.IsInfinite(F) then
    Exit(1 - 2 * Ord(F > 0));
  { first with the whole part, and then the fraction decides }
  Result := BigNum.BigCompare(BigOf(A),
    BigNum.BigFromDoubleExact(System.Int(F)));
  if Result = 0 then
    Result := Ord(Frac(F) < 0) - Ord(Frac(F) > 0);
end;

{ A == B in Python }
function ValuesEqual(const A, B: TJsonValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if (A.Kind in [jkBool, jkNumber]) and (B.Kind in [jkBool, jkNumber]) then
    Exit(CompareNumbers(A, B) = 0);
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not ValuesEqual(A.Items[I], B.Items[I]) then
            Exit(False);
      end;
    jkObject:
      begin
        { the order of the keys does not count }
        if Length(A.Keys) <> Length(B.Keys) then
          Exit(False);
        for I := 0 to High(A.Keys) do
        begin
          Found := False;
          for J := 0 to High(B.Keys) do
            if A.Keys[I] = B.Keys[J] then
              Found := ValuesEqual(A.Values[I], B.Values[J]);
          if not Found then
            Exit(False);
        end;
      end;
  end;
end;

{ A < B in Python. Op is the sign for the message: with ">" it was B > A
  that Python was asked for }
function ValueLess(const A, B: TJsonValue; const Op: string): Boolean;
var
  I: Integer;
  First, Second: string;
begin
  if (A.Kind in [jkBool, jkNumber]) and (B.Kind in [jkBool, jkNumber]) then
    Exit(CompareNumbers(A, B) = -1);
  if (A.Kind = jkString) and (B.Kind = jkString) then
    { UTF-8 has the order of the code points }
    Exit(A.StringValue < B.StringValue);
  if (A.Kind = jkArray) and (B.Kind = jkArray) then
  begin
    { the first difference decides }
    for I := 0 to Min(High(A.Items), High(B.Items)) do
      if not ValuesEqual(A.Items[I], B.Items[I]) then
        Exit(ValueLess(A.Items[I], B.Items[I], Op));
    Exit(Length(A.Items) < Length(B.Items));
  end;
  First := PyTypeName(A);
  Second := PyTypeName(B);
  if Op = '>' then
  begin
    First := Second;
    Second := PyTypeName(A);
  end;
  { DOWNPORT: raise -> error code }
  raise EEnumTypeError.CreateFmt('''%s'' not supported between ' +
    'instances of ''%s'' and ''%s''', [Op, First, Second]);
end;

{ V + 1; False where Python has no such sum }
function PlusOne(const V: TJsonValue; out Sum: TJsonValue): Boolean;
begin
  Sum := Json.JsonNull;
  Result := V.Kind in [jkBool, jkNumber];
  if not Result then
    Exit;
  if IsIntValue(V) then
    Sum := JsonOf(BigNum.BigAdd(BigOf(V), BigNum.BigFromInt64(1)))
  else
    Sum := Json.JsonNumber(V.NumberValue + 1.0);
end;

{ list.sort() for up to 63 values: count_run and binarysort of
  Objects/listobject.c. If two values cannot be compared, the error comes
  while the list is partly sorted, and it stays so }
procedure SortValues(Values: TEnumValueArray);
var
  N, Run, I, P, Left, Right: Integer;
  Falling: Boolean;
  Pivot: TJsonValue;
begin
  N := Length(Values);
  if N < 2 then
    Exit;
  { the part at the start that is in order already }
  Run := 2;
  Falling := ValueLess(Values[1], Values[0], '<');
  while (Run < N) and
    (ValueLess(Values[Run], Values[Run - 1], '<') = Falling) do
    Inc(Run);
  if Falling then
    for I := 0 to Run div 2 - 1 do
    begin
      Pivot := Values[I];
      Values[I] := Values[Run - 1 - I];
      Values[Run - 1 - I] := Pivot;
    end;
  { each other value goes to its place among those before it }
  for I := Run to N - 1 do
  begin
    Pivot := Values[I];
    Left := 0;
    Right := I;
    repeat
      P := Left + (Right - Left) shr 1;
      if ValueLess(Pivot, Values[P], '<') then
        Right := P
      else
        Left := P + 1;
    until Left >= Right;
    for P := I downto Left + 1 do
      Values[P] := Values[P - 1];
    Values[Left] := Pivot;
  end;
end;

{ ---- int() and float() ---- }

{ int(V) }
function PyInt(const V: TJsonValue): TJsonValue;
var
  B: TBigNum;
begin
  if IsIntValue(V) then
    Exit(JsonOf(BigOf(V)));
  case V.Kind of
    jkNumber:
      begin
        if Math.IsNan(V.NumberValue) then
          { DOWNPORT: raise -> error code }
          raise EEnumValueError.Create(
            'cannot convert float NaN to integer');
        if Math.IsInfinite(V.NumberValue) then
          { DOWNPORT: raise -> error code }
          raise EEnumOverflowError.Create(
            'cannot convert float infinity to integer');
        Result := JsonOf(BigNum.BigFromDoubleExact(
          System.Int(V.NumberValue)));
      end;
    jkString:
      begin
        try
          B := BigNum.BigFromString(SysUtils.Trim(V.StringValue));
        except
          on EBigNumError do
            { DOWNPORT: raise -> error code }
            raise EEnumValueError.Create('invalid literal for int() ' +
              'with base 10: ' + StringX.PythonReprStr(V.StringValue));
        end;
        Result := JsonOf(B);
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('int() argument must be a string, a ' +
      'bytes-like object or a real number, not ''%s''', [PyTypeName(V)]);
  end;
end;

{ the float that a text holds, by the rules of float() }
function TextToFloat(const Text: string; out F: Double): Boolean;
var
  S, Digits: string;
  I, Count: Integer;

  { digits with single underscores between them }
  procedure TakeDigits;
  begin
    Count := 0;
    while I <= Length(S) do
    begin
      if S[I] in ['0'..'9'] then
      begin
        Digits := Digits + S[I];
        Inc(Count);
      end
      else if not ((S[I] = '_') and (Count > 0) and
        (S[I - 1] <> '_') and (I < Length(S)) and
        (S[I + 1] in ['0'..'9'])) then
        Exit;
      Inc(I);
    end;
  end;

var
  Whole: Integer;
begin
  Result := False;
  F := 0;
  S := SysUtils.LowerCase(SysUtils.Trim(Text));
  Digits := '';
  I := 1;
  if (S <> '') and (S[1] in ['+', '-']) then
  begin
    if S[1] = '-' then
      Digits := '-';
    Inc(I);
  end;
  { the names of the special values }
  case System.Copy(S, I, Length(S)) of
    'inf', 'infinity':
      begin
        F := Math.Infinity;
        if Digits = '-' then
          F := Math.NegInfinity;
        Exit(True);
      end;
    'nan':
      begin
        F := Math.NaN;
        Exit(True);
      end;
  end;
  TakeDigits;
  Whole := Count;
  if Whole = 0 then
    Digits := Digits + '0';
  if (I <= Length(S)) and (S[I] = '.') then
  begin
    Inc(I);
    Digits := Digits + '.';
    TakeDigits;
    if Count = 0 then
      Digits := Digits + '0';
    Inc(Whole, Count);
  end;
  { at least one digit has to be there }
  if Whole = 0 then
    Exit;
  if (I <= Length(S)) and (S[I] = 'e') then
  begin
    Inc(I);
    Digits := Digits + 'e';
    if (I <= Length(S)) and (S[I] in ['+', '-']) then
    begin
      Digits := Digits + S[I];
      Inc(I);
    end;
    TakeDigits;
    if Count = 0 then
      Exit;
  end;
  if I <= Length(S) then
    Exit;
  F := Json.PythonFloatParse(Digits);
  Result := True;
end;

{ float(V) }
function PyFloat(const V: TJsonValue): TJsonValue;
var
  F: Double;
begin
  if IsIntValue(V) then
  begin
    F := BigNum.BigToDouble(BigOf(V));
    if Math.IsInfinite(F) then
      { DOWNPORT: raise -> error code }
      raise EEnumOverflowError.Create(
        'int too large to convert to float');
    Exit(Json.JsonNumber(F));
  end;
  case V.Kind of
    jkNumber: Result := V;
    jkString:
      begin
        if not TextToFloat(V.StringValue, F) then
          { DOWNPORT: raise -> error code }
          raise EEnumValueError.Create('could not convert string to ' +
            'float: ' + StringX.PythonReprStr(V.StringValue));
        Result := Json.JsonNumber(F);
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('float() argument must be a string ' +
      'or a real number, not ''%s''', [PyTypeName(V)]);
  end;
end;

{ ---- bits ---- }

function IsSingleBit(const Num: TBigNum): Boolean;
begin
  { 0 has no bit at all }
  if BigNum.BigIsZero(Num) then
    Exit(False);
  { takes away the lowest bit }
  Result := BigNum.BigIsZero(BigNum.BigAnd(Num,
    BigNum.BigSub(Num, BigNum.BigFromInt64(1))));
end;

{ _iter_bits_lsb: the bits of a number, the lowest first }
function BitsOf(Num: TBigNum): TEnumValueArray;
var
  B: TBigNum;
begin
  Result := nil;
  if BigNum.BigSign(Num) < 0 then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create(BigNum.BigToString(Num) +
      ' is not a positive integer');
  while not BigNum.BigIsZero(Num) do
  begin
    { the lowest bit that is set }
    B := BigNum.BigAnd(Num, BigNum.BigNeg(Num));
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := JsonOf(B);
    Num := BigNum.BigXor(Num, B);
  end;
end;

{ the error that Python gives for "A & B" of anything but ints }
procedure CheckInts(const Op: string; const A, B: TJsonValue);
begin
  if not (IsIntValue(A) and IsIntValue(B)) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('unsupported operand type(s) for ' +
      '%s: ''%s'' and ''%s''', [Op, PyTypeName(A), PyTypeName(B)]);
end;

{ an int, or the error that Python gives for "V & 1" and the like }
function NeedInt(const V: TJsonValue; const Op: string): TBigNum;
begin
  CheckInts(Op, V, Json.JsonInt(0));
  Result := BigOf(V);
end;

function ShowFlagValues(const V: TJsonValue): TEnumValueArray;
begin
  if not IsIntValue(V) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('''<'' not supported between ' +
      'instances of ''%s'' and ''int''', [PyTypeName(V)]);
  Result := BitsOf(BigOf(V));
end;

function EnumBin(const Num: TBigNum; MaxBits: Integer): string;
var
  Ceiling, X: TBigNum;
  Digits: string;
begin
  { one bit above the highest one of the number }
  Ceiling := PowerOfTwo(BigNum.BigBitLength(Num));
  if BigNum.BigSign(Num) >= 0 then
    X := BigNum.BigAdd(Num, Ceiling)
  else
    { the bits below the sign, without the sign itself }
    X := BigNum.BigXor(BigNum.BigNot(Num), BigNum.BigAdd(
      BigNum.BigSub(Ceiling, BigNum.BigFromInt64(1)), Ceiling));
  Digits := BigNum.BigToStringBase(X, 2);
  { the leading 1 only held the zeros in place }
  if BigNum.BigSign(Num) >= 0 then
    Digits[1] := '0';
  Result := '0b' + Digits[1] + ' ';
  { fill up with the sign, which stands apart }
  if Length(Digits) - 1 < MaxBits then
    Result := Result + System.StringOfChar(Digits[1],
      MaxBits - Length(Digits) + 1);
  Result := Result + System.Copy(Digits, 2, Length(Digits));
end;

{ ---- names ---- }

{ __dunder__ }
function IsDunder(const S: string): Boolean;
var
  N: Integer;
begin
  N := Length(S);
  Result := (N > 4) and (System.Copy(S, 1, 2) = '__') and
    (System.Copy(S, N - 1, 2) = '__') and (S[3] <> '_') and
    (S[N - 2] <> '_');
end;

{ _sunder_ }
function IsSunder(const S: string): Boolean;
var
  N: Integer;
begin
  N := Length(S);
  Result := (N > 2) and (S[1] = '_') and (S[N] = '_') and
    (S[2] <> '_') and (S[N - 1] <> '_');
end;

{ what Python makes of __name in the body of a class }
function IsPrivate(const ClassName, S: string): Boolean;
var
  Pattern: string;
  N: Integer;
begin
  Pattern := '_' + ClassName + '__';
  N := Length(S);
  Result := (N > Length(Pattern)) and
    (System.Copy(S, 1, Length(Pattern)) = Pattern) and
    ((S[N] <> '_') or (S[N - 1] <> '_'));
end;

{ names.replace(',', ' ').split() }
function SplitNames(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 0;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] in [',', ' ', #9..#13, #28..#31]) then
    begin
      if Start > 0 then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := System.Copy(S, Start, I - Start);
      end;
      Start := 0;
    end
    else if Start = 0 then
      Start := I;
end;

{ repr() of a list of names }
function NamesRepr(const Names: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(Names[I]);
  end;
  Result := Result + ']';
end;

{ S[:Count] of a UTF-8 text }
function FirstLetters(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    { a letter begins with any byte but one of $80 to $BF }
    if (Ord(S[I]) and $C0) <> $80 then
    begin
      if Count = 0 then
        Exit(System.Copy(S, 1, I - 1));
      Dec(Count);
    end;
  Result := S;
end;

{ ---- EEnumPlainValue ---- }

constructor EEnumPlainValue.Create(const AValue: TJsonValue);
begin
  inherited Create('the result is the plain value ' +
    StringX.PythonReprOf(AValue) + ', not a member');
  FValue := AValue;
end;

{ ---- TEnumMember ---- }

constructor TEnumMember.Create(AType: TEnumType;
  const AName: string; HasName: Boolean;
  const AValue: TJsonValue);
begin
  inherited Create;
  FEnumType := AType;
  FName := AName;
  FHasName := HasName;
  FValue := AValue;
  { no place among the members, until Define sets it }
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

function TEnumMember.SortOrder: Integer;
begin
  Result := FSortOrder;
end;

function TEnumMember.IsFlagComposite: Boolean;
begin
  { a made up name joins several names with a bar }
  Result := FEnumType.IsFlagKind and FHasName and
    (Pos('|', FName) > 0);
end;

function TEnumMember.BigValue: TBigNum;
begin
  { True and False count as 1 and 0 }
  if not IsIntValue(FValue) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.Create(Format(
      '''%s'' object cannot be interpreted as an integer',
      [FEnumType.EnumName]));
  Result := BigOf(FValue);
end;

function TEnumMember.IntValue: Int64;
begin
  if not BigNum.BigTryToInt64(BigValue, Result) then
    { DOWNPORT: raise -> error code }
    raise EEnumOverflowError.Create(
      'the value does not fit into Int64');
end;

function TEnumMember.StrValue: string;
begin
  if FValue.Kind = jkString then
    Exit(FValue.StringValue);
  { DOWNPORT: raise -> error code }
  raise EEnumTypeError.Create(Format(
    '''%s'' object cannot be interpreted as a string',
    [FEnumType.EnumName]));
end;

function TEnumMember.ToStr: string;
begin
  if FEnumType.FGlobalStr then
  begin
    { global_str }
    if FHasName then
      Exit(FName);
    Exit(FEnumType.EnumName + '(' + StringX.PythonReprOf(FValue) + ')');
  end;
  { IntEnum, StrEnum and IntFlag show their value only }
  if FEnumType.Kind in [enkInt, enkIntFlag] then
    Exit(BigNum.BigToString(BigOf(FValue)));
  if FEnumType.Kind = enkStr then
    Exit(FValue.StringValue);
  { a mix of flags that has no name }
  if not FHasName then
    Result := FEnumType.EnumName + '(' +
      StringX.PythonReprOf(FValue) + ')'
  else
    Result := FEnumType.EnumName + '.' + FName;
end;

function TEnumMember.ToRepr: string;
var
  Module, Part, Rest: string;
  P: Integer;
begin
  if FEnumType.FGlobalRepr then
  begin
    { global_enum_repr and global_flag_repr }
    Module := FEnumType.FGlobalModule + '.';
    if not FHasName then
      Exit(Module + FEnumType.EnumName + '(' +
        StringX.PythonReprOf(FValue) + ')');
    if (not FEnumType.IsFlagKind) or
      IsSingleBit(NeedInt(FValue, '&')) then
      Exit(Module + FName);
    { the module before each name, but not before a number of KEEP }
    Result := '';
    Rest := FName;
    repeat
      P := Pos('|', Rest);
      if P = 0 then
        P := Length(Rest) + 1;
      Part := System.Copy(Rest, 1, P - 1);
      System.Delete(Rest, 1, P);
      if Result <> '' then
        Result := Result + '|';
      if (FEnumType.Boundary = fbKeep) and (Part <> '') and
        (Part[1] in ['0'..'9']) then
        Result := Result + Part
      else
        Result := Result + Module + Part;
    until Rest = '';
    Exit;
  end;
  { a bool that is mixed with int is shown as a number }
  Rest := StringX.PythonReprOf(FValue);
  if (FEnumType.DataType = edInt) and (FValue.Kind = jkBool) then
    Rest := IntToStr(Ord(FValue.BoolValue));
  { without a name only the value is shown }
  if not FHasName then
    Result := '<' + FEnumType.EnumName + ': ' + Rest + '>'
  else
    Result := '<' + FEnumType.EnumName + '.' + FName + ': ' + Rest + '>';
end;

function TEnumMember.ToFormat(const Spec: string): string;
var
  F: TStringFormatter;
  Msg: string;
begin
  if Spec = '' then
    Exit(ToStr);
  F := TStringFormatter.Create;
  try
    { IntEnum and the like are formatted as their value, the others as the
      text of str() }
    if FEnumType.Kind in [enkInt, enkStr, enkIntFlag] then
    begin
      try
        Result := F.FormatField(FValue, Spec);
      except
        on E: EFormatterValueError do
        begin
          { the message names the class of the object }
          Msg := SysUtils.StringReplace(E.Message, 'object of type ''' +
            PyTypeName(FValue) + '''', 'object of type ''' +
            FEnumType.EnumName + '''', []);
          { DOWNPORT: raise -> error code }
          raise EFormatterValueError.Create(Msg);
        end;
      end;
    end
    else
      Result := F.FormatField(Json.JsonString(ToStr), Spec);
  finally
    F.Free;
  end;
end;

{ Flag.__or__, __and__ and __xor__. Other is nil for a plain value }
function TEnumMember.BitOp(Op: Char; Other: TEnumMember;
  const Plain: TJsonValue): TEnumMember;
var
  V: TJsonValue;
  TypeName: string;
  A, B: TBigNum;
  IsNumber: Boolean;
begin
  if Other <> nil then
  begin
    V := Other.FValue;
    TypeName := Other.FEnumType.EnumName;
    { is the other member an int as well? }
    IsNumber := Other.FEnumType.DataType = edInt;
  end
  else
  begin
    V := Plain;
    TypeName := PyTypeName(Plain);
    IsNumber := IsIntValue(Plain);
  end;
  { _get_value: a member of the same flag, or a value of the data type }
  if not (FEnumType.IsFlagKind and (Other <> nil) and
    (Other.FEnumType = FEnumType)) and
    not ((FEnumType.DataType = edInt) and IsNumber) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('unsupported operand type(s) for ' +
      '%s: ''%s'' and ''%s''', [Op, FEnumType.EnumName, TypeName]);
  if (FValue.Kind = jkNull) or (V.Kind = jkNull) then
  begin
    { a flag whose value is None }
    if FValue.Kind = jkNull then
      TypeName := ToStr
    else
      TypeName := Other.ToStr;
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('''%s'' cannot be combined with ' +
      'other flags with %s', [TypeName, Op]);
  end;
  CheckInts(Op, FValue, V);
  A := BigOf(FValue);
  B := BigOf(V);
  case Op of
    '|': A := BigNum.BigOr(A, B);
    '&': A := BigNum.BigAnd(A, B);
  else
    A := BigNum.BigXor(A, B);
  end;
  { members of IntEnum are ints, and so is the result }
  if not FEnumType.IsFlagKind then
    { DOWNPORT: raise -> error code }
    raise EEnumPlainValue.Create(JsonOf(A));
  { finds or makes the member for the mix }
  Result := FEnumType.ByValue(JsonOf(A));
end;

function TEnumMember.BitOr(Other: TEnumMember): TEnumMember;
begin
  Result := BitOp('|', Other, Other.FValue);
end;

function TEnumMember.BitOr(const Plain: TJsonValue): TEnumMember;
begin
  Result := BitOp('|', nil, Plain);
end;

function TEnumMember.BitAnd(Other: TEnumMember): TEnumMember;
begin
  Result := BitOp('&', Other, Other.FValue);
end;

function TEnumMember.BitAnd(const Plain: TJsonValue): TEnumMember;
begin
  Result := BitOp('&', nil, Plain);
end;

function TEnumMember.BitXor(Other: TEnumMember): TEnumMember;
begin
  Result := BitOp('^', Other, Other.FValue);
end;

function TEnumMember.BitXor(const Plain: TJsonValue): TEnumMember;
begin
  Result := BitOp('^', nil, Plain);
end;

function TEnumMember.Invert: TEnumMember;
var
  V: TBigNum;
begin
  if FEnumType.IsFlagKind and (FValue.Kind = jkNull) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('''%s'' cannot be inverted', [ToStr]);
  if FInverted <> nil then
    Exit(FInverted);
  if FEnumType.IsFlagKind and not IsIntValue(FValue) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('bad operand type for unary ~: ''%s''',
      [PyTypeName(FValue)]);
  if (not FEnumType.IsFlagKind) and (FEnumType.DataType <> edInt) then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('bad operand type for unary ~: ''%s''',
      [FEnumType.EnumName]);
  V := BigNum.BigNot(BigOf(FValue));
  if not FEnumType.IsFlagKind then
    { DOWNPORT: raise -> error code }
    raise EEnumPlainValue.Create(JsonOf(V));
  { without the bits that only a mix has }
  if FEnumType.Boundary in [fbStrict, fbConform] then
    V := BigNum.BigAnd(FEnumType.FSinglesMask, V);
  FInverted := FEnumType.ByValue(JsonOf(V));
  Result := FInverted;
end;

function TEnumMember.Parts: TEnumMemberArray;
begin
  if not FEnumType.IsFlagKind then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('''%s'' object is not iterable',
      [FEnumType.EnumName]);
  Result := FEnumType.IterMembers(NeedInt(FValue, '&'));
end;

function TEnumMember.Contains(Part: TEnumMember): Boolean;
var
  P: TBigNum;
begin
  if not FEnumType.IsFlagKind then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('argument of type ''%s'' is not ' +
      'iterable', [FEnumType.EnumName]);
  if Part.FEnumType <> FEnumType then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('unsupported operand type(s) for ' +
      '''in'': ''%s'' and ''%s''',
      [Part.FEnumType.EnumName, FEnumType.EnumName]);
  { all bits of the part have to be there }
  CheckInts('&', Part.FValue, FValue);
  P := BigOf(Part.FValue);
  Result := BigNum.BigEqual(BigNum.BigAnd(P, BigOf(FValue)), P);
end;

function TEnumMember.BitCount: Integer;
var
  I: Integer;
  S: string;
begin
  if not FEnumType.IsFlagKind then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('object of type ''%s'' has no len()',
      [FEnumType.EnumName]);
  if not IsIntValue(FValue) then
    { DOWNPORT: raise -> error code }
    raise EEnumError.CreateFmt(
      '''%s'' object has no attribute ''bit_count''',
      [PyTypeName(FValue)]);
  { int.bit_count: the ones of the amount, without the sign }
  Result := 0;
  S := BigNum.BigToStringBase(BigNum.BigAbs(BigOf(FValue)), 2);
  for I := 1 to Length(S) do
    if S[I] = '1' then
      Inc(Result);
end;

function TEnumMember.Truth: Boolean;
begin
  { members of a plain Enum are always true }
  if (not FEnumType.IsFlagKind) and (FEnumType.DataType = edObject) then
    Exit(True);
  case FValue.Kind of
    jkNull: Result := False;
    jkString: Result := FValue.StringValue <> '';
    jkArray: Result := Length(FValue.Items) > 0;
    jkObject: Result := Length(FValue.Keys) > 0;
  else
    { NaN is not equal to 0, so it is true }
    Result := CompareNumbers(FValue, Json.JsonInt(0)) <> 0;
  end;
end;

{ ---- TEnumType ---- }

constructor TEnumType.Create(const AName: string;
  AKind: TEnumKind);
begin
  if AKind = enkIntFlag then
    Create(AName, AKind, fbKeep)
  else
    Create(AName, AKind, fbStrict);
end;

constructor TEnumType.Create(const AName: string; AKind: TEnumKind;
  ABoundary: TFlagBoundary);
begin
  inherited Create;
  FName := AName;
  FKind := AKind;
  FBoundary := ABoundary;
  case AKind of
    enkInt, enkIntFlag: FDataType := edInt;
    enkStr: FDataType := edStr;
  else
    FDataType := edObject;
  end;
  FFlagMask := BigNum.BigZero;
  FSinglesMask := BigNum.BigZero;
  FAllBits := BigNum.BigZero;
end;

constructor TEnumType.CreateMixed(const AName: string;
  ADataType: TEnumDataType; IsFlag: Boolean; ABoundary: TFlagBoundary);
begin
  if IsFlag then
    Create(AName, enkFlag, ABoundary)
  else
    Create(AName, enkPlain, ABoundary);
  FDataType := ADataType;
end;

destructor TEnumType.Destroy;
var
  I: Integer;
begin
  { all members belong to the type }
  for I := 0 to High(FOwned) do
    FOwned[I].Free;
  inherited Destroy;
end;

function TEnumType.Own(M: TEnumMember): TEnumMember;
begin
  { keep it, to free it at the end }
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

function TEnumType.DataType: TEnumDataType;
begin
  Result := FDataType;
end;

function TEnumType.Boundary: TFlagBoundary;
begin
  Result := FBoundary;
end;

function TEnumType.IsFlagKind: Boolean;
begin
  Result := (FKind = enkFlag) or (FKind = enkIntFlag);
end;

function TEnumType.FlagMask: TBigNum;
begin
  Result := FFlagMask;
end;

function TEnumType.ClassRepr: string;
begin
  if IsFlagKind then
    Result := '<flag ' + StringX.PythonReprStr(FName) + '>'
  else
    Result := '<enum ' + StringX.PythonReprStr(FName) + '>';
end;

function TEnumType.ValueIndex(const V: TJsonValue): Integer;
var
  I: Integer;
begin
  { values cannot be hashed here, so a plain search has to do }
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
  { a known value gets the new member }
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

{ _generate_next_value_ of Enum, StrEnum and Flag }
function TEnumType.GenerateNextValue(const MemberName: string;
  const Start: TJsonValue; Defined: Integer;
  const LastValues: TEnumValueArray): TJsonValue;
var
  Sorted: TEnumValueArray;
  Last: TJsonValue;
  I: Integer;
begin
  if FKind = enkStr then
    Exit(Json.JsonString(HtmlParser.PyStrLower(MemberName)));
  if IsFlagKind then
  begin
    { the first flag is 1 }
    if Defined = 0 then
    begin
      if Start.Kind = jkNull then
        Exit(Json.JsonInt(1));
      Exit(Start);
    end;
    { max(last_values) }
    Last := LastValues[0];
    for I := 1 to High(LastValues) do
      if ValueLess(Last, LastValues[I], '>') then
        Last := LastValues[I];
    if not IsIntValue(Last) then
      { DOWNPORT: raise -> error code }
      raise EEnumTypeError.Create('invalid flag value ' +
        StringX.PythonReprOf(Last));
    { 2 ** (_high_bit(last_value) + 1) }
    Exit(JsonOf(PowerOfTwo(BigNum.BigBitLength(BigOf(Last)))));
  end;
  { the first member has the value 1 }
  if Length(LastValues) = 0 then
    Exit(Start);
  Last := LastValues[High(LastValues)];
  Sorted := System.Copy(LastValues);
  try
    SortValues(Sorted);
    { one more than the last value, if that is the largest }
    if ValuesEqual(Last, Sorted[High(Sorted)]) and
      PlusOne(Last, Result) then
      Exit;
  except
    { values that cannot be compared; the list stays partly sorted }
    on EEnumTypeError do ;
  end;
  { the largest value that 1 can be added to }
  for I := High(Sorted) downto 0 do
    if PlusOne(Sorted[I], Result) then
      Exit;
  Result := Start;
end;

{ _EnumDict.__setitem__: does this name make a member? }
function TEnumType.IsMemberName(const MemberName: string): Boolean;
begin
  if IsPrivate(FName, MemberName) then
    Exit(False);
  if IsSunder(MemberName) then
  begin
    { these mean something in a class body }
    case MemberName of
      '_order_', '_generate_next_value_', '_numeric_repr_', '_missing_',
      '_ignore_', '_iter_member_', '_iter_member_by_value_',
      '_iter_member_by_def_':
        Exit(False);
    end;
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.CreateFmt('_sunder_ names, such as %s, are ' +
      'reserved for future Enum use', [StringX.PythonReprStr(MemberName)]);
  end;
  Result := not IsDunder(MemberName);
end;

{ a name can be used only once }
procedure TEnumType.CheckNewName(const MemberName: string);
var
  Idx: Integer;
begin
  Idx := MapIndex(MemberName);
  if Idx >= 0 then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.Create(StringX.PythonReprStr(MemberName) +
      ' already defined as ' + StringX.PythonReprOf(FLastValues[Idx]));
end;

{ the value as the class that the enum is mixed with makes it }
function TEnumType.ToDataType(const V: TJsonValue): TJsonValue;
begin
  case FDataType of
    edInt: Result := PyInt(V);
    edFloat: Result := PyFloat(V);
    edStr:
      begin
        { StrEnum takes nothing but texts }
        if (FKind = enkStr) and (V.Kind <> jkString) then
          { DOWNPORT: raise -> error code }
          raise EEnumTypeError.Create(StringX.PythonReprOf(V) +
            ' is not a string');
        Result := Json.JsonString(StringX.PythonStrOf(V));
      end;
  else
    Result := V;
  end;
end;

procedure TEnumType.Define(const MemberName: string;
  const V: TJsonValue);
var
  Member, Existing: TEnumMember;
  I, Idx: Integer;
  Value: TJsonValue;
  Big: TBigNum;
begin
  if not IsMemberName(MemberName) then
    Exit;
  CheckNewName(MemberName);
  { names that Python does not allow either }
  if (MemberName = '') or (MemberName = 'mro') then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create('invalid enum member name(s) ' +
      StringX.PythonReprStr(MemberName));
  Value := ToDataType(V);
  SetLength(FLastValues, Length(FLastValues) + 1);
  { the automatic values look at all values, also of aliases }
  FLastValues[High(FLastValues)] := V;
  Member := Own(TEnumMember.Create(Self, MemberName, True, Value));
  Member.FSortOrder := Length(FMemberNames);
  Big := BigNum.BigZero;
  if IsFlagKind and IsIntValue(Value) then
  begin
    { the masks for all flags, single flags and all bits up to the top }
    Big := BigOf(Value);
    FFlagMask := BigNum.BigOr(FFlagMask, Big);
    if IsSingleBit(Big) then
      FSinglesMask := BigNum.BigOr(FSinglesMask, Big);
    FAllBits := BigNum.BigSub(PowerOfTwo(BigNum.BigBitLength(FFlagMask)),
      BigNum.BigFromInt64(1));
  end;
  { an earlier member with the same value makes this an alias }
  Existing := nil;
  for I := 0 to High(FMapMembers) do
    if ValuesEqual(FMapMembers[I].Value, Value) then
    begin
      Existing := FMapMembers[I];
      Break;
    end;
  if Existing <> nil then
    Member := Existing
  { a mix of flags is no member of its own, so it is not counted }
  else if (not IsFlagKind) or IsSingleBit(Big) then
  begin
    SetLength(FMemberNames, Length(FMemberNames) + 1);
    FMemberNames[High(FMemberNames)] := MemberName;
  end;
  { an alias has its own name, but the member of the first one }
  SetLength(FMapNames, Length(FMapNames) + 1);
  SetLength(FMapMembers, Length(FMapMembers) + 1);
  FMapNames[High(FMapNames)] := MemberName;
  FMapMembers[High(FMapMembers)] := Member;
  { _value2member_map_.setdefault(value, member); a cached
    pseudo-member is replaced (adaptation, see the header) }
  Idx := ValueIndex(Value);
  if (Idx < 0) or (FValMembers[Idx].FSortOrder < 0) then
    SetValueEntry(Value, Member);
end;

procedure TEnumType.DefineAuto(const MemberName: string);
begin
  if not IsMemberName(MemberName) then
    Exit;
  { check first, as the next value may raise an error of its own }
  CheckNewName(MemberName);
  Define(MemberName, GenerateNextValue(MemberName, Json.JsonInt(1),
    Length(FMapNames), System.Copy(FLastValues)));
end;

procedure TEnumType.DefineNames(const Names: string; Start: Int64);
begin
  DefineNames(SplitNames(Names), Start);
end;

procedure TEnumType.DefineNames(const Names: array of string;
  Start: Int64);
var
  Last, Values: TEnumValueArray;
  I: Integer;
begin
  { first all values, then the members, as Python does }
  Values := nil;
  for I := 0 to High(Names) do
  begin
    Last := System.Copy(Values);
    SetLength(Values, I + 1);
    Values[I] := GenerateNextValue(Names[I], Json.JsonInt(Start), I, Last);
  end;
  for I := 0 to High(Names) do
    Define(Names[I], Values[I]);
end;

function TEnumType.ByName(const MemberName: string): TEnumMember;
var
  Idx: Integer;
begin
  Idx := MapIndex(MemberName);
  if Idx < 0 then
    { DOWNPORT: raise -> error code }
    raise EEnumKeyError.Create(StringX.PythonReprStr(MemberName));
  Result := FMapMembers[Idx];
end;

{ EnumType.__new__: member_list != sorted(member_list) selects
  _iter_member_by_def_ }
function TEnumType.IterByDef: Boolean;
var
  I: Integer;
  Prev, Cur: TBigNum;
begin
  Result := False;
  Prev := BigNum.BigZero;
  for I := 0 to High(FMemberNames) do
  { is the order of the values the order of the members? }
  begin
    Cur := ByName(FMemberNames[I]).BigValue;
    if (I > 0) and Below(Cur, Prev) then
      Exit(True);
    Prev := Cur;
  end;
end;

{ _iter_member_(value) }
function TEnumType.IterMembers(Num: TBigNum): TEnumMemberArray;
var
  Bits: TEnumValueArray;
  Idx, I, J: Integer;
  T: TEnumMember;
begin
  Result := nil;
  { _iter_member_by_value_: _iter_bits_lsb(value & _flag_mask_) }
  Bits := BitsOf(BigNum.BigAnd(Num, FFlagMask));
  SetLength(Result, Length(Bits));
  for I := 0 to High(Bits) do
  begin
    Idx := ValueIndex(Bits[I]);
    if Idx >= 0 then
      Result[I] := FValMembers[Idx]
    else
      { a bit without a member of its own }
      Result[I] := nil;
  end;
  if not IterByDef then
    Exit;
  { _iter_member_by_def_: sorted(..., key=_sort_order_) }
  for I := 0 to High(Result) do
  begin
    if Result[I] = nil then
      { DOWNPORT: raise -> error code }
      raise EEnumError.Create(
        '''NoneType'' object has no attribute ''_sort_order_''');
    if Result[I].FSortOrder < 0 then
      { DOWNPORT: raise -> error code }
      raise EEnumError.Create(StringX.PythonReprStr(FName) +
        ' object has no attribute ''_sort_order_''');
  end;
  { a simple sort; a few flags at most }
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

{ _missing_: that of Enum gives None, and Flag has its own }
function TEnumType.Missing(const V: TJsonValue): TEnumMember;
begin
  if IsFlagKind then
    Result := FlagMissing(V)
  else
    Result := nil;
end;

{ Flag._missing_ }
function TEnumType.FlagMissing(const V: TJsonValue): TEnumMember;
var
  Value, NegValue, Unknown, Aliases, MemberValue, Combined, Bits,
    One: TBigNum;
  MaxBits, I, J, Idx: Integer;
  HasNeg, Named, Seen, Conformed: Boolean;
  Found, Parts: TEnumMemberArray;
  PName: string;
  PM: TEnumMember;
  Shown: TJsonValue;
begin
  { only whole numbers can be a mix of flags }
  if not IsIntValue(V) then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create(StringX.PythonReprOf(V) +
      ' is not a valid ' + FName);
  One := BigNum.BigFromInt64(1);
  Value := BigOf(V);
  Conformed := False;
  HasNeg := False;
  NegValue := BigNum.BigZero;
  { out of range, or with bits that no flag has }
  if Below(Value, BigNum.BigNot(FAllBits)) or Below(FAllBits, Value) or
    not BigNum.BigIsZero(BigNum.BigAnd(Value,
      BigNum.BigXor(FAllBits, FFlagMask))) then
    case FBoundary of
      fbStrict:
        begin
          MaxBits := Max(BigNum.BigBitLength(Value),
            BigNum.BigBitLength(FFlagMask));
          { DOWNPORT: raise -> error code }
          raise EEnumValueError.Create(ClassRepr + ' invalid value ' +
            StringX.PythonReprOf(V) + #10 +
            '    given ' + EnumBin(Value, MaxBits) + #10 +
            '  allowed ' + EnumBin(FFlagMask, MaxBits));
        end;
      fbConform:
        begin
          Value := BigNum.BigAnd(Value, FFlagMask);
          Conformed := True;
        end;
      fbEject:
        { DOWNPORT: raise -> error code }
        raise EEnumPlainValue.Create(V);
      fbKeep:
        if BigNum.BigSign(Value) < 0 then
        begin
          { max(all_bits+1, 2**(value.bit_length())) + value }
          Bits := PowerOfTwo(BigNum.BigBitLength(Value));
          if Below(Bits, BigNum.BigAdd(FAllBits, One)) then
            Bits := BigNum.BigAdd(FAllBits, One);
          Value := BigNum.BigAdd(Bits, Value);
        end;
    end;
  { a negative value means "all flags but these" }
  if BigNum.BigSign(Value) < 0 then
  begin
    HasNeg := True;
    NegValue := Value;
    Value := BigNum.BigAdd(BigNum.BigAdd(FAllBits, One), Value);
  end;
  { bits without a flag, bits of aliases only, and bits of members }
  Unknown := BigNum.BigAnd(Value, BigNum.BigNot(FFlagMask));
  Aliases := BigNum.BigAnd(Value, BigNum.BigNot(FSinglesMask));
  MemberValue := BigNum.BigAnd(Value, FSinglesMask);
  if (not BigNum.BigIsZero(Unknown)) and (FBoundary <> fbKeep) then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create(FName + '(' +
      BigNum.BigToString(Value) + ') -->  unknown values ' +
      BigNum.BigToString(Unknown) + ' [' + EnumBin(Unknown, 0) + ']');
  PName := '';
  Named := False;
  if not (BigNum.BigIsZero(MemberValue) and
    BigNum.BigIsZero(Aliases)) then
  begin
    Found := nil;
    Combined := BigNum.BigZero;
    { the single flags in it }
    Parts := IterMembers(MemberValue);
    for I := 0 to High(Parts) do
    begin
      if Parts[I] = nil then
        { DOWNPORT: raise -> error code }
        raise EEnumError.Create(
          '''NoneType'' object has no attribute ''_value_''');
      SetLength(Found, Length(Found) + 1);
      Found[High(Found)] := Parts[I];
      Combined := BigNum.BigOr(Combined, Parts[I].BigValue);
    end;
    { look for names with several bits as well }
    if not BigNum.BigIsZero(Aliases) then
    begin
      Value := BigNum.BigOr(MemberValue, Aliases);
      for I := 0 to High(FMapMembers) do
      begin
        PM := FMapMembers[I];
        Seen := False;
        for J := 0 to High(Found) do
          if Found[J] = PM then
            Seen := True;
        if Seen or not PM.Truth then
          Continue;
        { each one that lies completely within the value }
        Bits := NeedInt(PM.Value, '&');
        if BigNum.BigEqual(BigNum.BigAnd(Bits, Value), Bits) then
        begin
          SetLength(Found, Length(Found) + 1);
          Found[High(Found)] := PM;
          Combined := BigNum.BigOr(Combined, Bits);
        end;
      end;
    end;
    { what no name covers }
    Unknown := BigNum.BigXor(Value, Combined);
    for I := 0 to High(Found) do
    begin
      if I > 0 then
        PName := PName + '|';
      PName := PName + Found[I].Name;
    end;
    { a name only if at least one flag was found }
    Named := not BigNum.BigIsZero(Combined);
    if Named and not BigNum.BigIsZero(Unknown) then
    begin
      if FBoundary = fbStrict then
        { DOWNPORT: raise -> error code }
        raise EEnumValueError.Create(ClassRepr +
          ': no members with value ' + BigNum.BigToString(Unknown));
      PName := PName + '|' + BigNum.BigToString(Unknown);
    end;
  end;
  { without a flag there is no name }
  if not Named then
    PName := '';
  { keep it, so that the same value gives the same member again }
  { _value2member_map_.setdefault(value, pseudo_member) }
  Idx := ValueIndex(JsonOf(Value));
  if Idx >= 0 then
    Result := FValMembers[Idx]
  else
  begin
    { a bool stays one, if the boundary did not change it }
    Shown := JsonOf(Value);
    if (V.Kind = jkBool) and not Conformed then
      Shown := V;
    Result := Own(TEnumMember.Create(Self, PName, Named, Shown));
    SetValueEntry(JsonOf(Value), Result);
  end;
  { the negative value leads to it as well }
  if HasNeg then
    SetValueEntry(JsonOf(NegValue), Result);
end;

{ EnumType.__call__ -> Enum.__new__ }
function TEnumType.ByValue(const V: TJsonValue): TEnumMember;
var
  Idx: Integer;
begin
  { a known value, or an alias of one }
  Idx := ValueIndex(V);
  if Idx >= 0 then
    Exit(FValMembers[Idx]);
  if Length(FMapNames) = 0 then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.Create(ClassRepr + ' has no members defined');
  { flags may be mixed, so there may be a member yet to make }
  Result := Missing(V);
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create(StringX.PythonReprOf(V) +
      ' is not a valid ' + FName);
  if Result.FEnumType <> Self then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.CreateFmt('error in %s._missing_: returned %s ' +
      'instead of None or a valid member', [FName, Result.ToRepr]);
end;

function TEnumType.ByValueOrPlain(const V: TJsonValue;
  out Plain: TJsonValue): TEnumMember;
begin
  Plain := Json.JsonNull;
  try
    Result := ByValue(V);
  except
    on E: EEnumPlainValue do
    begin
      Plain := E.Value;
      Result := nil;
    end;
  end;
end;

function TEnumType.ContainsValue(const V: TJsonValue): Boolean;
var
  Plain: TJsonValue;
begin
  Result := True;
  try
    ByValueOrPlain(V, Plain);
  except
    { other errors, such as those of an own Missing, are passed on }
    on EEnumValueError do
      Result := False;
  end;
end;

function TEnumType.Members: TEnumMemberArray;
var
  I: Integer;
begin
  Result := nil;
  { without the aliases }
  SetLength(Result, Length(FMemberNames));
  for I := 0 to High(FMemberNames) do
    Result[I] := ByName(FMemberNames[I]);
end;

function TEnumType.Count: Integer;
begin
  Result := Length(FMemberNames);
end;

function TEnumType.MemberNames: TStringArray;
begin
  { with the aliases }
  Result := System.Copy(FMapNames);
end;

function TEnumType.ContainsName(const MemberName: string): Boolean;
begin
  Result := MapIndex(MemberName) >= 0;
end;

{ 'alias -> name' for each alias, or '' }
function TEnumType.AliasDetails: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FMapNames) do
    { the member carries another name, so this is an alias }
    if FMapNames[I] <> FMapMembers[I].Name then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + FMapNames[I] + ' -> ' + FMapMembers[I].Name;
    end;
end;

{ unique() }
function TEnumType.CheckUnique: Boolean;
var
  Msg: string;
begin
  Result := True;
  Msg := AliasDetails;
  if Msg <> '' then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create('duplicate values found in ' +
      ClassRepr + ': ' + Msg);
end;

{ verify(CONTINUOUS): no number is missing between the lowest and the
  highest one, or no bit for flags }
procedure TEnumType.VerifyContinuous;
var
  Values: TEnumValueArray;
  Low, High, V: TJsonValue;
  I, Cur, Last: TBigNum;
  J: Integer;
  Msg, Sep, Word: string;
begin
  Values := nil;
  SetLength(Values, Length(FMemberNames));
  for J := 0 to System.High(Values) do
    Values[J] := ByName(FMemberNames[J]).Value;
  if Length(Values) < 2 then
    Exit;
  Low := Values[0];
  High := Values[0];
  for J := 1 to System.High(Values) do
  begin
    if ValueLess(Values[J], Low, '<') then
      Low := Values[J];
    if ValueLess(High, Values[J], '>') then
      High := Values[J];
  end;
  if not (IsIntValue(Low) and IsIntValue(High)) then
  begin
    { range() takes only ints, and a str not even the + 1 before }
    V := Low;
    if IsIntValue(V) then
      V := High;
    case V.Kind of
      jkString:
        Msg := 'can only concatenate str (not "int") to str';
      jkArray:
        Msg := 'can only concatenate list (not "int") to list';
    else
      Msg := '''' + PyTypeName(V) +
        ''' object cannot be interpreted as an integer';
    end;
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.Create(Msg);
  end;
  if IsFlagKind then
  begin
    Word := 'flag';
    I := BigNum.BigFromInt64(BigNum.BigBitLength(BigOf(Low)));
    Last := BigNum.BigFromInt64(BigNum.BigBitLength(BigOf(High)) - 1);
  end
  else
  begin
    Word := 'enum';
    I := BigNum.BigAdd(BigOf(Low), BigNum.BigFromInt64(1));
    Last := BigOf(High);
  end;
  Msg := '';
  Sep := '';
  { the message is cut after 256 letters, so more need not be found }
  while Below(I, Last) and (Length(Msg) < 256) do
  begin
    Cur := I;
    if IsFlagKind then
      Cur := PowerOfTwo(BigNum.BigToInt64(I));
    V := JsonOf(Cur);
    for J := 0 to System.High(Values) do
      if ValuesEqual(Values[J], V) then
        V := Json.JsonNull;
    if V.Kind <> jkNull then
    begin
      Msg := Msg + Sep + BigNum.BigToString(Cur);
      Sep := ', ';
    end;
    I := BigNum.BigAdd(I, BigNum.BigFromInt64(1));
  end;
  if Msg <> '' then
    { DOWNPORT: raise -> error code }
    raise EEnumValueError.Create(FirstLetters('invalid ' + Word + ' ' +
      StringX.PythonReprStr(FName) + ': missing values ' + Msg, 256));
end;

{ verify(NAMED_FLAGS): each bit of an alias has a member }
procedure TEnumType.VerifyNamedFlags;
var
  Names: TStringArray;
  MissingBits: TBigNum;
  Values: TEnumValueArray;
  I, J, K: Integer;
  Found, Missed: Boolean;
  Msg: string;
begin
  Names := nil;
  MissingBits := BigNum.BigZero;
  for I := 0 to High(FMapNames) do
  begin
    Found := False;
    for J := 0 to High(FMemberNames) do
      if FMemberNames[J] = FMapNames[I] then
        Found := True;
    if Found then
      Continue;
    if not (FMapMembers[I].Value.Kind in [jkBool, jkNumber]) then
      { DOWNPORT: raise -> error code }
      raise EEnumTypeError.CreateFmt('''<'' not supported between ' +
        'instances of ''%s'' and ''int''',
        [PyTypeName(FMapMembers[I].Value)]);
    { negative aliases are not looked at }
    if CompareNumbers(FMapMembers[I].Value, Json.JsonInt(0)) = -1 then
      Continue;
    Values := BitsOf(NeedInt(FMapMembers[I].Value, '&'));
    Missed := False;
    for J := 0 to High(Values) do
    begin
      Found := False;
      for K := 0 to High(FMemberNames) do
        if ValuesEqual(ByName(FMemberNames[K]).Value, Values[J]) then
          Found := True;
      if Found then
        Continue;
      Missed := True;
      MissingBits := BigNum.BigOr(MissingBits, BigOf(Values[J]));
    end;
    if Missed then
    begin
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := FMapNames[I];
    end;
  end;
  if Length(Names) = 0 then
    Exit;
  if Length(Names) = 1 then
    Msg := 'alias ' + Names[0] + ' is missing'
  else
  begin
    Msg := 'aliases ' + Names[0];
    for I := 1 to High(Names) - 1 do
      Msg := Msg + ', ' + Names[I];
    Msg := Msg + ' and ' + Names[High(Names)] + ' are missing';
  end;
  if IsSingleBit(MissingBits) then
    Msg := Msg + ' value 0x'
  else
    Msg := Msg + ' combined values of 0x';
  { DOWNPORT: raise -> error code }
  raise EEnumValueError.Create('invalid Flag ' +
    StringX.PythonReprStr(FName) + ': ' + Msg +
    BigNum.BigToStringBase(MissingBits, 16) +
    ' [use enum.show_flag_values(value) for details]');
end;

procedure TEnumType.Verify(const Checks: array of TEnumCheck);
var
  I: Integer;
  Msg: string;
begin
  for I := 0 to High(Checks) do
    case Checks[I] of
      ecUnique:
        begin
          Msg := AliasDetails;
          if Msg <> '' then
            { DOWNPORT: raise -> error code }
            raise EEnumValueError.Create('aliases found in ' +
              ClassRepr + ': ' + Msg);
        end;
      ecContinuous: VerifyContinuous;
      ecNamedFlags: VerifyNamedFlags;
    end;
end;

procedure TEnumType.CheckOrder(const Order: string);
var
  Given, Names: TStringArray;
  I, J, Idx: Integer;
  Keep, Same: Boolean;
begin
  Given := SplitNames(Order);
  { aliases and mixes of flags may be in the list, but do not count }
  Names := nil;
  for I := 0 to High(Given) do
  begin
    Idx := MapIndex(Given[I]);
    Keep := Idx < 0;
    for J := 0 to High(FMemberNames) do
      if FMemberNames[J] = Given[I] then
        Keep := True;
    if not Keep then
      Continue;
    SetLength(Names, Length(Names) + 1);
    Names[High(Names)] := Given[I];
  end;
  { an empty list is no list }
  if Length(Names) = 0 then
    Exit;
  Same := Length(Names) = Length(FMemberNames);
  for I := 0 to High(Names) do
    if Same and (Names[I] <> FMemberNames[I]) then
      Same := False;
  if not Same then
    { DOWNPORT: raise -> error code }
    raise EEnumTypeError.Create('member order does not match _order_:' +
      #10'  ' + NamesRepr(FMemberNames) + #10'  ' + NamesRepr(Names));
end;

procedure TEnumType.GlobalEnum(const ModuleName: string;
  UpdateStr: Boolean);
begin
  { only the part after the last dot }
  FGlobalModule := System.Copy(ModuleName,
    SysUtils.LastDelimiter('.', ModuleName) + 1, Length(ModuleName));
  FGlobalRepr := True;
  { the str() of a ReprEnum is that of its data type }
  if UpdateStr or not (FKind in [enkInt, enkStr, enkIntFlag]) then
    FGlobalStr := True;
end;

function TEnumType.Combine(A, B: TEnumMember): TEnumMember;
begin
  Result := A.BitOr(B);
end;

function TEnumType.FlagParts(M: TEnumMember): TEnumMemberArray;
begin
  Result := M.Parts;
end;

function TEnumType.FlagContains(Composite,
  Part: TEnumMember): Boolean;
begin
  Result := Composite.Contains(Part);
end;

end.
