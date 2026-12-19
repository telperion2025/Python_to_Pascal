unit ReprLib;

{ ReprLib - Pascal port of Python's reprlib module.

  Ported from CPython 3.12 Lib/reprlib.py: the Repr class
  (maxlevel/maxtuple/maxlist/... limits, fillvalue, indent
  joining) and the module-level repr, over two value models:
  - TPickleValue (units/fpc/Pickle), the full Python value
    model: repr1 dispatches like CPython's type-name lookup
    to repr_list/repr_tuple (one-item trailing comma)/
    repr_dict/repr_set/repr_frozenset/repr_str/repr_int, and
    everything else (None, bool, float, bytes, bytearray,
    datetime, timedelta, timezone) to repr_instance with
    builtins.repr. _possibly_sorted is CPython 3.12's
    sorted() (listsort count_run + binarysort) over Python's
    < and == for these kinds, so mixed-type keys that make
    sorted() fail part way fall back to iteration order and
    frozenset subset (partial) orders come out as CPython's.
  - TJsonValue (the original API): list, dict with string
    keys, str, int, and repr_instance for bool/float/null.
  Checked against 2000 goldens recorded from CPython 3.12.13
  (src/reprlib_goldens.py), the values passed pickled.

  Documented gaps and adaptations:
  - No array or deque kind exists in either value model, so
    maxarray/maxdeque are kept for parity only. Pickled
    globals (classes, functions) have no repr: EReprError.
  - sorted() is CPython's exact algorithm for fewer than 64
    items; for longer inputs it gives the same result
    whenever the order is total (all but frozenset-subset
    orders). Equality ignores identity, so NaN inside sets,
    dict keys and tuples compares as CPython's == does, not
    as its identity shortcut does.
  - The recursive_repr decorator is not ported (no custom
    __repr__ methods; cyclic structures are unrepresentable).
  - Indent is modelled as IndentMode None/Text/Int with
    SetIndentInt; the TypeError for a wrong-typed indent is
    not representable.
  - String truncation slices by codepoint (UTF-8 decoded).
  - EReprError carries CPython's ValueError text for a
    negative int indent. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, Pickle;

type
  EReprError = class(Exception);

  TIndentMode = (imNone, imText, imInt);

  TRepr = class
  public
    MaxLevel: Integer;
    MaxTuple: Integer;
    MaxList: Integer;
    MaxArray: Integer;
    MaxDict: Integer;
    MaxSet: Integer;
    MaxFrozenSet: Integer;
    MaxDeque: Integer;
    MaxString: Integer;
    MaxLong: Integer;
    MaxOther: Integer;
    FillValue: string;
    IndentMode: TIndentMode;
    IndentText: string;
    IndentInt: Integer;
    constructor Create(AMaxLevel: Integer = 6;
      AMaxTuple: Integer = 6; AMaxList: Integer = 6;
      AMaxArray: Integer = 5; AMaxDict: Integer = 4;
      AMaxSet: Integer = 6; AMaxFrozenSet: Integer = 6;
      AMaxDeque: Integer = 6; AMaxString: Integer = 30;
      AMaxLong: Integer = 40; AMaxOther: Integer = 30;
      AFillValue: string = '...'; AIndent: string = '');
    function Repr(const V: TJsonValue): string; overload;
    function Repr1(const V: TJsonValue; Level: Integer): string;
      overload;
    { Full Python value model (TPickleValue): tuple, set,
      frozenset, bytes, bytearray, big ints, datetime,
      timedelta and timezone besides the JSON kinds. }
    function Repr(const V: TPickleValue): string; overload;
    function Repr1(const V: TPickleValue; Level: Integer): string;
      overload;
    function ReprList(const V: TJsonValue;
      Level: Integer): string;
    function ReprDict(const V: TJsonValue;
      Level: Integer): string;
    function ReprStr(const V: TJsonValue;
      Level: Integer): string;
    function ReprInt(const V: TJsonValue;
      Level: Integer): string;
    function ReprInstance(const V: TJsonValue;
      Level: Integer): string;
    procedure SetIndentInt(N: Integer);
  end;

{ Module-level repr (CPython reprlib.repr via aRepr). }
function ReprOf(const V: TJsonValue): string; overload;
function ReprOf(const V: TPickleValue): string; overload;

{ Python value helpers over TPickleValue, shared with PPrint
  (Pascal-ergonomic exports of the operations reprlib relies on). }
type
  { CPython's TypeError from an unsupported < comparison }
  EPyCompareError = class(Exception);
  TPickleValueArray = array of TPickleValue;
  TPyLessFunc = function(const A, B: TPickleValue): Boolean;

{ builtins.repr }
function PyValueRepr(const V: TPickleValue): string;
{ Python == and < (the latter raising EPyCompareError) }
function PyValueEq(const A, B: TPickleValue): Boolean;
function PyValueLt(const A, B: TPickleValue): Boolean;
{ CPython 3.12 listsort (count_run + binarysort) with Less as the
  comparison; exceptions from Less propagate }
function PyListSort(const Src: TPickleValueArray;
  Less: TPyLessFunc): TPickleValueArray;
{ str(type(x)), e.g. "<class 'int'>" }
function PyTypeStr(const V: TPickleValue): string;

implementation

uses
  StringX, BigNum, PyTypes;

function CpSlice(const S: string; Count: Integer): string;
{ first Count codepoints of S }
var
  I, Cp, L, Taken: Integer;
begin
  Result := '';
  Taken := 0;
  I := 1;
  while (I <= Length(S)) and (Taken < Count) do
  begin
    { local UTF-8 length }
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Result := Result + Copy(S, I, L);
    Inc(I, L);
    Inc(Taken);
  end;
end;

function CpLen(const S: string): Integer;
var
  I, Cp, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Inc(I, L);
    Inc(Result);
  end;
end;

function CpSub(const S: string; StartCp, CountCp: Integer): string;
var
  I, Cp, L, K: Integer;
begin
  Result := '';
  I := 1;
  K := 0;
  while I <= Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < $80 then
      L := 1
    else if (Cp >= $C2) and (Cp <= $DF) then
      L := 2
    else if (Cp >= $E0) and (Cp <= $EF) then
      L := 3
    else if (Cp >= $F0) and (Cp <= $F4) then
      L := 4
    else
      L := 1;
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    if (K >= StartCp) and (K < StartCp + CountCp) then
      Result := Result + Copy(S, I, L);
    Inc(I, L);
    Inc(K);
  end;
end;

function CpTail(const S: string; J: Integer): string;
{ last J codepoints }
var
  Total: Integer;
begin
  Total := CpLen(S);
  Result := CpSub(S, Total - J, J);
end;

constructor TRepr.Create(AMaxLevel: Integer = 6;
  AMaxTuple: Integer = 6; AMaxList: Integer = 6;
  AMaxArray: Integer = 5; AMaxDict: Integer = 4;
  AMaxSet: Integer = 6; AMaxFrozenSet: Integer = 6;
  AMaxDeque: Integer = 6; AMaxString: Integer = 30;
  AMaxLong: Integer = 40; AMaxOther: Integer = 30;
  AFillValue: string = '...'; AIndent: string = '');
begin
  inherited Create;
  Self.MaxLevel := AMaxLevel;
  Self.MaxTuple := AMaxTuple;
  Self.MaxList := AMaxList;
  Self.MaxArray := AMaxArray;
  Self.MaxDict := AMaxDict;
  Self.MaxSet := AMaxSet;
  Self.MaxFrozenSet := AMaxFrozenSet;
  Self.MaxDeque := AMaxDeque;
  Self.MaxString := AMaxString;
  Self.MaxLong := AMaxLong;
  Self.MaxOther := AMaxOther;
  Self.FillValue := AFillValue;
  if AIndent <> '' then
    IndentMode := imText
  else
    IndentMode := imNone;
  IndentText := AIndent;
  IndentInt := 0;
end;

procedure TRepr.SetIndentInt(N: Integer);
begin
  IndentMode := imInt;
  IndentInt := N;
end;

function PySliceTail(const S: string; J: Integer): string;
{ x[len(x)-j:] with Python's negative-index wrap }
var
  L, St: Integer;
begin
  L := CpLen(S);
  St := L - J;
  if St < 0 then
    St := St + L;
  if St < 0 then
    St := 0;
  Result := CpSub(S, St, L - St);
end;

function TRepr.Repr(const V: TJsonValue): string;
begin
  Result := Repr1(V, MaxLevel);
end;

function JoinPieces(Self_: TRepr;
  const Pieces: TStringArray; Level: Integer): string;
var
  Indent: string;
  Sep: string;
  I, Reps: Integer;
begin
  if Self_.IndentMode = imNone then
  begin
    Result := '';
    for I := 0 to High(Pieces) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Pieces[I];
    end;
    Exit;
  end;
  if Length(Pieces) = 0 then
    Exit('');
  if Self_.IndentMode = imInt then
  begin
    if Self_.IndentInt < 0 then
      raise EReprError.Create(Format(
        'Repr.indent cannot be negative int (was %d)',
        [Self_.IndentInt]));
    Indent := '';
    for I := 1 to Self_.IndentInt do
      Indent := Indent + ' ';
  end
  else
    Indent := Self_.IndentText;
  Reps := Self_.MaxLevel - Level + 1;
  Sep := ',' + #10;
  for I := 1 to Reps do
    Sep := Sep + Indent;
  { sep.join(('', *pieces, '')) }
  Result := Sep;
  for I := 0 to High(Pieces) do
    Result := Result + Pieces[I] + Sep;
  { [1:-len(indent) or None] }
  Result := Copy(Result, 2, Length(Result) - 1);
  if Length(Indent) > 0 then
    Result := Copy(Result, 1, Length(Result) - Length(Indent));
end;

function TRepr.Repr1(const V: TJsonValue; Level: Integer): string;
begin
  case V.Kind of
    jkArray: Result := ReprList(V, Level);
    jkObject: Result := ReprDict(V, Level);
    jkString: Result := ReprStr(V, Level);
    jkNumber:
      if V.IsInt then
        Result := ReprInt(V, Level)
      else
        Result := ReprInstance(V, Level);
  else
    Result := ReprInstance(V, Level);
  end;
end;

function TRepr.ReprList(const V: TJsonValue;
  Level: Integer): string;
var
  N, Max, I, NewLevel: Integer;
  Pieces: TStringArray;
  S: string;
begin
  N := Length(V.Items);
  Max := MaxList;
  if Level <= 0 then
    if N > 0 then
      Exit('[' + FillValue + ']');
  NewLevel := Level - 1;
  Pieces := nil;
  for I := 0 to N - 1 do
  begin
    if I >= Max then
      Break;
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := Repr1(V.Items[I], NewLevel);
  end;
  if N > Max then
  begin
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := FillValue;
  end;
  S := JoinPieces(Self, Pieces, Level);
  Result := '[' + S + ']';
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  Tmp: string;
begin
  for I := 1 to High(A) do
  begin
    Tmp := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > Tmp) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := Tmp;
  end;
end;

function TRepr.ReprDict(const V: TJsonValue;
  Level: Integer): string;
var
  N, I, J, NewLevel: Integer;
  Keys: TStringArray;
  Pieces: TStringArray;
  S, Key: string;
  Found: Boolean;
begin
  N := Length(V.Keys);
  if N = 0 then
    Exit('{}');
  if Level <= 0 then
    Exit('{' + FillValue + '}');
  NewLevel := Level - 1;
  Keys := System.Copy(V.Keys);
  SortStrings(Keys);
  Pieces := nil;
  for I := 0 to N - 1 do
  begin
    if I >= MaxDict then
      Break;
    Key := Keys[I];
    Found := False;
    for J := 0 to High(V.Keys) do
      if V.Keys[J] = Key then
      begin
        SetLength(Pieces, Length(Pieces) + 1);
        Pieces[High(Pieces)] :=
          Repr1(JsonString(Key), NewLevel) + ': ' +
          Repr1(V.Values[J], NewLevel);
        Found := True;
        Break;
      end;
    if not Found then
      Raise EReprError.Create('dict key vanished');
  end;
  if N > MaxDict then
  begin
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := FillValue;
  end;
  S := JoinPieces(Self, Pieces, Level);
  Result := '{' + S + '}';
end;

function TruncateMiddle(const S: string; Limit: Integer;
  const FillValue: string): string;
var
  I, J: Integer;
begin
  I := (Limit - 3) div 2;
  if ((Limit - 3) mod 2) <> 0 then
    { Python // floors toward negative; (Limit-3)//2 for
      negative numerators also floors; FPC div truncates
      toward zero - adjust }
    if Limit - 3 < 0 then
      Dec(I);
  if I < 0 then
    I := 0;
  J := Limit - 3 - I;
  if J < 0 then
    J := 0;
  Result := CpSlice(S, I) + FillValue + CpTail(S, J);
end;

function TRepr.ReprStr(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
  I, J: Integer;
begin
  S := PythonReprStr(CpSlice(V.StringValue, MaxString));
  if CpLen(S) > MaxString then
  begin
    I := (MaxString - 3) div 2;
    if ((MaxString - 3) mod 2) <> 0 then
      if MaxString - 3 < 0 then
        Dec(I);
    if I < 0 then
      I := 0;
    J := MaxString - 3 - I;
    if J < 0 then
      J := 0;
    S := PythonReprStr(CpSlice(V.StringValue, I) +
      PySliceTail(V.StringValue, J));
    S := CpSlice(S, I) + FillValue + CpTail(S, J);
  end;
  Result := S;
end;

function TRepr.ReprInt(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
begin
  S := IntToStr(V.IntValue);
  if Length(S) > MaxLong then
    S := TruncateMiddle(S, MaxLong, FillValue);
  Result := S;
end;

function TRepr.ReprInstance(const V: TJsonValue;
  Level: Integer): string;
var
  S: string;
begin
  S := PythonReprOf(V);
  if CpLen(S) > MaxOther then
    S := TruncateMiddle(S, MaxOther, FillValue);
  Result := S;
end;

function ReprOf(const V: TJsonValue): string;
var
  R: TRepr;
begin
  R := TRepr.Create;
  try
    Result := R.Repr(V);
  finally
    R.Free;
  end;
end;

{ ---- full Python value model (TPickleValue) ----

  repr1 dispatches on type(x).__name__ exactly as CPython: list, tuple,
  dict, set, frozenset, str and int have repr_* methods; everything
  else (bool, float, None, bytes, bytearray, datetime, timedelta,
  timezone) goes through repr_instance, i.e. builtins.repr truncated
  to maxother. dict and set contents go through _possibly_sorted:
  sorted() if every comparison it makes succeeds, else the iteration
  order. sorted() is CPython 3.12's listsort (count_run + binarysort
  for fewer than 64 items), so even partial orders such as frozenset
  subsets and comparisons that fail part way give CPython's result. }

function IsNumKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkBool, pkInt, pkFloat];
end;

function IsBytesKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkBytes, pkByteArray];
end;

function IsSetKind(K: TPickleKind): Boolean;
begin
  Result := K in [pkSet, pkFrozenSet];
end;

function NumBig(const V: TPickleValue): TBigNum;
begin
  if V.Kind = pkBool then
    Result := BigFromInt64(Ord(V.BoolValue))
  else
    Result := V.IntValue;
end;

{ CPython's exact int/float comparison: -1, 0, 1, or 2 when F is NaN. }
function CompareBigFloat(const B: TBigNum; F: Double): Integer;
var
  T, Frac: Double;
  C: Integer;
begin
  if F <> F then
    Exit(2);
  if F > 1.7976931348623157e308 then
    Exit(-1);
  if F < -1.7976931348623157e308 then
    Exit(1);
  T := Int(F);
  C := BigCompare(B, BigFromDoubleExact(T));
  if C <> 0 then
    Exit(C);
  Frac := F - T;
  if Frac > 0 then
    Result := -1
  else if Frac < 0 then
    Result := 1
  else
    Result := 0;
end;

{ numeric comparison: -1, 0, 1, or 2 (unordered: NaN) }
function NumCompare(const A, B: TPickleValue): Integer;
begin
  if (A.Kind = pkFloat) and (B.Kind = pkFloat) then
  begin
    if (A.FloatValue <> A.FloatValue) or (B.FloatValue <> B.FloatValue) then
      Exit(2);
    if A.FloatValue < B.FloatValue then
      Result := -1
    else if A.FloatValue > B.FloatValue then
      Result := 1
    else
      Result := 0;
  end
  else if A.Kind = pkFloat then
  begin
    Result := CompareBigFloat(NumBig(B), A.FloatValue);
    if Result <> 2 then
      Result := -Result;
  end
  else if B.Kind = pkFloat then
    Result := CompareBigFloat(NumBig(A), B.FloatValue)
  else
    Result := BigCompare(NumBig(A), NumBig(B));
end;

function BytesCompare(const A, B: TByteArray): Integer;
var
  I, N: Integer;
begin
  N := Length(A);
  if Length(B) < N then
    N := Length(B);
  for I := 0 to N - 1 do
    if A[I] <> B[I] then
      Exit(Ord(A[I] > B[I]) * 2 - 1);
  if Length(A) < Length(B) then
    Result := -1
  else if Length(A) > Length(B) then
    Result := 1
  else
    Result := 0;
end;

function DtUtcMicros(const V: TPickleValue): Int64;
{ microseconds since 0001-01-01 of the (UTC-adjusted) instant }
var
  Y, M, Days: Int64;
const
  Cum: array[1..12] of Integer =
    (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334);
begin
  Y := V.DTYear - 1;
  Days := Y * 365 + Y div 4 - Y div 100 + Y div 400;
  M := V.DTMonth;
  Days := Days + Cum[M];
  if (M > 2) and (((V.DTYear mod 4 = 0) and (V.DTYear mod 100 <> 0)) or
    (V.DTYear mod 400 = 0)) then
    Inc(Days);
  Days := Days + V.DTDay - 1;
  Result := ((Days * 24 + V.DTHour) * 60 + V.DTMinute) * 60 + V.DTSecond;
  Result := Result * 1000000 + V.DTMicro;
  if V.DTHasTZ then
    Result := Result - V.DTOffsetMicros;
end;

function PyEq(const A, B: TPickleValue): Boolean; forward;

function SetContains(const S, X: TPickleValue): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(S.Items) do
    if PyEq(S.Items[I], X) then
      Exit(True);
  Result := False;
end;

function SetIsSubset(const A, B: TPickleValue): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A.Items) do
    if not SetContains(B, A.Items[I]) then
      Exit(False);
  Result := True;
end;

{ Python ==, for the value kinds TPickleValue holds. }
function PyEq(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if IsNumKind(A.Kind) and IsNumKind(B.Kind) then
    Exit(NumCompare(A, B) = 0);
  if IsBytesKind(A.Kind) and IsBytesKind(B.Kind) then
    Exit(BytesCompare(A.DataValue, B.DataValue) = 0);
  if IsSetKind(A.Kind) and IsSetKind(B.Kind) then
    Exit((Length(A.Items) = Length(B.Items)) and SetIsSubset(A, B));
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    pkNone: Result := True;
    pkStr: Result := A.StringValue = B.StringValue;
    pkList, pkTuple:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not PyEq(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
    pkDict:
      begin
        if Length(A.Keys) <> Length(B.Keys) then
          Exit(False);
        for I := 0 to High(A.Keys) do
        begin
          Found := False;
          for J := 0 to High(B.Keys) do
            if PyEq(A.Keys[I], B.Keys[J]) then
            begin
              if not PyEq(A.DictValues[I], B.DictValues[J]) then
                Exit(False);
              Found := True;
              Break;
            end;
          if not Found then
            Exit(False);
        end;
        Result := True;
      end;
    pkDateTime:
      if A.DTHasTZ <> B.DTHasTZ then
        Result := False
      else
        Result := DtUtcMicros(A) = DtUtcMicros(B);
    pkTimedelta: Result := A.TDTotalMicros = B.TDTotalMicros;
    pkTZOffset: Result := A.DTOffsetMicros = B.DTOffsetMicros;
    pkGlobal:
      Result := (A.GlobalModule = B.GlobalModule) and
        (A.GlobalName = B.GlobalName);
  else
    Result := False;
  end;
end;

procedure RaiseNoLt(const A, B: TPickleValue);
begin
  raise EPyCompareError.Create(Format(
    '''<'' not supported between instances of ''%s'' and ''%s''',
    [PickleTypeName(A), PickleTypeName(B)]));
end;

{ Python <, raising EPyCompareError where CPython raises TypeError. }
function PyLt(const A, B: TPickleValue): Boolean;
var
  I, N: Integer;
  TA, TB: Int64;
begin
  if IsNumKind(A.Kind) and IsNumKind(B.Kind) then
    Exit(NumCompare(A, B) = -1);
  if IsBytesKind(A.Kind) and IsBytesKind(B.Kind) then
    Exit(BytesCompare(A.DataValue, B.DataValue) < 0);
  if IsSetKind(A.Kind) and IsSetKind(B.Kind) then
    Exit((Length(A.Items) < Length(B.Items)) and SetIsSubset(A, B));
  if A.Kind <> B.Kind then
    RaiseNoLt(A, B);
  case A.Kind of
    pkStr: Result := A.StringValue < B.StringValue;
    pkList, pkTuple:
      begin
        N := Length(A.Items);
        if Length(B.Items) < N then
          N := Length(B.Items);
        for I := 0 to N - 1 do
          if not PyEq(A.Items[I], B.Items[I]) then
            Exit(PyLt(A.Items[I], B.Items[I]));
        Result := Length(A.Items) < Length(B.Items);
      end;
    pkDateTime:
      begin
        if A.DTHasTZ <> B.DTHasTZ then
          raise EPyCompareError.Create(
            'can''t compare offset-naive and offset-aware datetimes');
        TA := DtUtcMicros(A);
        TB := DtUtcMicros(B);
        Result := TA < TB;
      end;
    pkTimedelta: Result := A.TDTotalMicros < B.TDTotalMicros;
  else
    RaiseNoLt(A, B);
    Result := False;
  end;
end;

{ CPython 3.12 sorted(): listsort's count_run then binarysort (the
  whole algorithm for fewer than 64 items; for longer inputs the same
  stable result whenever the order is total). }
function PyListSort(const Src: TPickleValueArray;
  Less: TPyLessFunc): TPickleValueArray;
var
  N, RunLen, I, L, R, P: Integer;
  Descending: Boolean;
  Pivot, Tmp: TPickleValue;
begin
  Result := System.Copy(Src);
  N := Length(Result);
  if N < 2 then
    Exit;
  { count_run }
  RunLen := 2;
  if Less(Result[1], Result[0]) then
  begin
    Descending := True;
    while (RunLen < N) and Less(Result[RunLen], Result[RunLen - 1]) do
      Inc(RunLen);
  end
  else
  begin
    Descending := False;
    while (RunLen < N) and not Less(Result[RunLen], Result[RunLen - 1]) do
      Inc(RunLen);
  end;
  if Descending then
    for I := 0 to RunLen div 2 - 1 do
    begin
      Tmp := Result[I];
      Result[I] := Result[RunLen - 1 - I];
      Result[RunLen - 1 - I] := Tmp;
    end;
  { binarysort of the rest }
  for I := RunLen to N - 1 do
  begin
    L := 0;
    R := I;
    Pivot := Result[I];
    repeat
      P := L + ((R - L) shr 1);
      if Less(Pivot, Result[P]) then
        R := P
      else
        L := P + 1;
    until L >= R;
    for P := I downto L + 1 do
      Result[P] := Result[P - 1];
    Result[L] := Pivot;
  end;
end;

function PyValueLt(const A, B: TPickleValue): Boolean;
begin
  Result := PyLt(A, B);
end;

function PyValueEq(const A, B: TPickleValue): Boolean;
begin
  Result := PyEq(A, B);
end;

function PyTypeStr(const V: TPickleValue): string;
const
  Names: array[TPickleKind] of string = ('NoneType', 'bool', 'int',
    'float', 'str', 'bytes', 'bytearray', 'list', 'tuple', 'dict', 'set',
    'frozenset', 'datetime.datetime', 'datetime.timedelta', '',
    'datetime.timezone');
begin
  if V.Kind = pkGlobal then
    Result := '<class ''' + PickleTypeName(V) + '''>'
  else
    Result := '<class ''' + Names[V.Kind] + '''>';
end;

{ reprlib._possibly_sorted }
function PossiblySorted(const Src: TPickleValueArray): TPickleValueArray;
begin
  try
    Result := PyListSort(Src, @PyLt);
  except
    on EPyCompareError do
      Result := System.Copy(Src);
  end;
end;

function PyBytesRepr(const D: TByteArray;
  IsByteArray: Boolean = False): string;
{ bytes_repr / bytearray_repr: the quote is " only when the data has a
  ' and no "; bytearray's repr escapes ' even inside "-quotes. }
var
  I: Integer;
  Q: Char;
  HasSingle, HasDouble: Boolean;
  B: Byte;
begin
  HasSingle := False;
  HasDouble := False;
  for I := 0 to High(D) do
    if D[I] = Ord('''') then
      HasSingle := True
    else if D[I] = Ord('"') then
      HasDouble := True;
  if HasSingle and not HasDouble then
    Q := '"'
  else
    Q := '''';
  Result := 'b' + Q;
  for I := 0 to High(D) do
  begin
    B := D[I];
    if (Chr(B) = Q) or (B = Ord('\')) or
      (IsByteArray and (B = Ord(''''))) then
      Result := Result + '\' + Chr(B)
    else if B = 9 then
      Result := Result + '\t'
    else if B = 10 then
      Result := Result + '\n'
    else if B = 13 then
      Result := Result + '\r'
    else if (B < 32) or (B >= 127) then
      Result := Result + '\x' + LowerCase(IntToHex(B, 2))
    else
      Result := Result + Chr(B);
  end;
  Result := Result + Q;
end;

function TimedeltaRepr(TotalMicros: Int64): string;
var
  Days, Secs, Micros, Rest: Int64;
  Parts: string;
begin
  Days := TotalMicros div 86400000000;
  Rest := TotalMicros mod 86400000000;
  if Rest < 0 then
  begin
    Dec(Days);
    Rest := Rest + 86400000000;
  end;
  Secs := Rest div 1000000;
  Micros := Rest mod 1000000;
  Parts := '';
  if Days <> 0 then
    Parts := 'days=' + IntToStr(Days);
  if Secs <> 0 then
  begin
    if Parts <> '' then
      Parts := Parts + ', ';
    Parts := Parts + 'seconds=' + IntToStr(Secs);
  end;
  if Micros <> 0 then
  begin
    if Parts <> '' then
      Parts := Parts + ', ';
    Parts := Parts + 'microseconds=' + IntToStr(Micros);
  end;
  if Parts = '' then
    Parts := '0';
  Result := 'datetime.timedelta(' + Parts + ')';
end;

function TimezoneRepr(OffsetMicros: Int64): string;
begin
  if OffsetMicros = 0 then
    Result := 'datetime.timezone.utc'
  else
    Result := 'datetime.timezone(' + TimedeltaRepr(OffsetMicros) + ')';
end;

function PyBuiltinRepr(const V: TPickleValue): string; forward;

function JoinReprs(const Items: TPickleValueArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyBuiltinRepr(Items[I]);
  end;
end;

{ builtins.repr }
function PyBuiltinRepr(const V: TPickleValue): string;
var
  I: Integer;
begin
  case V.Kind of
    pkList: Result := '[' + JoinReprs(V.Items) + ']';
    pkTuple:
      if Length(V.Items) = 1 then
        Result := '(' + JoinReprs(V.Items) + ',)'
      else
        Result := '(' + JoinReprs(V.Items) + ')';
    pkSet:
      if Length(V.Items) = 0 then
        Result := 'set()'
      else
        Result := '{' + JoinReprs(V.Items) + '}';
    pkFrozenSet:
      if Length(V.Items) = 0 then
        Result := 'frozenset()'
      else
        Result := 'frozenset({' + JoinReprs(V.Items) + '})';
    pkDict:
      begin
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PyBuiltinRepr(V.Keys[I]) + ': ' +
            PyBuiltinRepr(V.DictValues[I]);
        end;
        Result := Result + '}';
      end;
    pkNone: Result := 'None';
    pkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    pkInt: Result := BigToString(V.IntValue);
    pkFloat: Result := PythonFloatRepr(V.FloatValue);
    pkStr: Result := PythonReprStr(V.StringValue);
    pkBytes: Result := PyBytesRepr(V.DataValue);
    pkByteArray: Result := 'bytearray(' + PyBytesRepr(V.DataValue, True) + ')';
    pkTimedelta: Result := TimedeltaRepr(V.TDTotalMicros);
    pkTZOffset: Result := TimezoneRepr(V.DTOffsetMicros);
    pkDateTime:
      begin
        Result := Format('datetime.datetime(%d, %d, %d, %d, %d',
          [V.DTYear, V.DTMonth, V.DTDay, V.DTHour, V.DTMinute]);
        if V.DTMicro <> 0 then
          Result := Result + Format(', %d, %d', [V.DTSecond, V.DTMicro])
        else if V.DTSecond <> 0 then
          Result := Result + Format(', %d', [V.DTSecond]);
        if V.DTHasTZ then
          Result := Result + ', tzinfo=' + TimezoneRepr(V.DTOffsetMicros);
        Result := Result + ')';
      end;
  else
    raise EReprError.Create('repr of a ' + PickleTypeName(V) +
      ' value is not available');
  end;
end;

function TRepr.Repr(const V: TPickleValue): string;
begin
  Result := Repr1(V, MaxLevel);
end;

function TruncMiddleCp(const S: string; Limit: Integer;
  const FillValue: string): string;
{ s[:i] + fillvalue + s[len(s)-j:] with CPython's i and j }
var
  I, J: Integer;
begin
  I := Limit - 3;
  if I < 0 then
    I := (I - 1) div 2
  else
    I := I div 2;
  if I < 0 then
    I := 0;
  J := Limit - 3 - I;
  if J < 0 then
    J := 0;
  Result := CpSlice(S, I) + FillValue + CpTail(S, J);
end;

function ReprIterable(Self_: TRepr; const Items: TPickleValueArray;
  Level: Integer; const Left, Right: string; MaxIter: Integer;
  const Trail: string): string;
var
  N, I: Integer;
  Pieces: TStringArray;
  S, R: string;
begin
  N := Length(Items);
  R := Right;
  if (Level <= 0) and (N > 0) then
    S := Self_.FillValue
  else
  begin
    Pieces := nil;
    for I := 0 to N - 1 do
    begin
      if I >= MaxIter then
        Break;
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Self_.Repr1(Items[I], Level - 1);
    end;
    if N > MaxIter then
    begin
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Self_.FillValue;
    end;
    S := JoinPieces(Self_, Pieces, Level);
    if (N = 1) and (Trail <> '') and (Self_.IndentMode = imNone) then
      R := Trail + R;
  end;
  Result := Left + S + R;
end;

function TRepr.Repr1(const V: TPickleValue; Level: Integer): string;
var
  S: string;
  Keys, Sorted: TPickleValueArray;
  Pieces: TStringArray;
  I, J, N: Integer;
begin
  case V.Kind of
    pkList:
      Result := ReprIterable(Self, V.Items, Level, '[', ']', MaxList, '');
    pkTuple:
      Result := ReprIterable(Self, V.Items, Level, '(', ')', MaxTuple, ',');
    pkSet:
      if Length(V.Items) = 0 then
        Result := 'set()'
      else
        Result := ReprIterable(Self, PossiblySorted(V.Items), Level,
          '{', '}', MaxSet, '');
    pkFrozenSet:
      if Length(V.Items) = 0 then
        Result := 'frozenset()'
      else
        Result := ReprIterable(Self, PossiblySorted(V.Items), Level,
          'frozenset({', '})', MaxFrozenSet, '');
    pkDict:
      begin
        N := Length(V.Keys);
        if N = 0 then
          Exit('{}');
        if Level <= 0 then
          Exit('{' + FillValue + '}');
        Keys := V.Keys;
        Sorted := PossiblySorted(Keys);
        Pieces := nil;
        for I := 0 to N - 1 do
        begin
          if I >= MaxDict then
            Break;
          { x[key]: the stored key equal to this one }
          for J := 0 to High(V.Keys) do
            if PyEq(V.Keys[J], Sorted[I]) then
              Break;
          SetLength(Pieces, Length(Pieces) + 1);
          Pieces[High(Pieces)] := Repr1(Sorted[I], Level - 1) + ': ' +
            Repr1(V.DictValues[J], Level - 1);
        end;
        if N > MaxDict then
        begin
          SetLength(Pieces, Length(Pieces) + 1);
          Pieces[High(Pieces)] := FillValue;
        end;
        Result := '{' + JoinPieces(Self, Pieces, Level) + '}';
      end;
    pkStr:
      begin
        S := PythonReprStr(CpSlice(V.StringValue, MaxString));
        if CpLen(S) > MaxString then
        begin
          I := MaxString - 3;
          if I < 0 then
            I := (I - 1) div 2
          else
            I := I div 2;
          if I < 0 then
            I := 0;
          J := MaxString - 3 - I;
          if J < 0 then
            J := 0;
          S := PythonReprStr(CpSlice(V.StringValue, I) +
            PySliceTail(V.StringValue, J));
          S := CpSlice(S, I) + FillValue + CpTail(S, J);
        end;
        Result := S;
      end;
    pkInt:
      begin
        S := BigToString(V.IntValue);
        if Length(S) > MaxLong then
          S := TruncMiddleCp(S, MaxLong, FillValue);
        Result := S;
      end;
  else
    begin
      S := PyBuiltinRepr(V);
      if CpLen(S) > MaxOther then
        S := TruncMiddleCp(S, MaxOther, FillValue);
      Result := S;
    end;
  end;
end;

function PyValueRepr(const V: TPickleValue): string;
begin
  Result := PyBuiltinRepr(V);
end;

function ReprOf(const V: TPickleValue): string;
var
  R: TRepr;
begin
  R := TRepr.Create;
  try
    Result := R.Repr(V);
  finally
    R.Free;
  end;
end;


end.
