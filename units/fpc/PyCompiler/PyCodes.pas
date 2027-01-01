unit PyCodes;

{ PyCodes - the code objects of Python 3.12 and the constants in them.

  A translation of the parts of Objects/codeobject.c (CPython v3.12.13) that
  a code object needs without an interpreter: its fields, co_varnames,
  co_cellvars and co_freevars, co_lines(), co_positions(), ==, repr() and
  _PyCode_ConstantKey, by which the compiler keeps one copy of a constant.

  TPyConst is a constant of a program: None, a bool, an int of any size, a
  float, a complex, a str, a bytes, the Ellipsis, a tuple or a frozenset of
  such constants, or a code object.

  Adaptations:
  - co_code is the code as the compiler writes it; there is no specializing
    interpreter that would change it in place.
  - A code object owns the code objects among its constants, and frees them
    with itself.
  - The items of a frozenset keep the order of the source, as Pascal has no
    hash order to follow.
  - repr() has the address of the Pascal object. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

const
  { co_flags: Include/cpython/code.h }
  CO_OPTIMIZED = $0001;
  CO_NEWLOCALS = $0002;
  CO_VARARGS = $0004;
  CO_VARKEYWORDS = $0008;
  CO_NESTED = $0010;
  CO_GENERATOR = $0020;
  CO_COROUTINE = $0080;
  CO_ITERABLE_COROUTINE = $0100;
  CO_ASYNC_GENERATOR = $0200;

  { what a name of co_localsplusnames is }
  CO_FAST_HIDDEN = $10;
  CO_FAST_LOCAL = $20;
  CO_FAST_CELL = $40;
  CO_FAST_FREE = $80;

type
  TPyCode = class;

  TPyConstKind = (pcNone, pcEllipsis, pcBool, pcInt, pcFloat, pcComplex,
    pcStr, pcBytes, pcTuple, pcFrozenSet, pcCode,
    { these are no constants of a program, but marshal has them: a dict has a
      key and its value in turn in Items }
    pcList, pcSet, pcDict, pcStopIteration);

  TPyConst = record
    Kind: TPyConstKind;
    { True or False }
    Bool: Boolean;
    { a float, and the two parts of a complex }
    Num, Imag: Double;
    { the digits of an int, the text of a str in UTF-8, the bytes; for a float
      or a complex that is not a number a text that tells it from others, as
      such a constant is only equal to itself }
    Text: string;
    { of a tuple, a frozenset, a list, a set or a dict }
    Items: array of TPyConst;
    Code: TPyCode;
  end;
  TPyConstArray = array of TPyConst;

  { a line of co_lines(): the line is -1 where Python has None }
  TCodeLine = record
    StartOffset, EndOffset, Line: Integer;
  end;
  TCodeLines = array of TCodeLine;

  { an item of co_positions(): -1 stands for None }
  TCodePosition = record
    Line, EndLine, Col, EndCol: Integer;
  end;
  TCodePositions = array of TCodePosition;

  { types.CodeType }
  TPyCode = class
  private
    function NamesOf(Kind: Byte): TStringArray;
  public
    Name, QualName, Filename: string;
    Flags: Integer;
    ArgCount, PosOnlyArgCount, KwOnlyArgCount: Integer;
    StackSize, FirstLineNo: Integer;
    { two bytes for each instruction }
    Code: RawByteString;
    Consts: TPyConstArray;
    Names: TStringArray;
    { the local variables, then the cells that are no arguments, then the
      free variables, and the kind of each }
    LocalsPlusNames: TStringArray;
    LocalsPlusKinds: array of Byte;
    LineTable: RawByteString;
    ExceptionTable: RawByteString;
    { co_qualname is the same object as one of the constants, which shows in
      the bytes of marshal.dumps() }
    QualNameShared: Boolean;
    destructor Destroy; override;
    { the same code object again, with its constants }
    function Clone: TPyCode;
    { co_varnames, co_cellvars and co_freevars }
    function VarNames: TStringArray;
    function CellVars: TStringArray;
    function FreeVars: TStringArray;
    { co_nlocals }
    function NLocals: Integer;
    { co_lines() and co_positions() }
    function Lines: TCodeLines;
    function Positions: TCodePositions;
    { PyCode_Addr2Line: the line of the instruction at a byte offset, or
      -1 }
    function LineOf(Offset: Integer): Integer;
    { == }
    function Equals(Other: TObject): Boolean; override;
    { repr() }
    function ToString: string; override;
  end;

{ the constants }
function ConstNone: TPyConst;
function ConstEllipsis: TPyConst;
function ConstBool(B: Boolean): TPyConst;
function ConstInt(V: Int64): TPyConst;
function ConstFloat(V: Double): TPyConst;
function ConstComplex(Re, Im: Double): TPyConst;
function ConstStr(const S: string): TPyConst;
function ConstBytes(const S: RawByteString): TPyConst;
function ConstTuple(const Items: array of TPyConst): TPyConst;
function ConstStrTuple(const Items: array of string): TPyConst;
function ConstFrozenSet(const Items: array of TPyConst): TPyConst;
function ConstCode(Code: TPyCode): TPyConst;
{ a list, a set or a dict }
function ConstItems(Kind: TPyConstKind;
  const Items: array of TPyConst): TPyConst;
{ the constant with copies of the code objects in it }
function ConstClone(const C: TPyConst): TPyConst;
{ frees the code objects in a constant }
procedure ConstFree(const C: TPyConst);

{ _PyCode_ConstantKey: a text that is the same for two constants only if
  they have the same type and value }
function ConstKey(const C: TPyConst): string;
{ a text that is the same for two constants if they are equal with ==, such
  as 1, 1.0 and True }
function ConstEqualKey(const C: TPyConst): string;
{ repr() of a constant }
function ConstRepr(const C: TPyConst): string;
{ the name of its type }
function ConstTypeName(const C: TPyConst): string;
{ bool() of a constant }
function ConstTruth(const C: TPyConst): Boolean;

implementation

uses
  Math, BigNum, StringX, PyStr, Json;

{ ---- constants ---- }

function ConstNone: TPyConst;
begin
  Result.Kind := pcNone;
  Result.Bool := False;
  Result.Num := 0;
  Result.Imag := 0;
  Result.Text := '';
  Result.Items := nil;
  Result.Code := nil;
end;

function ConstEllipsis: TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcEllipsis;
end;

function ConstBool(B: Boolean): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcBool;
  Result.Bool := B;
end;

function ConstInt(V: Int64): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcInt;
  Result.Text := IntToStr(V);
end;

var
  { how many constants that are not numbers were made }
  NanCount: LongInt = 0;

{ a constant that is not a number gets a text of its own }
procedure Mark(var C: TPyConst);
begin
  if Math.IsNan(C.Num) or Math.IsNan(C.Imag) then
    C.Text := '#' + IntToStr(InterlockedIncrement(NanCount));
end;

function ConstFloat(V: Double): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcFloat;
  Result.Num := V;
  Mark(Result);
end;

function ConstComplex(Re, Im: Double): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcComplex;
  Result.Num := Re;
  Result.Imag := Im;
  Mark(Result);
end;

function ConstStr(const S: string): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcStr;
  Result.Text := S;
end;

function ConstBytes(const S: RawByteString): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcBytes;
  Result.Text := S;
end;

function ConstTuple(const Items: array of TPyConst): TPyConst;
var
  I: Integer;
begin
  Result := ConstNone;
  Result.Kind := pcTuple;
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function ConstStrTuple(const Items: array of string): TPyConst;
var
  I: Integer;
begin
  Result := ConstNone;
  Result.Kind := pcTuple;
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := ConstStr(Items[I]);
end;

{ a text with its length before it, so that texts can stand in a row }
function Sized(const S: string): string;
begin
  Result := IntToStr(Length(S)) + ':' + S;
end;

{ the digits of a float that is a whole number }
function DigitsOfWhole(V: Double): string;
begin
  Result := BigNum.BigToString(BigNum.BigFromDoubleExact(V));
end;

function ConstEqualKey(const C: TPyConst): string;
var
  I: Integer;
begin
  case C.Kind of
    pcBool:
      Result := 'i' + IntToStr(Ord(C.Bool));
    pcFloat, pcComplex:
      if Math.IsNan(C.Num) or Math.IsNan(C.Imag) or (C.Imag <> 0) then
      begin
        { adding zero makes 0.0 of -0.0 }
        if C.Text <> '' then
          Result := ConstKey(C)
        else
          { a complex that is equal to another has equal bits now }
          Result := ConstKey(ConstComplex(C.Num + 0.0, C.Imag));
      end
      else if Math.IsInfinite(C.Num) or (Frac(C.Num) <> 0) then
        Result := ConstKey(ConstFloat(C.Num))
      else
        Result := 'i' + DigitsOfWhole(C.Num);
    pcTuple:
      begin
        Result := 't' + IntToStr(Length(C.Items)) + '(';
        for I := 0 to High(C.Items) do
          Result := Result + Sized(ConstEqualKey(C.Items[I]));
      end;
  else
    Result := ConstKey(C);
  end;
end;

function ConstFrozenSet(const Items: array of TPyConst): TPyConst;
var
  I, J, N: Integer;
  Keys: TStringArray;
  K: string;
  Seen: Boolean;
begin
  Result := ConstNone;
  Result.Kind := pcFrozenSet;
  Keys := nil;
  SetLength(Keys, Length(Items));
  SetLength(Result.Items, Length(Items));
  N := 0;
  { an item that is there already is left out }
  for I := 0 to High(Items) do
  begin
    K := ConstEqualKey(Items[I]);
    Seen := False;
    for J := 0 to N - 1 do
      Seen := Seen or (Keys[J] = K);
    if Seen then
      Continue;
    Keys[N] := K;
    Result.Items[N] := Items[I];
    Inc(N);
  end;
  SetLength(Result.Items, N);
end;

function ConstCode(Code: TPyCode): TPyConst;
begin
  Result := ConstNone;
  Result.Kind := pcCode;
  Result.Code := Code;
end;

function ConstItems(Kind: TPyConstKind;
  const Items: array of TPyConst): TPyConst;
begin
  Result := ConstTuple(Items);
  Result.Kind := Kind;
end;

function ConstClone(const C: TPyConst): TPyConst;
var
  I: Integer;
begin
  Result := C;
  if C.Code <> nil then
    Result.Code := C.Code.Clone;
  Result.Items := Copy(C.Items);
  for I := 0 to High(Result.Items) do
    Result.Items[I] := ConstClone(C.Items[I]);
end;

procedure ConstFree(const C: TPyConst);
var
  I: Integer;
begin
  C.Code.Free;
  for I := 0 to High(C.Items) do
    ConstFree(C.Items[I]);
end;

{ the bits of a float, so that 0.0 and -0.0 differ }
function BitsOf(V: Double): string;
var
  Q: QWord absolute V;
begin
  Result := IntToHex(Q, 16);
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function KeyOfNames(const A: array of string): string;
var
  I: Integer;
begin
  Result := IntToStr(Length(A)) + '[';
  for I := 0 to High(A) do
    Result := Result + Sized(A[I]);
end;

{ code_richcompare compares these fields; co_qualname is not one of them }
function KeyOfCode(C: TPyCode): string;
var
  I: Integer;
begin
  Result := 'c' + Sized(C.Name) + Format('%d,%d,%d,%d,%d;', [C.ArgCount,
    C.PosOnlyArgCount, C.KwOnlyArgCount, C.Flags, C.FirstLineNo]) +
    Sized(C.Code) + KeyOfNames(C.Names) + KeyOfNames(C.LocalsPlusNames) +
    Sized(C.LineTable) + Sized(C.ExceptionTable) +
    IntToStr(Length(C.Consts)) + '[';
  for I := 0 to High(C.Consts) do
    Result := Result + Sized(ConstKey(C.Consts[I]));
end;

function ConstKey(const C: TPyConst): string;
var
  I: Integer;
  Keys: TStringArray;
begin
  Result := '';
  case C.Kind of
    pcNone:
      Result := 'N';
    pcEllipsis:
      Result := 'E';
    pcBool:
      Result := 'B' + IntToStr(Ord(C.Bool));
    pcInt:
      Result := 'i' + C.Text;
    pcFloat:
      Result := 'f' + BitsOf(C.Num) + C.Text;
    pcComplex:
      Result := 'j' + BitsOf(C.Num) + BitsOf(C.Imag) + C.Text;
    pcStr:
      Result := 's' + C.Text;
    pcBytes:
      Result := 'b' + C.Text;
    pcTuple, pcList, pcDict:
      begin
        Result := 't';
        if C.Kind = pcList then
          Result := 'l'
        else if C.Kind = pcDict then
          Result := 'd';
        Result := Result + IntToStr(Length(C.Items)) + '(';
        for I := 0 to High(C.Items) do
          Result := Result + Sized(ConstKey(C.Items[I]));
      end;
    pcStopIteration:
      Result := 'X';
    pcFrozenSet, pcSet:
      begin
        { the order of the items does not matter }
        Keys := nil;
        SetLength(Keys, Length(C.Items));
        for I := 0 to High(Keys) do
          Keys[I] := ConstKey(C.Items[I]);
        SortStrings(Keys);
        Result := 'z' + KeyOfNames(Keys);
        if C.Kind = pcSet then
          Result[1] := 'y';
      end;
    pcCode:
      Result := KeyOfCode(C.Code);
  end;
end;

function ConstRepr(const C: TPyConst): string;
var
  I: Integer;
  Items: TStringArray;
begin
  Result := '';
  Items := nil;
  SetLength(Items, Length(C.Items));
  for I := 0 to High(Items) do
    Items[I] := ConstRepr(C.Items[I]);
  case C.Kind of
    pcNone:
      Result := 'None';
    pcEllipsis:
      Result := 'Ellipsis';
    pcBool:
      if C.Bool then
        Result := 'True'
      else
        Result := 'False';
    pcInt:
      Result := C.Text;
    pcFloat:
      Result := Json.PythonFloatRepr(C.Num);
    pcComplex:
      Result := StringX.PythonComplexRepr(C.Num, C.Imag);
    pcStr:
      Result := StringX.PythonReprStr(C.Text);
    pcBytes:
      Result := StringX.PythonReprBytes(C.Text);
    pcTuple:
      if Length(Items) = 1 then
        Result := '(' + Items[0] + ',)'
      else
        Result := '(' + PyStr.Join(', ', Items) + ')';
    pcFrozenSet:
      if Length(Items) = 0 then
        Result := 'frozenset()'
      else
        Result := 'frozenset({' + PyStr.Join(', ', Items) + '})';
    pcCode:
      Result := C.Code.ToString;
    pcList:
      Result := '[' + PyStr.Join(', ', Items) + ']';
    pcSet:
      if Length(Items) = 0 then
        Result := 'set()'
      else
        Result := '{' + PyStr.Join(', ', Items) + '}';
    pcDict:
      begin
        for I := 0 to Length(Items) div 2 - 1 do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + Items[2 * I] + ': ' + Items[2 * I + 1];
        end;
        Result := '{' + Result + '}';
      end;
    pcStopIteration:
      Result := '<class ''StopIteration''>';
  end;
end;

function ConstTypeName(const C: TPyConst): string;
const
  NAMES: array[TPyConstKind] of string = ('NoneType', 'ellipsis', 'bool',
    'int', 'float', 'complex', 'str', 'bytes', 'tuple', 'frozenset',
    'code', 'list', 'set', 'dict', 'type');
begin
  Result := NAMES[C.Kind];
end;

function ConstTruth(const C: TPyConst): Boolean;
begin
  case C.Kind of
    pcNone:
      Result := False;
    pcBool:
      Result := C.Bool;
    pcInt:
      Result := C.Text <> '0';
    pcFloat:
      { a NaN is true }
      Result := (BitsOf(C.Num) <> BitsOf(0.0)) and
        (Copy(BitsOf(C.Num), 2, 15) <> '000000000000000');
    pcComplex:
      Result := (Copy(BitsOf(C.Num), 2, 15) <> '000000000000000') or
        (BitsOf(C.Num)[1] in ['1'..'7', '9', 'A'..'F']) or
        (Copy(BitsOf(C.Imag), 2, 15) <> '000000000000000') or
        (BitsOf(C.Imag)[1] in ['1'..'7', '9', 'A'..'F']);
    pcStr, pcBytes:
      Result := C.Text <> '';
    pcTuple, pcFrozenSet, pcList, pcSet, pcDict:
      Result := Length(C.Items) > 0;
  else
    Result := True;
  end;
end;

{ ---- the table of lines: Objects/locations.md ---- }

type
  TLineReader = record
    Data: RawByteString;
    Next: Integer; { 1-based }
    ComputedLine: Integer;
    StartOffset, EndOffset: Integer;
    Line, EndLine, Col, EndCol: Integer;
  end;

procedure InitReader(out R: TLineReader; C: TPyCode);
begin
  { _PyCode_InitAddressRange }
  R.Data := C.LineTable;
  R.Next := 1;
  R.ComputedLine := C.FirstLineNo;
  R.StartOffset := -1;
  R.EndOffset := 0;
  R.Line := -1;
  R.EndLine := -1;
  R.Col := -1;
  R.EndCol := -1;
end;

function ReadByte(var R: TLineReader): Integer;
begin
  Result := Ord(R.Data[R.Next]);
  Inc(R.Next);
end;

function ReadVarint(var R: TLineReader): Cardinal;
var
  B, Shift: Integer;
begin
  B := ReadByte(R);
  Result := B and 63;
  Shift := 0;
  while (B and 64) <> 0 do
  begin
    B := ReadByte(R);
    Inc(Shift, 6);
    Result := Result or (Cardinal(B and 63) shl Shift);
  end;
end;

function ReadSignedVarint(var R: TLineReader): Integer;
var
  V: Cardinal;
begin
  V := ReadVarint(R);
  if (V and 1) <> 0 then
    Result := -Integer(V shr 1)
  else
    Result := Integer(V shr 1);
end;

{ advance_with_locations; False at the end of the table }
function Advance(var R: TLineReader): Boolean;
var
  First, Code, Second: Integer;
begin
  Result := R.Next <= Length(R.Data);
  if not Result then
    Exit;
  First := ReadByte(R);
  Code := (First shr 3) and 15;
  R.StartOffset := R.EndOffset;
  R.EndOffset := R.StartOffset + ((First and 7) + 1) * 2;
  case Code of
    15: { PY_CODE_LOCATION_INFO_NONE }
      begin
        R.Line := -1;
        R.EndLine := -1;
        R.Col := -1;
        R.EndCol := -1;
      end;
    14: { PY_CODE_LOCATION_INFO_LONG }
      begin
        Inc(R.ComputedLine, ReadSignedVarint(R));
        R.Line := R.ComputedLine;
        R.EndLine := R.Line + Integer(ReadVarint(R));
        R.Col := Integer(ReadVarint(R)) - 1;
        R.EndCol := Integer(ReadVarint(R)) - 1;
      end;
    13: { PY_CODE_LOCATION_INFO_NO_COLUMNS }
      begin
        Inc(R.ComputedLine, ReadSignedVarint(R));
        R.Line := R.ComputedLine;
        R.EndLine := R.Line;
        R.Col := -1;
        R.EndCol := -1;
      end;
    10..12: { PY_CODE_LOCATION_INFO_ONE_LINE0 and the next two }
      begin
        Inc(R.ComputedLine, Code - 10);
        R.Line := R.ComputedLine;
        R.EndLine := R.Line;
        R.Col := ReadByte(R);
        R.EndCol := ReadByte(R);
      end;
  else
    { the short forms }
    Second := ReadByte(R);
    R.Line := R.ComputedLine;
    R.EndLine := R.Line;
    R.Col := (Code shl 3) or (Second shr 4);
    R.EndCol := R.Col + (Second and 15);
  end;
end;

{ ---- TPyCode ---- }

destructor TPyCode.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(Consts) do
    ConstFree(Consts[I]);
  inherited Destroy;
end;

function TPyCode.Clone: TPyCode;
var
  I: Integer;
begin
  Result := TPyCode.Create;
  Result.Name := Name;
  Result.QualName := QualName;
  Result.Filename := Filename;
  Result.Flags := Flags;
  Result.ArgCount := ArgCount;
  Result.PosOnlyArgCount := PosOnlyArgCount;
  Result.KwOnlyArgCount := KwOnlyArgCount;
  Result.StackSize := StackSize;
  Result.FirstLineNo := FirstLineNo;
  Result.Code := Code;
  Result.Names := Names;
  Result.LocalsPlusNames := LocalsPlusNames;
  Result.LocalsPlusKinds := LocalsPlusKinds;
  Result.LineTable := LineTable;
  Result.ExceptionTable := ExceptionTable;
  Result.QualNameShared := QualNameShared;
  SetLength(Result.Consts, Length(Consts));
  for I := 0 to High(Consts) do
    Result.Consts[I] := ConstClone(Consts[I]);
end;

function TPyCode.NamesOf(Kind: Byte): TStringArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(LocalsPlusNames));
  N := 0;
  for I := 0 to High(LocalsPlusNames) do
    if (LocalsPlusKinds[I] and Kind) <> 0 then
    begin
      Result[N] := LocalsPlusNames[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

function TPyCode.VarNames: TStringArray;
begin
  Result := NamesOf(CO_FAST_LOCAL);
end;

function TPyCode.CellVars: TStringArray;
begin
  Result := NamesOf(CO_FAST_CELL);
end;

function TPyCode.FreeVars: TStringArray;
begin
  Result := NamesOf(CO_FAST_FREE);
end;

function TPyCode.NLocals: Integer;
begin
  Result := Length(NamesOf(CO_FAST_LOCAL));
end;

function TPyCode.Lines: TCodeLines;
var
  R: TLineReader;
  N: Integer;
begin
  Result := nil;
  N := 0;
  InitReader(R, Self);
  while Advance(R) do
  begin
    { entries of the same line in a row are one }
    if (N > 0) and (Result[N - 1].Line = R.Line) then
    begin
      Result[N - 1].EndOffset := R.EndOffset;
      Continue;
    end;
    if N = Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N].StartOffset := R.StartOffset;
    Result[N].EndOffset := R.EndOffset;
    Result[N].Line := R.Line;
    Inc(N);
  end;
  SetLength(Result, N);
