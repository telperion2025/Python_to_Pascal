unit ReprLib;

{ ReprLib - Pascal port of Python's reprlib module
  (subset).

  Ported from CPython 3.12 Lib/reprlib.py: the Repr class
  (maxlevel/maxtuple/maxlist/... limits, fillvalue, indent
  joining) and the module-level repr, transliterated over
  TJsonValue values: list and dict truncation via
  _repr_iterable/repr_dict (dict keys sorted when possible,
  matching _possibly_sorted for string keys), string
  truncation via repr_str, int truncation via repr_int,
  and the repr_instance fallback (maxother) for bool/
  float/None.

  Documented gaps and adaptations:
  - Values are TJsonValue trees: there is no tuple, set,
    frozenset, array or deque kind, so maxtuple/maxset/
    maxfrozenset/maxarray/maxdeque fields exist for parity
    but no kind dispatches to them.
  - The recursive_repr decorator is not ported (no custom
    __repr__ methods exist in the value model); cyclic
    structures are unrepresentable, so level exhaustion is
    the only recursion bound.
  - Indent is modelled as IndentText (string mode) or
    IndentSpaces (int mode when >= 0); indent=None is the
    default (IndentEnabled = False). The TypeError for a
    wrong-typed indent argument is not representable.
  - String truncation slices by codepoint (UTF-8 decoded);
    CPython's _possibly_sorted applies to dict string keys
    (byte order equals codepoint order for UTF-8).
  - EReprError carries CPython's ValueError text for a
    negative int indent. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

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
    function Repr(const V: TJsonValue): string;
    function Repr1(const V: TJsonValue; Level: Integer): string;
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
function ReprOf(const V: TJsonValue): string;

implementation

uses
  StringX;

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
      CpTail(V.StringValue, J));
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

end.
