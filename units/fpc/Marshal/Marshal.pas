unit Marshal;

{ Marshal - Python's marshal module: values and code objects as bytes, in the
  format of .pyc files.

  A translation of Python/marshal.c (CPython v3.12.13). A value is a TPyConst
  of the unit PyCodes, which has every type that marshal knows: None, the
  Ellipsis, StopIteration, bool, int, float, complex, str (UTF-8, with single
  surrogates), bytes, tuple, list, dict, set, frozenset and code objects.

  Adaptations:
  - From version 3 on, marshal writes an object a second time as a reference
    to the first, and marks the objects that could come again: those that have
    more than one reference, and the strings that are interned. There are no
    objects with references here. For a code object of the unit PyCompiler
    this unit works out which objects Python's compiler shares, and the bytes
    are those that py_compile writes. Anywhere else a value counts as one
    that nothing else refers to, except for small ints, empty tuples, empty
    bytes, and texts of one Latin-1 character or none, which Python has only
    once.
    Two things cannot be known from the code alone, and there the bytes can
    differ from Python's, though they mean the same: whether two equal
    frozensets of names are one object, which depends on the names that the
    running interpreter already had, and a name with letters outside of ASCII
    that is also the text of a constant.
  - What is a reference in the bytes is a copy in the value that Loads gives.
    A container that is in itself cannot be read: ValueError.
  - The items of a set keep the order of the bytes.
  - Dump and Load work on a TStream; a Python file object with a read method
    of its own is not needed here.
  - The caller frees the code objects in a value with PyCodes.ConstFree. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyCodes;

const
  { marshal.version }
  MARSHAL_VERSION = 4;

{ marshal.dumps(Value, Version); ValueError for a value that is nested too
  deeply }
function Dumps(const Value: TPyConst;
  Version: Integer = MARSHAL_VERSION): RawByteString; overload;
function Dumps(Code: TPyCode;
  Version: Integer = MARSHAL_VERSION): RawByteString; overload;
{ marshal.loads(Data); what comes after the value is left alone. EOFError,
  ValueError or TypeError for bytes that are no value }
function Loads(const Data: RawByteString): TPyConst;
{ the same for the bytes of a code object; TypeError if they are something
  else }
function LoadsCode(const Data: RawByteString; const Filename: string = ''):
  TPyCode;
{ marshal.dump(Value, Stream, Version) and marshal.load(Stream) }
procedure Dump(const Value: TPyConst; Stream: TStream;
  Version: Integer = MARSHAL_VERSION);
function Load(Stream: TStream): TPyConst;

implementation

uses
  Math, Json, StringX, BigNum, Codecs, SymTables, Sys;

const
  TYPE_NULL = '0';
  TYPE_NONE = 'N';
  TYPE_FALSE = 'F';
  TYPE_TRUE = 'T';
  TYPE_STOPITER = 'S';
  TYPE_ELLIPSIS = '.';
  TYPE_INT = 'i';
  TYPE_INT64 = 'I'; { not written any more, but read }
  TYPE_FLOAT = 'f';
  TYPE_BINARY_FLOAT = 'g';
  TYPE_COMPLEX = 'x';
  TYPE_BINARY_COMPLEX = 'y';
  TYPE_LONG = 'l';
  TYPE_STRING = 's';
  TYPE_INTERNED = 't';
  TYPE_REF = 'r';
  TYPE_TUPLE = '(';
  TYPE_LIST = '[';
  TYPE_DICT = '{';
  TYPE_CODE = 'c';
  TYPE_UNICODE = 'u';
  TYPE_SET = '<';
  TYPE_FROZENSET = '>';
  { version 4 }
  TYPE_ASCII = 'a';
  TYPE_ASCII_INTERNED = 'A';
  TYPE_SMALL_TUPLE = ')';
  TYPE_SHORT_ASCII = 'z';
  TYPE_SHORT_ASCII_INTERNED = 'Z';
  FLAG_REF = $80;

  {$IFDEF WINDOWS}
  MAX_MARSHAL_STACK_DEPTH = 1000;
  {$ELSE}
  MAX_MARSHAL_STACK_DEPTH = 2000;
  {$ENDIF}

  { an int in the bytes has digits of 15 bits }
  MARSHAL_SHIFT = 15;
  MARSHAL_BASE = 1 shl MARSHAL_SHIFT;

function IsAscii(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if C >= #128 then
      Exit(False);
  Result := True;
end;

{ whether S is a number with digits and no white space }
function IsNumber(const S: string): Boolean;
var
  I: Integer;

  function Digits: Integer;
  begin
    Result := 0;
    while (I <= Length(S)) and (S[I] in ['0'..'9']) do
    begin
      Inc(I);
      Inc(Result);
    end;
  end;

  procedure Sign;
  begin
    if (I <= Length(S)) and (S[I] in ['+', '-']) then
      Inc(I);
  end;

var
  N: Integer;
begin
  I := 1;
  Sign;
  N := Digits;
  if (I <= Length(S)) and (S[I] = '.') then
  begin
    Inc(I);
    Inc(N, Digits);
  end;
  if N = 0 then
    Exit(False);
  if (I <= Length(S)) and (S[I] in ['e', 'E']) then
  begin
    Inc(I);
    Sign;
    if Digits = 0 then
      Exit(False);
  end;
  Result := I > Length(S);
end;

{ float() of a text that marshal wrote }
function FloatOf(const Data: string): Double;
var
  S: string;
begin
  { the C code stops at a null byte }
  S := Data;
  if Pos(#0, S) > 0 then
    S := Copy(S, 1, Pos(#0, S) - 1);
  if (S = 'inf') or (S = '+inf') then
    Exit(Math.Infinity);
  if S = '-inf' then
    Exit(Math.NegInfinity);
  if (S = 'nan') or (S = '-nan') then
    Exit(Math.NaN);
  if not IsNumber(S) then
    raise EPyValueError.Create('could not convert string to float: ''' +
      Copy(S, 1, 200) + '''');
  Result := Json.PythonFloatParse(S);
end;

{ bytes of Latin-1 and UTF-8 as a text }
function Latin1Text(const S: RawByteString): string;
var
  C: AnsiChar;
begin
  if IsAscii(S) then
    Exit(S);
  Result := '';
  for C in S do
    if C < #128 then
      Result := Result + C
    else
      Result := Result + Chr($C0 or (Ord(C) shr 6)) +
        Chr($80 or (Ord(C) and $3F));
end;

function Utf8Text(const S: RawByteString): string;
var
  Data: TByteArray;
begin
  if IsAscii(S) then
    Exit(S);
  Data := nil;
  SetLength(Data, Length(S));
  Move(S[1], Data[0], Length(S));
  Result := Codecs.CodecDecodeBytes(Data, 'utf-8', 'surrogatepass');
end;

{ ---- what Python has only once ---- }

{ how many characters are in S, up to 2, and whether the first is one of
  Latin-1 }
function IsOneLatin(const S: string): Boolean;
begin
  Result := (Length(S) = 1) or
    ((Length(S) = 2) and (S[1] in [#$C2, #$C3]));
end;

{ all_name_chars: the compiler interns such a constant }
function IsNameChars(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if not (C in ['a'..'z', 'A'..'Z', '0'..'9', '_']) then
      Exit(False);
  Result := True;
end;

{ an int from -5 to 256 }
function IsSmallInt(const Digits: string): Boolean;
var
  V: Int64;
begin
  Result := (Length(Digits) <= 3) and TryStrToInt64(Digits, V) and
    (V >= -5) and (V <= 256);
end;

{ ---- writing ---- }

type
  TWriter = class
  private
    FOut: RawByteString;
    FLen: Integer;
    FVersion: Integer;
    FDepth: Integer;
    { the objects that were written, by their keys, and how many there are }
    FRefs: TNameDict;
    FRefCount: Integer;
    { how often an object is in another one, for a program }
    FCounts: TNameDict;
    { the value is a program of the compiler }
    FProgram: Boolean;
    procedure WByte(B: Byte);
    procedure WShort(V: Integer);
    procedure WLong(V: LongInt);
    procedure WString(const S: RawByteString);
    procedure WPString(const S: RawByteString);
    procedure WFloatBin(V: Double);
    procedure WFloatStr(V: Double);
    procedure WBigInt(const Digits: string; Flag: Byte);
    { w_ref: whether the object with this key was written before; if not, it
      is marked }
    function WRef(const Key: string; var Flag: Byte): Boolean;
    { how often a part of a program is in another part }
    procedure CountKey(const Key: string; out First: Boolean);
    procedure CountConst(const C: TPyConst);
    procedure CountNames(const A: TStringArray);
    procedure CountBytes(const S: RawByteString);
    procedure CountCode(C: TPyCode);
    function ObjectKey(const C: TPyConst; InSet: Boolean = False): string;
    procedure WStr(const S: string; Interned: Boolean; Flag: Byte);
    { a text with a key, or '' if nothing else refers to it }
    procedure WText(const S: string; Interned: Boolean; const Key: string);
    procedure WBytes(const S: RawByteString; const Key: string);
    procedure WObject(const C: TPyConst; InSet: Boolean = False);
    procedure WComplexObject(const C: TPyConst; Flag: Byte);
    procedure WSet(const C: TPyConst; Flag: Byte);
    procedure WCode(C: TPyCode; Flag: Byte);
  public
    constructor Create(AVersion: Integer; ACounts: TNameDict;
      AProgram: Boolean);
    destructor Destroy; override;
    function Text: RawByteString;
  end;

constructor TWriter.Create(AVersion: Integer; ACounts: TNameDict;
  AProgram: Boolean);
begin
  inherited Create;
  FVersion := AVersion;
  FCounts := ACounts;
  FProgram := AProgram;
  FRefs := TNameDict.Create;
end;

destructor TWriter.Destroy;
begin
  FRefs.Free;
  inherited Destroy;
end;

function TWriter.Text: RawByteString;
begin
  Result := Copy(FOut, 1, FLen);
end;

procedure TWriter.WString(const S: RawByteString);
begin
  if S = '' then
    Exit;
  if FLen + Length(S) > Length(FOut) then
    SetLength(FOut, 2 * (FLen + Length(S)) + 64);
  Move(S[1], FOut[FLen + 1], Length(S));
  Inc(FLen, Length(S));
end;

procedure TWriter.WByte(B: Byte);
begin
  if FLen + 1 > Length(FOut) then
    SetLength(FOut, 2 * FLen + 64);
  Inc(FLen);
  FOut[FLen] := AnsiChar(B);
end;

procedure TWriter.WShort(V: Integer);
begin
  WByte(V and $FF);
  WByte((V shr 8) and $FF);
end;

procedure TWriter.WLong(V: LongInt);
var
  U: LongWord;
begin
  U := LongWord(V);
  WByte(U and $FF);
  WByte((U shr 8) and $FF);
  WByte((U shr 16) and $FF);
  WByte((U shr 24) and $FF);
end;

{ bytes with their length before them }
procedure TWriter.WPString(const S: RawByteString);
begin
  WLong(Length(S));
  WString(S);
end;

procedure TWriter.WFloatBin(V: Double);
var
  Bits: QWord absolute V;
  I: Integer;
begin
  for I := 0 to 7 do
    WByte((Bits shr (8 * I)) and $FF);
end;

procedure TWriter.WFloatStr(V: Double);
var
  S: string;
begin
  S := StringX.PercentFormat('%.17g', Json.JsonNumber(V));
  WByte(Length(S));
  WString(S);
end;

procedure TWriter.WBigInt(const Digits: string; Flag: Byte);
const
  HEX_DIGITS = '0123456789abcdef';
var
  Hex: string;
  Parts: array of Integer;
  Value: TBigNum;
  I, N, Bits, Have: Integer;
  Negative: Boolean;
begin
  WByte(Ord(TYPE_LONG) or Flag);
  Value := BigNum.BigFromString(Digits);
  Negative := BigNum.BigSign(Value) < 0;
  Hex := LowerCase(BigNum.BigToStringBase(BigNum.BigAbs(Value), 16));
  { from the last digit on, four bits at a time }
  Parts := nil;
  SetLength(Parts, Length(Hex) * 4 div MARSHAL_SHIFT + 1);
  N := 0;
  Bits := 0;
  Have := 0;
  for I := Length(Hex) downto 1 do
  begin
    Bits := Bits or ((Pos(Hex[I], HEX_DIGITS) - 1) shl Have);
    Inc(Have, 4);
    if Have >= MARSHAL_SHIFT then
    begin
      Parts[N] := Bits and (MARSHAL_BASE - 1);
      Inc(N);
      Bits := Bits shr MARSHAL_SHIFT;
      Dec(Have, MARSHAL_SHIFT);
    end;
  end;
  if Bits <> 0 then
  begin
    Parts[N] := Bits;
    Inc(N);
  end;
  while (N > 0) and (Parts[N - 1] = 0) do
    Dec(N);
  if Negative then
    WLong(-N)
  else
    WLong(N);
  for I := 0 to N - 1 do
    WShort(Parts[I]);
end;

function TWriter.WRef(const Key: string; var Flag: Byte): Boolean;
var
  Place: Integer;
begin
  Result := False;
  if (FVersion < 3) or (Key = '') then
    Exit;
  Place := FRefs.Get(Key, -1);
  if Place >= 0 then
  begin
    WByte(Ord(TYPE_REF));
    WLong(Place);
    Exit(True);
  end;
  FRefs.Put(Key, FRefCount);
  Inc(FRefCount);
  Flag := Flag or FLAG_REF;
end;

{ ---- what the compiler shares ---- }

procedure TWriter.CountKey(const Key: string; out First: Boolean);
var
  N: Integer;
begin
  N := FCounts.Get(Key, 0);
  First := N = 0;
  FCounts.Put(Key, N + 1);
end;

procedure TWriter.CountConst(const C: TPyConst);
var
  First: Boolean;
  I: Integer;
begin
  if C.Kind in [pcNone, pcEllipsis, pcBool, pcStopIteration] then
    Exit;
  { the constants of a program are merged when they are equal }
  CountKey(PyCodes.ConstKey(C), First);
  if (C.Code = nil) and (Length(C.Items) = 0) then
    Exit;
  { what is in it counts once }
  CountKey('in ' + PyCodes.ConstKey(C), First);
  if not First then
    Exit;
  for I := 0 to High(C.Items) do
    CountConst(C.Items[I]);
  if C.Kind = pcCode then
    CountCode(C.Code);
end;

procedure TWriter.CountNames(const A: TStringArray);
var
  First: Boolean;
begin
  CountKey(PyCodes.ConstKey(PyCodes.ConstStrTuple(A)), First);
end;

procedure TWriter.CountBytes(const S: RawByteString);
var
  First: Boolean;
begin
  CountKey(PyCodes.ConstKey(PyCodes.ConstBytes(S)), First);
end;

procedure TWriter.CountCode(C: TPyCode);
begin
  CountConst(PyCodes.ConstTuple(C.Consts));
  { the names themselves are interned }
  CountNames(C.Names);
  CountNames(C.LocalsPlusNames);
  CountBytes(C.LineTable);
  CountBytes(C.ExceptionTable);
  if C.QualNameShared then
    CountConst(PyCodes.ConstStr(C.QualName));
end;

{ the key of an object that there is only once or that is in more than one
  place, else ''. An item of a set is in the sorted list as well }
function TWriter.ObjectKey(const C: TPyConst; InSet: Boolean): string;
begin
  case C.Kind of
    pcInt:
      if IsSmallInt(C.Text) then
        Exit(PyCodes.ConstKey(C));
    pcStr:
      if (C.Text = '') or IsOneLatin(C.Text) or
        (FProgram and IsNameChars(C.Text)) then
        Exit('I' + C.Text);
    pcBytes:
      if (C.Text = '') or (FProgram and (Length(C.Text) = 1)) then
        Exit(PyCodes.ConstKey(C));
    pcTuple:
      if Length(C.Items) = 0 then
        Exit(PyCodes.ConstKey(C));
  end;
  Result := '';
  if FProgram then
  begin
    Result := PyCodes.ConstKey(C);
    if (FCounts.Get(Result, 0) < 2) and not InSet then
      Result := '';
  end
  else if InSet then
    Result := '@' + IntToStr(FRefCount);
end;

{ ---- the objects ---- }

procedure TWriter.WStr(const S: string; Interned: Boolean; Flag: Byte);
const
  SHORT: array[Boolean] of Char = (TYPE_SHORT_ASCII,
    TYPE_SHORT_ASCII_INTERNED);
  LONG: array[Boolean] of Char = (TYPE_ASCII, TYPE_ASCII_INTERNED);
  OTHER: array[Boolean] of Char = (TYPE_UNICODE, TYPE_INTERNED);
begin
  if (FVersion >= 4) and IsAscii(S) then
  begin
    if Length(S) < 256 then
    begin
      WByte(Ord(SHORT[Interned]) or Flag);
      WByte(Length(S));
      WString(S);
    end
    else
    begin
      WByte(Ord(LONG[Interned]) or Flag);
      WPString(S);
    end;
    Exit;
  end;
  WByte(Ord(OTHER[Interned and (FVersion >= 3)]) or Flag);
  WPString(S);
end;

procedure TWriter.WText(const S: string; Interned: Boolean;
  const Key: string);
var
  Flag: Byte;
begin
  Flag := 0;
  if not WRef(Key, Flag) then
    WStr(S, Interned, Flag);
end;

procedure TWriter.WBytes(const S: RawByteString; const Key: string);
var
  Flag: Byte;
begin
  Flag := 0;
  if WRef(Key, Flag) then
    Exit;
  WByte(Ord(TYPE_STRING) or Flag);
  WPString(S);
end;

procedure TWriter.WObject(const C: TPyConst; InSet: Boolean);
var
  Flag: Byte;
begin
  Inc(FDepth);
  if FDepth > MAX_MARSHAL_STACK_DEPTH then
    raise EPyValueError.Create('object too deeply nested to marshal');
  Flag := 0;
  case C.Kind of
    pcNone:
      WByte(Ord(TYPE_NONE));
    pcStopIteration:
      WByte(Ord(TYPE_STOPITER));
    pcEllipsis:
      WByte(Ord(TYPE_ELLIPSIS));
    pcBool:
      if C.Bool then
        WByte(Ord(TYPE_TRUE))
      else
        WByte(Ord(TYPE_FALSE));
  else
    if not WRef(ObjectKey(C, InSet), Flag) then
      WComplexObject(C, Flag);
  end;
  Dec(FDepth);
end;

procedure TWriter.WComplexObject(const C: TPyConst; Flag: Byte);
var
  V: Int64;
  I: Integer;
begin
  case C.Kind of
    pcInt:
      if TryStrToInt64(C.Text, V) and (V >= Low(LongInt)) and
        (V <= High(LongInt)) then
      begin
        WByte(Ord(TYPE_INT) or Flag);
        WLong(V);
      end
      else
        WBigInt(C.Text, Flag);
    pcFloat:
      if FVersion > 1 then
      begin
        WByte(Ord(TYPE_BINARY_FLOAT) or Flag);
        WFloatBin(C.Num);
      end
      else
      begin
        WByte(Ord(TYPE_FLOAT) or Flag);
        WFloatStr(C.Num);
      end;
    pcComplex:
      if FVersion > 1 then
      begin
        WByte(Ord(TYPE_BINARY_COMPLEX) or Flag);
        WFloatBin(C.Num);
        WFloatBin(C.Imag);
      end
      else
      begin
        WByte(Ord(TYPE_COMPLEX) or Flag);
        WFloatStr(C.Num);
        WFloatStr(C.Imag);
      end;
    pcStr:
      WStr(C.Text, (C.Text = '') or IsOneLatin(C.Text) or
        (FProgram and IsNameChars(C.Text)), Flag);
    pcBytes:
      begin
        WByte(Ord(TYPE_STRING) or Flag);
        WPString(C.Text);
      end;
    pcTuple, pcList:
      begin
        if C.Kind = pcList then
        begin
          WByte(Ord(TYPE_LIST) or Flag);
          WLong(Length(C.Items));
        end
        else if (FVersion >= 4) and (Length(C.Items) < 256) then
        begin
          WByte(Ord(TYPE_SMALL_TUPLE) or Flag);
          WByte(Length(C.Items));
        end
        else
        begin
          WByte(Ord(TYPE_TUPLE) or Flag);
          WLong(Length(C.Items));
        end;
        for I := 0 to High(C.Items) do
          WObject(C.Items[I]);
      end;
    pcDict:
      begin
        WByte(Ord(TYPE_DICT) or Flag);
        for I := 0 to High(C.Items) do
          WObject(C.Items[I]);
        WByte(Ord(TYPE_NULL));
      end;
    pcSet, pcFrozenSet:
      WSet(C, Flag);
    pcCode:
      WCode(C.Code, Flag);
  end;
end;

{ the items are written in the order of their own bytes }
procedure TWriter.WSet(const C: TPyConst; Flag: Byte);
var
  Keys: array of RawByteString;
  Order: array of Integer;
  W: TWriter;
  I, J, N: Integer;
begin
  if C.Kind = pcSet then
    WByte(Ord(TYPE_SET) or Flag)
  else
    WByte(Ord(TYPE_FROZENSET) or Flag);
  N := Length(C.Items);
  WLong(N);
  Keys := nil;
  Order := nil;
  SetLength(Keys, N);
  SetLength(Order, N);
  for I := 0 to N - 1 do
  begin
    W := TWriter.Create(FVersion, FCounts, FProgram);
    try
      W.WObject(C.Items[I]);
      Keys[I] := W.Text;
    finally
      W.Free;
    end;
    J := I;
    while (J > 0) and (CompareStr(Keys[Order[J - 1]], Keys[I]) > 0) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
  end;
  for I := 0 to N - 1 do
    WObject(C.Items[Order[I]], True);
end;

{ the names in a code object are interned, all of them }
procedure TWriter.WCode(C: TPyCode; Flag: Byte);

  procedure Names(const A: TStringArray);
  var
    T: TPyConst;
    F: Byte;
    I: Integer;
  begin
    T := PyCodes.ConstStrTuple(A);
    F := 0;
    if WRef(ObjectKey(T), F) then
      Exit;
    if (FVersion >= 4) and (Length(A) < 256) then
    begin
      WByte(Ord(TYPE_SMALL_TUPLE) or F);
      WByte(Length(A));
    end
    else
    begin
      WByte(Ord(TYPE_TUPLE) or F);
      WLong(Length(A));
    end;
    for I := 0 to High(A) do
      WText(A[I], True, 'I' + A[I]);
  end;

const
  GENERIC_NAME = '<generic parameters of ';
var
  Kinds, Own: string;
  I: Integer;
begin
  WByte(Ord(TYPE_CODE) or Flag);
  WLong(C.ArgCount);
  WLong(C.PosOnlyArgCount);
  WLong(C.KwOnlyArgCount);
  WLong(C.StackSize);
  WLong(C.Flags);
  { the code object keeps the bytes of co_code once it has made them, so that
    they have a second reference; Own tells them from all others }
  Own := '@' + IntToStr(FRefCount);
  WBytes(C.Code, Own);
  WObject(PyCodes.ConstTuple(C.Consts));
  Names(C.Names);
  Names(C.LocalsPlusNames);
  Kinds := '';
  for I := 0 to High(C.LocalsPlusKinds) do
    Kinds := Kinds + Chr(C.LocalsPlusKinds[I]);
  if Kinds = '' then
    WObject(PyCodes.ConstBytes(''))
  else
    WBytes(Kinds, '');
  { every code object of a program has the same file name }
  WText(C.Filename, False, 'F' + C.Filename);
  if Copy(C.Name, 1, Length(GENERIC_NAME)) <> GENERIC_NAME then
  begin
    WText(C.Name, True, 'I' + C.Name);
    if C.QualName = C.Name then
      WText(C.Name, True, 'I' + C.Name)
    else if C.QualNameShared then
      WObject(PyCodes.ConstStr(C.QualName))
    else
      WText(C.QualName, False, '');
  end
  else if C.QualName = C.Name then
  begin
    WText(C.Name, False, Own + 'n');
    WText(C.Name, False, Own + 'n');
  end
  else
  begin
    WText(C.Name, False, '');
    WText(C.QualName, False, '');
  end;
  WLong(C.FirstLineNo);
  WObject(PyCodes.ConstBytes(C.LineTable));
  WObject(PyCodes.ConstBytes(C.ExceptionTable));
end;

function DoDumps(const Value: TPyConst; Version: Integer): RawByteString;
var
  W: TWriter;
  Counts: TNameDict;
  Flag: Byte;
begin
  Counts := TNameDict.Create;
  W := TWriter.Create(Version, Counts, Value.Kind = pcCode);
  try
    if Value.Kind = pcCode then
    begin
      W.CountCode(Value.Code);
      { the caller has the code object too }
      Flag := 0;
      W.WRef('@', Flag);
      W.WCode(Value.Code, Flag);
    end
    else
      W.WObject(Value);
    Result := W.Text;
  finally
    W.Free;
    Counts.Free;
  end;
end;

function Dumps(const Value: TPyConst; Version: Integer): RawByteString;
begin
  Sys.SysAudit('marshal.dumps', [@Value, Version]);
  Result := DoDumps(Value, Version);
end;

function Dumps(Code: TPyCode; Version: Integer): RawByteString;
begin
  Result := Dumps(PyCodes.ConstCode(Code), Version);
end;

procedure Dump(const Value: TPyConst; Stream: TStream; Version: Integer);
var
  S: RawByteString;
begin
  Sys.SysAudit('marshal.dumps', [@Value, Version]);
  S := DoDumps(Value, Version);
  if S <> '' then
    Stream.WriteBuffer(S[1], Length(S));
end;

{ ---- reading ---- }

type
  TReader = class
  private
    FData: RawByteString;
    FPos: Integer;
    FStream: TStream;
    FDepth: Integer;
    { the first byte of the object that was begun last }
    FCode: Integer;
    FRefs: TPyConstArray;
    { an object that is not complete yet cannot be referred to }
    FReady: array of Boolean;
    { the code objects in FRefs belong to the value that is read }
    FRefCount: Integer;
    function RString(N: Integer): RawByteString;
    function RByte: Integer;
    function RShort: Integer;
    function RLong: LongInt;
    function RInt64: Int64;
    { a length that is not negative }
    function RSize(const What: string): Integer;
    function RBigInt: string;
    function RFloatBin: Double;
    function RFloatStr: Double;
    function Reserve(Flag: Boolean): Integer;
    procedure Insert(Place: Integer; const C: TPyConst);
    { False for a NULL }
    function RObject(out C: TPyConst): Boolean;
    procedure RItem(out C: TPyConst; const What: string);
    procedure RItems(var C: TPyConst; N: Integer; const What: string);
    procedure RDict(var C: TPyConst);
    procedure RSet(var C: TPyConst; N: Integer);
    function RCode: TPyCode;
  public
    constructor Create(const AData: RawByteString; AStream: TStream);
    function ReadObject: TPyConst;
  end;

constructor TReader.Create(const AData: RawByteString; AStream: TStream);
begin
  inherited Create;
  FData := AData;
  FStream := AStream;
  FPos := 1;
end;

function TReader.RString(N: Integer): RawByteString;
begin
  Result := '';
  if FStream <> nil then
  begin
    { a wrong length should not take all of the memory }
    if N > FStream.Size - FStream.Position then
      raise EPyEOFError.Create('EOF read where not expected');
    SetLength(Result, N);
    if N > 0 then
      FStream.ReadBuffer(Result[1], N);
    Exit;
  end;
  if Length(FData) - FPos + 1 < N then
    raise EPyEOFError.Create('marshal data too short');
  Result := Copy(FData, FPos, N);
  Inc(FPos, N);
end;

{ the next byte, or -1 at the end }
function TReader.RByte: Integer;
var
  B: Byte;
begin
  if FStream <> nil then
  begin
    if FStream.Read(B, 1) <> 1 then
      Exit(-1);
    Exit(B);
  end;
  if FPos > Length(FData) then
    Exit(-1);
  Result := Ord(FData[FPos]);
  Inc(FPos);
end;

function TReader.RShort: Integer;
var
  S: RawByteString;
begin
  S := RString(2);
  Result := SmallInt(Ord(S[1]) or (Ord(S[2]) shl 8));
end;

function TReader.RLong: LongInt;
var
  S: RawByteString;
begin
  S := RString(4);
  Result := LongInt(LongWord(Ord(S[1])) or (LongWord(Ord(S[2])) shl 8) or
    (LongWord(Ord(S[3])) shl 16) or (LongWord(Ord(S[4])) shl 24));
end;

function TReader.RInt64: Int64;
var
  S: RawByteString;
  Bits: QWord;
  I: Integer;
begin
  S := RString(8);
  Bits := 0;
  for I := 8 downto 1 do
    Bits := (Bits shl 8) or Ord(S[I]);
  Result := Int64(Bits);
end;

function TReader.RSize(const What: string): Integer;
begin
  Result := RLong;
  if Result < 0 then
    raise EPyValueError.Create('bad marshal data (' + What +
      ' size out of range)');
end;

function TReader.RBigInt: string;
var
  N, I, D, Count: Integer;
  Value: TBigNum;
  Digits: array of Integer;
begin
  N := RLong;
  if N = 0 then
    Exit('0');
  if N = Low(LongInt) then
    raise EPyValueError.Create('bad marshal data (long size out of range)');
  Count := Abs(N);
  Digits := nil;
  { a wrong length should not take all of the memory }
  for I := 0 to Count - 1 do
  begin
    D := RShort;
    { as in the C code, MARSHAL_BASE itself is let through }
    if (D < 0) or (D > MARSHAL_BASE) then
      raise EPyValueError.Create('bad marshal data (digit out of range in ' +
        'long)');
    if (D = 0) and (I = Count - 1) then
      raise EPyValueError.Create('bad marshal data (unnormalized long ' +
        'data)');
    if I > High(Digits) then
      SetLength(Digits, 2 * I + 8);
    Digits[I] := D;
  end;
  Value := BigNum.BigZero;
  for I := Count - 1 downto 0 do
    Value := BigNum.BigAdd(BigNum.BigShl(Value, MARSHAL_SHIFT),
      BigNum.BigFromInt64(Digits[I]));
  if N < 0 then
    Value := BigNum.BigNeg(Value);
  Result := BigNum.BigToString(Value);
end;

function TReader.RFloatBin: Double;
var
  Bits: QWord;
  V: Double absolute Bits;
begin
  Bits := QWord(RInt64);
  Result := V;
end;

function TReader.RFloatStr: Double;
var
  N: Integer;
  S: string;
begin
  N := RByte;
  if N < 0 then
    raise EPyEOFError.Create('EOF read where not expected');
  S := RString(N);
  Result := FloatOf(S);
end;

{ r_ref_reserve: a place in the list of objects, or -1 }
function TReader.Reserve(Flag: Boolean): Integer;
begin
  if not Flag then
    Exit(-1);
  Result := FRefCount;
  Inc(FRefCount);
  if FRefCount > Length(FRefs) then
  begin
    SetLength(FRefs, 2 * FRefCount + 16);
    SetLength(FReady, Length(FRefs));
  end;
  FReady[Result] := False;
end;

procedure TReader.Insert(Place: Integer; const C: TPyConst);
begin
  if Place < 0 then
    Exit;
  FRefs[Place] := C;
  FReady[Place] := True;
end;

procedure TReader.RItem(out C: TPyConst; const What: string);
begin
  if not RObject(C) then
    raise EPyTypeError.Create('NULL object in marshal data for ' + What);
end;

procedure TReader.RItems(var C: TPyConst; N: Integer; const What: string);
var
  I: Integer;
  Item: TPyConst;
begin
  { what was read before an error is freed by the one that has C }
  for I := 0 to N - 1 do
  begin
    RItem(Item, What);
    if I > High(C.Items) then
      if N < 2 * I + 8 then
        SetLength(C.Items, N)
      else
        SetLength(C.Items, 2 * I + 8);
    C.Items[I] := Item;
  end;
  SetLength(C.Items, N);
end;

procedure TReader.RDict(var C: TPyConst);
var
  Key, Value: TPyConst;
  Place: TNameDict;
  N, I: Integer;
begin
  Place := TNameDict.Create;
  try
    while RObject(Key) do
    begin
      if Key.Kind in [pcList, pcSet, pcDict] then
      begin
        PyCodes.ConstFree(Key);
        raise EPyTypeError.Create('unhashable type: ''' +
          PyCodes.ConstTypeName(Key) + '''');
      end;
      if not RObject(Value) then
      begin
        PyCodes.ConstFree(Key);
        Break;
      end;
      { a key that is there already gets the new value }
      N := Length(C.Items);
      I := Place.Get(PyCodes.ConstEqualKey(Key), N);
      if I < N then
      begin
        PyCodes.ConstFree(Key);
        PyCodes.ConstFree(C.Items[I + 1]);
        C.Items[I + 1] := Value;
        Continue;
      end;
      Place.Put(PyCodes.ConstEqualKey(Key), N);
      SetLength(C.Items, N + 2);
      C.Items[N] := Key;
      C.Items[N + 1] := Value;
    end;
  finally
    Place.Free;
  end;
end;

procedure TReader.RSet(var C: TPyConst; N: Integer);
var
  Item: TPyConst;
  Seen: TNameDict;
  I: Integer;
  Key: string;
begin
  Seen := TNameDict.Create;
  try
    for I := 0 to N - 1 do
    begin
      RItem(Item, 'set');
      if Item.Kind in [pcList, pcSet, pcDict] then
      begin
        PyCodes.ConstFree(Item);
        raise EPyTypeError.Create('unhashable type: ''' +
          PyCodes.ConstTypeName(Item) + '''');
      end;
      Key := PyCodes.ConstEqualKey(Item);
      if Seen.Has(Key) then
        PyCodes.ConstFree(Item)
      else
      begin
        Seen.Include(Key);
        SetLength(C.Items, Length(C.Items) + 1);
        C.Items[High(C.Items)] := Item;
      end;
    end;
  finally
    Seen.Free;
  end;
end;

function TReader.RCode: TPyCode;

  { a part of the code object }
  procedure Part(out C: TPyConst; Kind: TPyConstKind);
  begin
    RItem(C, 'code object');
    if C.Kind <> Kind then
    begin
      PyCodes.ConstFree(C);
      raise EPyTypeError.Create('bad marshal data (a ' +
        PyCodes.ConstTypeName(C) + ' in a code object)');
    end;
  end;

  procedure Names(out A: TStringArray);
  var
    C: TPyConst;
    I: Integer;
  begin
    Part(C, pcTuple);
    A := nil;
    SetLength(A, Length(C.Items));
    for I := 0 to High(A) do
    begin
      if C.Items[I].Kind <> pcStr then
      begin
        PyCodes.ConstFree(C);
        raise EPyRuntimeError.Create('non-string found in code slot');
      end;
      A[I] := C.Items[I].Text;
    end;
  end;

var
  C: TPyConst;
  I: Integer;
  Code: TPyCode;
begin
  Code := TPyCode.Create;
  try
    Code.ArgCount := RLong;
    Code.PosOnlyArgCount := RLong;
    Code.KwOnlyArgCount := RLong;
    Code.StackSize := RLong;
    Code.Flags := RLong;
    Part(C, pcBytes);
    Code.Code := C.Text;
    Part(C, pcTuple);
    Code.Consts := C.Items;
    Names(Code.Names);
    Names(Code.LocalsPlusNames);
    Part(C, pcBytes);
    SetLength(Code.LocalsPlusKinds, Length(C.Text));
    for I := 1 to Length(C.Text) do
      Code.LocalsPlusKinds[I - 1] := Ord(C.Text[I]);
    Part(C, pcStr);
    Code.Filename := C.Text;
    Part(C, pcStr);
    Code.Name := C.Text;
    Part(C, pcStr);
    Code.QualName := C.Text;
    { a marked text is the same as one of the constants }
    Code.QualNameShared := ((FCode >= FLAG_REF) or (FCode = Ord(TYPE_REF)))
      and (Code.QualName <> Code.Name);
    Code.FirstLineNo := RLong;
    Part(C, pcBytes);
    Code.LineTable := C.Text;
    Part(C, pcBytes);
    Code.ExceptionTable := C.Text;
    if Length(Code.LocalsPlusKinds) <> Length(Code.LocalsPlusNames) then
      raise EPyValueError.Create('code: co_localsplusnames and ' +
        'co_localspluskinds differ in length');
  except
    Code.Free;
    raise;
  end;
  Result := Code;
end;

function TReader.RObject(out C: TPyConst): Boolean;
var
  Code, N, Place: Integer;
  Flag: Boolean;
  Re, Im: Double;
begin
  C := PyCodes.ConstNone;
  Result := True;
  Code := RByte;
  FCode := Code;
  if Code < 0 then
    raise EPyEOFError.Create('EOF read where object expected');
  Inc(FDepth);
  if FDepth > MAX_MARSHAL_STACK_DEPTH then
    raise EPyValueError.Create('recursion limit exceeded');
  Flag := (Code and FLAG_REF) <> 0;
  case Chr(Code and not FLAG_REF) of
    TYPE_NULL:
      Result := False;
    TYPE_NONE:
      ;
    TYPE_STOPITER:
      C.Kind := pcStopIteration;
    TYPE_ELLIPSIS:
      C := PyCodes.ConstEllipsis;
    TYPE_FALSE:
      C := PyCodes.ConstBool(False);
    TYPE_TRUE:
      C := PyCodes.ConstBool(True);
    TYPE_INT:
      begin
        C := PyCodes.ConstInt(RLong);
        Insert(Reserve(Flag), C);
      end;
    TYPE_INT64:
      begin
        C := PyCodes.ConstInt(RInt64);
        Insert(Reserve(Flag), C);
      end;
    TYPE_LONG:
      begin
        C := PyCodes.ConstInt(0);
        C.Text := RBigInt;
        Insert(Reserve(Flag), C);
      end;
    TYPE_FLOAT:
      begin
        C := PyCodes.ConstFloat(RFloatStr);
        Insert(Reserve(Flag), C);
      end;
    TYPE_BINARY_FLOAT:
      begin
        C := PyCodes.ConstFloat(RFloatBin);
        Insert(Reserve(Flag), C);
      end;
    TYPE_COMPLEX:
      begin
        Re := RFloatStr;
        Im := RFloatStr;
        C := PyCodes.ConstComplex(Re, Im);
        Insert(Reserve(Flag), C);
      end;
    TYPE_BINARY_COMPLEX:
      begin
        Re := RFloatBin;
        Im := RFloatBin;
        C := PyCodes.ConstComplex(Re, Im);
        Insert(Reserve(Flag), C);
      end;
    TYPE_STRING:
      begin
        N := RSize('bytes object');
        C := PyCodes.ConstBytes(RString(N));
        Insert(Reserve(Flag), C);
      end;
    TYPE_ASCII, TYPE_ASCII_INTERNED:
      begin
        N := RSize('string');
        C := PyCodes.ConstStr(Latin1Text(RString(N)));
        Insert(Reserve(Flag), C);
      end;
    TYPE_SHORT_ASCII, TYPE_SHORT_ASCII_INTERNED:
      begin
        N := RByte;
        if N < 0 then
          raise EPyEOFError.Create('EOF read where not expected');
        C := PyCodes.ConstStr(Latin1Text(RString(N)));
        Insert(Reserve(Flag), C);
      end;
    TYPE_UNICODE, TYPE_INTERNED:
      begin
        N := RSize('string');
        C := PyCodes.ConstStr(Utf8Text(RString(N)));
        Insert(Reserve(Flag), C);
      end;
    TYPE_SMALL_TUPLE, TYPE_TUPLE, TYPE_LIST, TYPE_SET, TYPE_FROZENSET,
    TYPE_DICT:
      begin
        case Chr(Code and not FLAG_REF) of
          TYPE_SMALL_TUPLE:
            begin
              N := RByte;
              if N < 0 then
                raise EPyEOFError.Create('EOF read where not expected');
              C.Kind := pcTuple;
            end;
          TYPE_TUPLE:
            begin
              N := RSize('tuple');
              C.Kind := pcTuple;
            end;
          TYPE_LIST:
            begin
              N := RSize('list');
              C.Kind := pcList;
            end;
          TYPE_SET:
            begin
              N := RSize('set');
              C.Kind := pcSet;
            end;
          TYPE_FROZENSET:
            begin
              N := RSize('set');
              C.Kind := pcFrozenSet;
            end;
        else
          N := 0;
          C.Kind := pcDict;
        end;
        { the place comes before those of the items }
        Place := Reserve(Flag);
        try
          case C.Kind of
            pcTuple:
              RItems(C, N, 'tuple');
            pcList:
              RItems(C, N, 'list');
            pcDict:
              RDict(C);
          else
            RSet(C, N);
          end;
        except
          PyCodes.ConstFree(C);
          raise;
        end;
        Insert(Place, C);
      end;
    TYPE_CODE:
      begin
        Place := Reserve(Flag);
        C := PyCodes.ConstCode(RCode);
        Insert(Place, C);
      end;
    TYPE_REF:
      begin
        N := RLong;
        if (N < 0) or (N >= FRefCount) or not FReady[N] then
          raise EPyValueError.Create('bad marshal data (invalid reference)');
        C := PyCodes.ConstClone(FRefs[N]);
      end;
  else
    raise EPyValueError.Create('bad marshal data (unknown type code)');
  end;
  Dec(FDepth);
end;

function TReader.ReadObject: TPyConst;
begin
  if not RObject(Result) then
    raise EPyTypeError.Create('NULL object in marshal data for object');
end;

function Loads(const Data: RawByteString): TPyConst;
var
  R: TReader;
begin
  Sys.SysAudit('marshal.loads', [Data]);
  R := TReader.Create(Data, nil);
  try
    Result := R.ReadObject;
  finally
    R.Free;
  end;
end;

function Load(Stream: TStream): TPyConst;
var
  R: TReader;
begin
  Sys.SysAudit('marshal.load', []);
  R := TReader.Create('', Stream);
  try
    Result := R.ReadObject;
  finally
    R.Free;
  end;
end;

function LoadsCode(const Data: RawByteString;
  const Filename: string): TPyCode;
var
  C: TPyConst;
  Text: string;
begin
  C := Loads(Data);
  if C.Kind = pcCode then
    Exit(C.Code);
  PyCodes.ConstFree(C);
  { _compile_bytecode of importlib }
  Text := 'Non-code object in ''' + Filename + '''';
  if Filename = '' then
    Text := 'not a code object: ' + PyCodes.ConstTypeName(C);
  raise EPyTypeError.Create(Text);
end;

end.