end;

function TPyCode.Positions: TCodePositions;
var
  R: TLineReader;
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Code) div 2);
  N := 0;
  InitReader(R, Self);
  while Advance(R) do
    for I := 1 to (R.EndOffset - R.StartOffset) div 2 do
    begin
      if N = Length(Result) then
        SetLength(Result, 2 * N + 8);
      Result[N].Line := R.Line;
      Result[N].EndLine := R.EndLine;
      Result[N].Col := R.Col;
      Result[N].EndCol := R.EndCol;
      Inc(N);
    end;
  SetLength(Result, N);
end;

function TPyCode.LineOf(Offset: Integer): Integer;
var
  R: TLineReader;
begin
  if Offset < 0 then
    Exit(FirstLineNo);
  InitReader(R, Self);
  while Advance(R) do
    if Offset < R.EndOffset then
      Exit(R.Line);
  Result := -1;
end;

function TPyCode.Equals(Other: TObject): Boolean;
begin
  Result := (Other = Self) or ((Other is TPyCode) and
    (KeyOfCode(Self) = KeyOfCode(TPyCode(Other))));
end;

function TPyCode.ToString: string;
var
  L: Integer;
begin
  L := FirstLineNo;
  if L = 0 then
    L := -1;
  Result := '<code object ' + Name + ' at 0x' +
    LowerCase(IntToHex(Int64(PtrUInt(Pointer(Self))), 1)) + ', file "' +
    Filename + '", line ' + IntToStr(L) + '>';
end;

end.
