unit Pickle;

{ Pickle - Pascal port of Python's pickle module (subset).

  Ported from CPython 3.12 Lib/pickle.py: the _Pickler
  dispatch (save_* methods, memoization timing, batch
  appends/setitems, _Framer framing for protocols >= 4)
  and the _Unpickler opcode dispatch transliterate the
  CPython logic for the supported value types. Dumps are
  byte-identical to CPython's for values without shared
  subobjects; loads accept everything CPython dumps for
  the supported types (protocols 0-5).

  Supported types: None, bool, int (arbitrary precision,
  via BigNum), float, str, bytes, bytearray, list, tuple,
  dict, set, frozenset, and the types of datetime: date,
  time, datetime, timedelta, timezone and the ZoneInfo of
  zoneinfo. The unit DateTimePickle makes them from the
  records and zones of the unit DateTimeTz, and back.

  The unit PickleObjects has the rest of the module: shared and
  circular structures, objects of classes, persistent ids,
  out-of-band buffers and the classes Pickler and Unpickler.
  This unit is the shorter way for plain data, as its values
  are records that need no owner.

  Documented deviations:
  - Values are trees: shared subobjects dump as copies
    (memo indices may differ from CPython's identity-based
    memo when the same container appears twice). str and
    bytes leaves, globals, timezone.utc and ZoneInfo(key)
    are memoized by value, which matches CPython when equal
    values are the same object (literals, interned or reused
    objects); bytearray, date, time, datetime, timedelta,
    other zones and the
    payloads the pickler builds for __reduce__ (bytearray
    and datetime state bytes, latin-1 strings longer than
    one character) are new objects per occurrence, as in
    CPython. Cyclic structures cannot be represented.
  - REDUCE reconstruction is supported only for the
    globals CPython emits for the supported types
    (_codecs.encode, builtins.bytes/bytearray/set/
    frozenset/getattr, datetime.date/time/datetime/
    timezone/timedelta, zoneinfo.ZoneInfo._unpickle).
    Globals are inert references: nothing is
    imported or called. Other REDUCE targets, NEWOBJ/
    NEWOBJ_EX/INST/OBJ and persistent IDs raise
    EUnpicklingError after CPython's own stack and type
    checks; BUILD follows the default __setstate__ and
    raises for globals.
  - Self-referencing structures (a memoized container
    modified after being fetched by GET/DUP) cannot be
    represented in the tree model and raise
    EUnpicklingError; this is conservative for some
    handcrafted alias patterns CPython accepts.
  - Out-of-band buffers (protocol 5 NEXT_BUFFER) are not
    supported; READONLY_BUFFER converts bytearray to bytes.
  - STRING/BINSTRING payloads decode as strict ASCII
    (CPython's default Unpickler encoding), not bytes.
  - Unpickler errors follow the C accelerator
    (Modules/_pickle.c, what pickle.loads runs) with its
    exact message texts. CPython's non-pickle exceptions
    map to EPickle* subclasses (EPickleEOFError,
    EPickleValueError, EPickleTypeError, ...);
    PickleErrorName gives the CPython class name. Text
    integers follow LP64 strtol; MemoryError for huge
    lengths becomes "pickle data was truncated"; globals
    report type name 'type'. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, BigNum, PickleCodec;

type
  { the errors; see the unit PickleCodec }
  EPickleError = PickleCodec.EPickleError;
  EPicklingError = PickleCodec.EPicklingError;
  EUnpicklingError = PickleCodec.EUnpicklingError;
  EPickleEOFError = PickleCodec.EPickleEOFError;
  EPickleValueError = PickleCodec.EPickleValueError;
  EPickleUnicodeDecodeError = PickleCodec.EPickleUnicodeDecodeError;
  EPickleUnicodeEncodeError = PickleCodec.EPickleUnicodeEncodeError;
  EPickleTypeError = PickleCodec.EPickleTypeError;
  EPickleAttributeError = PickleCodec.EPickleAttributeError;
  EPickleIndexError = PickleCodec.EPickleIndexError;
  EPickleOverflowError = PickleCodec.EPickleOverflowError;

  TPickleKind = (pkNone, pkBool, pkInt, pkFloat, pkStr,
    pkBytes, pkByteArray, pkList, pkTuple, pkDict, pkSet,
    pkFrozenSet, pkDateTime, pkTimedelta, pkGlobal,
    pkTZOffset, pkDate, pkTime,
    { an object of another class, made by the ReprLib unit for
      reprlib and pprint; it cannot be pickled }
    pkObject);

  { a timezone without and with a name, and a ZoneInfo from
    its cache or made with no_cache }
  TPickleZoneKind = (pzOffset, pzNamed, pzZoneInfo,
    pzZoneInfoNoCache);

  TPickleValue = record
    Kind: TPickleKind;
    BoolValue: Boolean;
    IntValue: TBigNum;
    FloatValue: Double;
    StringValue: string;
    DataValue: TByteArray;
    Items: array of TPickleValue;
    Keys: array of TPickleValue;
    DictValues: array of TPickleValue;
    DTYear, DTMonth, DTDay, DTHour, DTMinute, DTSecond,
      DTMicro: Integer;
    DTFold: Integer;
    { the zone: of a pkTZOffset itself, and of a pkDateTime
      or pkTime if DTHasTZ is set. The offset is for the
      kinds pzOffset and pzNamed. }
    DTHasTZ: Boolean;
    DTZoneKind: TPickleZoneKind;
    DTOffsetMicros: Int64;
    { the name of a timezone, or the key of a ZoneInfo }
    DTZoneName: string;
    { a timedelta as Python holds it: only the days can be
      negative }
    TDDays, TDSeconds, TDMicros: Int64;
    GlobalModule: string;
    GlobalName: string;
    { Internal to the pickler: the value stands for a newly
      created CPython object (a __reduce__ payload), so it is
      never shared through the memo by value. }
    Fresh: Boolean;
  end;

function PickleNone: TPickleValue;
function PickleBool(V: Boolean): TPickleValue;
function PickleInt(V: Int64): TPickleValue;
function PickleBigInt(const V: TBigNum): TPickleValue;
function PickleFloat(V: Double): TPickleValue;
function PickleStr(const S: string): TPickleValue;
function PickleBytes(const Data: TByteArray): TPickleValue;
function PickleByteArray(const Data: TByteArray): TPickleValue;
function PickleList: TPickleValue;
function PickleTuple: TPickleValue;
function PickleDict: TPickleValue;
function PickleSet: TPickleValue;
function PickleFrozenSet: TPickleValue;
function PickleDateTime(Y, Mo, D, H, Mi, Se, Micro: Integer;
  HasTZ: Boolean = False;
  TZOffsetMicros: Int64 = 0): TPickleValue;
function PickleDate(Y, Mo, D: Integer): TPickleValue;
function PickleTime(H, Mi, Se, Micro: Integer): TPickleValue;
{ the timezone with this offset, and with a name }
function PickleTimezone(OffsetMicros: Int64): TPickleValue;
  overload;
function PickleTimezone(OffsetMicros: Int64;
  const Name: string): TPickleValue; overload;
{ zoneinfo.ZoneInfo(Key), or ZoneInfo.no_cache(Key) }
function PickleZoneInfo(const Key: string;
  FromCache: Boolean = True): TPickleValue;
{ V, a datetime or a time, with this zone }
function PickleWithZone(const V, Zone: TPickleValue):
  TPickleValue;
{ the zone of a datetime or a time that has one }
function PickleZoneOf(const V: TPickleValue): TPickleValue;
function PickleTimedelta(Days, Seconds, Micros: Int64):
  TPickleValue;
function PickleGlobal(const ModuleName, Name: string): TPickleValue;

procedure PickleListAppend(var V: TPickleValue;
  const Item: TPickleValue);
procedure PickleDictSet(var V: TPickleValue;
  const Key, Val: TPickleValue);
function PickleDictGet(const V, Key: TPickleValue;
  out Val: TPickleValue): Boolean;
{ repr() of a timedelta }
function PickleTimedeltaRepr(const V: TPickleValue): string;
function PickleEqual(const A, B: TPickleValue): Boolean;
{ a date, time or datetime in the ISO form; the key of a
  ZoneInfo stands in brackets, as its offset is not known }
function PickleDateTimeText(const V: TPickleValue): string;

function PickleDumps(const V: TPickleValue;
  Protocol: Integer = 4): TByteArray;
function PickleLoads(const Data: TByteArray): TPickleValue;
procedure PickleDumpToFile(const V: TPickleValue;
  const FileName: string; Protocol: Integer = 4);
function PickleLoadFromFile(const FileName: string): TPickleValue;

{ Pascal-ergonomic additions: the Python type name of a
  value (as CPython error messages spell it) and the
  CPython exception name for a Pickle exception. }
function PickleTypeName(const V: TPickleValue): string;
function PickleErrorName(E: Exception): string;
{ for the unit PickleObjects: what a call of one of the supported globals
  gives, and the state bytes of a date, time or datetime }
function PickleCallGlobal(const ModuleName, Name: string;
  const Args: TPickleValue): TPickleValue;
function PickleDateTimeState(const V: TPickleValue;
  Protocol: Integer): TByteArray;

implementation

uses
  MathX, Json;

function BlankPickle: TPickleValue;
begin
  { every field gets a value, as a record is not cleared by itself }
  Result.Kind := pkNone;
  Result.BoolValue := False;
  Result.IntValue := BigZero;
  Result.FloatValue := 0.0;
  Result.StringValue := '';
  Result.DataValue := nil;
  Result.Items := nil;
  Result.Keys := nil;
  Result.DictValues := nil;
  Result.DTYear := 0;
  Result.DTMonth := 0;
  Result.DTDay := 0;
  Result.DTHour := 0;
  Result.DTMinute := 0;
  Result.DTSecond := 0;
  Result.DTMicro := 0;
  Result.DTFold := 0;
  Result.DTHasTZ := False;
  Result.DTZoneKind := pzOffset;
  Result.DTZoneName := '';
  Result.DTOffsetMicros := 0;
  Result.TDDays := 0;
  Result.TDSeconds := 0;
  Result.TDMicros := 0;
  Result.GlobalModule := '';
  Result.GlobalName := '';
  Result.Fresh := False;
end;

function PickleNone: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkNone;
end;

function PickleBool(V: Boolean): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkBool;
  Result.BoolValue := V;
end;

function PickleInt(V: Int64): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkInt;
  Result.IntValue := BigFromInt64(V);
end;

function PickleBigInt(const V: TBigNum): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkInt;
  Result.IntValue := V;
end;

function PickleFloat(V: Double): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkFloat;
  Result.FloatValue := V;
end;

function PickleStr(const S: string): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkStr;
  Result.StringValue := S;
end;

function PickleBytes(const Data: TByteArray): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkBytes;
  { a copy, so later changes of Data do not count }
  Result.DataValue := Copy(Data);
end;

function PickleByteArray(const Data: TByteArray): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkByteArray;
  Result.DataValue := Copy(Data);
end;

function PickleList: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkList;
end;

function PickleTuple: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkTuple;
end;

function PickleDict: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkDict;
end;

function PickleSet: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkSet;
end;

function PickleFrozenSet: TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkFrozenSet;
end;

function PickleDateTime(Y, Mo, D, H, Mi, Se, Micro: Integer;
  HasTZ: Boolean; TZOffsetMicros: Int64): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkDateTime;
  Result.DTYear := Y;
  Result.DTMonth := Mo;
  Result.DTDay := D;
  Result.DTHour := H;
  Result.DTMinute := Mi;
  Result.DTSecond := Se;
  Result.DTMicro := Micro;
  Result.DTHasTZ := HasTZ;
  Result.DTOffsetMicros := TZOffsetMicros;
end;

function FloorDiv64(A, B: Int64): Int64;
begin
  { div cuts towards 0, Python rounds down }
  if A >= 0 then
    Result := A div B
  else
    Result := - ((-A + B - 1) div B);
end;

function PickleDate(Y, Mo, D: Integer): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkDate;
  Result.DTYear := Y;
  Result.DTMonth := Mo;
  Result.DTDay := D;
end;

function PickleTime(H, Mi, Se, Micro: Integer): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkTime;
  Result.DTHour := H;
  Result.DTMinute := Mi;
  Result.DTSecond := Se;
  Result.DTMicro := Micro;
end;

function PickleTimezone(OffsetMicros: Int64): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkTZOffset;
  Result.DTOffsetMicros := OffsetMicros;
end;

function PickleTimezone(OffsetMicros: Int64;
  const Name: string): TPickleValue;
begin
  Result := PickleTimezone(OffsetMicros);
  Result.DTZoneKind := pzNamed;
  Result.DTZoneName := Name;
end;

function PickleZoneInfo(const Key: string;
  FromCache: Boolean): TPickleValue;
begin
  Result := PickleTimezone(0);
  if FromCache then
    Result.DTZoneKind := pzZoneInfo
  else
    Result.DTZoneKind := pzZoneInfoNoCache;
  Result.DTZoneName := Key;
end;

procedure CopyZone(var Target: TPickleValue;
  const Source: TPickleValue);
begin
  Target.DTZoneKind := Source.DTZoneKind;
  Target.DTOffsetMicros := Source.DTOffsetMicros;
  Target.DTZoneName := Source.DTZoneName;
end;

function PickleWithZone(const V, Zone: TPickleValue):
  TPickleValue;
begin
  Result := V;
  Result.DTHasTZ := True;
  CopyZone(Result, Zone);
end;

function PickleZoneOf(const V: TPickleValue): TPickleValue;
begin
  Result := PickleTimezone(0);
  CopyZone(Result, V);
end;

function SameZone(const A, B: TPickleValue): Boolean;
begin
  Result := (A.DTZoneKind = B.DTZoneKind) and
    (A.DTOffsetMicros = B.DTOffsetMicros) and
    (A.DTZoneName = B.DTZoneName);
end;

function PickleTimedelta(Days, Seconds, Micros: Int64):
  TPickleValue;
var
  Carry: Int64;
begin
  { normalize_d_s_us: only the days can be negative }
  Carry := FloorDiv64(Micros, 1000000);
  Micros := Micros - Carry * 1000000;
  { first the days of the seconds, so that the sum with the
    carry has room }
  if Abs(Days) <= 2000000000000 then
    Days := Days + FloorDiv64(Seconds, 86400);
  Seconds := Seconds - FloorDiv64(Seconds, 86400) * 86400 +
    Carry;
  Carry := FloorDiv64(Seconds, 86400);
  Seconds := Seconds - Carry * 86400;
  if Abs(Days) <= 2000000000000 then
    Days := Days + Carry;
  if Abs(Days) > 999999999 then
    raise EPickleOverflowError.CreateFmt(
      'days=%d; must have magnitude <= 999999999', [Days]);
  Result := BlankPickle;
  Result.Kind := pkTimedelta;
  Result.TDDays := Days;
  Result.TDSeconds := Seconds;
  Result.TDMicros := Micros;
end;

function PickleTimedeltaRepr(const V: TPickleValue): string;

  procedure Part(const Name: string; Value: Int64);
  begin
    { parts that are zero are left out }
    if Value = 0 then
      Exit;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Name + '=' + IntToStr(Value);
  end;

begin
  Result := '';
  Part('days', V.TDDays);
  Part('seconds', V.TDSeconds);
  Part('microseconds', V.TDMicros);
  if Result = '' then
    Result := '0';
  Result := 'datetime.timedelta(' + Result + ')';
end;

function PickleGlobal(const ModuleName, Name: string): TPickleValue;
begin
  Result := BlankPickle;
  Result.Kind := pkGlobal;
  Result.GlobalModule := ModuleName;
  Result.GlobalName := Name;
end;

procedure PickleListAppend(var V: TPickleValue;
  const Item: TPickleValue);
begin
  SetLength(V.Items, Length(V.Items) + 1);
  V.Items[High(V.Items)] := Item;
end;

procedure PickleDictSet(var V: TPickleValue;
  const Key, Val: TPickleValue);
var
  I: Integer;
begin
  { a key that is there keeps its place }
  for I := 0 to High(V.Keys) do
    if PickleEqual(V.Keys[I], Key) then
    begin
      V.DictValues[I] := Val;
      Exit;
    end;
  SetLength(V.Keys, Length(V.Keys) + 1);
  SetLength(V.DictValues, Length(V.DictValues) + 1);
  V.Keys[High(V.Keys)] := Key;
  V.DictValues[High(V.DictValues)] := Val;
end;

function PickleDictGet(const V, Key: TPickleValue;
  out Val: TPickleValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  Val := BlankPickle;
  for I := 0 to High(V.Keys) do
    if PickleEqual(V.Keys[I], Key) then
    begin
      Val := V.DictValues[I];
      Exit(True);
    end;
end;

function PickleDateTimeText(const V: TPickleValue): string;
var
  AbsOff, OffH, OffM, OffS, OffUs: Int64;
  SignC: Char;
begin
  Result := Format('%.4d-%.2d-%.2d',
    [V.DTYear, V.DTMonth, V.DTDay]);
  if V.Kind = pkDate then
    Exit;
  if V.Kind = pkTime then
    Result := ''
  else
    Result := Result + 'T';
  Result := Result + Format('%.2d:%.2d:%.2d',
    [V.DTHour, V.DTMinute, V.DTSecond]);
  if V.DTMicro <> 0 then
    Result := Result + Format('.%.6d', [V.DTMicro]);
  { the offset of a ZoneInfo needs its rules }
  if V.DTHasTZ and
    (V.DTZoneKind in [pzZoneInfo, pzZoneInfoNoCache]) then
    Result := Result + '[' + V.DTZoneName + ']'
  else if V.DTHasTZ then
  begin
    { the sign stands in front, so take the size without it }
    if V.DTOffsetMicros < 0 then
    begin
      SignC := '-';
      AbsOff := -V.DTOffsetMicros;
    end
    else
    begin
      SignC := '+';
      AbsOff := V.DTOffsetMicros;
    end;
    { split into hours, minutes, seconds and the rest }
    OffH := AbsOff div 3600000000;
    AbsOff := AbsOff - OffH * 3600000000;
    OffM := AbsOff div 60000000;
    AbsOff := AbsOff - OffM * 60000000;
    OffS := AbsOff div 1000000;
    OffUs := AbsOff - OffS * 1000000;
    Result := Result + SignC + Format('%.2d:%.2d',
      [OffH, OffM]);
    { most zones have no seconds }
    if (OffS <> 0) or (OffUs <> 0) then
    begin
      Result := Result + Format(':%.2d', [OffS]);
      if OffUs <> 0 then
        Result := Result + Format('.%.6d', [OffUs]);
    end;
  end;
end;

function FloatBitsEq(X, Y: Double): Boolean;
begin
  Result := FloatBitsOf(X) = FloatBitsOf(Y);
end;

function PickleEqual(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    pkNone: Result := True;
    pkBool: Result := A.BoolValue = B.BoolValue;
    pkInt: Result := BigEqual(A.IntValue, B.IntValue);
    pkFloat:
      { here one NaN is equal to another, so a round trip can be tested }
      if MathX.IsNaN(A.FloatValue) and
        MathX.IsNaN(B.FloatValue) then
        Result := True
      else
        { by the bits, so 0.0 and -0.0 differ }
        Result := FloatBitsEq(A.FloatValue, B.FloatValue);
    pkStr: Result := A.StringValue = B.StringValue;
    pkBytes, pkByteArray:
    begin
      Result := Length(A.DataValue) = Length(B.DataValue);
      if Result then
        for I := 0 to High(A.DataValue) do
          if A.DataValue[I] <> B.DataValue[I] then
            Exit(False);
    end;
    pkList, pkTuple:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit(False);
      for I := 0 to High(A.Items) do
        if not PickleEqual(A.Items[I], B.Items[I]) then
          Exit(False);
    end;
    { the order does not count }
    pkSet, pkFrozenSet:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit(False);
      for I := 0 to High(A.Items) do
      begin
        Found := False;
        for J := 0 to High(B.Items) do
          if PickleEqual(A.Items[I], B.Items[J]) then
          begin
            Found := True;
            Break;
          end;
        if not Found then
          Exit(False);
      end;
    end;
    { the order does not count, but both must match }
    pkDict:
    begin
      if Length(A.Keys) <> Length(B.Keys) then
        Exit(False);
      for I := 0 to High(A.Keys) do
      begin
        Found := False;
        for J := 0 to High(B.Keys) do
          if PickleEqual(A.Keys[I], B.Keys[J]) then
          begin
            Found := True;
            if not PickleEqual(A.DictValues[I],
              B.DictValues[J]) then
              Exit(False);
            Break;
          end;
        if not Found then
          Exit(False);
      end;
    end;
    { fields that a date or a time does not have are 0 }
    pkDate, pkTime, pkDateTime:
      Result := (A.DTYear = B.DTYear) and
        (A.DTMonth = B.DTMonth) and (A.DTDay = B.DTDay) and
        (A.DTHour = B.DTHour) and (A.DTMinute = B.DTMinute) and
        (A.DTSecond = B.DTSecond) and
        (A.DTMicro = B.DTMicro) and
        (A.DTHasTZ = B.DTHasTZ) and
        (A.DTFold = B.DTFold) and
        { a zone only counts if there is one }
        ((not A.DTHasTZ) or SameZone(A, B));
    pkTimedelta:
      Result := (A.TDDays = B.TDDays) and
        (A.TDSeconds = B.TDSeconds) and
        (A.TDMicros = B.TDMicros);
    pkGlobal:
      Result := (A.GlobalModule = B.GlobalModule) and
        (A.GlobalName = B.GlobalName);
    pkTZOffset:
      Result := SameZone(A, B);
  else
    Result := False;
  end;
end;

{ ---- encode_long / decode_long (CPython pickle.py) ---- }

function PickleTupleOf(const Item: TPickleValue): TPickleValue;
begin
  Result := PickleTuple;
  PickleListAppend(Result, Item);
end;

{ ---- pickler ---- }

type
  { which value has which number in the stream }
  TMemoEntry = record
    Key: string;
    Idx: Integer;
  end;

  TMemoArray = array of TMemoEntry;

  TPickler = class
  private
    FOut: TMemoryStream;
    FFrame: TMemoryStream;
    FProto: Integer;
    FBin: Boolean;
    FMemo: TMemoArray;
    FMemoCount: Integer;
    procedure WriteData(const Data: TByteArray);
    procedure WriteByte(B: Byte);
    procedure WriteText(const S: string);
    procedure CommitFrame(Force: Boolean);
    procedure StartFraming;
    procedure EndFraming;
    procedure WriteLargeBytes(const Header,
      Payload: TByteArray);
    function PutOpcode(Idx: Integer): TByteArray;
    function GetOpcode(Idx: Integer): TByteArray;
    procedure MemoizeKey(const Key: string);
    function MemoLookup(const Key: string;
      out Idx: Integer): Boolean;
    function ScalarMemoKey(const V: TPickleValue;
      out Key: string): Boolean;
    function SharesByValue(const V: TPickleValue): Boolean;
    function MemoKeyFor(const V: TPickleValue): string;
    procedure SaveValue(const V: TPickleValue);
    procedure SaveLong(const V: TBigNum);
    procedure SaveFloat(V: Double);
    procedure SaveStr(const V: TPickleValue);
    procedure SaveBytes(const V: TPickleValue);
    procedure SaveByteArray(const V: TPickleValue);
    procedure SaveTuple(const V: TPickleValue);
    procedure SaveList(const V: TPickleValue);
    procedure SaveDict(const V: TPickleValue);
    procedure SaveSet(const V: TPickleValue;
      Frozen: Boolean);
    procedure BatchAppends(const Items: array of TPickleValue;
      Count: Integer);
    procedure BatchSetItems(const V: TPickleValue);
    procedure SaveGlobalFunc(const ModuleName, Name: string);
    procedure SaveReduceGlobal(const ModuleName, Name: string;
      const Args: TPickleValue;
      const ResultMemoKey: string);
    procedure SaveDateTime(const V: TPickleValue);
    procedure SaveZoneInfo(const V: TPickleValue);
    procedure SaveTimedelta(const V: TPickleValue);
    procedure SaveTZ(const V: TPickleValue);
  public
    constructor Create(Protocol: Integer);
    destructor Destroy; override;
    function Dump(const V: TPickleValue): TByteArray;
  end;

constructor TPickler.Create(Protocol: Integer);
begin
  inherited Create;
  { a negative number asks for the highest protocol }
  if Protocol < 0 then
    Protocol := 5;
  if Protocol > 5 then
    raise EPickleValueError.Create(
      'pickle protocol must be <= 5');
  FProto := Protocol;
  { protocol 0 is made of text, all others of bytes }
  FBin := Protocol >= 1;
  FOut := TMemoryStream.Create;
  FFrame := nil;
  FMemo := nil;
  FMemoCount := 0;
end;

destructor TPickler.Destroy;
begin
  { only there if something went wrong }
  if FFrame <> nil then
    FFrame.Free;
  FOut.Free;
  inherited Destroy;
end;

procedure TPickler.WriteData(const Data: TByteArray);
begin
  if Length(Data) = 0 then
    Exit;
  { with protocol 4 all goes through the current frame }
  if FFrame <> nil then
    FFrame.Write(Data[0], Length(Data))
  else
    FOut.Write(Data[0], Length(Data));
end;

procedure TPickler.WriteByte(B: Byte);
var
  Arr: TByteArray;
begin
  SetLength(Arr, 1);
  Arr[0] := B;
  WriteData(Arr);
end;

procedure TPickler.WriteText(const S: string);
begin
  WriteData(TextBytes(S));
end;

procedure TPickler.CommitFrame(Force: Boolean);
var
  Data: TByteArray;
  Header: TByteArray;
begin
  if FFrame = nil then
    Exit;
  { about 64 KB for one frame }
  if (FFrame.Position >= 65536) or Force then
  begin
    SetLength(Data, FFrame.Position);
    if Length(Data) > 0 then
    begin
      FFrame.Position := 0;
      FFrame.Read(Data[0], Length(Data));
    end;
    { a very short frame would not pay for its head }
    if Length(Data) >= 4 then
    begin
      Header := nil;
      { FRAME }
      AppendByte(Header, Byte($95));
      AppendU64LE(Header, UInt64(Length(Data)));
      FOut.Write(Header[0], Length(Header));
    end;
    if Length(Data) > 0 then
      FOut.Write(Data[0], Length(Data));
    { begin the next one }
    FFrame.Free;
    FFrame := TMemoryStream.Create;
  end;
end;

procedure TPickler.StartFraming;
begin
  FFrame := TMemoryStream.Create;
end;

procedure TPickler.EndFraming;
begin
  if (FFrame <> nil) and (FFrame.Position > 0) then
  begin
    CommitFrame(True);
    FFrame.Free;
    FFrame := nil;
  end;
end;

procedure TPickler.WriteLargeBytes(const Header,
  Payload: TByteArray);
begin
  { a frame ends first, as large data stands outside of frames }
  if FFrame <> nil then
    CommitFrame(True);
  if Length(Header) > 0 then
    FOut.Write(Header[0], Length(Header));
  if Length(Payload) > 0 then
    FOut.Write(Payload[0], Length(Payload));
end;

function TPickler.PutOpcode(Idx: Integer): TByteArray;
begin
  Result := nil;
  if FProto >= 4 then
    { MEMOIZE counts by itself, so it needs no number }
    AppendByte(Result, Byte($94))
  else if FBin then
  begin
    if Idx < 256 then
    begin
      { BINPUT, with a number of one byte }
      AppendByte(Result, Byte($71));
      AppendU8(Result, UInt32(Idx));
    end
    else
    begin
      { LONG_BINPUT, with four bytes }
      AppendByte(Result, Byte($72));
      AppendU32LE(Result, UInt32(Idx));
    end;
  end
  else
    AppendText(Result, 'p' + IntToStr(Idx) + #10);
end;

function TPickler.GetOpcode(Idx: Integer): TByteArray;
begin
  Result := nil;
  if FBin then
  begin
    if Idx < 256 then
    begin
      { BINGET, with a number of one byte }
      AppendByte(Result, Byte($68));
      AppendU8(Result, UInt32(Idx));
    end
    else
    begin
      { LONG_BINGET, with four bytes }
      AppendByte(Result, Byte($6A));
      AppendU32LE(Result, UInt32(Idx));
    end;
  end
  else
    AppendText(Result, 'g' + IntToStr(Idx) + #10);
end;

procedure TPickler.MemoizeKey(const Key: string);
var
  Idx: Integer;
begin
  { the numbers just count up }
  Idx := FMemoCount;
  Inc(FMemoCount);
  SetLength(FMemo, Length(FMemo) + 1);
  FMemo[High(FMemo)].Key := Key;
  FMemo[High(FMemo)].Idx := Idx;
  WriteData(PutOpcode(Idx));
end;

function TPickler.MemoLookup(const Key: string;
  out Idx: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Idx := 0;
  for I := 0 to High(FMemo) do
    if FMemo[I].Key = Key then
    begin
      Idx := FMemo[I].Idx;
      Exit(True);
    end;
end;

function TPickler.ScalarMemoKey(const V: TPickleValue;
  out Key: string): Boolean;
begin
  Result := True;
  Key := '';
  case V.Kind of
    { a letter for the kind, so two kinds never have the same key }
    pkStr:
      Key := 'S' + IntToStr(Length(V.StringValue)) + ':' +
        V.StringValue;
    pkBytes:
      Key := 'B' + IntToStr(Length(V.DataValue)) + ':' +
        BytesToText(V.DataValue);
    pkByteArray:
      Key := 'Y' + IntToStr(Length(V.DataValue)) + ':' +
        BytesToText(V.DataValue);
    pkTZOffset:
      Key := 'Z' + IntToStr(V.DTOffsetMicros) + V.DTZoneName;
    pkGlobal:
      Key := 'G' + V.GlobalModule + '.' + V.GlobalName;
  else
    Result := False;
  end;
  if V.Kind = pkFloat then
    Result := False;
end;

{ CPython's memo is keyed by object identity. The tree model
  shares by value exactly the objects that are shared in CPython:
  str and bytes leaves (one object per distinct value, as interned
  or reused objects are), globals, the timezone.utc singleton and
  the zones that ZoneInfo keeps in its cache. bytearray, date, time,
  datetime, timedelta and other timezone values are distinct objects per occurrence, as are reduce payloads the
  pickler builds itself (Fresh). }
function TPickler.SharesByValue(const V: TPickleValue): Boolean;
begin
  if V.Fresh then
    Exit(False);
  case V.Kind of
    pkStr, pkBytes, pkGlobal:
      Result := True;
    pkTZOffset:
      { timezone.utc, or a ZoneInfo from the cache }
      Result := (V.DTZoneKind = pzZoneInfo) or
        ((V.DTZoneKind = pzOffset) and (V.DTOffsetMicros = 0));
  else
    Result := False;
  end;
end;

function TPickler.MemoKeyFor(const V: TPickleValue): string;
begin
  if not (SharesByValue(V) and ScalarMemoKey(V, Result)) then
    { a key that nothing else can have }
    Result := 'F' + IntToStr(FMemoCount);
end;

procedure TPickler.SaveLong(const V: TBigNum);
var
  Enc: TByteArray;
  MagVal, Small: Int64;
  N: Integer;
begin
  MagVal := 0;
  { Int64 is enough for all of the short forms }
  if BigBitLength(V) <= 32 then
    MagVal := BigToInt64(BigAbs(V));
  if FBin then
  begin
    if not V.Negative then
    begin
      { one byte: BININT1 }
      if (BigBitLength(V) <= 32) and (MagVal <= $FF) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4B));
        AppendU8(Enc, UInt32(MagVal));
        WriteData(Enc);
        Exit;
      end;
      { two bytes: BININT2 }
      if (BigBitLength(V) <= 32) and (MagVal <= $FFFF) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4D));
        AppendU16LE(Enc, UInt32(MagVal));
        WriteData(Enc);
        Exit;
      end;
      { four bytes: BININT }
      if (BigBitLength(V) <= 32) and
        (MagVal <= 2147483647) then
      begin
        Enc := nil;
        AppendByte(Enc, Byte($4A));
        AppendI32LE(Enc, Int32(MagVal));
        WriteData(Enc);
        Exit;
      end;
    end
    { there is only one short form for negative numbers }
    else if (BigBitLength(V) <= 32) and
      (MagVal <= 2147483648) then
    begin
      Enc := nil;
      AppendByte(Enc, Byte($4A));
      AppendI32LE(Enc, Int32(-MagVal));
      WriteData(Enc);
      Exit;
    end;
  end;
  if FProto >= 2 then
  begin
    Enc := EncodeLong(V);
    N := Length(Enc);
    { up to 255 bytes: LONG1 }
    if N < 256 then
    begin
      WriteByte(Byte($8A));
      WriteByte(Byte(N));
      WriteData(Enc);
    end
    else
    begin
      Enc := nil;
      { any size: LONG4 }
      AppendByte(Enc, Byte($8B));
      AppendI32LE(Enc, Int32(N));
      AppendBytesLocal(Enc, EncodeLong(V));
      WriteData(Enc);
    end;
    Exit;
  end;
  { protocols 0 and 1 write the number as text }
  Small := 0;
  if BigBitLength(V) <= 32 then
  begin
    if V.Negative then
      Small := -MagVal
    else
      Small := MagVal;
    if (Small >= -2147483648) and (Small <= 2147483647) then
    begin
      WriteText('I' + IntToStr(Small) + #10);
      Exit;
    end;
  end;
  { the L at the end marks a long, as in Python 2 }
  WriteText('L' + BigToString(V) + 'L' + #10);
end;

procedure TPickler.SaveFloat(V: Double);
var
  Bits: UInt64;
  Enc: TByteArray;
  I: Integer;
begin
  if FBin then
  begin
    Bits := FloatBitsOf(V);
    Enc := nil;
    { BINFLOAT, here with the high byte first }
    AppendByte(Enc, Byte($47));
    for I := 7 downto 0 do
      AppendByte(Enc, Byte((Bits shr (I * 8)) and $FF));
    WriteData(Enc);
  end
  else
    WriteText('F' + Json.PythonFloatRepr(V) + #10);
end;

procedure TPickler.SaveStr(const V: TPickleValue);
var
  Encoded: TByteArray;
  Header: TByteArray;
begin
  Encoded := TextBytes(V.StringValue);
  if FBin then
  begin
    { a short text needs only one byte for its length }
    if (Length(Encoded) <= $FF) and (FProto >= 4) then
    begin
      Header := nil;
      AppendByte(Header, Byte($8C));
      AppendU8(Header, UInt32(Length(Encoded)));
      WriteData(Header);
      WriteData(Encoded);
    end
    { so large that it stands outside of the frame }
    else if Length(Encoded) >= 65536 then
    begin
      { BINUNICODE }
      Header := nil;
      AppendByte(Header, Byte($58));
      AppendU32LE(Header, UInt32(Length(Encoded)));
      WriteLargeBytes(Header, Encoded);
    end
    else
    begin
      Header := nil;
      AppendByte(Header, Byte($58));
      AppendU32LE(Header, UInt32(Length(Encoded)));
      WriteData(Header);
      WriteData(Encoded);
    end;
  end
  else
  begin
    { UNICODE, up to the end of the line }
    WriteByte(Byte($56));
    WriteText(Proto0EscapeStr(V.StringValue));
    WriteByte(10);
  end;
  MemoizeKey(MemoKeyFor(V));
end;

procedure TPickler.SaveBytes(const V: TPickleValue);
var
  Header: TByteArray;
  Arg1, Arg2, Args: TPickleValue;
begin
  { no code for bytes yet: write a call that makes them }
  if FProto < 3 then
  begin
    if Length(V.DataValue) = 0 then
    begin
      Args := PickleTuple;
      SaveReduceGlobal('builtins', 'bytes', Args, MemoKeyFor(V));
    end
    else
    begin
      { PyUnicode_DecodeLatin1 makes a new str unless it is one
        of the one-character singletons; 'latin1' is interned }
      Arg1 := PickleStr(Latin1StringOf(V.DataValue));
      Arg1.Fresh := Length(V.DataValue) > 1;
      Arg2 := PickleStr('latin1');
      Args := PickleTuple;
      PickleListAppend(Args, Arg1);
      PickleListAppend(Args, Arg2);
      SaveReduceGlobal('_codecs', 'encode', Args, MemoKeyFor(V));
    end;
    Exit;
  end;
  { SHORT_BINBYTES }
  if Length(V.DataValue) <= $FF then
  begin
    Header := nil;
    AppendByte(Header, Byte($43));
    AppendU8(Header, UInt32(Length(V.DataValue)));
    WriteData(Header);
    WriteData(V.DataValue);
  end
  { BINBYTES, outside of the frame }
  else if Length(V.DataValue) >= 65536 then
  begin
    Header := nil;
    AppendByte(Header, Byte($42));
    AppendU32LE(Header, UInt32(Length(V.DataValue)));
    WriteLargeBytes(Header, V.DataValue);
  end
  else
  begin
    Header := nil;
    AppendByte(Header, Byte($42));
    AppendU32LE(Header, UInt32(Length(V.DataValue)));
    WriteData(Header);
    WriteData(V.DataValue);
  end;
  MemoizeKey(MemoKeyFor(V));
end;

procedure TPickler.SaveByteArray(const V: TPickleValue);
var
  Header: TByteArray;
  Args, Inner: TPickleValue;
begin
  { no code for it yet: write a call that makes it }
  if FProto < 5 then
  begin
    Args := PickleTuple;
    if Length(V.DataValue) > 0 then
    begin
      { save_bytearray: PyBytes_FromObject makes a new bytes }
      Inner := PickleBytes(V.DataValue);
      Inner.Fresh := True;
      PickleListAppend(Args, Inner);
    end;
    SaveReduceGlobal('builtins', 'bytearray', Args, MemoKeyFor(V));
    Exit;
  end;
  Header := nil;
  { BYTEARRAY8 }
  AppendByte(Header, Byte($96));
  AppendU64LE(Header, UInt64(Length(V.DataValue)));
  if Length(V.DataValue) >= 65536 then
    WriteLargeBytes(Header, V.DataValue)
  else
  begin
    WriteData(Header);
    WriteData(V.DataValue);
  end;
  MemoizeKey(MemoKeyFor(V));
end;

procedure TPickler.SaveTuple(const V: TPickleValue);
var
  I: Integer;
  Key: string;
begin
  { the empty tuple is not remembered }
  if Length(V.Items) = 0 then
  begin
    if FBin then
      { EMPTY_TUPLE }
      WriteByte(Byte($29))
    else
    begin
      { MARK and TUPLE }
      WriteByte(Byte($28));
      WriteByte(Byte($74));
    end;
    Exit;
  end;
  { these have codes of their own, without a mark }
  if (Length(V.Items) <= 3) and (FProto >= 2) then
  begin
    for I := 0 to High(V.Items) do
      SaveValue(V.Items[I]);
    { TUPLE1, TUPLE2 or TUPLE3 }
    WriteByte(Byte($84 + Length(V.Items)));
    Key := 'C' + IntToStr(FMemoCount);
    MemoizeKey(Key);
    Exit;
  end;
  { MARK, then the items, then TUPLE }
  WriteByte(Byte($28));
  for I := 0 to High(V.Items) do
    SaveValue(V.Items[I]);
  WriteByte(Byte($74));
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
end;

procedure TPickler.BatchAppends(
  const Items: array of TPickleValue; Count: Integer);
var
  I, J, BatchEnd: Integer;
begin
  if Count = 0 then
    Exit;
  if not FBin then
  begin
    for I := 0 to Count - 1 do
    begin
      SaveValue(Items[I]);
      { APPEND for each single item }
      WriteByte(Byte($61));
    end;
    Exit;
  end;
  { batch_list_exact (Modules/_pickle.c, what pickle.dumps runs):
    a one-item list uses APPEND; otherwise every batch, the last
    one included, is MARK ... APPENDS }
  if Count = 1 then
  begin
    SaveValue(Items[0]);
    WriteByte(Byte($61));
    Exit;
  end;
  I := 0;
  repeat
    { at most 1000 items at a time }
    BatchEnd := I + 1000;
    if BatchEnd > Count then
      BatchEnd := Count;
    WriteByte(Byte($28));
    for J := I to BatchEnd - 1 do
      SaveValue(Items[J]);
    { APPENDS }
    WriteByte(Byte($65));
    I := BatchEnd;
  until I >= Count;
end;

procedure TPickler.SaveList(const V: TPickleValue);
var
  Key: string;
begin
  if FBin then
    { EMPTY_LIST }
    WriteByte(Byte($5D))
  else
  begin
    { MARK and LIST }
    WriteByte(Byte($28));
    WriteByte(Byte($6C));
  end;
  { before the items, as Python numbers it first }
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  BatchAppends(V.Items, Length(V.Items));
end;

procedure TPickler.BatchSetItems(const V: TPickleValue);
var
  I, J, BatchEnd, N: Integer;
begin
  if Length(V.Keys) = 0 then
    Exit;
  if not FBin then
  begin
    for I := 0 to High(V.Keys) do
    begin
      SaveValue(V.Keys[I]);
      SaveValue(V.DictValues[I]);
      { SETITEM for each single pair }
      WriteByte(Byte($73));
    end;
    Exit;
  end;
  { batch_dict_exact: a one-item dict uses SETITEM; otherwise
    MARK ... SETITEMS batches repeat while the last batch was
    full, so a multiple of 1000 items ends with an empty batch }
  if Length(V.Keys) = 1 then
  begin
    SaveValue(V.Keys[0]);
    SaveValue(V.DictValues[0]);
    WriteByte(Byte($73));
    Exit;
  end;
  I := 0;
  repeat
    BatchEnd := I + 1000;
    if BatchEnd > Length(V.Keys) then
      BatchEnd := Length(V.Keys);
    N := BatchEnd - I;
    WriteByte(Byte($28));
    for J := I to BatchEnd - 1 do
    begin
      SaveValue(V.Keys[J]);
      SaveValue(V.DictValues[J]);
    end;
    { SETITEMS }
    WriteByte(Byte($75));
    I := BatchEnd;
  until N < 1000;
end;

procedure TPickler.SaveDict(const V: TPickleValue);
var
  Key: string;
begin
  if FBin then
    { EMPTY_DICT }
    WriteByte(Byte($7D))
  else
  begin
    { MARK and DICT }
    WriteByte(Byte($28));
    WriteByte(Byte($64));
  end;
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  BatchSetItems(V);
end;

procedure TPickler.SaveSet(const V: TPickleValue;
  Frozen: Boolean);
var
  I, J, BatchEnd, N: Integer;
  Key: string;
  ListArg, Args: TPickleValue;
begin
  { no code for sets yet: write a call with a list }
  if FProto < 4 then
  begin
    ListArg := PickleList;
    ListArg.Items := Copy(V.Items);
    Args := PickleTupleOf(ListArg);
    Key := 'C' + IntToStr(FMemoCount);
    if Frozen then
      SaveReduceGlobal('builtins', 'frozenset', Args, Key)
    else
      SaveReduceGlobal('builtins', 'set', Args, Key);
    Exit;
  end;
  if Frozen then
  begin
    { a frozen set cannot grow, so all its items come first }
    WriteByte(Byte($28));
    for I := 0 to High(V.Items) do
      SaveValue(V.Items[I]);
    { FROZENSET }
    WriteByte(Byte($91));
    Key := 'C' + IntToStr(FMemoCount);
    MemoizeKey(Key);
    Exit;
  end;
  { EMPTY_SET }
  WriteByte(Byte($8F));
  Key := 'C' + IntToStr(FMemoCount);
  MemoizeKey(Key);
  { save_set: MARK ... ADDITEMS batches repeat while the last
    batch was full (a multiple of 1000 ends with an empty batch) }
  if Length(V.Items) = 0 then
    Exit;
  I := 0;
  repeat
    BatchEnd := I + 1000;
    if BatchEnd > Length(V.Items) then
      BatchEnd := Length(V.Items);
    N := BatchEnd - I;
    WriteByte(Byte($28));
    for J := I to BatchEnd - 1 do
      SaveValue(V.Items[J]);
    { ADDITEMS }
    WriteByte(Byte($90));
    I := BatchEnd;
  until N < 1000;
end;

function IsAsciiText(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= $80 then
      Exit(False);
  Result := True;
end;

procedure TPickler.SaveGlobalFunc(const ModuleName,
  Name: string);
var
  Key, ModKey, NameKey: string;
  Idx: Integer;
  ModVal, NameVal: TPickleValue;
  Encoded: TByteArray;
  Header: TByteArray;
begin
  Key := 'G' + ModuleName + '.' + Name;
  { written before, so only point to it }
  if MemoLookup(Key, Idx) then
  begin
    WriteData(GetOpcode(Idx));
    Exit;
  end;
  if FProto >= 4 then
  begin
    { CPython memoizes module/name strings by identity:
      the module string (a sys.modules key) dedups across
      globals of the same module, while the name string is
      a distinct object even when equal to the module. }
    ModKey := 'M' + ModuleName;
    if MemoLookup(ModKey, Idx) then
      WriteData(GetOpcode(Idx))
    else
    begin
      ModVal := PickleStr(ModuleName);
      Encoded := TextBytes(ModVal.StringValue);
      Header := nil;
      if Length(Encoded) <= $FF then
      begin
        AppendByte(Header, Byte($8C));
        AppendU8(Header, UInt32(Length(Encoded)));
      end
      else
      begin
        AppendByte(Header, Byte($58));
        AppendU32LE(Header, UInt32(Length(Encoded)));
      end;
      WriteData(Header);
      WriteData(Encoded);
      MemoizeKey(ModKey);
    end;
    NameKey := 'N' + ModuleName + '.' + Name;
    if MemoLookup(NameKey, Idx) then
      WriteData(GetOpcode(Idx))
    else
    begin
      NameVal := PickleStr(Name);
      Encoded := TextBytes(NameVal.StringValue);
      Header := nil;
      if Length(Encoded) <= $FF then
      begin
        AppendByte(Header, Byte($8C));
        AppendU8(Header, UInt32(Length(Encoded)));
      end
      else
      begin
        AppendByte(Header, Byte($58));
        AppendU32LE(Header, UInt32(Length(Encoded)));
      end;
      WriteData(Header);
      WriteData(Encoded);
      MemoizeKey(NameKey);
    end;
    { STACK_GLOBAL takes both names from the stack }
    WriteByte(Byte($93));
  end
  else
  begin
    { save_global: protocols 0-2 write identifiers as
      ASCII and refuse anything else. }
    if FProto < 3 then
    begin
      if not IsAsciiText(ModuleName) then
        raise EPicklingError.Create(Format(
          'can''t pickle module identifier ''%s'' using ' +
          'pickle protocol %d', [ModuleName, FProto]));
      if not IsAsciiText(Name) then
        raise EPicklingError.Create(Format(
          'can''t pickle global identifier ''%s'' using ' +
          'pickle protocol %d', [Name, FProto]));
    end;
    { GLOBAL, with both names as lines }
    WriteByte(Byte($63));
    { the name of this module in Python 2 }
    if (ModuleName = 'builtins') and (FProto < 3) then
      WriteText('__builtin__' + #10 + Name + #10)
    else
      WriteText(ModuleName + #10 + Name + #10);
  end;
  MemoizeKey(Key);
end;

procedure TPickler.SaveReduceGlobal(const ModuleName,
  Name: string; const Args: TPickleValue;
  const ResultMemoKey: string);
begin
  SaveGlobalFunc(ModuleName, Name);
  SaveValue(Args);
  { REDUCE calls the function with its arguments }
  WriteByte(Byte($52));
  if ResultMemoKey <> '' then
    MemoizeKey(ResultMemoKey)
  else
    MemoizeKey('C' + IntToStr(FMemoCount));
end;

function PickleDateTimeState(const V: TPickleValue;
  Protocol: Integer): TByteArray;
var
  FoldBit: Integer;
begin
  Result := nil;
  { the fold is the highest bit of the month of a datetime,
    or of the hour of a time; old protocols leave it out }
  FoldBit := 0;
  if (V.DTFold <> 0) and (Protocol > 3) then
    FoldBit := $80;
  { the high byte comes first in all parts }
  if V.Kind <> pkTime then
  begin
    AppendByte(Result, Byte((V.DTYear shr 8) and $FF));
    AppendByte(Result, Byte(V.DTYear and $FF));
    AppendByte(Result, Byte(V.DTMonth or FoldBit));
    AppendByte(Result, Byte(V.DTDay));
    FoldBit := 0;
  end;
  if V.Kind = pkDate then
    Exit;
  AppendByte(Result, Byte(V.DTHour or FoldBit));
  AppendByte(Result, Byte(V.DTMinute));
  AppendByte(Result, Byte(V.DTSecond));
  AppendByte(Result, Byte((V.DTMicro shr 16) and $FF));
  AppendByte(Result, Byte((V.DTMicro shr 8) and $FF));
  AppendByte(Result, Byte(V.DTMicro and $FF));
end;

procedure TPickler.SaveTimedelta(const V: TPickleValue);
var
  Args: TPickleValue;
begin
  Args := PickleTuple;
  PickleListAppend(Args, PickleInt(V.TDDays));
  PickleListAppend(Args, PickleInt(V.TDSeconds));
  PickleListAppend(Args, PickleInt(V.TDMicros));
  SaveReduceGlobal('datetime', 'timedelta', Args, MemoKeyFor(V));
end;

procedure TPickler.SaveTZ(const V: TPickleValue);
var
  TD, Args: TPickleValue;
begin
  if V.DTZoneKind in [pzZoneInfo, pzZoneInfoNoCache] then
  begin
    SaveZoneInfo(V);
    Exit;
  end;
  TD := PickleTimedelta(0, 0, V.DTOffsetMicros);
  TD.Fresh := True;
  Args := PickleTupleOf(TD);
  { a name can be empty and still be there }
  if V.DTZoneKind = pzNamed then
    PickleListAppend(Args, PickleStr(V.DTZoneName));
  { only timezone.utc is a shared singleton }
  SaveReduceGlobal('datetime', 'timezone', Args, MemoKeyFor(V));
end;

procedure TPickler.SaveZoneInfo(const V: TPickleValue);
var
  Method, Args: TPickleValue;
begin
  { ZoneInfo.__reduce__ gives the method _unpickle of the
    class, which itself is written as getattr(ZoneInfo, ...)
    in every protocol }
  Method := PickleStr('_unpickle');
  Method.Fresh := True;
  Args := PickleTupleOf(PickleGlobal('zoneinfo', 'ZoneInfo'));
  PickleListAppend(Args, Method);
  SaveReduceGlobal('builtins', 'getattr', Args, '');
  Args := PickleTupleOf(PickleStr(V.DTZoneName));
  PickleListAppend(Args,
    PickleInt(Ord(V.DTZoneKind = pzZoneInfo)));
  SaveValue(Args);
  { REDUCE calls the method with its arguments }
  WriteByte(Byte($52));
  MemoizeKey(MemoKeyFor(V));
end;

procedure TPickler.SaveDateTime(const V: TPickleValue);
var
  State: TByteArray;
  StateVal, Args: TPickleValue;
  Key: string;
begin
  Key := MemoKeyFor(V);
  State := PickleDateTimeState(V, FProto);
  { the state bytes of datetime.__reduce_ex__ are a new object }
  StateVal := PickleBytes(State);
  StateVal.Fresh := True;
  Args := PickleTuple;
  PickleListAppend(Args, StateVal);
  if V.DTHasTZ then
    PickleListAppend(Args, PickleZoneOf(V));
  case V.Kind of
    pkDate: SaveReduceGlobal('datetime', 'date', Args, Key);
    pkTime: SaveReduceGlobal('datetime', 'time', Args, Key);
  else
    SaveReduceGlobal('datetime', 'datetime', Args, Key);
  end;
end;

procedure TPickler.SaveValue(const V: TPickleValue);
var
  Key: string;
  Idx: Integer;
begin
  { between two values is the place to end a frame }
  CommitFrame(False);
  if SharesByValue(V) and ScalarMemoKey(V, Key) then
  begin
    { the same object again, so only point to it }
    if MemoLookup(Key, Idx) then
    begin
      WriteData(GetOpcode(Idx));
      Exit;
    end;
  end;
  case V.Kind of
    { NONE }
    pkNone: WriteByte(Byte($4E));
    pkBool:
      if FProto >= 2 then
      begin
        if V.BoolValue then
          { NEWTRUE }
          WriteByte(Byte($88))
        else
          { NEWFALSE }
          WriteByte(Byte($89));
      end
      else if V.BoolValue then
        { written like the number 1, but with a 0 in front }
        WriteText('I01' + #10)
      else
        WriteText('I00' + #10);
    pkInt: SaveLong(V.IntValue);
    pkFloat: SaveFloat(V.FloatValue);
    pkStr: SaveStr(V);
    pkBytes: SaveBytes(V);
    pkByteArray: SaveByteArray(V);
    pkList: SaveList(V);
    pkTuple: SaveTuple(V);
    pkDict: SaveDict(V);
    pkSet: SaveSet(V, False);
    pkFrozenSet: SaveSet(V, True);
    pkDate, pkTime, pkDateTime: SaveDateTime(V);
    pkTimedelta: SaveTimedelta(V);
    pkTZOffset: SaveTZ(V);
    pkGlobal: SaveGlobalFunc(V.GlobalModule, V.GlobalName);
  else
    raise EPicklingError.Create('unsupported pickle value kind');
  end;
end;

function TPickler.Dump(const V: TPickleValue): TByteArray;
begin
  Result := nil;
  if FProto >= 2 then
  begin
    { PROTO, with the number of the protocol }
    WriteByte(Byte($80));
    WriteByte(Byte(FProto));
  end;
  if FProto >= 4 then
    StartFraming;
  SaveValue(V);
  { STOP }
  WriteByte(Byte($2E));
  if FProto >= 4 then
    EndFraming;
  FOut.Position := 0;
  SetLength(Result, FOut.Size);
  if FOut.Size > 0 then
    FOut.Read(Result[0], FOut.Size);
end;

function PickleDumps(const V: TPickleValue;
  Protocol: Integer): TByteArray;
var
  P: TPickler;
begin
  P := TPickler.Create(Protocol);
  try
    Result := P.Dump(V);
  finally
    P.Free;
  end;
end;

{ ---- CPython-compatible error helpers (unpickler) ---- }

{ The unpickler's error behaviour follows CPython's C
  accelerator (Modules/_pickle.c, 3.12), which is what
  pickle.loads() runs; the pure-Python _Unpickler surfaces
  bare IndexError/KeyError for the same malformed input. }

function PickleTypeName(const V: TPickleValue): string;
begin
  case V.Kind of
    pkNone: Result := 'NoneType';
    pkBool: Result := 'bool';
    pkInt: Result := 'int';
    pkFloat: Result := 'float';
    pkStr: Result := 'str';
    pkBytes: Result := 'bytes';
    pkByteArray: Result := 'bytearray';
    pkList: Result := 'list';
    pkTuple: Result := 'tuple';
    pkDict: Result := 'dict';
    pkSet: Result := 'set';
    pkFrozenSet: Result := 'frozenset';
    pkDateTime: Result := 'datetime.datetime';
    pkTimedelta: Result := 'datetime.timedelta';
    pkTZOffset:
      if V.DTZoneKind in [pzOffset, pzNamed] then
        Result := 'datetime.timezone'
      else
        Result := 'zoneinfo.ZoneInfo';
    pkDate: Result := 'datetime.date';
    pkTime: Result := 'datetime.time';
    pkObject: Result := V.GlobalName;
  else
    Result := 'type';
  end;
end;

function PickleErrorName(E: Exception): string;
begin
  if E is EUnpicklingError then
    Result := 'UnpicklingError'
  else if E is EPicklingError then
    Result := 'PicklingError'
  else if E is EPickleEOFError then
    Result := 'EOFError'
  else if E is EPickleUnicodeDecodeError then
    Result := 'UnicodeDecodeError'
  else if E is EPickleUnicodeEncodeError then
    Result := 'UnicodeEncodeError'
  else if E is EPickleValueError then
    Result := 'ValueError'
  else if E is EPickleTypeError then
    Result := 'TypeError'
  else if E is EPickleAttributeError then
    Result := 'AttributeError'
  else if E is EPickleIndexError then
    Result := 'IndexError'
  else if E is EPickleOverflowError then
    Result := 'OverflowError'
  else if E is EPickleError then
    Result := 'PickleError'
  else
    Result := E.ClassName;
end;

function FindUnhashable(const V: TPickleValue;
  out TypeName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  TypeName := '';
  case V.Kind of
    pkList, pkDict, pkSet, pkByteArray:
    begin
      TypeName := PickleTypeName(V);
      Result := True;
    end;
    pkTuple:
      for I := 0 to High(V.Items) do
        if FindUnhashable(V.Items[I], TypeName) then
          Exit(True);
  end;
end;

procedure CheckHashable(const V: TPickleValue);
var
  N: string;
begin
  { also looks into tuples }
  if FindUnhashable(V, N) then
    raise EPickleTypeError.Create(Format(
      'unhashable type: ''%s''', [N]));
end;

function IsMutableKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkList, pkDict, pkSet, pkByteArray];
end;

const
  SelfRefMessage = 'cannot load a self-referencing structure: ' +
    'a memoized container was modified after being fetched ' +
    '(the Pascal value model is a tree)';

{ ---- unpickler ---- }

type
  { carries the result out of the loop }
  EPickleStop = class(Exception)
  private
    FValue: TPickleValue;
  public
    constructor Create(const V: TPickleValue);
    property Value: TPickleValue read FValue;
  end;

constructor EPickleStop.Create(const V: TPickleValue);
begin
  inherited Create('stop');
  FValue := V;
end;

type
  TStackArray = array of TPickleValue;
  TMetaArray = array of TStackArray;
  TIdArray = array of Int64;
  TMetaIdArray = array of TIdArray;

  TUnpickler = class
  private
    FData: TByteArray;
    FPos: Int64;
    FProto: Integer;
    FStack: TStackArray;
    FStackIds: TIdArray;
    FMeta: TMetaArray;
    FMetaIds: TMetaIdArray;
    { number, value and node of each remembered value }
    FMemoKeys: array of Int64;
    FMemoVals: TStackArray;
    FMemoNodeIds: TIdArray;
    FNextId: Int64;
    { True for a container that was fetched a second time }
    FAliased: array of Boolean;
    function ReadRaw(N: Int64): TByteArray;
    function ReadByte: Integer;
    function ReadUIntLE(N: Integer): UInt64;
    function ReadLineRaw: TByteArray;
    procedure Underflow;
    procedure Push(const V: TPickleValue;
      NodeId: Int64 = 0);
    function Pop: TPickleValue;
    function Marker: TStackArray;
    procedure MemoPut(Idx: Int64; const V: TPickleValue;
      NodeId: Int64 = 0);
    function MemoGetWithId(Idx: Int64;
      out NodeId: Int64): TPickleValue;
    procedure PushMemo(Idx: Int64);
    procedure PutTop(Idx: Int64);
    function NewNodeId: Int64;
    procedure MarkAliased(NodeId: Int64; Kind: TPickleKind);
    procedure CheckNotAliased(StackIndex: Integer);
    procedure SyncMemoForSlot(StackIndex: Integer);
    function MemoCount: Integer;
    procedure DoAppend(const Items: TStackArray);
    procedure DoSetItems(const Items: TStackArray);
    procedure DoAddItems(const Items: TStackArray);
    function ReadGlobalName(Ascii: Boolean): string;
    function LoadNext: Boolean;
    procedure DoReduce;
  public
    constructor Create(const Data: TByteArray);
    function Load: TPickleValue;
  end;

constructor TUnpickler.Create(const Data: TByteArray);
begin
  inherited Create;
  FData := Data;
  FPos := 0;
  FProto := 0;
  FStack := nil;
  FStackIds := nil;
  FMeta := nil;
  FMetaIds := nil;
  FMemoKeys := nil;
  FMemoVals := nil;
  FMemoNodeIds := nil;
  FAliased := nil;
  FNextId := 1;
end;

{ _Unpickler_Read over an in-memory buffer. }
function TUnpickler.ReadRaw(N: Int64): TByteArray;
begin
  Result := nil;
  { first the size, so no memory is taken for nothing }
  if N > Int64(Length(FData)) - FPos then
  begin
    if FPos > High(Int64) - N then
      raise EUnpicklingError.Create(
        'read would overflow (invalid bytecode)');
    raise EUnpicklingError.Create('pickle data was truncated');
  end;
  SetLength(Result, Integer(N));
  if N > 0 then
    Move(FData[FPos], Result[0], Integer(N));
  FPos := FPos + N;
end;

function TUnpickler.ReadByte: Integer;
var
  B: TByteArray;
begin
  B := ReadRaw(1);
  Result := B[0];
end;

function TUnpickler.ReadUIntLE(N: Integer): UInt64;
var
  B: TByteArray;
  I: Integer;
begin
  B := ReadRaw(N);
  Result := 0;
  { the low byte comes first in the data }
  for I := N - 1 downto 0 do
    Result := (Result shl 8) or B[I];
end;

{ _Unpickler_Readline: the line including its LF; running
  off the end of the input is a truncation. }
function TUnpickler.ReadLineRaw: TByteArray;
var
  I: Int64;
begin
  Result := nil;
  I := FPos;
  while (I < Length(FData)) and (FData[I] <> 10) do
    Inc(I);
  { the line has no end }
  if I >= Length(FData) then
    raise EUnpicklingError.Create('pickle data was truncated');
  SetLength(Result, Integer(I - FPos + 1));
  Move(FData[FPos], Result[0], Integer(I - FPos + 1));
  FPos := I + 1;
end;

{ Pdata_stack_underflow: FStack holds the items above the
  current MARK (CPython's fence), FMeta the saved levels. }
procedure TUnpickler.Underflow;
begin
  { there are values, but only below the mark }
  if Length(FMeta) > 0 then
    raise EUnpicklingError.Create('unexpected MARK found')
  else
    raise EUnpicklingError.Create('unpickling stack underflow');
end;

procedure TUnpickler.Push(const V: TPickleValue;
  NodeId: Int64);
begin
  SetLength(FStack, Length(FStack) + 1);
  SetLength(FStackIds, Length(FStackIds) + 1);
  FStack[High(FStack)] := V;
  FStackIds[High(FStackIds)] := NodeId;
end;

function TUnpickler.NewNodeId: Int64;
begin
  Result := FNextId;
  Inc(FNextId);
end;

procedure TUnpickler.MarkAliased(NodeId: Int64; Kind: TPickleKind);
begin
  { only a container can change later }
  if (NodeId <= 0) or not IsMutableKind(Kind) then
    Exit;
  { make room for some more at once }
  if NodeId >= Length(FAliased) then
    SetLength(FAliased, NodeId + 16);
  FAliased[NodeId] := True;
end;

{ A container fetched by GET/DUP while still being built is
  only ever modified afterwards by streams describing a
  self-referencing structure; a tree cannot hold it. }
procedure TUnpickler.CheckNotAliased(StackIndex: Integer);
var
  NodeId: Int64;
begin
  { 0 means that it was never a container of its own }
  NodeId := FStackIds[StackIndex];
  if (NodeId > 0) and (NodeId < Length(FAliased)) and
    FAliased[NodeId] then
    raise EUnpicklingError.Create(SelfRefMessage);
end;

procedure TUnpickler.SyncMemoForSlot(StackIndex: Integer);
var
  NodeId: Int64;
  I: Integer;
begin
  if (StackIndex < 0) or (StackIndex > High(FStackIds)) then
    Exit;
  NodeId := FStackIds[StackIndex];
  if NodeId = 0 then
    Exit;
  { the memo holds copies, so bring them up to date }
  for I := 0 to High(FMemoNodeIds) do
    if FMemoNodeIds[I] = NodeId then
      FMemoVals[I] := FStack[StackIndex];
end;

function TUnpickler.Pop: TPickleValue;
begin
  if Length(FStack) = 0 then
    Underflow;
  Result := FStack[High(FStack)];
  SetLength(FStack, Length(FStack) - 1);
  SetLength(FStackIds, Length(FStackIds) - 1);
end;

{ marker(): pops the innermost MARK and returns the items
  pushed since it. }
function TUnpickler.Marker: TStackArray;
begin
  if Length(FMeta) = 0 then
    raise EUnpicklingError.Create('could not find MARK');
  { what stands above the mark }
  Result := FStack;
  { back to what was there before }
  FStack := FMeta[High(FMeta)];
  FStackIds := FMetaIds[High(FMetaIds)];
  SetLength(FMeta, Length(FMeta) - 1);
  SetLength(FMetaIds, Length(FMetaIds) - 1);
end;

procedure TUnpickler.MemoPut(Idx: Int64;
  const V: TPickleValue; NodeId: Int64);
var
  I: Integer;
begin
  { the same number again: the new value counts }
  for I := 0 to High(FMemoKeys) do
    if FMemoKeys[I] = Idx then
    begin
      FMemoVals[I] := V;
      FMemoNodeIds[I] := NodeId;
      Exit;
    end;
  SetLength(FMemoKeys, Length(FMemoKeys) + 1);
  SetLength(FMemoVals, Length(FMemoVals) + 1);
  SetLength(FMemoNodeIds, Length(FMemoNodeIds) + 1);
  FMemoKeys[High(FMemoKeys)] := Idx;
  FMemoVals[High(FMemoVals)] := V;
  FMemoNodeIds[High(FMemoNodeIds)] := NodeId;
end;

function TUnpickler.MemoGetWithId(Idx: Int64;
  out NodeId: Int64): TPickleValue;
var
  I: Integer;
begin
  Result := BlankPickle;
  NodeId := 0;
  for I := 0 to High(FMemoKeys) do
    if FMemoKeys[I] = Idx then
    begin
      NodeId := FMemoNodeIds[I];
      Exit(FMemoVals[I]);
    end;
  raise EUnpicklingError.Create(Format(
    'Memo value not found at index %d', [Idx]));
end;

procedure TUnpickler.PushMemo(Idx: Int64);
var
  V: TPickleValue;
  NodeId: Int64;
begin
  V := MemoGetWithId(Idx, NodeId);
  { from now on it must not change any more }
  MarkAliased(NodeId, V.Kind);
  Push(V, NodeId);
end;

procedure TUnpickler.PutTop(Idx: Int64);
begin
  MemoPut(Idx, FStack[High(FStack)], FStackIds[High(FStackIds)]);
end;

function TUnpickler.MemoCount: Integer;
begin
  Result := Length(FMemoKeys);
end;

function ByteValueOf(const V: TPickleValue): Byte;
var
  I64: Int64;
begin
  { True and False count as 1 and 0 }
  if V.Kind = pkBool then
    Exit(Ord(V.BoolValue));
  if V.Kind <> pkInt then
    raise EPickleTypeError.Create(Format(
      '''%s'' object cannot be interpreted as an integer',
      [PickleTypeName(V)]));
  if (not BigTryToInt64(V.IntValue, I64)) or (I64 < 0) or
    (I64 > 255) then
    raise EPickleValueError.Create('byte must be in range(0, 256)');
  Result := Byte(I64);
end;

{ do_append: list.extend for lists, bytearray.extend for
  bytearrays, AttributeError for objects without append. }
procedure TUnpickler.DoAppend(const Items: TStackArray);
var
  Slot, I: Integer;
  B: Byte;
begin
  Slot := High(FStack);
  case FStack[Slot].Kind of
    pkList:
    begin
      CheckNotAliased(Slot);
      for I := 0 to High(Items) do
        PickleListAppend(FStack[Slot], Items[I]);
    end;
    pkByteArray:
    begin
      CheckNotAliased(Slot);
      for I := 0 to High(Items) do
      begin
        B := ByteValueOf(Items[I]);
        AppendByte(FStack[Slot].DataValue, B);
      end;
    end;
  else
    raise EPickleAttributeError.Create(Format(
      '''%s'' object has no attribute ''append''',
      [PickleTypeName(FStack[Slot])]));
  end;
  { a copy can be in the memo }
  SyncMemoForSlot(Slot);
end;

function IndexOfKey(const K: TPickleValue; Len: Integer;
  const Container: string; out Idx: Integer): Boolean;
var
  I64: Int64;
begin
  Result := False;
  Idx := 0;
  { True and False count as 1 and 0 }
  if K.Kind = pkBool then
    I64 := Ord(K.BoolValue)
  else if K.Kind = pkInt then
  begin
    if not BigTryToInt64(K.IntValue, I64) then
      raise EPickleIndexError.Create(
        'cannot fit ''int'' into an index-sized integer');
  end
  else
    raise EPickleTypeError.Create(Format(
      '%s indices must be integers or slices, not %s',
      [Container, PickleTypeName(K)]));
  { count from the end }
  if I64 < 0 then
    I64 := I64 + Len;
  if (I64 < 0) or (I64 >= Len) then
    Exit;
  Idx := Integer(I64);
  Result := True;
end;

{ do_setitems: PyObject_SetItem on the target. }
procedure TUnpickler.DoSetItems(const Items: TStackArray);
var
  Slot, I, Idx: Integer;
  B: Byte;
begin
  Slot := High(FStack);
  I := 0;
  { key and value stand side by side }
  while I + 1 <= High(Items) do
  begin
    case FStack[Slot].Kind of
      pkDict:
      begin
        CheckHashable(Items[I]);
        CheckNotAliased(Slot);
        PickleDictSet(FStack[Slot], Items[I], Items[I + 1]);
      end;
      pkList:
      begin
        CheckNotAliased(Slot);
        if not IndexOfKey(Items[I], Length(FStack[Slot].Items),
          'list', Idx) then
          raise EPickleIndexError.Create(
            'list assignment index out of range');
        FStack[Slot].Items[Idx] := Items[I + 1];
      end;
      pkByteArray:
      begin
        CheckNotAliased(Slot);
        if not IndexOfKey(Items[I], Length(FStack[Slot].DataValue),
          'bytearray', Idx) then
          raise EPickleIndexError.Create(
            'bytearray index out of range');
        B := ByteValueOf(Items[I + 1]);
        FStack[Slot].DataValue[Idx] := B;
      end;
    else
      raise EPickleTypeError.Create(Format(
        '''%s'' object does not support item assignment',
        [PickleTypeName(FStack[Slot])]));
    end;
    Inc(I, 2);
  end;
  SyncMemoForSlot(Slot);
end;

{ load_additems: set update for sets, AttributeError for
  objects without add (frozenset included). }
procedure TUnpickler.DoAddItems(const Items: TStackArray);
var
  Slot, I, J: Integer;
  Found: Boolean;
begin
  Slot := High(FStack);
  if FStack[Slot].Kind <> pkSet then
    raise EPickleAttributeError.Create(Format(
      '''%s'' object has no attribute ''add''',
      [PickleTypeName(FStack[Slot])]));
  { look at all of them before the first is added }
  for I := 0 to High(Items) do
    CheckHashable(Items[I]);
  CheckNotAliased(Slot);
  for I := 0 to High(Items) do
  begin
    Found := False;
    for J := 0 to High(FStack[Slot].Items) do
      if PickleEqual(Items[I], FStack[Slot].Items[J]) then
        Found := True;
    if not Found then
      PickleListAppend(FStack[Slot], Items[I]);
  end;
  SyncMemoForSlot(Slot);
end;

function TUnpickler.ReadGlobalName(Ascii: Boolean): string;
var
  Line, Data: TByteArray;
begin
  Line := ReadLineRaw;
  { only the line end }
  if Length(Line) < 2 then
    raise EUnpicklingError.Create('pickle data was truncated');
  Data := Copy(Line, 0, Length(Line) - 1);
  if Ascii then
    CheckAscii(Data)
  else
    CheckUtf8(Data, False);
  Result := BytesToText(Data);
end;

function DecodeDateState(const Args: TPickleValue;
  Kind: TPickleKind): TPickleValue;
const
  { the sizes of a date, a time and a datetime }
  Sizes: array[pkDate..pkTime] of Integer = (4, 6);
var
  Data: TByteArray;
  At, Size: Integer;
begin
  Result := BlankPickle;
  Result.Kind := Kind;
  if Length(Args.Items) = 0 then
  begin
    { time() is midnight, the others need a year }
    if Kind = pkTime then
      Exit;
    raise EPickleTypeError.Create(
      'function missing required argument ''year'' (pos 1)');
  end;
  Size := 10;
  if Kind <> pkDateTime then
    Size := Sizes[Kind];
  Data := nil;
  if Args.Items[0].Kind = pkBytes then
    Data := Args.Items[0].DataValue;
  { bytes that are no state are taken for the first number }
  if (Length(Data) <> Size) or
    (Length(Args.Items) > 2 - Ord(Kind = pkDate)) or
    ((Kind <> pkTime) and
      not ((Data[2] and $7F) in [1..12])) or
    ((Kind = pkDate) and (Data[2] > $7F)) or
    ((Kind = pkTime) and ((Data[0] and $7F) > 23)) then
  begin
    if Args.Items[0].Kind = pkBytes then
      raise EPickleTypeError.Create('''bytes'' object ' +
        'cannot be interpreted as an integer');
    raise EUnpicklingError.Create(
      'invalid ' + PickleTypeName(Result) +
      '() arguments in pickle');
  end;
  At := 0;
  { the high byte comes first in all parts }
  if Kind <> pkTime then
  begin
    Result.DTYear := (Integer(Data[0]) shl 8) or Data[1];
    { the highest bit is the fold }
    Result.DTMonth := Data[2] and $7F;
    Result.DTFold := Data[2] shr 7;
    Result.DTDay := Data[3];
    At := 4;
  end;
  if Kind = pkDate then
    Exit;
  Result.DTHour := Data[At];
  if Kind = pkTime then
  begin
    Result.DTHour := Data[At] and $7F;
    Result.DTFold := Data[At] shr 7;
  end;
  Result.DTMinute := Data[At + 1];
  Result.DTSecond := Data[At + 2];
  Result.DTMicro := (Integer(Data[At + 3]) shl 16) or
    (Integer(Data[At + 4]) shl 8) or Data[At + 5];
  { the second one is the zone }
  if (Length(Args.Items) = 2) and
    (Args.Items[1].Kind <> pkNone) then
  begin
    if Args.Items[1].Kind <> pkTZOffset then
      raise EPickleTypeError.Create('bad tzinfo state arg');
    Result := PickleWithZone(Result, Args.Items[1]);
  end;
end;

{ an argument of timedelta(), 0 if it is not there }
function DeltaPart(const Args: TPickleValue; Index: Integer;
  const Name: string): Int64;
begin
  if Index > High(Args.Items) then
    Exit(0);
  if Args.Items[Index].Kind <> pkInt then
    raise EPickleTypeError.Create('unsupported type for ' +
      'timedelta ' + Name + ' component: ' +
      PickleTypeName(Args.Items[Index]));
  { far more days than a timedelta can have }
  if BigNum.BigBitLength(Args.Items[Index].IntValue) > 62 then
    raise EPickleOverflowError.Create(
      'Python int too large to convert to C int');
  Result := BigNum.BigToInt64(Args.Items[Index].IntValue);
end;

function PickleCallGlobal(const ModuleName, Name: string;
  const Args: TPickleValue): TPickleValue;
var
  Arg0: TPickleValue;
  Key: string;
  Days, Secs, Micros: Int64;
  Total: Int64;
  I, J2: Integer;
  Dup: Boolean;
  Uniq: TStackArray;
begin
  Result := BlankPickle;
  Key := ModuleName + '.' + Name;
  { how protocols 0 to 2 write bytes }
  if Key = '_codecs.encode' then
  begin
    if (Args.Kind <> pkTuple) or (Length(Args.Items) <> 2) then
      raise EUnpicklingError.Create('invalid _codecs.encode arguments');
    if Args.Items[1].StringValue <> 'latin1' then
      raise EUnpicklingError.Create(
        'unsupported _codecs.encode encoding');
    Result :=
      PickleBytes(Latin1BytesOf(Args.Items[0].StringValue));
    Exit;
  end;
  if Key = 'builtins.bytes' then
  begin
    if Length(Args.Items) = 0 then
      Result := PickleBytes(nil)
    else if Args.Items[0].Kind = pkBytes then
      Result :=
        PickleBytes(Args.Items[0].DataValue)
    else if Args.Items[0].Kind = pkByteArray then
      Result :=
        PickleBytes(Args.Items[0].DataValue)
    { a number gives that many zeros }
    else if Args.Items[0].Kind = pkInt then
    begin
      Total := BigToInt64(Args.Items[0].IntValue);
      if Total < 0 then
        raise EUnpicklingError.Create('negative count');
      SetLength(Result.DataValue,
        Integer(Total));
      if Total > 0 then
        FillChar(Result.DataValue[0],
          Integer(Total), 0);
      Result.Kind := pkBytes;
    end
    else
      raise EUnpicklingError.Create(
        'unsupported bytes() argument in pickle');
    Exit;
  end;
  if Key = 'builtins.bytearray' then
  begin
    if Length(Args.Items) = 0 then
      Result := PickleByteArray(nil)
    else if Args.Items[0].Kind = pkBytes then
      Result :=
        PickleByteArray(Args.Items[0].DataValue)
    else if Args.Items[0].Kind = pkByteArray then
      Result :=
        PickleByteArray(Args.Items[0].DataValue)
    else
      raise EUnpicklingError.Create(
        'unsupported bytearray() argument in pickle');
    Exit;
  end;
  if (Key = 'builtins.set') or (Key = 'builtins.frozenset') then
  begin
    Arg0 := BlankPickle;
    Arg0.Kind := pkList;
    if Length(Args.Items) > 0 then
    begin
      { only these two are written by a pickler }
      if (Args.Items[0].Kind <> pkList) and
        (Args.Items[0].Kind <> pkTuple) then
        raise EUnpicklingError.Create(
          'unsupported set() argument in pickle');
      Arg0.Items := Copy(Args.Items[0].Items);
    end;
    if Key = 'builtins.set' then
      Arg0.Kind := pkSet
    else
      Arg0.Kind := pkFrozenSet;
    { set(iterable): unhashable members raise, duplicates
      collapse to the first occurrence. (Rebuilt by copying:
      a raw Move of managed TPickleValue records corrupted
      the heap.) }
    Uniq := nil;
    for I := 0 to High(Arg0.Items) do
    begin
      CheckHashable(Arg0.Items[I]);
      Dup := False;
      for J2 := 0 to High(Uniq) do
        if PickleEqual(Arg0.Items[I], Uniq[J2]) then
          Dup := True;
      if not Dup then
      begin
        SetLength(Uniq, Length(Uniq) + 1);
        Uniq[High(Uniq)] := Arg0.Items[I];
      end;
    end;
    Arg0.Items := Uniq;
    Result := Arg0;
    Exit;
  end;
  { a name with a point, like a method }
  if Key = 'builtins.getattr' then
  begin
    if (Length(Args.Items) <> 2) or
      (Args.Items[0].Kind <> pkGlobal) or
      (Args.Items[1].Kind <> pkStr) then
      raise EUnpicklingError.Create(
        'unsupported getattr() in pickle');
    Result := PickleGlobal(
      Args.Items[0].GlobalModule,
      Args.Items[0].GlobalName + '.' +
      Args.Items[1].StringValue);
    Exit;
  end;
  if Key = 'datetime.timedelta' then
  begin
    if Length(Args.Items) > 3 then
      raise EUnpicklingError.Create(
        'invalid timedelta() arguments in pickle');
    Days := DeltaPart(Args, 0, 'days');
    Secs := DeltaPart(Args, 1, 'seconds');
    Micros := DeltaPart(Args, 2, 'microseconds');
    Result :=
      PickleTimedelta(Days, Secs, Micros);
    Exit;
  end;
  if Key = 'datetime.timezone' then
  begin
    if (Length(Args.Items) < 1) or
      (Length(Args.Items) > 2) then
      raise EUnpicklingError.Create(
        'invalid timezone() arguments in pickle');
    if Args.Items[0].Kind <> pkTimedelta then
      raise EPickleTypeError.Create('timezone() argument 1 ' +
        'must be datetime.timedelta, not ' +
        PickleTypeName(Args.Items[0]));
    if (Length(Args.Items) = 2) and
      (Args.Items[1].Kind <> pkStr) then
      raise EPickleTypeError.Create('timezone() argument 2 ' +
        'must be str, not ' + PickleTypeName(Args.Items[1]));
    { one day or more is not allowed }
    if (Args.Items[0].TDDays < -1) or
      (Args.Items[0].TDDays > 0) or
      ((Args.Items[0].TDDays = -1) and
        (Args.Items[0].TDSeconds = 0) and
        (Args.Items[0].TDMicros = 0)) then
      raise EPickleValueError.Create('offset must be a ' +
        'timedelta strictly between -timedelta(hours=24) ' +
        'and timedelta(hours=24), not ' +
        PickleTimedeltaRepr(Args.Items[0]) + '.');
    Total := (Args.Items[0].TDDays * 86400 +
      Args.Items[0].TDSeconds) * 1000000 +
      Args.Items[0].TDMicros;
    if Length(Args.Items) = 2 then
      Result := PickleTimezone(Total,
        Args.Items[1].StringValue)
    else
      Result := PickleTimezone(Total);
    Exit;
  end;
  if Key = 'datetime.datetime' then
  begin
    Result := DecodeDateState(Args, pkDateTime);
    Exit;
  end;
  if Key = 'datetime.date' then
  begin
    Result := DecodeDateState(Args, pkDate);
    Exit;
  end;
  if Key = 'datetime.time' then
  begin
    Result := DecodeDateState(Args, pkTime);
    Exit;
  end;
  if Key = 'zoneinfo.ZoneInfo._unpickle' then
  begin
    if (Length(Args.Items) <> 2) or
      (Args.Items[0].Kind <> pkStr) or
      not (Args.Items[1].Kind in [pkInt, pkBool]) then
      raise EUnpicklingError.Create(
        'invalid ZoneInfo._unpickle() arguments in pickle');
    if Args.Items[1].Kind = pkBool then
      Result := PickleZoneInfo(
        Args.Items[0].StringValue, Args.Items[1].BoolValue)
    else
      Result := PickleZoneInfo(
        Args.Items[0].StringValue,
        BigNum.BigSign(Args.Items[1].IntValue) <> 0);
    Exit;
  end;
  raise EUnpicklingError.Create(Format(
    'unsupported REDUCE for global %s', [Key]));
end;

procedure TUnpickler.DoReduce;
var
  Args, Func: TPickleValue;
begin
  { load_reduce: pop args and callable, then
    PyObject_CallObject's own checks }
  Args := Pop;
  Func := Pop;
  if Args.Kind <> pkTuple then
    raise EPickleTypeError.Create('argument list must be a tuple');
  if Func.Kind <> pkGlobal then
    raise EPickleTypeError.Create(Format(
      '''%s'' object is not callable', [PickleTypeName(Func)]));
  Push(PickleCallGlobal(Func.GlobalModule, Func.GlobalName, Args),
    NewNodeId);
end;

function TUnpickler.LoadNext: Boolean;
var
  Op, N, I: Integer;
  Data, Line: TByteArray;
  V, KeyVal, Cls: TPickleValue;
  Items: TStackArray;
  Text, ModName, Name: string;
  BigV: TBigNum;
  Size: UInt64;
  X, Idx: Int64;
  EndPos: Integer;
  Ovf: Boolean;
  EndCh: Char;
  D: Double;
begin
  Result := True;
  if FPos >= Length(FData) then
    raise EPickleEOFError.Create('Ran out of input');
  { one byte says what to do }
  Op := FData[FPos];
  Inc(FPos);
  case Op of
    { STOP: the result is on top of the stack }
    Ord('.'):
    begin
      V := Pop;
      raise EPickleStop.Create(V);
    end;
    { MARK: put the stack aside and start an empty one }
    Ord('('):
    begin
      SetLength(FMeta, Length(FMeta) + 1);
      SetLength(FMetaIds, Length(FMetaIds) + 1);
      FMeta[High(FMeta)] := FStack;
      FMetaIds[High(FMetaIds)] := FStackIds;
      FStack := nil;
      FStackIds := nil;
    end;
    { POP: a value, or the mark if nothing is above it }
    Ord('0'):
    begin
      if (Length(FMeta) > 0) and (Length(FStack) = 0) then
        Marker
      else
        Pop;
    end;
    { POP_MARK }
    Ord('1'): Marker;
    { DUP }
    Ord('2'):
    begin
      if Length(FStack) = 0 then
        Underflow;
      { there are two of it now, so it must not change any more }
      MarkAliased(FStackIds[High(FStackIds)], FStack[High(FStack)].Kind);
      Push(FStack[High(FStack)], FStackIds[High(FStackIds)]);
    end;
    { NONE, NEWTRUE and NEWFALSE }
    Ord('N'): Push(PickleNone);
    Ord($88): Push(PickleBool(True));
    Ord($89): Push(PickleBool(False));
    { INT, a number as text }
    Ord('I'):
    begin
      Line := ReadLineRaw;
      if Length(Line) < 2 then
        raise EUnpicklingError.Create('pickle data was truncated');
      Text := CStrOfBytes(Line);
      X := CStrtol(Text, EndPos, Ovf);
      if EndPos > Length(Text) then
        { what stands behind the number }
        EndCh := #0
      else
        EndCh := Text[EndPos];
      { too large for C, or in a form that only Python knows }
      if Ovf or ((EndCh <> #10) and (EndCh <> #0)) then
      begin
        try
          BigV := PyLongFromString(Text, 0);
        except
          on EPickleValueError do
            raise EPickleValueError.Create(
              'could not convert string to int');
        end;
        Push(PickleBigInt(BigV));
      end
      { 00 and 01 stand for False and True }
      else if (Length(Line) = 3) and ((X = 0) or (X = 1)) then
        Push(PickleBool(X = 1))
      else
        Push(PickleInt(X));
    end;
    { BININT, BININT1 and BININT2 }
    Ord('J'):
      Push(PickleInt(Int64(Int32(UInt32(ReadUIntLE(4))))));
    Ord('K'): Push(PickleInt(ReadByte));
    Ord('M'): Push(PickleInt(Int64(ReadUIntLE(2))));
    { LONG, a number as text }
    Ord('L'):
    begin
      Line := ReadLineRaw;
      if Length(Line) < 2 then
        raise EUnpicklingError.Create('pickle data was truncated');
      { the L is not a part of the number }
      if Line[Length(Line) - 2] = Ord('L') then
        Line[Length(Line) - 2] := 0;
      Push(PickleBigInt(PyLongFromString(CStrOfBytes(Line), 0)));
    end;
    { LONG1 and LONG4, two's complement }
    Ord($8A), Ord($8B):
    begin
      if Op = $8A then
        N := ReadByte
      else
      begin
        N := Int32(UInt32(ReadUIntLE(4)));
        if N < 0 then
          raise EUnpicklingError.Create(
            'LONG pickle has negative byte count');
      end;
      { no bytes stand for 0 }
      if N = 0 then
        Push(PickleInt(0))
      else
        Push(PickleBigInt(DecodeLong(ReadRaw(N))));
    end;
    { FLOAT, a number as text }
    Ord('F'):
    begin
      Line := ReadLineRaw;
      if Length(Line) < 2 then
        raise EUnpicklingError.Create('pickle data was truncated');
      Text := CStrOfBytes(Line);
      D := PyOSStringToDouble(Text, EndPos);
      if EndPos > Length(Text) then
        EndCh := #0
      else
        EndCh := Text[EndPos];
      if (EndCh <> #10) and (EndCh <> #0) then
        raise EPickleValueError.Create(
          'could not convert string to float');
      Push(PickleFloat(D));
    end;
    { BINFLOAT, with the high byte first }
    Ord('G'):
    begin
      Data := ReadRaw(8);
      Size := 0;
      for I := 0 to 7 do
        Size := (Size shl 8) or Data[I];
      Push(PickleFloat(DoubleOfBits(Size)));
    end;
    { STRING, a text in quotes }
    Ord('S'):
    begin
      Line := ReadLineRaw;
      Data := Copy(Line, 0, Length(Line) - 1);
      { the same quote on both sides }
      if (Length(Data) >= 2) and (Data[0] = Data[High(Data)]) and
        ((Data[0] = Ord('''')) or (Data[0] = Ord('"'))) then
        Data := Copy(Data, 1, Length(Data) - 2)
      else
        raise EUnpicklingError.Create(
          'the STRING opcode argument must be quoted');
      Data := DecodeEscapeC(Data);
      CheckAscii(Data);
      Push(PickleStr(BytesToText(Data)));
    end;
    { BINSTRING and SHORT_BINSTRING }
    Ord('T'), Ord('U'):
    begin
      if Op = Ord('T') then
        Size := ReadUIntLE(4)
      else
        Size := ReadUIntLE(1);
      Data := ReadRaw(Int64(Size));
      CheckAscii(Data);
      Push(PickleStr(BytesToText(Data)));
    end;
    { UNICODE, up to the end of the line }
    Ord('V'):
    begin
      Line := ReadLineRaw;
      Data := Copy(Line, 0, Length(Line) - 1);
      Push(PickleStr(RawUnicodeEscapeDecodeC(Data)));
    end;
    { BINUNICODE, with a length of 4, 1 or 8 bytes }
    Ord('X'), Ord($8C), Ord($8D):
    begin
      if Op = Ord('X') then
        Size := ReadUIntLE(4)
      else if Op = $8C then
        Size := ReadUIntLE(1)
      else
        Size := ReadUIntLE(8);
      if Size > UInt64(High(Int64)) then
        raise EPickleOverflowError.Create(
          'BINUNICODE exceeds system''s maximum size of ' +
          '9223372036854775807 bytes');
      Data := ReadRaw(Int64(Size));
      CheckUtf8(Data, True);
      Push(PickleStr(BytesToText(Data)));
    end;
    { BINBYTES, SHORT_BINBYTES, BINBYTES8 and BYTEARRAY8 }
    Ord('B'), Ord('C'), Ord($8E), Ord($96):
    begin
      if Op = Ord('B') then
        Size := ReadUIntLE(4)
      else if Op = Ord('C') then
        Size := ReadUIntLE(1)
      else
        Size := ReadUIntLE(8);
      if Size > UInt64(High(Int64)) then
      begin
        if Op = $96 then
          raise EPickleOverflowError.Create(
            'BYTEARRAY8 exceeds system''s maximum size of ' +
            '9223372036854775807 bytes');
        raise EPickleOverflowError.Create(
          'BINBYTES exceeds system''s maximum size of ' +
          '9223372036854775807 bytes');
      end;
      { _Unpickler_ReadInto: CPython allocates the object
        before reading, so an enormous count can fail with
        MemoryError first (the port checks the input length
        instead), and even a zero-length read fails when no
        input is left. }
      if (Int64(Size) > Int64(Length(FData)) - FPos) or
        (FPos >= Length(FData)) then
        raise EUnpicklingError.Create('pickle data was truncated');
      Data := ReadRaw(Int64(Size));
      if Op = $96 then
        Push(PickleByteArray(Data), NewNodeId)
      else
        Push(PickleBytes(Data));
    end;
    { NEXT_BUFFER }
    Ord($97):
      raise EUnpicklingError.Create(
        'pickle stream refers to out-of-band data but no ' +
        '*buffers* argument was given');
    { READONLY_BUFFER }
    Ord($98):
    begin
      if Length(FStack) = 0 then
        Underflow;
      case FStack[High(FStack)].Kind of
        pkByteArray:
        begin
          { it cannot change any more, which is what bytes are }
          FStack[High(FStack)].Kind := pkBytes;
          FStackIds[High(FStackIds)] := 0;
        end;
        pkBytes: ;
      else
        raise EPickleTypeError.Create(Format(
          'memoryview: a bytes-like object is required, not ''%s''',
          [PickleTypeName(FStack[High(FStack)])]));
      end;
    end;
    { TUPLE: all above the mark }
    Ord('t'):
    begin
      Items := Marker;
      V := PickleTuple;
      V.Items := Items;
      Push(V, NewNodeId);
    end;
    { the empty tuple, or 1 to 3 values }
    Ord(')'), Ord($85), Ord($86), Ord($87):
    begin
      if Op = Ord(')') then
        N := 0
      else
        N := Op - $84;
      if Length(FStack) < N then
        Underflow;
      V := PickleTuple;
      SetLength(V.Items, N);
      for I := 0 to N - 1 do
        { in the order in which they were put there }
        V.Items[I] := FStack[Length(FStack) - N + I];
      SetLength(FStack, Length(FStack) - N);
      SetLength(FStackIds, Length(FStackIds) - N);
      Push(V, NewNodeId);
    end;
    { EMPTY_LIST, EMPTY_DICT and EMPTY_SET }
    Ord(']'): Push(PickleList, NewNodeId);
    Ord('}'): Push(PickleDict, NewNodeId);
    Ord($8F): Push(PickleSet, NewNodeId);
    { LIST: all above the mark }
    Ord('l'):
    begin
      Items := Marker;
      V := PickleList;
      V.Items := Items;
      Push(V, NewNodeId);
    end;
    { DICT: keys and values above the mark }
    Ord('d'):
    begin
      Items := Marker;
      if (Length(Items) mod 2) <> 0 then
        raise EUnpicklingError.Create('odd number of items for DICT');
      V := PickleDict;
      for I := 0 to (Length(Items) div 2) - 1 do
      begin
        CheckHashable(Items[I * 2]);
        PickleDictSet(V, Items[I * 2], Items[I * 2 + 1]);
      end;
      Push(V, NewNodeId);
    end;
    { FROZENSET }
    Ord($91):
    begin
      Items := Marker;
      V := PickleFrozenSet;
      for I := 0 to High(Items) do
      begin
        CheckHashable(Items[I]);
        { Ovf is used here for: it is there already }
        Ovf := False;
        for N := 0 to High(V.Items) do
          if PickleEqual(Items[I], V.Items[N]) then
            Ovf := True;
        if not Ovf then
          PickleListAppend(V, Items[I]);
      end;
      Push(V, NewNodeId);
    end;
    { APPEND }
    Ord('a'):
    begin
      if Length(FStack) < 2 then
        Underflow;
      SetLength(Items, 1);
      Items[0] := Pop;
      DoAppend(Items);
    end;
    { APPENDS }
    Ord('e'):
    begin
      Items := Marker;
      if Length(FStack) = 0 then
        Underflow;
      if Length(Items) > 0 then
        DoAppend(Items);
    end;
    { SETITEM }
    Ord('s'):
    begin
      if Length(FStack) < 3 then
        Underflow;
      SetLength(Items, 2);
      { the value is on top, the key below }
      Items[1] := Pop;
      Items[0] := Pop;
      DoSetItems(Items);
    end;
    { SETITEMS }
    Ord('u'):
    begin
      Items := Marker;
      if Length(FStack) = 0 then
        Underflow;
      if Length(Items) > 0 then
      begin
        if (Length(Items) mod 2) <> 0 then
          raise EUnpicklingError.Create(
            'odd number of items for SETITEMS');
        DoSetItems(Items);
      end;
    end;
    { ADDITEMS }
    Ord($90):
    begin
      Items := Marker;
      if Length(FStack) = 0 then
        Underflow;
      if Length(Items) > 0 then
        DoAddItems(Items);
    end;
    { GET and PUT, with the number as text }
    Ord('g'), Ord('p'):
    begin
      Line := ReadLineRaw;
      if Length(Line) < 2 then
        raise EUnpicklingError.Create('pickle data was truncated');
      if (Op = Ord('p')) and (Length(FStack) = 0) then
        Underflow;
      BigV := PyLongFromString(CStrOfBytes(Line), 10);
      if not BigTryToInt64(BigV, Idx) then
        raise EPickleOverflowError.Create(
          'Python int too large to convert to C ssize_t');
      if Op = Ord('g') then
        PushMemo(Idx)
      else
      begin
        if Idx < 0 then
          raise EPickleValueError.Create('negative PUT argument');
        PutTop(Idx);
      end;
    end;
    { BINGET and LONG_BINGET }
    Ord('h'): PushMemo(ReadByte);
    Ord('j'): PushMemo(Int64(ReadUIntLE(4)));
    { BINPUT and LONG_BINPUT }
    Ord('q'), Ord('r'):
    begin
      if Op = Ord('q') then
        Idx := ReadByte
      else
        Idx := Int64(ReadUIntLE(4));
      if Length(FStack) = 0 then
        Underflow;
      PutTop(Idx);
    end;
    { MEMOIZE: the next number }
    Ord($94):
    begin
      if Length(FStack) = 0 then
        Underflow;
      PutTop(MemoCount);
    end;
    Ord('R'):
      DoReduce;
    { GLOBAL: two lines, module and name }
    Ord('c'):
    begin
      ModName := ReadGlobalName(False);
      Name := ReadGlobalName(False);
      { the name of this module in Python 2 }
      if (FProto < 3) and (ModName = '__builtin__') then
        ModName := 'builtins';
      Push(PickleGlobal(ModName, Name));
    end;
    { STACK_GLOBAL: the name is on top, the module below }
    Ord($93):
    begin
      V := Pop;
      KeyVal := Pop;
      if (V.Kind <> pkStr) or (KeyVal.Kind <> pkStr) then
        raise EUnpicklingError.Create('STACK_GLOBAL requires str');
      Push(PickleGlobal(KeyVal.StringValue, V.StringValue));
    end;
    { EXT1, EXT2 and EXT4 }
    Ord($82), Ord($83), Ord($84):
    begin
      if Op = $82 then
        X := ReadByte
      else if Op = $83 then
        X := Int64(ReadUIntLE(2))
      else
        X := Int32(UInt32(ReadUIntLE(4)));
      if X <= 0 then
        raise EUnpicklingError.Create('EXT specifies code <= 0');
      raise EPickleValueError.Create(Format(
        'unregistered extension code %d', [X]));
    end;
    { PROTO }
    Ord($80):
    begin
      N := ReadByte;
      if N > 5 then
        raise EPickleValueError.Create(Format(
          'unsupported pickle protocol: %d', [N]));
      FProto := N;
    end;
    { FRAME }
    Ord($95):
    begin
      { load_frame: the frame must be fully present; its
        contents are then read as ordinary opcodes. }
      Size := ReadUIntLE(8);
      if Size > UInt64(High(Int64)) then
        raise EPickleOverflowError.Create(
          'FRAME length exceeds system''s maximum of ' +
          '9223372036854775807 bytes');
      ReadRaw(Int64(Size));
      { only a check, so go back to the start of the frame }
      FPos := FPos - Int64(Size);
    end;
    { PERSID and BINPERSID }
    Ord('P'), Ord('Q'):
      raise EUnpicklingError.Create(
        'A load persistent id instruction was encountered, ' +
        'but no persistent_load function was specified.');
    { BUILD }
    Ord('b'):
    begin
      { load_build with the default __setstate__: none of the
        value-model types has __setstate__ or a __dict__. }
      if Length(FStack) < 2 then
        Underflow;
      V := Pop;
      Cls := FStack[High(FStack)];
      if Cls.Kind = pkGlobal then
        raise EUnpicklingError.Create(Format(
          'BUILD of %s.%s is not supported by this port',
          [Cls.GlobalModule, Cls.GlobalName]));
      KeyVal := PickleNone;
      Ovf := False;
      { a pair: the state, and the state of the slots }
      if (V.Kind = pkTuple) and (Length(V.Items) = 2) then
      begin
        KeyVal := V.Items[1];
        V := V.Items[0];
        Ovf := True;
      end;
      if V.Kind <> pkNone then
      begin
        if V.Kind <> pkDict then
          raise EUnpicklingError.Create('state is not a dictionary');
        raise EPickleAttributeError.Create(Format(
          '''%s'' object has no attribute ''__dict__''',
          [PickleTypeName(Cls)]));
      end;
      { Ovf is used here for: there is a slot state }
      if Ovf then
      begin
        if KeyVal.Kind <> pkDict then
          raise EUnpicklingError.Create(
            'slot state is not a dictionary');
        if Length(KeyVal.Keys) > 0 then
        begin
          if KeyVal.Keys[0].Kind <> pkStr then
            raise EPickleTypeError.Create(Format(
              'attribute name must be string, not ''%s''',
              [PickleTypeName(KeyVal.Keys[0])]));
          raise EPickleAttributeError.Create(Format(
            '''%s'' object has no attribute ''%s''',
            [PickleTypeName(Cls), KeyVal.Keys[0].StringValue]));
        end;
      end;
    end;
    { OBJ }
    Ord('o'):
    begin
      Items := Marker;
      if Length(Items) < 1 then
        Underflow;
      Cls := Items[0];
      if Cls.Kind <> pkGlobal then
        raise EPickleTypeError.Create(Format(
          '''%s'' object is not callable', [PickleTypeName(Cls)]));
      raise EUnpicklingError.Create(Format(
        'OBJ instantiation of %s.%s is not supported by this port',
        [Cls.GlobalModule, Cls.GlobalName]));
    end;
    { INST }
    Ord('i'):
    begin
      Marker;
      ModName := ReadGlobalName(True);
      Name := ReadGlobalName(True);
      raise EUnpicklingError.Create(Format(
        'INST instantiation of %s.%s is not supported by this port',
        [ModName, Name]));
    end;
    { NEWOBJ and NEWOBJ_EX }
    Ord($81), Ord($92):
    begin
      if Op = $92 then
        Pop;
      { the arguments are not needed for the error }
      Pop;
      Cls := Pop;
      if Op = $81 then
        Text := 'NEWOBJ'
      else
        Text := 'NEWOBJ_EX';
      if Cls.Kind <> pkGlobal then
        raise EUnpicklingError.Create(Format(
          '%s class argument must be a type, not %s',
          [Text, PickleTypeName(Cls)]));
      raise EUnpicklingError.Create(Format(
        '%s of %s.%s is not supported by this port',
        [Text, Cls.GlobalModule, Cls.GlobalName]));
    end;
  else
    { show the character if it can be shown }
    if (Op >= $20) and (Op <= $7E) and (Op <> Ord('''')) and
      (Op <> Ord('\')) then
      raise EUnpicklingError.Create(Format(
        'invalid load key, ''%s''.', [Chr(Op)]))
    else
      raise EUnpicklingError.Create(Format(
        'invalid load key, ''\x%s''.', [HexLower(Op, 2)]));
  end;
end;

function TUnpickler.Load: TPickleValue;
begin
  try
    { until STOP raises its exception }
    while True do
      LoadNext;
  except
    on E: EPickleStop do
    begin
      Result := E.Value;
      Exit;
    end;
  end;
  Result := BlankPickle;
end;

function PickleLoads(const Data: TByteArray): TPickleValue;
var
  U: TUnpickler;
begin
  U := TUnpickler.Create(Data);
  try
    Result := U.Load;
  finally
    U.Free;
  end;
end;

procedure PickleDumpToFile(const V: TPickleValue;
  const FileName: string; Protocol: Integer);
var
  FS: TFileStream;
  Data: TByteArray;
begin
  Data := PickleDumps(V, Protocol);
  FS := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Data) > 0 then
      FS.Write(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

function PickleLoadFromFile(const FileName: string): TPickleValue;
var
  FS: TFileStream;
  Data: TByteArray;
begin
  if not FileExists(FileName) then
    raise EPickleError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [FileName]));
  FS := TFileStream.Create(FileName, fmOpenRead);
  try
    SetLength(Data, FS.Size);
    if FS.Size > 0 then
      FS.Read(Data[0], FS.Size);
  finally
    FS.Free;
  end;
  Result := PickleLoads(Data);
end;

end.
