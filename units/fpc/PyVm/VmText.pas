unit VmText;

{ VmText - str, bytes, bytearray and memoryview of the virtual machine, and
  the format mini-language.

  A translation of Objects/unicodeobject.c, bytesobject.c, bytes_methods.c,
  bytearrayobject.c, memoryobject.c, Python/formatter_unicode.c and
  Objects/stringlib/unicode_format.h of CPython v3.12.15. The texts are in
  UTF-8; the units PyStr, StringX and Codecs do the work where they can.

  Adaptations:
  - This part writes the type str and the whole format part. InitBytes,
    InitByteArray and InitMemoryView are empty for now, and the routines of
    those parts keep their "not written" bodies.
  - The format part translates Python/formatter_unicode.c, the
    PyOS_double_to_string of Python/pystrtod.c, the % formatting of
    Objects/unicodeobject.c and Objects/bytesobject.c and
    Objects/stringlib/unicode_format.h. The digits of a float are computed
    exactly with BigNum (round-half-even on the exact binary value), as
    _Py_dg_dtoa does; the shortest digits of the 'r' format are parsed out
    of Json.PythonFloatRepr, which is PyOS_double_to_string with 'r' and
    Py_DTSF_ADD_DOT_0. The 'n' type uses the C locale, the locale CPython
    keeps unless a program calls locale.setlocale; this machine has no
    locale module, so the decimal point is '.' and there is no grouping.
    PyErr_BadInternalCall of pystrtod.c (a format code or precision that
    the callers never pass) raises SystemError. The guard "int too large
    to format" of long_format_binary needs 2**60 bits and is unreachable.
  - str.format and str.format_map are registered by InitFormat, which also
    sets the FormatIntHook, FormatFloatHook and FormatComplexHook of VmNum.
    _string.formatter_parser and _string.formatter_field_name_split are
    the public functions FormatterParser and FormatterFieldNameSplit; their
    iterator types formatteriterator and fieldnameiterator are made here,
    and VmMods can put the functions into its _string module.
  - While VmSeq has not registered the subscript slot of dict, a TVmDict
    is read with its own Get and counts as a mapping, as in str.translate
    of the first part; the seam switches itself off when the slot exists.
  - A text is a Pascal string of UTF-8, and a surrogate is the three bytes
    that "surrogatepass" gives, as VmCore.TVmStr holds it. Indexes and
    lengths count code points. Comparison is byte-wise on the UTF-8 text,
    which is the order of the code points.
  - The string work of the methods is done by PyStr, StringX and Codecs,
    whose results are those of the C code; the argument parsing and the
    error messages here are those of the C code and of its Argument Clinic
    wrappers.
  - EncodeStr and DecodeBytes take the effective names of the encoding and
    of the error handler; a caller puts the default 'utf-8' and 'strict' in
    for an argument that was not given. An empty name is looked up and
    fails, as in CPython. The fields of the UnicodeError classes are read
    out of the message that the Codecs unit raises, which is CPython's
    text; the Codecs unit keeps the positions of a decode error in its
    exception and only the text for an encode error.
  - The checks against a result that is too large for PY_SSIZE_T_MAX are
    unreachable here, because a Pascal string cannot grow that large; an
    allocation that fails raises MemoryError, where CPython attempts it and
    fails it on the reference machine. A width or count beyond High(Integer)
    raises MemoryError without the attempt, as the units of this library
    do.
  - The fast paths of the C code (ascii_upper_or_lower, unicode_fast_translate,
    the kind-specific loops, the bloom filters) are not ported; the general
    paths give the same results. unicode_check_encoding_errors only checks
    in the development mode of CPython and is not done here.
  - __sizeof__ gives the sizes of a 64-bit CPython: 40 + len + 1 for an
    ASCII str, 56 + (len + 1) * kind for a non-ASCII one, 64 + (len + 1) *
    kind for a subclass, and 61 for a single character of U+0080..U+00FF,
    whose static singleton carries its UTF-8 in CPython. The UTF-8 cache of
    a str that was encoded is not counted.
  - str.translate reads a mapping with GetItem, as the C code does. While
    the dict part of VmSeq has not registered the subscript slot of dict,
    a TVmDict is read with its own Get instead; the seam switches itself
    off when the slot exists. A dict subclass with its own __getitem__ is
    therefore not honoured until then. str(b'') without an encoding gives
    the repr of the bytes, which the bytes part must provide. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  { PyMemoryViewObject: the object and the part of its bytes }
  TVmMemoryView = class(TVmObj)
  public
    Obj: TRef;
    Offset, ByteLen, ItemSize: Int64;
    Fmt: string;
    Shape, Strides: TInt64Array;
    ReadOnly, Released: Boolean;
    HashV: Int64;
    HashDone: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { unicodeiterobject: the iterator of a str; Seq is nil when it is through }
  TVmStrIter = class(TVmObj)
  public
    Seq: TRef;
    Index: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyByteArray, tyMemoryView, tyStrIter, tyBytesIter,
    tyByteArrayIter: TVmType;
  { _PyUnicodeASCIIIter_Type: the iterator of an ASCII str }
  tyStrAsciiIter: TVmType;

{ PyObject_Format: format(O, Spec) }
function FormatValue(O: TVmObj; const Spec: string): TRef;
{ __format__ of int, float, complex and str }
function FormatIntSpec(O: TVmObj; const Spec: string): string;
function FormatFloatSpec(V: Double; const Spec: string): string;
function FormatComplexSpec(Re, Im: Double; const Spec: string): string;
function FormatStrSpec(const S, Spec: string): string;
{ Fmt % Args of a str, and of bytes }
function PercentStr(const Fmt: string; Args: TVmObj): TRef;
function PercentBytes(const Fmt: RawByteString; Args: TVmObj): RawByteString;
{ _string.formatter_parser and _string.formatter_field_name_split }
function FormatterParser(S: TVmObj): TRef;
function FormatterFieldNameSplit(S: TVmObj): TRef;
{ repr() of a str and ascii() of any object }
function StrRepr(const S: string): string;
function AsciiOf(O: TVmObj): TRef;
function BytesRepr(const S: RawByteString): string;
{ the bytes of a bytes-like object, or TypeError "a bytes-like object is
  required, not 'x'" }
function BytesOf(O: TVmObj): RawByteString;
{ str.encode and bytes.decode, with the error handlers and the three
  UnicodeError classes }
function EncodeStr(S: TVmObj; const Encoding, Errors: string): TRef;
function DecodeBytes(const B: RawByteString; const Encoding,
  Errors: string): TRef;
function NewByteArray(const S: RawByteString): TRef;
function NewMemoryView(O: TVmObj): TRef;
{ sep.join(items) }
function JoinStr(Sep, Items: TVmObj): TRef;
procedure InitStr;
procedure InitBytes;
procedure InitByteArray;
procedure InitMemoryView;
procedure InitFormat;
procedure InitText;

implementation

uses
  StrUtils, PyErrors, PyStr, StringX, Codecs, VmTypes, VmSeq, VmNum, Json,
  MathX, BigNum, UnicodeDataX;

const
  { the highest code point }
  MaxCp = $10FFFF;

{ the format part, whose body is at the end of the unit; str.__format__ of
  the first part calls it with the object, so that an error names the type
  of a subclass }
function FormatStrSpecOf(S: TVmObj; const Spec: string): string; forward;

{ ---- small helpers ---- }

function TextOf(S: TVmObj): string; inline;
begin
  Result := TVmStr(S).S;
end;

{ unicode_result_unchanged: the same object for an exact str, a copy for a
  subclass }
function Unchanged(S: TVmObj): TRef;
begin
  if S.Typ = tyStr then
    Result := S
  else
    Result := VmCore.NewStr(TextOf(S));
end;

{ a new str; an allocation that fails is a MemoryError }
function NewStrOf(const T: string): TRef;
begin
  try
    Result := VmCore.NewStr(T);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ the UTF-8 bytes of one code point, as PyStr.TextOf writes them }
function CpText(Ch: Integer): string;
begin
  if Ch < 0 then
    Exit(Chr(-Ch));
  if Ch < $80 then
    Result := Chr(Ch)
  else if Ch < $800 then
    Result := Chr($C0 or (Ch shr 6)) + Chr($80 or (Ch and $3F))
  else if Ch < $10000 then
    Result := Chr($E0 or (Ch shr 12)) + Chr($80 or ((Ch shr 6) and $3F)) +
      Chr($80 or (Ch and $3F))
  else
    Result := Chr($F0 or (Ch shr 18)) + Chr($80 or ((Ch shr 12) and $3F)) +
      Chr($80 or ((Ch shr 6) and $3F)) + Chr($80 or (Ch and $3F));
end;

{ a byte array as a text }
function TextOfBytes(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

{ a text as a byte array }
function BytesOfText(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

{ the highest code point of a text }
function MaxCpOf(S: TVmObj): Integer;
var
  Cps: TIntArray;
  I: Integer;
begin
  Cps := TVmStr(S).Cps;
  Result := 0;
  for I := 0 to High(Cps) do
    if Cps[I] > Result then
      Result := Cps[I];
end;

{ the kind of the C code: 1, 2 or 4 bytes for each character }
function KindOfStr(S: TVmObj): Int64;
var
  M: Integer;
begin
  M := MaxCpOf(S);
  if M > $FFFF then
    Exit(4);
  if M > $FF then
    Exit(2);
  Result := 1;
end;

{ PyUnicode_Substring: the characters [First, Last) }
function SubStr(S: TVmObj; First, Last: Int64): TRef;
var
  L: Int64;
begin
  L := TVmStr(S).Len;
  if Last > L then
    Last := L;
  if (First = 0) and (Last = L) then
    Exit(Unchanged(S));
  if (First < 0) or (Last < 0) then
    raise VmCore.IndexErr('string index out of range');
  if (First >= L) or (Last <= First) then
    Exit(VmCore.NewStr(''));
  Result := NewStrOf(PyStr.Slice(TextOf(S), Integer(First), Integer(Last)));
end;

{ ADJUST_INDICES of stringlib; Start is not clamped above the length }
procedure AdjustRange(Len: Int64; var Start, Stop: Int64);
begin
  if Stop > Len then
    Stop := Len
  else if Stop < 0 then
  begin
    Inc(Stop, Len);
    if Stop < 0 then
      Stop := 0;
  end;
  if Start < 0 then
  begin
    Inc(Start, Len);
    if Start < 0 then
      Start := 0;
  end;
end;

{ _PyEval_SliceIndex: an index for a slice, clipped to the range of Int64 }
function SliceIndexOf(V: TVmObj): Int64;
begin
  if not VmCore.HasIndex(V) then
    raise VmCore.TypeErr('slice indices must be integers or None or have ' +
      'an __index__ method');
  Result := VmCore.IndexInt(V, True);
end;

{ ensure_unicode }
procedure NeedStr(O: TVmObj);
begin
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('must be str, not ' + Copy(O.Typ.Name, 1, 100));
end;

{ asciilib_parse_args_finds: "O|OO:name", one to three arguments by position;
  start and end go through _PyEval_SliceIndex }
procedure ParseFindArgs(const Name: string; const A: TArgs; out Sub: TVmObj;
  out Start, Stop: Int64);
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw('str.' + Name, A);
  if A.N < 1 then
    raise VmCore.TypeErr(Name + '() takes at least 1 argument (' +
      IntToStr(A.N) + ' given)');
  if A.N > 3 then
    raise VmCore.TypeErr(Name + '() takes at most 3 arguments (' +
      IntToStr(A.N) + ' given)');
  Sub := A.Arg(0);
  Start := 0;
  Stop := High(Int64);
  if (A.N >= 2) and (A.Arg(1) <> VmCore.NoneO) then
    Start := SliceIndexOf(A.Arg(1));
  if (A.N >= 3) and (A.Arg(2) <> VmCore.NoneO) then
    Stop := SliceIndexOf(A.Arg(2));
end;

{ any_find_slice: the place of Sub in S within [Start, Stop), or -1 }
function FindSlice(S, Sub: TVmObj; Start, Stop: Int64; Direction: Integer):
  Int64;
var
  L, L2: Int64;
begin
  L := TVmStr(S).Len;
  L2 := TVmStr(Sub).Len;
  AdjustRange(L, Start, Stop);
  if Stop - Start < L2 then
    Exit(-1);
  if Direction > 0 then
    Result := PyStr.Find(TextOf(S), TextOf(Sub), Integer(Start),
      Integer(Stop))
  else
    Result := PyStr.RFind(TextOf(S), TextOf(Sub), Integer(Start),
      Integer(Stop));
end;

{ unicode_count_impl }
function CountSlice(S, Sub: TVmObj; Start, Stop: Int64): Int64;
var
  L, L2: Int64;
begin
  L := TVmStr(S).Len;
  L2 := TVmStr(Sub).Len;
  AdjustRange(L, Start, Stop);
  if Stop - Start < L2 then
    Exit(0);
  Result := PyStr.Count(TextOf(S), TextOf(Sub), Integer(Start),
    Integer(Stop));
end;

{ tailmatch: does Sub stand at Start (Direction < 0) or end at Stop (> 0) }
function TailMatch(S, Sub: TVmObj; Start, Stop: Int64; Direction: Integer):
  Boolean;
var
  L, L2, Off, J: Int64;
  Cps, Wanted: TIntArray;
begin
  L := TVmStr(S).Len;
  L2 := TVmStr(Sub).Len;
  AdjustRange(L, Start, Stop);
  Dec(Stop, L2);
  if Stop < Start then
    Exit(False);
  if L2 = 0 then
    Exit(True);
  Cps := TVmStr(S).Cps;
  Wanted := TVmStr(Sub).Cps;
  if Direction > 0 then
    Off := Stop
  else
    Off := Start;
  for J := 0 to L2 - 1 do
    if Cps[Off + J] <> Wanted[J] then
      Exit(False);
  Result := True;
end;

{ the Argument Clinic converter Py_ssize_t: _PyNumber_Index and
  PyLong_AsSsize_t }
function ArgSsizeT(O: TVmObj): Int64;
var
  R: TRef;
  I: TVmInt;
begin
  R := VmCore.Index(O);
  I := TVmInt(Ob(R));
  if not I.IsBig then
    Exit(I.V);
  raise VmCore.OverflowErr('Python int too large to convert to C ssize_t');
end;

{ the Argument Clinic converter int: _PyNumber_Index and _PyLong_AsInt }
function ArgCInt(O: TVmObj): Integer;
var
  R: TRef;
  I: TVmInt;
  V: Int64;
begin
  R := VmCore.Index(O);
  I := TVmInt(Ob(R));
  if not I.IsBig then
  begin
    V := I.V;
    if (V >= Low(Integer)) and (V <= High(Integer)) then
      Exit(Integer(V));
  end;
  raise VmCore.OverflowErr('Python int too large to convert to C int');
end;

{ PyLong_AsSsize_t directly, as unicodeiter_setstate calls it: an int, no
  __index__ }
function ArgLongDirect(O: TVmObj): Int64;
var
  I: TVmInt;
begin
  if not (O is TVmInt) then
    raise VmCore.TypeErr('an integer is required');
  I := TVmInt(O);
  if I.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ssize_t');
  Result := I.V;
end;

{ convert_uc: the fill character of center, ljust and rjust }
function FillCharOf(O: TVmObj): string;
begin
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('The fill character must be a unicode character, ' +
      'not ' + Copy(O.Typ.Name, 1, 100));
  if TVmStr(O).Len <> 1 then
    raise VmCore.TypeErr('The fill character must be exactly one character ' +
      'long');
  Result := TextOf(O);
end;

{ a width or count that a Pascal string cannot hold: MemoryError, where
  CPython attempts the allocation and fails it on the reference machine }
procedure CheckBig(W: Int64);
begin
  if W > High(Integer) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
end;

{ a list of one object }
function List1(O: TVmObj): TRef;
var
  Refs: TRefs;
begin
  SetLength(Refs, 1);
  Refs[0] := O;
  Result := VmCore.ListOf(Refs);
end;

{ a list of the pieces of S; a piece that is the whole text is S itself
  when S is an exact str, as the C code uses the string when no split was
  made }
function ListOfTexts(S: TVmObj; const Pieces: TStringArray): TRef;
var
  Refs: TRefs;
  I: Integer;
  Whole: string;
begin
  SetLength(Refs, Length(Pieces));
  Whole := TextOf(S);
  for I := 0 to High(Pieces) do
    if (S.Typ = tyStr) and (Pieces[I] = Whole) then
      Refs[I] := S
    else
      Refs[I] := NewStrOf(Pieces[I]);
  Result := VmCore.ListOf(Refs);
end;

{ ---- repr and ascii ---- }

{ unicode_repr }
function StrRepr(const S: string): string;
var
  Cps: TIntArray;
  I, N, Ch, SQ, DQ: Integer;
  Quote: Char;
begin
  Cps := PyStr.CodePoints(S);
  N := Length(Cps);
  SQ := 0;
  DQ := 0;
  for I := 0 to N - 1 do
    case Cps[I] of
      39: Inc(SQ);
      34: Inc(DQ);
    end;
  Quote := '''';
  if (SQ > 0) and (DQ = 0) then
    Quote := '"';
  Result := Quote;
  for I := 0 to N - 1 do
  begin
    Ch := Cps[I];
    if Ch < 0 then
      Ch := -Ch;
    if (Ch = Ord(Quote)) or (Ch = 92) then
      Result := Result + '\' + Chr(Ch)
    else if Ch = 9 then
      Result := Result + '\t'
    else if Ch = 10 then
      Result := Result + '\n'
    else if Ch = 13 then
      Result := Result + '\r'
    else if (Ch < 32) or (Ch = 127) then
      Result := Result + '\x' + LowerCase(IntToHex(Ch, 2))
    else if Ch < 127 then
      Result := Result + Chr(Ch)
    else if PyStr.IsPrintable(CpText(Ch)) then
      Result := Result + CpText(Ch)
    else if Ch <= $FF then
      Result := Result + '\x' + LowerCase(IntToHex(Ch, 2))
    else if Ch <= $FFFF then
      Result := Result + '\u' + LowerCase(IntToHex(Ch, 4))
    else
      Result := Result + '\U' + LowerCase(IntToHex(Ch, 8));
  end;
  Result := Result + Quote;
end;

{ PyObject_ASCII }
function AsciiOf(O: TVmObj): TRef;
var
  R: TRef;
  T: string;
begin
  R := VmCore.Repr(O);
  T := VmCore.SRef(R);
  if PyStr.IsAscii(T) then
    Exit(R);
  { _PyUnicode_AsASCIIString(repr, "backslashreplace"), read as ASCII }
  try
    T := TextOfBytes(Codecs.CodecEncodeText(T, 'ascii', 'backslashreplace'));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ ---- the codecs: EncodeStr and DecodeBytes ---- }

{ the clinic wrappers reject a name with a null character }
procedure CheckNoNull(const Enc, Err: string);
begin
  if (Pos(#0, Enc) > 0) or (Pos(#0, Err) > 0) then
    raise VmCore.ValueErr('embedded null character');
end;

{ the encoding and the reason out of a codec message of the Codecs unit,
  which is CPython's text }
procedure SplitCodecMsg(const Msg: string; out Enc, Reason: string);
var
  P, Q: Integer;
begin
  P := 1;
  while (P <= Length(Msg)) and (Msg[P] <> '''') do
    Inc(P);
  Q := P + 1;
  while (Q <= Length(Msg)) and (Msg[Q] <> '''') do
    Inc(Q);
  Enc := Copy(Msg, P + 1, Q - P - 1);
  P := Pos('in position ', Msg);
  if P = 0 then
    P := 1;
  Inc(P, Length('in position '));
  Q := P;
  while (Q <= Length(Msg)) and (Msg[Q] <> ':') do
    Inc(Q);
  Reason := Copy(Msg, Q + 2, Length(Msg));
end;

{ the start and the end out of an encode error message }
procedure EncodePositions(const Msg: string; out Start, Finish: Int64);
var
  P, Q: Integer;
begin
  P := Pos('in position ', Msg) + Length('in position ');
  Q := P;
  while (Q <= Length(Msg)) and (Msg[Q] in ['0'..'9']) do
    Inc(Q);
  Start := StrToInt64(Copy(Msg, P, Q - P));
  if (Q <= Length(Msg)) and (Msg[Q] = '-') then
  begin
    P := Q + 1;
    Q := P;
    while (Q <= Length(Msg)) and (Msg[Q] in ['0'..'9']) do
      Inc(Q);
    Finish := StrToInt64(Copy(Msg, P, Q - P)) + 1;
  end
  else
    Finish := Start + 1;
end;

{ the UnicodeEncodeError that a Codecs encode error stands for }
function EncodeErrorOf(E: Codecs.ECodecsUnicodeEncodeError; S: TVmObj):
  EVmError;
var
  Enc, Reason: string;
  Start, Finish: Int64;
  A: TRefs;
  R: TRef;
begin
  SplitCodecMsg(E.Message, Enc, Reason);
  EncodePositions(E.Message, Start, Finish);
  SetLength(A, 5);
  A[0] := VmCore.NewStr(Enc);
  A[1] := S;
  A[2] := VmCore.NewInt(Start);
  A[3] := VmCore.NewInt(Finish);
  A[4] := VmCore.NewStr(Reason);
  R := VmCore.CallRefs(VmCore.exUnicodeEncodeError, A);
  Result := VmCore.ErrExc(Ob(R));
end;

{ the UnicodeDecodeError that a Codecs decode error stands for }
function DecodeErrorOf(E: Codecs.ECodecsUnicodeDecodeError;
  const B: RawByteString): EVmError;
var
  Enc, Reason: string;
  A: TRefs;
  R: TRef;
begin
  SplitCodecMsg(E.Message, Enc, Reason);
  SetLength(A, 5);
  A[0] := VmCore.NewStr(Enc);
  A[1] := VmCore.NewBytes(B);
  A[2] := VmCore.NewInt(E.StartPos);
  A[3] := VmCore.NewInt(E.EndPos);
  A[4] := VmCore.NewStr(Reason);
  R := VmCore.CallRefs(VmCore.exUnicodeDecodeError, A);
  Result := VmCore.ErrExc(Ob(R));
end;

{ the codec of a name, with the LookupError of CPython }
function CodecOf(const Encoding, Command: string): Codecs.TTextCodec;
var
  C: Codecs.TCodec;
begin
  try
    C := Codecs.LookupCodec(Encoding);
  except
    on E: Codecs.ECodecsLookupError do
      raise VmCore.ErrOf(VmCore.exLookupError, E.Message);
  end;
  if not (C is Codecs.TTextCodec) then
    raise VmCore.ErrOf(VmCore.exLookupError,
      '''' + Copy(Encoding, 1, 400) + ''' is not a text encoding; use ' +
      Command + ' to handle arbitrary codecs');
  Result := Codecs.TTextCodec(C);
end;

{ PyUnicode_AsEncodedString: the bytes of the str S in the encoding }
function EncodeStr(S: TVmObj; const Encoding, Errors: string): TRef;
var
  C: Codecs.TTextCodec;
  B: TByteArray;
begin
  CheckNoNull(Encoding, Errors);
  C := CodecOf(Encoding, 'codecs.encode()');
  try
    B := C.EncodeText(TextOf(S), Errors);
  except
    on E: Codecs.ECodecsUnicodeEncodeError do
      raise EncodeErrorOf(E, S);
    on E: Codecs.ECodecsLookupError do
      raise VmCore.ErrOf(VmCore.exLookupError, E.Message);
    on E: Codecs.ECodecsUnicodeError do
      raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := VmCore.NewBytes(TextOfBytes(B));
end;

{ PyUnicode_Decode: the text of the bytes B in the encoding }
function DecodeBytes(const B: RawByteString; const Encoding,
  Errors: string): TRef;
var
  C: Codecs.TTextCodec;
  T: string;
begin
  CheckNoNull(Encoding, Errors);
  C := CodecOf(Encoding, 'codecs.decode()');
  try
    T := C.DecodeBytes(BytesOfText(B), Errors);
  except
    on E: Codecs.ECodecsUnicodeDecodeError do
      raise DecodeErrorOf(E, B);
    on E: Codecs.ECodecsLookupError do
      raise VmCore.ErrOf(VmCore.exLookupError, E.Message);
    on E: Codecs.ECodecsUnicodeError do
      raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ ---- the slots of str ---- }

{ unicode_repr }
function StrReprSlot(S: TVmObj): TRef;
begin
  Result := NewStrOf(StrRepr(TextOf(S)));
end;

{ unicode_str: unicode_result_unchanged }
function StrStrSlot(S: TVmObj): TRef;
begin
  Result := Unchanged(S);
end;

{ unicode_hash; VmCore.HashOf has the hash of an exact str already }
function StrHashSlot(S: TVmObj): Int64;
begin
  Result := TVmStr(S).Hash;
end;

{ unicode_length }
function StrLenSlot(S: TVmObj): Int64;
begin
  Result := TVmStr(S).Len;
end;

{ PyUnicode_RichCompare }
function StrRich(A, B: TVmObj; Op: Integer): TRef;
var
  SA, SB: string;
  Cmp: Integer;
begin
  if not VmCore.IsStr(B) then
    Exit(VmCore.NotImpl);
  if A = B then
    case Op of
      opEq, opLe, opGe:
        Exit(VmCore.NewBool(True));
      opNe, opLt, opGt:
        Exit(VmCore.NewBool(False));
    else
      raise VmCore.SystemErr('bad argument to comparison');
    end;
  SA := TextOf(A);
  SB := TextOf(B);
  if (Op = opEq) or (Op = opNe) then
  begin
    { unicode_compare_eq: the same characters }
    if (SA = SB) xor (Op = opNe) then
      Exit(VmCore.NewBool(True))
    else
      Exit(VmCore.NewBool(False));
  end;
  if SA < SB then
    Cmp := -1
  else if SA > SB then
    Cmp := 1
  else
    Cmp := 0;
  case Op of
    opLt:
      Result := VmCore.NewBool(Cmp < 0);
    opLe:
      Result := VmCore.NewBool(Cmp <= 0);
    opGt:
      Result := VmCore.NewBool(Cmp > 0);
    opGe:
      Result := VmCore.NewBool(Cmp >= 0);
  else
    raise VmCore.SystemErr('bad argument to comparison');
  end;
end;

{ unicode_getitem: sq_item, with the index already adjusted by SeqItem }
function StrGetItem(S: TVmObj; I: Int64): TRef;
var
  L: Int64;
begin
  L := TVmStr(S).Len;
  if (I < 0) or (I >= L) then
    raise VmCore.IndexErr('string index out of range');
  Result := NewStrOf(PyStr.CharAt(TextOf(S), Integer(I)));
end;

{ unicode_subscript: mp_subscript }
function StrSubscript(S, Item: TVmObj): TRef;
var
  I, L, Start, Stop, Step, N, J: Int64;
  SL: TVmSlice;
  Cps: TIntArray;
  Out: string;
begin
  if VmCore.HasIndex(Item) then
  begin
    { PyNumber_AsSsize_t(item, PyExc_IndexError) }
    try
      I := VmCore.IndexInt(Item, False);
    except
      on E: EVmError do
      begin
        if not VmCore.ErrIs(E, VmCore.exOverflowError) then
          raise;
        raise VmCore.IndexErr('cannot fit ''' + Item.Typ.Name +
          ''' into an index-sized integer');
      end;
    end;
    L := TVmStr(S).Len;
    if I < 0 then
      Inc(I, L);
    Exit(StrGetItem(S, I));
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    L := TVmStr(S).Len;
    VmSeq.SliceIndices(SL, L, Start, Stop, Step, N);
    if N <= 0 then
      Exit(VmCore.NewStr(''));
    if (Start = 0) and (Step = 1) and (N = L) then
      Exit(Unchanged(S));
    if Step = 1 then
      Exit(SubStr(S, Start, Start + N));
    { the general case }
    Cps := TVmStr(S).Cps;
    Out := '';
    J := Start;
    while N > 0 do
    begin
      Out := Out + CpText(Cps[J]);
      Inc(J, Step);
      Dec(N);
    end;
    Exit(NewStrOf(Out));
  end;
  raise VmCore.TypeErr('string indices must be integers, not ''' +
    Copy(Item.Typ.Name, 1, 200) + '''');
end;

{ PyUnicode_Contains }
function StrContains(S, V: TVmObj): Boolean;
begin
  if not VmCore.IsStr(V) then
    raise VmCore.TypeErr('''in <string>'' requires string as left operand, ' +
      'not ' + Copy(V.Typ.Name, 1, 100));
  Result := PyStr.Find(TextOf(S), TextOf(V)) >= 0;
end;

{ PyUnicode_Concat }
function StrConcat(A, B: TVmObj): TRef;
var
  T: string;
begin
  if not VmCore.IsStr(B) then
    raise VmCore.TypeErr('can only concatenate str (not "' +
      Copy(B.Typ.Name, 1, 200) + '") to str');
  if A = Ob(VmCore.EmptyStr) then
    Exit(Unchanged(B));
  if B = Ob(VmCore.EmptyStr) then
    Exit(Unchanged(A));
  try
    T := TextOf(A) + TextOf(B);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := VmCore.NewStr(T);
end;

{ n times the text }
function RepeatText(const T: string; N: Int64): string;
var
  I, BL: Integer;
begin
  BL := Length(T);
  if (BL = 0) or (N <= 0) then
    Exit('');
  SetLength(Result, BL * N);
  for I := 0 to N - 1 do
    Move(T[1], Result[I * BL + 1], BL);
end;

{ unicode_repeat }
function StrRepeat(S: TVmObj; N: Int64): TRef;
var
  L: Int64;
begin
  if N < 1 then
    Exit(VmCore.NewStr(''));
  if N = 1 then
    Exit(Unchanged(S));
  L := TVmStr(S).Len;
  if (L > 0) and (N > High(Int64) div L) then
    raise VmCore.OverflowErr('repeated string is too long');
  CheckBig(N * L);
  try
    Result := NewStrOf(RepeatText(TextOf(S), N));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ unicode_mod: the % operator, whose body is PercentStr of the format part }
function StrMod(A, B: TVmObj): TRef;
begin
  Result := PercentStr(TextOf(A), B);
end;

{ ---- the iterator of a str ---- }

procedure TVmStrIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  V(Ob(Seq));
end;

procedure TVmStrIter.ClearRefs;
begin
  inherited ClearRefs;
  Seq := nil;
end;

{ unicode_iter }
function StrIter(S: TVmObj): TRef;
var
  It: TVmStrIter;
begin
  if TVmStr(S).IsAscii then
    It := TVmStrIter.Create(tyStrAsciiIter)
  else
    It := TVmStrIter.Create(tyStrIter);
  It.Seq := S;
  It.Index := 0;
  Result := It;
  It.Track;
end;

{ unicodeiter_next and unicode_ascii_iter_next }
function StrIterNext(S: TVmObj): TRef;
var
  It: TVmStrIter;
  Seq: TVmStr;
begin
  It := TVmStrIter(S);
  if It.Seq = nil then
    Exit(nil);
  Seq := TVmStr(Ob(It.Seq));
  if It.Index < Seq.Len then
  begin
    Result := NewStrOf(PyStr.CharAt(Seq.S, Integer(It.Index)));
    Inc(It.Index);
    Exit;
  end;
  It.Seq := nil;
  Result := nil;
end;

{ unicodeiter_len }
function StrIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStrIter;
  L: Int64;
begin
  It := TVmStrIter(S);
  L := 0;
  if It.Seq <> nil then
    L := TVmStr(Ob(It.Seq)).Len - It.Index;
  Result := VmCore.NewInt(L);
end;

{ unicodeiter_reduce }
function StrIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStrIter;
  M, F: TRef;
begin
  It := TVmStrIter(S);
  M := VmCore.ImportModule('builtins');
  F := VmCore.GetAttrS(Ob(M), 'iter');
  if It.Seq <> nil then
    Result := VmCore.Tuple3(Ob(F), Ob(VmCore.Tuple1(Ob(It.Seq))),
      Ob(VmCore.NewInt(It.Index)))
  else
    Result := VmCore.Tuple2(Ob(F), Ob(VmCore.EmptyStr));
end;

{ unicodeiter_setstate }
function StrIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStrIter;
  Idx, L: Int64;
begin
  It := TVmStrIter(S);
  Idx := ArgLongDirect(A.Arg(0));
  if It.Seq <> nil then
  begin
    L := TVmStr(Ob(It.Seq)).Len;
    if Idx < 0 then
      Idx := 0
    else if Idx > L then
      Idx := L;
    It.Index := Idx;
  end;
  Result := VmCore.None;
end;

{ ---- the constructor ---- }

{ unicode_subtype_new: a plain str, copied into an instance of T }
function StrSubtypeNew(T: TVmType; R: TRef): TRef;
var
  O: TVmStr;
begin
  Result := VmCore.Alloc(T);
  O := TVmStr(Ob(Result));
  O.S := TextOf(Ob(R));
end;

{ unicode_new }
function StrNew(T: TVmType; const A: TArgs): TRef;
var
  Args: TObjs;
  X: TVmObj;
  Enc, Err: string;
  HasEnc, HasErr: Boolean;
  R: TRef;
  Buf: TBufInfo;
  B: RawByteString;
begin
  Args := VmCore.ParseKw('str', A, ['object', 'encoding', 'errors'], 0);
  X := Args[0];
  HasEnc := Args[1] <> nil;
  HasErr := Args[2] <> nil;
  Enc := '';
  Err := '';
  if HasEnc then
  begin
    if not VmCore.IsStr(Args[1]) then
      raise VmCore.TypeErr('str() argument ''encoding'' must be str, not ' +
        Copy(Args[1].Typ.Name, 1, 50));
    Enc := TextOf(Args[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if HasErr then
  begin
    if not VmCore.IsStr(Args[2]) then
      raise VmCore.TypeErr('str() argument ''errors'' must be str, not ' +
        Copy(Args[2].Typ.Name, 1, 50));
    Err := TextOf(Args[2]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if X = nil then
    R := VmCore.NewStr('')
  else if not HasEnc and not HasErr then
    R := VmCore.Str(X)
  else
  begin
    { PyUnicode_FromEncodedObject; an absent name is the default }
    if not HasEnc then
      Enc := 'utf-8';
    if not HasErr then
      Err := 'strict';
    if VmCore.IsBytes(X) then
    begin
      B := TVmBytes(X).S;
      if B = '' then
        R := VmCore.NewStr('')
      else
        R := DecodeBytes(B, Enc, Err);
    end
    else if VmCore.IsStr(X) then
      raise VmCore.TypeErr('decoding str is not supported')
    else
    begin
      if not VmCore.GetBuffer(X, Buf) then
        raise VmCore.TypeErr('decoding to str: need a bytes-like object, ' +
          Copy(X.Typ.Name, 1, 80) + ' found');
      if Buf.Len = 0 then
        R := VmCore.NewStr('')
      else
      begin
        SetLength(B, Buf.Len);
        Move(Buf.P^, B[1], Buf.Len);
        R := DecodeBytes(B, Enc, Err);
      end;
    end;
  end;
  if T <> tyStr then
    R := StrSubtypeNew(T, R);
  Result := R;
end;

{ ---- the methods of str ---- }

{ str.encode }
function StrEncode(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  Enc, Err: string;
begin
  Args := VmCore.ParseKw('encode', A, ['encoding', 'errors'], 0);
  Enc := 'utf-8';
  Err := 'strict';
  if Args[0] <> nil then
  begin
    if not VmCore.IsStr(Args[0]) then
      raise VmCore.TypeErr('encode() argument ''encoding'' must be str, ' +
        'not ' + Copy(Args[0].Typ.Name, 1, 50));
    Enc := TextOf(Args[0]);
  end;
  if Args[1] <> nil then
  begin
    if not VmCore.IsStr(Args[1]) then
      raise VmCore.TypeErr('encode() argument ''errors'' must be str, ' +
        'not ' + Copy(Args[1].Typ.Name, 1, 50));
    Err := TextOf(Args[1]);
  end;
  Result := EncodeStr(S, Enc, Err);
end;

{ str.replace }
function StrReplace(S: TVmObj; const A: TArgs): TRef;
var
  Old, New: TVmObj;
  Count, L, L1, L2, N, NewSize: Int64;
  T: string;
begin
  Old := A.Arg(0);
  New := A.Arg(1);
  if not VmCore.IsStr(Old) then
    raise VmCore.TypeErr('replace() argument 1 must be str, not ' +
      Copy(Old.Typ.Name, 1, 50));
  if not VmCore.IsStr(New) then
    raise VmCore.TypeErr('replace() argument 2 must be str, not ' +
      Copy(New.Typ.Name, 1, 50));
  Count := -1;
  if A.N >= 3 then
    Count := ArgSsizeT(A.Arg(2));
  L := TVmStr(S).Len;
  L1 := TVmStr(Old).Len;
  L2 := TVmStr(New).Len;
  { the cases in which the C code returns the string unchanged }
  if (Count = 0) or (Old = New) or (L1 > L) or
    (KindOfStr(Old) > KindOfStr(S)) or ((L1 = 0) and (L2 = 0)) then
    Exit(Unchanged(S));
  if PyStr.Find(TextOf(S), TextOf(Old)) < 0 then
    Exit(Unchanged(S));
  { the size that replace checks }
  N := PyStr.Count(TextOf(S), TextOf(Old));
  if (Count >= 0) and (N > Count) then
    N := Count;
  if (N > 0) and (L2 > L1) and
    (N > (High(Int64) - L) div (L2 - L1)) then
    raise VmCore.OverflowErr('replace string is too long');
  NewSize := L + N * (L2 - L1);
  CheckBig(NewSize);
  if Count > High(Integer) then
    Count := High(Integer)
  else if Count < 0 then
    Count := -1;
  try
    T := PyStr.Replace(TextOf(S), TextOf(Old), TextOf(New), Integer(Count));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ str.split and str.rsplit }
function SplitWith(S: TVmObj; const A: TArgs; const Name: string;
  Right: Boolean): TRef;
var
  Args: TObjs;
  Sep: TVmObj;
  MaxSplit, L1, L2: Int64;
  MS: Integer;
  Pieces: TStringArray;
begin
  Args := VmCore.ParseKw(Name, A, ['sep', 'maxsplit'], 0);
  Sep := Args[0];
  MaxSplit := -1;
  if Args[1] <> nil then
    MaxSplit := ArgSsizeT(Args[1]);
  if Sep = nil then
    Sep := VmCore.NoneO;
  if Sep <> VmCore.NoneO then
  begin
    if not VmCore.IsStr(Sep) then
      raise VmCore.TypeErr('must be str or None, not ' +
        Copy(Sep.Typ.Name, 1, 100));
    L1 := TVmStr(S).Len;
    L2 := TVmStr(Sep).Len;
    if (L2 > L1) or (KindOfStr(Sep) > KindOfStr(S)) then
      Exit(List1(S));
    if TextOf(Sep) = '' then
      raise VmCore.ValueErr('empty separator');
  end;
  if MaxSplit > High(Integer) then
    MS := High(Integer)
  else if MaxSplit < 0 then
    MS := -1
  else
    MS := Integer(MaxSplit);
  try
    if Sep = VmCore.NoneO then
      if Right then
        Pieces := PyStr.RSplit(TextOf(S), MS)
      else
        Pieces := PyStr.Split(TextOf(S), MS)
    else
      if Right then
        Pieces := PyStr.RSplit(TextOf(S), TextOf(Sep), MS)
      else
        Pieces := PyStr.Split(TextOf(S), TextOf(Sep), MS);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := ListOfTexts(S, Pieces);
end;

function StrSplit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SplitWith(S, A, 'split', False);
end;

function StrRSplit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SplitWith(S, A, 'rsplit', True);
end;

{ str.join }
function StrJoin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := JoinStr(S, A.Arg(0));
end;

{ PyUnicode_Join }
function JoinStr(Sep, Items: TVmObj): TRef;
var
  Refs: TRefs;
  N, I: Integer;
  Item: TVmObj;
  Total, Add: Int64;
  Parts: TStringArray;
  SepText: string;
begin
  { PySequence_Fast(seq, "can only join an iterable") }
  Refs := VmCore.ToRefsMsg(Items, 'can only join an iterable');
  N := Length(Refs);
  if N = 0 then
    Exit(VmCore.NewStr(''));
  if (N = 1) and (Ob(Refs[0]).Typ = tyStr) then
    Exit(Refs[0]);
  SepText := '';
  if N > 1 then
  begin
    if not VmCore.IsStr(Sep) then
      raise VmCore.TypeErr('separator: expected str instance, ' +
        Copy(Sep.Typ.Name, 1, 80) + ' found');
    SepText := TextOf(Sep);
  end;
  SetLength(Parts, N);
  Total := 0;
  for I := 0 to N - 1 do
  begin
    Item := Ob(Refs[I]);
    if not VmCore.IsStr(Item) then
      raise VmCore.TypeErr(Format('sequence item %d: expected str instance, '
        + '%.80s found', [I, Copy(Item.Typ.Name, 1, 80)]));
    Parts[I] := TextOf(Item);
    Add := TVmStr(Item).Len;
    if I > 0 then
      Inc(Add, TVmStr(Sep).Len);
    if Add > High(Int64) - Total then
      raise VmCore.OverflowErr('join() result is too long for a Python ' +
        'string');
    Inc(Total, Add);
  end;
  CheckBig(Total);
  try
    Result := NewStrOf(PyStr.Join(SepText, Parts));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ the case methods, whose work is PyStr's }
function StrCapitalize(S: TVmObj; const A: TArgs): TRef;
begin
  if TVmStr(S).Len = 0 then
    Exit(Unchanged(S));
  Result := NewStrOf(PyStr.Capitalize(TextOf(S)));
end;

function StrCasefold(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewStrOf(PyStr.CaseFold(TextOf(S)));
end;

function StrTitle(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewStrOf(PyStr.Title(TextOf(S)));
end;

function StrLower(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewStrOf(PyStr.Lower(TextOf(S)));
end;

function StrUpper(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewStrOf(PyStr.Upper(TextOf(S)));
end;

function StrSwapcase(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewStrOf(PyStr.SwapCase(TextOf(S)));
end;

{ pad: left and right of S with the fill character }
function PadStr(S: TVmObj; Left, Right: Int64; const Fill: string): TRef;
var
  T: string;
begin
  if Left < 0 then
    Left := 0;
  if Right < 0 then
    Right := 0;
  if (Left = 0) and (Right = 0) then
    Exit(Unchanged(S));
  CheckBig(Left + TVmStr(S).Len + Right);
  try
    T := StringOfChar(Fill[1], 0);
    SetLength(T, 0);
    T := DupeString(Fill, Integer(Left)) + TextOf(S) +
      DupeString(Fill, Integer(Right));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ str.center, str.ljust, str.rjust }
function PadMethod(S: TVmObj; const A: TArgs; const Name: string;
  Side: Integer): TRef;
var
  Width: Int64;
  Fill: string;
  Marg, Left: Int64;
begin
  Width := ArgSsizeT(A.Arg(0));
  Fill := ' ';
  if A.N >= 2 then
    Fill := FillCharOf(A.Arg(1));
  if TVmStr(S).Len >= Width then
    Exit(Unchanged(S));
  Marg := Width - TVmStr(S).Len;
  case Side of
    0: { center }
      begin
        Left := Marg div 2 + (Marg and Width and 1);
        Exit(PadStr(S, Left, Marg - Left, Fill));
      end;
    1: { ljust }
      Exit(PadStr(S, 0, Marg, Fill));
  else { rjust }
    Exit(PadStr(S, Marg, 0, Fill));
  end;
end;

function StrCenter(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PadMethod(S, A, 'center', 0);
end;

function StrLjust(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PadMethod(S, A, 'ljust', 1);
end;

function StrRjust(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PadMethod(S, A, 'rjust', 2);
end;

{ str.zfill }
function StrZfill(S: TVmObj; const A: TArgs): TRef;
var
  Width, Fill: Int64;
  T, Body: string;
begin
  Width := ArgSsizeT(A.Arg(0));
  if TVmStr(S).Len >= Width then
    Exit(Unchanged(S));
  Fill := Width - TVmStr(S).Len;
  CheckBig(Width);
  Body := TextOf(S);
  try
    if (Body <> '') and (Body[1] in ['+', '-']) then
      T := Body[1] + DupeString('0', Integer(Fill)) + Copy(Body, 2,
        Length(Body))
    else
      T := DupeString('0', Integer(Fill)) + Body;
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ str.count, str.find, str.rfind, str.index, str.rindex }
function StrCount(S: TVmObj; const A: TArgs): TRef;
var
  Sub: TVmObj;
  Start, Stop: Int64;
begin
  ParseFindArgs('count', A, Sub, Start, Stop);
  NeedStr(Sub);
  Result := VmCore.NewInt(CountSlice(S, Sub, Start, Stop));
end;

function StrFind(S: TVmObj; const A: TArgs): TRef;
var
  Sub: TVmObj;
  Start, Stop: Int64;
begin
  ParseFindArgs('find', A, Sub, Start, Stop);
  NeedStr(Sub);
  Result := VmCore.NewInt(FindSlice(S, Sub, Start, Stop, 1));
end;

function StrRfind(S: TVmObj; const A: TArgs): TRef;
var
  Sub: TVmObj;
  Start, Stop: Int64;
begin
  ParseFindArgs('rfind', A, Sub, Start, Stop);
  NeedStr(Sub);
  Result := VmCore.NewInt(FindSlice(S, Sub, Start, Stop, -1));
end;

function StrIndex(S: TVmObj; const A: TArgs): TRef;
var
  Sub: TVmObj;
  Start, Stop, R: Int64;
begin
  ParseFindArgs('index', A, Sub, Start, Stop);
  NeedStr(Sub);
  R := FindSlice(S, Sub, Start, Stop, 1);
  if R < 0 then
    raise VmCore.ValueErr('substring not found');
  Result := VmCore.NewInt(R);
end;

function StrRindex(S: TVmObj; const A: TArgs): TRef;
var
  Sub: TVmObj;
  Start, Stop, R: Int64;
begin
  ParseFindArgs('rindex', A, Sub, Start, Stop);
  NeedStr(Sub);
  R := FindSlice(S, Sub, Start, Stop, -1);
  if R < 0 then
    raise VmCore.ValueErr('substring not found');
  Result := VmCore.NewInt(R);
end;

{ unicode_expandtabs_impl, with Int64 columns }
function ExpandTabsText(const S: string; TabSize: Integer): string;
var
  Cps: TIntArray;
  I: Integer;
  Col, Add: Int64;
begin
  Cps := PyStr.CodePoints(S);
  Result := '';
  Col := 0;
  for I := 0 to High(Cps) do
    if Cps[I] = 9 then
    begin
      if TabSize > 0 then
      begin
        Add := TabSize - (Col mod TabSize);
        Col := Col + Add;
        Result := Result + StringOfChar(' ', Integer(Add));
      end;
    end
    else
    begin
      Inc(Col);
      Result := Result + CpText(Cps[I]);
      if (Cps[I] = 10) or (Cps[I] = 13) then
        Col := 0;
    end;
end;

{ str.expandtabs }
function StrExpandtabs(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  TabSize: Integer;
  T: string;
begin
  Args := VmCore.ParseKw('expandtabs', A, ['tabsize'], 0);
  TabSize := 8;
  if Args[0] <> nil then
    TabSize := ArgCInt(Args[0]);
  if Pos(#9, TextOf(S)) = 0 then
    Exit(Unchanged(S));
  try
    T := ExpandTabsText(TextOf(S), TabSize);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := NewStrOf(T);
end;

{ str.partition and str.rpartition }
function PartitionWith(S: TVmObj; const A: TArgs; Right: Boolean): TRef;
var
  Sep: TVmObj;
  Before, Middle, After: string;
  L1, L2: Int64;
  Empty: TVmObj;
begin
  Sep := A.Arg(0);
  NeedStr(Sep);
  L1 := TVmStr(S).Len;
  L2 := TVmStr(Sep).Len;
  Empty := Ob(VmCore.EmptyStr);
  if (L2 > L1) or (KindOfStr(Sep) > KindOfStr(S)) then
    if Right then
      Exit(VmCore.Tuple3(Empty, Empty, S))
    else
      Exit(VmCore.Tuple3(S, Empty, Empty));
  if TextOf(Sep) = '' then
    raise VmCore.ValueErr('empty separator');
  if Right then
    PyStr.RPartition(TextOf(S), TextOf(Sep), Before, Middle, After)
  else
    PyStr.Partition(TextOf(S), TextOf(Sep), Before, Middle, After);
  if Middle = '' then
    if Right then
      Exit(VmCore.Tuple3(Empty, Empty, S))
    else
      Exit(VmCore.Tuple3(S, Empty, Empty));
  Result := VmCore.Tuple3(Ob(NewStrOf(Before)), Sep, Ob(NewStrOf(After)));
end;

function StrPartition(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PartitionWith(S, A, False);
end;

function StrRpartition(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PartitionWith(S, A, True);
end;

{ do_argstrip: str.strip, str.lstrip, str.rstrip; Side 0 left, 1 right,
  2 both }
function StripWith(S: TVmObj; const A: TArgs; Side: Integer): TRef;
var
  Chars: TVmObj;
  T, Name: string;
begin
  if A.N = 0 then
    Chars := VmCore.NoneO
  else
    Chars := A.Arg(0);
  case Side of
    0: Name := 'lstrip';
    1: Name := 'rstrip';
  else
    Name := 'strip';
  end;
  if Chars = VmCore.NoneO then
    case Side of
      0: T := PyStr.LStrip(TextOf(S));
      1: T := PyStr.RStrip(TextOf(S));
    else
      T := PyStr.Strip(TextOf(S));
    end
  else
  begin
    if not VmCore.IsStr(Chars) then
      raise VmCore.TypeErr(Name + ' arg must be None or str');
    case Side of
      0: T := PyStr.LStrip(TextOf(S), TextOf(Chars));
      1: T := PyStr.RStrip(TextOf(S), TextOf(Chars));
    else
      T := PyStr.Strip(TextOf(S), TextOf(Chars));
    end;
  end;
  if T = TextOf(S) then
    Exit(Unchanged(S));
  Result := NewStrOf(T);
end;

function StrLstrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StripWith(S, A, 0);
end;

function StrRstrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StripWith(S, A, 1);
end;

function StrStrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StripWith(S, A, 2);
end;

{ str.splitlines }
function StrSplitlines(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  Keep: Boolean;
  Pieces: TStringArray;
begin
  Args := VmCore.ParseKw('splitlines', A, ['keepends'], 0);
  Keep := False;
  if Args[0] <> nil then
    Keep := VmCore.Truth(Args[0]);
  try
    Pieces := PyStr.SplitLines(TextOf(S), Keep);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := ListOfTexts(S, Pieces);
end;

{ charmaptranslate_lookup: the value the table gives for the code point;
  nil when it has no entry (a LookupError), NoneO for a deletion }
function MapLookup(Table: TVmObj; Ch: Integer): TVmObj;
var
  Key, Val: TRef;
  O: TVmObj;
  I: TVmInt;
begin
  Key := VmCore.NewInt(Ch);
  if (Table is TVmDict) and (Table.Typ.S[mpSub] = nil) then
  begin
    { the dict part of VmSeq has not put the subscript slot of dict in
      yet; read the dict itself, which is what that slot will do. The
      value is borrowed from the dict, which the caller keeps alive. }
    O := TVmDict(Table).Get(Ob(Key));
    if O = nil then
      Exit(nil);
  end
  else
  begin
    try
      Val := VmCore.GetItem(Table, Ob(Key));
    except
      on E: EVmError do
      begin
        if not VmCore.ErrIs(E, VmCore.exLookupError) then
          raise;
        Exit(nil);
      end;
    end;
    O := Ob(Val);
  end;
  if O = VmCore.NoneO then
    Exit(O);
  if O is TVmInt then
  begin
    I := TVmInt(O);
    if I.IsBig or (I.V < 0) or (I.V > MaxCp) then
      raise VmCore.ValueErr('character mapping must be in range(0x110000)');
    Exit(O);
  end;
  if VmCore.IsStr(O) then
    Exit(O);
  raise VmCore.TypeErr('character mapping must return integer, None or str');
end;

{ _PyUnicode_TranslateCharmap with errors = "ignore", as str.translate
  calls it }
function StrTranslate(S: TVmObj; const A: TArgs): TRef;
var
  Table: TVmObj;
  Cps: TIntArray;
  N, I, Run: Integer;
  Out: string;
  Item, Item2: TVmObj;
begin
  Table := A.Arg(0);
  Cps := TVmStr(S).Cps;
  N := Length(Cps);
  if N = 0 then
    Exit(Unchanged(S));
  Out := '';
  I := 0;
  while I < N do
  begin
    Item := MapLookup(Table, Cps[I]);
    if Item = nil then
    begin
      { no entry: the character stays }
      Out := Out + CpText(Cps[I]);
      Inc(I);
      Continue;
    end;
    if Item = VmCore.NoneO then
    begin
      { a deletion: skip the run of deleted characters }
      Run := I + 1;
      while Run < N do
      begin
        Item2 := MapLookup(Table, Cps[Run]);
        if Item2 <> VmCore.NoneO then
          Break;
        Inc(Run);
      end;
      I := Run;
      Continue;
    end;
    if Item is TVmInt then
      Out := Out + CpText(Integer(TVmInt(Item).V))
    else
      Out := Out + TextOf(Item);
    Inc(I);
  end;
  Result := NewStrOf(Out);
end;

{ str.startswith and str.endswith }
function TailMethod(S: TVmObj; const A: TArgs; const Name: string;
  Direction: Integer): TRef;
var
  Sub, Item: TVmObj;
  Start, Stop: Int64;
  I: Integer;
  T: TVmTuple;
begin
  ParseFindArgs(Name, A, Sub, Start, Stop);
  if Sub is TVmTuple then
  begin
    T := TVmTuple(Sub);
    for I := 0 to T.Count - 1 do
    begin
      Item := T.Item(I);
      if not VmCore.IsStr(Item) then
        raise VmCore.TypeErr('tuple for ' + Name +
          ' must only contain str, not ' + Copy(Item.Typ.Name, 1, 100));
      if TailMatch(S, Item, Start, Stop, Direction) then
        Exit(VmCore.NewBool(True));
    end;
    Exit(VmCore.NewBool(False));
  end;
  if not VmCore.IsStr(Sub) then
    raise VmCore.TypeErr(Name + ' first arg must be str or a tuple of str, '
      + 'not ' + Copy(Sub.Typ.Name, 1, 100));
  Result := VmCore.NewBool(TailMatch(S, Sub, Start, Stop, Direction));
end;

function StrStartswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMethod(S, A, 'startswith', -1);
end;

function StrEndswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMethod(S, A, 'endswith', 1);
end;

{ str.removeprefix and str.removesuffix }
function StrRemoveprefix(S: TVmObj; const A: TArgs): TRef;
var
  Prefix: TVmObj;
begin
  Prefix := A.Arg(0);
  if not VmCore.IsStr(Prefix) then
    raise VmCore.TypeErr('removeprefix() argument must be str, not ' +
      Copy(Prefix.Typ.Name, 1, 50));
  if TailMatch(S, Prefix, 0, High(Int64), -1) then
    Exit(SubStr(S, TVmStr(Prefix).Len, TVmStr(S).Len));
  Result := Unchanged(S);
end;

function StrRemovesuffix(S: TVmObj; const A: TArgs): TRef;
var
  Suffix: TVmObj;
begin
  Suffix := A.Arg(0);
  if not VmCore.IsStr(Suffix) then
    raise VmCore.TypeErr('removesuffix() argument must be str, not ' +
      Copy(Suffix.Typ.Name, 1, 50));
  if TailMatch(S, Suffix, 0, High(Int64), 1) then
    Exit(SubStr(S, 0, TVmStr(S).Len - TVmStr(Suffix).Len));
  Result := Unchanged(S);
end;

{ the is* methods }
function StrIsascii(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(TVmStr(S).IsAscii);
end;

function StrIslower(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsLower(TextOf(S)));
end;

function StrIsupper(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsUpper(TextOf(S)));
end;

function StrIstitle(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsTitle(TextOf(S)));
end;

function StrIsspace(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsSpace(TextOf(S)));
end;

function StrIsdecimal(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsDecimal(TextOf(S)));
end;

function StrIsdigit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsDigit(TextOf(S)));
end;

function StrIsnumeric(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsNumeric(TextOf(S)));
end;

function StrIsalpha(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsAlpha(TextOf(S)));
end;

function StrIsalnum(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsAlnum(TextOf(S)));
end;

function StrIsidentifier(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StringX.PythonIsIdentifier(TextOf(S)));
end;

function StrIsprintable(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(PyStr.IsPrintable(TextOf(S)));
end;

{ str.__format__; a non-empty spec is the format part }
function StrFormat(S: TVmObj; const A: TArgs): TRef;
var
  Spec: TVmObj;
begin
  Spec := A.Arg(0);
  if not VmCore.IsStr(Spec) then
    raise VmCore.TypeErr('__format__() argument must be str, not ' +
      Copy(Spec.Typ.Name, 1, 50));
  if TVmStr(Spec).Len = 0 then
    Exit(VmCore.Str(S));
  Result := NewStrOf(FormatStrSpecOf(S, TextOf(Spec)));
end;

{ str.maketrans, a static method }
function StrMakeTrans(S: TVmObj; const A: TArgs): TRef;
var
  X, Y, Z, K, V: TVmObj;
  D: TVmDict;
  CpsX, CpsY, CpsZ: TIntArray;
  I, Pos: Integer;
  NewKey: TRef;
begin
  X := A.Arg(0);
  Y := nil;
  Z := nil;
  if A.N >= 2 then
  begin
    Y := A.Arg(1);
    if not VmCore.IsStr(Y) then
      raise VmCore.TypeErr('maketrans() argument 2 must be str, not ' +
        Copy(Y.Typ.Name, 1, 50));
  end;
  if A.N >= 3 then
  begin
    Z := A.Arg(2);
    if not VmCore.IsStr(Z) then
      raise VmCore.TypeErr('maketrans() argument 3 must be str, not ' +
        Copy(Z.Typ.Name, 1, 50));
  end;
  D := DictOf(VmCore.NewDict);
  if Y <> nil then
  begin
    if not VmCore.IsStr(X) then
      raise VmCore.TypeErr('first maketrans argument must be a string if ' +
        'there is a second argument');
    if TVmStr(X).Len <> TVmStr(Y).Len then
      raise VmCore.ValueErr('the first two maketrans arguments must have ' +
        'equal length');
    CpsX := TVmStr(X).Cps;
    CpsY := TVmStr(Y).Cps;
    for I := 0 to High(CpsX) do
      D.Put(Ob(VmCore.NewInt(CpsX[I])), Ob(VmCore.NewInt(CpsY[I])));
    if Z <> nil then
    begin
      CpsZ := TVmStr(Z).Cps;
      for I := 0 to High(CpsZ) do
        D.Put(Ob(VmCore.NewInt(CpsZ[I])), VmCore.NoneO);
    end;
  end
  else
  begin
    if X.Typ <> tyDict then
      raise VmCore.TypeErr('if you give only one argument to maketrans it ' +
        'must be a dict');
    Pos := 0;
    while TVmDict(X).Next(Pos, K, V) do
    begin
      if VmCore.IsStr(K) then
      begin
        if TVmStr(K).Len <> 1 then
          raise VmCore.ValueErr('string keys in translate table must be ' +
            'of length 1');
        NewKey := VmCore.NewInt(TVmStr(K).Cps[0]);
        D.Put(Ob(NewKey), V);
      end
      else if K is TVmInt then
        D.Put(K, V)
      else
        raise VmCore.TypeErr('keys in translate table must be strings or ' +
          'integers');
    end;
  end;
  Result := D;
end;

{ str.__sizeof__ }
function StrSizeof(S: TVmObj; const A: TArgs): TRef;
var
  L: Int64;
  Cps: TIntArray;
begin
  L := TVmStr(S).Len;
  if S.Typ <> tyStr then
  begin
    { a subclass is a legacy object with its own data }
    Result := VmCore.NewInt(64 + (L + 1) * KindOfStr(S));
    Exit;
  end;
  if TVmStr(S).IsAscii then
  begin
    Result := VmCore.NewInt(40 + L + 1);
    Exit;
  end;
  if L = 1 then
  begin
    Cps := TVmStr(S).Cps;
    if (Cps[0] >= $80) and (Cps[0] < $100) then
    begin
      { the static latin-1 singleton carries its UTF-8 in CPython }
      Result := VmCore.NewInt(61);
      Exit;
    end;
  end;
  Result := VmCore.NewInt(56 + (L + 1) * KindOfStr(S));
end;

{ str.__getnewargs__ }
function StrGetnewargs(S: TVmObj; const A: TArgs): TRef;
var
  C: TRef;
begin
  C := NewStrOf(TextOf(S));
  Result := VmCore.Tuple1(Ob(C));
end;

{ ---- the beginning ---- }

procedure InitStr;
var
  T: TVmType;
begin
  T := tyStr;
  T.S[sRepr] := @StrReprSlot;
  T.S[sStr] := @StrStrSlot;
  T.S[sHash] := @StrHashSlot;
  T.S[sRich] := @StrRich;
  T.S[sqLen] := @StrLenSlot;
  T.S[mpLen] := @StrLenSlot;
  T.S[sqItem] := @StrGetItem;
  T.S[mpSub] := @StrSubscript;
  T.S[sqContains] := @StrContains;
  T.S[sqConcat] := @StrConcat;
  T.S[sqRepeat] := @StrRepeat;
  T.S[nbMod] := @StrMod;
  T.S[sIter] := @StrIter;
  T.S[sNew] := @StrNew;
  VmCore.AddMethod(T, 'encode', @StrEncode, mkAny);
  VmCore.AddMethod(T, 'replace', @StrReplace, mkPos, 2, 3);
  VmCore.AddMethod(T, 'split', @StrSplit, mkAny);
  VmCore.AddMethod(T, 'rsplit', @StrRSplit, mkAny);
  VmCore.AddMethod(T, 'join', @StrJoin, mkOne);
  VmCore.AddMethod(T, 'capitalize', @StrCapitalize, mkNoArgs);
  VmCore.AddMethod(T, 'casefold', @StrCasefold, mkNoArgs);
  VmCore.AddMethod(T, 'title', @StrTitle, mkNoArgs);
  VmCore.AddMethod(T, 'center', @StrCenter, mkPos, 1, 2);
  VmCore.AddMethod(T, 'count', @StrCount, mkAny);
  VmCore.AddMethod(T, 'expandtabs', @StrExpandtabs, mkAny);
  VmCore.AddMethod(T, 'find', @StrFind, mkAny);
  VmCore.AddMethod(T, 'partition', @StrPartition, mkOne);
  VmCore.AddMethod(T, 'index', @StrIndex, mkAny);
  VmCore.AddMethod(T, 'ljust', @StrLjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'lower', @StrLower, mkNoArgs);
  VmCore.AddMethod(T, 'lstrip', @StrLstrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'rfind', @StrRfind, mkAny);
  VmCore.AddMethod(T, 'rindex', @StrRindex, mkAny);
  VmCore.AddMethod(T, 'rjust', @StrRjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'rstrip', @StrRstrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'rpartition', @StrRpartition, mkOne);
  VmCore.AddMethod(T, 'splitlines', @StrSplitlines, mkAny);
  VmCore.AddMethod(T, 'strip', @StrStrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'swapcase', @StrSwapcase, mkNoArgs);
  VmCore.AddMethod(T, 'translate', @StrTranslate, mkOne);
  VmCore.AddMethod(T, 'upper', @StrUpper, mkNoArgs);
  VmCore.AddMethod(T, 'startswith', @StrStartswith, mkAny);
  VmCore.AddMethod(T, 'endswith', @StrEndswith, mkAny);
  VmCore.AddMethod(T, 'removeprefix', @StrRemoveprefix, mkOne);
  VmCore.AddMethod(T, 'removesuffix', @StrRemovesuffix, mkOne);
  VmCore.AddMethod(T, 'isascii', @StrIsascii, mkNoArgs);
  VmCore.AddMethod(T, 'islower', @StrIslower, mkNoArgs);
  VmCore.AddMethod(T, 'isupper', @StrIsupper, mkNoArgs);
  VmCore.AddMethod(T, 'istitle', @StrIstitle, mkNoArgs);
  VmCore.AddMethod(T, 'isspace', @StrIsspace, mkNoArgs);
  VmCore.AddMethod(T, 'isdecimal', @StrIsdecimal, mkNoArgs);
  VmCore.AddMethod(T, 'isdigit', @StrIsdigit, mkNoArgs);
  VmCore.AddMethod(T, 'isnumeric', @StrIsnumeric, mkNoArgs);
  VmCore.AddMethod(T, 'isalpha', @StrIsalpha, mkNoArgs);
  VmCore.AddMethod(T, 'isalnum', @StrIsalnum, mkNoArgs);
  VmCore.AddMethod(T, 'isidentifier', @StrIsidentifier, mkNoArgs);
  VmCore.AddMethod(T, 'isprintable', @StrIsprintable, mkNoArgs);
  VmCore.AddMethod(T, 'zfill', @StrZfill, mkOne);
  VmCore.AddMethod(T, '__format__', @StrFormat, mkOne);
  VmCore.AddStatic(T, 'maketrans', @StrMakeTrans, mkPos, 1, 3);
  VmCore.AddMethod(T, '__sizeof__', @StrSizeof, mkNoArgs);
  VmCore.AddMethod(T, '__getnewargs__', @StrGetnewargs, mkNoArgs);
  T.Doc := 'str(object='''') -> str'#10 +
    'str(bytes_or_buffer[, encoding[, errors]]) -> str'#10#10 +
    'Create a new string object from the given object. If encoding or'#10 +
    'errors is specified, then the object must expose a data buffer'#10 +
    'that will be decoded using the given encoding and error handler.'#10 +
    'Otherwise, returns the result of object.__str__() (if defined)'#10 +
    'or repr(object).'#10 +
    'encoding defaults to sys.getdefaultencoding().'#10 +
    'errors defaults to ''strict''.';
  VmCore.ReadyType(T);
  { the iterators of a str }
  tyStrIter := VmCore.NewStatic('str_iterator', nil, TVmStrIter, []);
  T := tyStrIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StrIterNext;
  VmCore.AddMethod(T, '__length_hint__', @StrIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @StrIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @StrIterSetState, mkOne);
  VmCore.ReadyType(T);
  tyStrAsciiIter := VmCore.NewStatic('str_ascii_iterator', nil, TVmStrIter,
    []);
  T := tyStrAsciiIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StrIterNext;
  VmCore.AddMethod(T, '__length_hint__', @StrIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @StrIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @StrIterSetState, mkOne);
  VmCore.ReadyType(T);
end;

procedure InitBytes;
begin
  { the next part }
end;

procedure InitByteArray;
begin
  { the next part }
end;

procedure InitMemoryView;
begin
  { the next part }
end;

procedure InitText;
begin
  InitStr;
  InitBytes;
  InitByteArray;
  InitMemoryView;
  InitFormat;
end;

{ ---- the parts that are not written yet ---- }
{ the unreachable result assignments silence the compiler, as in VmSeq }

procedure TVmMemoryView.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmMemoryView.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

{ ---- the format part ---- }

{ the flags of PyOS_double_to_string, pystrtod.h }
const
  cDtsfAlt = 1;
  cDtsfAddDot0 = 2;
  cDtsfNoNeg0 = 4;
  { the locale kinds of formatter_unicode.c; the first two values are
    their characters, as the C enum has them }
  LT_NONE = 0;
  LT_DEFAULT = Ord(',');
  LT_UNDERSCORE = Ord('_');
  LT_UNDER_FOUR = 96;
  LT_CURRENT = 97;
  { the largest precision of PyOS_double_to_string: INT_MAX - 1024 }
  DtoStrPrecMax = High(Integer) - 1024;

{ ---- small helpers ---- }

{ Py_UNICODE_TODECIMAL: the decimal value of a code point, or -1 }
function CpDecimal(Cp: Integer): Integer;
begin
  if (Cp < 0) or ((Cp >= $D800) and (Cp <= $DFFF)) then
    Exit(-1);
  Result := UnicodeDataX.Decimal(CpText(Cp), -1);
end;

{ the text of Count code points of Cps from Start }
function CpRange(const Cps: TIntArray; Start, Count: Int64): string;
var
  Sub: TIntArray;
  I: Int64;
begin
  if Count <= 0 then
    Exit('');
  SetLength(Sub, Count);
  for I := 0 to Count - 1 do
    Sub[I] := Cps[Start + I];
  Result := PyStr.FromCodePoints(Sub);
end;

{ trailing zeros gone, but at least one digit stays }
function StripZeros(const D: string): string;
var
  I: Integer;
begin
  I := Length(D);
  while (I > 1) and (D[I] = '0') do
    Dec(I);
  Result := Copy(D, 1, I);
end;

{ the bits of a double }
function BitsOf(V: Double): UInt64;
begin
  Move(V, Result, SizeOf(Result));
end;

{ the sign bit, which sees -0.0 }
function SignBitOf(V: Double): Boolean;
begin
  Result := (BitsOf(V) shr 63) <> 0;
end;

function IsNanOf(V: Double): Boolean;
var
  B: UInt64;
begin
  B := BitsOf(V);
  Result := (((B shr 52) and $7FF) = $7FF) and
    ((B and $FFFFFFFFFFFFF) <> 0);
end;

function IsInfOf(V: Double): Boolean;
var
  B: UInt64;
begin
  B := BitsOf(V);
  Result := (((B shr 52) and $7FF) = $7FF) and
    ((B and $FFFFFFFFFFFFF) = 0);
end;

{ the %x of a code point, as C prints an unsigned int }
function HexOfCp(Cp: Integer): string;
begin
  Result := LowerCase(IntToHex(Cp and $FFFFFFFF, 1));
end;

function MaxI64(A, B: Int64): Int64;
begin
  if A > B then
    Result := A
  else
    Result := B;
end;

function MinI64(A, B: Int64): Int64;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

{ the exponent of PyOS_double_to_string: a sign and at least 2 digits }
function ExpText(E: Int64): string;
var
  A: Int64;
begin
  if E < 0 then
  begin
    Result := '-';
    A := -E;
  end
  else
  begin
    Result := '+';
    A := E;
  end;
  if A < 10 then
    Result := Result + '0';
  Result := Result + IntToStr(A);
end;

{ ---- the digits of a double, as _Py_dg_dtoa gives them ---- }

{ round(A * 10^Scale) half-even, exactly, as a decimal text; A is
  positive and finite, Scale is between -308 and 1100 }
function RoundScaledText(A: Double; Scale: Int64): string;
var
  B, Mant: UInt64;
  E2: Integer;
  Num, Den, Q, R, TwoR, Q2, R2: TBigNum;
  Cmp: Integer;
begin
  { A = Mant * 2^E2 }
  B := BitsOf(A);
  if ((B shr 52) and $7FF) = 0 then
  begin
    Mant := B and $FFFFFFFFFFFFF;
    E2 := -1074;
  end
  else
  begin
    Mant := (B and $FFFFFFFFFFFFF) or (UInt64(1) shl 52);
    E2 := Integer((B shr 52) and $7FF) - 1075;
  end;
  Num := BigNum.BigFromUInt64(Mant);
  Den := BigNum.BigFromInt64(1);
  if E2 >= 0 then
    Num := BigNum.BigShl(Num, UInt32(E2))
  else
    Den := BigNum.BigShl(Den, UInt32(-E2));
  if Scale >= 0 then
    Num := BigNum.BigMul(Num,
      BigNum.BigPow(BigNum.BigFromInt64(10), UInt64(Scale)))
  else
    Den := BigNum.BigMul(Den,
      BigNum.BigPow(BigNum.BigFromInt64(10), UInt64(-Scale)));
  BigNum.BigFloorDivMod(Num, Den, Q, R);
  TwoR := BigNum.BigAdd(R, R);
  Cmp := BigNum.BigCompare(TwoR, Den);
  if Cmp > 0 then
    Q := BigNum.BigAdd(Q, BigNum.BigFromInt64(1))
  else if Cmp = 0 then
  begin
    { a tie goes to the even digit }
    BigNum.BigFloorDivMod(Q, BigNum.BigFromInt64(2), Q2, R2);
    if not BigNum.BigIsZero(R2) then
      Q := BigNum.BigAdd(Q, BigNum.BigFromInt64(1));
  end;
  Result := BigNum.BigToString(Q);
end;

{ -1/0/1: A compared with 10^P, exactly; A is positive and finite }
function ComparePow10(A: Double; P: Int64): Integer;
var
  B, Mant: UInt64;
  E2: Integer;
  NumA, DenA, NumP, DenP, L, R: TBigNum;
  PP: Int64;
begin
  { outside the range of a double the answer is clear }
  if P >= 309 then
    Exit(-1);
  if P <= -324 then
    Exit(1);
  B := BitsOf(A);
  if ((B shr 52) and $7FF) = 0 then
  begin
    Mant := B and $FFFFFFFFFFFFF;
    E2 := -1074;
  end
  else
  begin
    Mant := (B and $FFFFFFFFFFFFF) or (UInt64(1) shl 52);
    E2 := Integer((B shr 52) and $7FF) - 1075;
  end;
  NumA := BigNum.BigFromUInt64(Mant);
  DenA := BigNum.BigFromInt64(1);
  if E2 >= 0 then
    NumA := BigNum.BigShl(NumA, UInt32(E2))
  else
    DenA := BigNum.BigShl(DenA, UInt32(-E2));
  NumP := BigNum.BigFromInt64(1);
  DenP := BigNum.BigFromInt64(1);
  if P >= 0 then
  begin
    NumP := BigNum.BigMul(NumP,
      BigNum.BigPow(BigNum.BigFromInt64(5), UInt64(P)));
    NumP := BigNum.BigShl(NumP, UInt32(P));
  end
  else
  begin
    PP := -P;
    DenP := BigNum.BigMul(DenP,
      BigNum.BigPow(BigNum.BigFromInt64(5), UInt64(PP)));
    DenP := BigNum.BigShl(DenP, UInt32(PP));
  end;
  L := BigNum.BigMul(NumA, DenP);
  R := BigNum.BigMul(NumP, DenA);
  Result := BigNum.BigCompare(L, R);
end;

{ floor(log10(A)), exactly; A is positive and finite }
function FloorLog10(A: Double): Int64;
var
  M: Double;
  E, T, Q: Integer;
begin
  MathX.Frexp(A, M, E);
  { log10(2) is about 1233/4096; the loops correct the estimate }
  T := E * 1233;
  Q := T div 4096;
  if (T < 0) and ((T mod 4096) <> 0) then
    Dec(Q);
  Result := Q - 1;
  while ComparePow10(A, Result + 1) >= 0 do
    Inc(Result);
  while ComparePow10(A, Result) < 0 do
    Dec(Result);
end;

{ the N significant digits of A, rounded half-even, trailing zeros
  suppressed; DecPt is so that A = 0.Digits * 10^DecPt; A is positive
  and finite, N >= 1 }
procedure SignifDigits(A: Double; N: Int64; out Digits: string;
  out DecPt: Int64);
var
  E10, Scale: Int64;
  D: string;
begin
  E10 := FloorLog10(A);
  DecPt := E10 + 1;
  Scale := N - 1 - E10;
  if Scale > 1100 then
  begin
    { A * 10^Scale is an exact integer; its significant digits are
      those of A * 10^1100, the decimal expansion of a double ending
      within 1074 places }
    D := RoundScaledText(A, 1100);
    Digits := StripZeros(D);
    Exit;
  end;
  D := RoundScaledText(A, Scale);
  if Int64(Length(D)) > N then
  begin
    { rounded up to a power of ten }
    DecPt := DecPt + 1;
    Digits := '1';
    Exit;
  end;
  Digits := StripZeros(D);
end;

{ the N digits of A past the decimal point, rounded half-even,
  trailing zeros suppressed; DecPt is so that A = 0.Digits * 10^DecPt;
  A is positive and finite, N >= 0 }
procedure PastPointDigits(A: Double; N: Int64; out Digits: string;
  out DecPt: Int64);
var
  D: string;
begin
  if N > 1100 then
  begin
    { A * 10^N is an exact integer }
    D := RoundScaledText(A, 1100);
    DecPt := Length(D) - 1100;
    Digits := StripZeros(D);
    Exit;
  end;
  D := RoundScaledText(A, N);
  if D = '0' then
  begin
    { rounded to zero; any DecPt in [1-N, 0] gives the same text }
    Digits := '0';
    DecPt := 1 - N;
    Exit;
  end;
  DecPt := Length(D) - N;
  Digits := StripZeros(D);
end;

{ the shortest digits of V, as dtoa mode 0 gives them, parsed out of
  Json.PythonFloatRepr, which is PyOS_double_to_string with 'r' and
  Py_DTSF_ADD_DOT_0; V is finite and not zero }
procedure ReprDigits(V: Double; out Neg: Boolean; out Digits: string;
  out DecPt: Int64);
var
  R, Mant: string;
  P, I, E, Sg: Int64;
begin
  R := Json.PythonFloatRepr(V);
  Neg := False;
  if (R <> '') and (R[1] = '-') then
  begin
    Neg := True;
    R := Copy(R, 2, Length(R));
  end;
  P := Pos('e', R);
  if P > 0 then
  begin
    { the exponent form: the point stands after the first digit }
    Mant := Copy(R, 1, P - 1);
    I := P + 1;
    Sg := 1;
    if R[I] = '+' then
      Inc(I)
    else if R[I] = '-' then
    begin
      Sg := -1;
      Inc(I);
    end;
    E := 0;
    while I <= Length(R) do
    begin
      E := E * 10 + (Ord(R[I]) - Ord('0'));
      Inc(I);
    end;
    DecPt := Sg * E + 1;
  end
  else
  begin
    P := Pos('.', R);
    Mant := R;
    DecPt := P - 1;
  end;
  Digits := '';
  for I := 1 to Length(Mant) do
    if Mant[I] <> '.' then
      Digits := Digits + Mant[I];
  Digits := StripZeros(Digits);
end;

{ PyOS_double_to_string: the text of V with the format code Code and
  the precision Prec; Flags are cDtsfAlt, cDtsfAddDot0, cDtsfNoNeg0 }
function DoubleToStr(V: Double; Code: Char; Prec: Int64;
  Flags: Integer): string;
var
  Neg, UseExp, Alt, AddDot0, Upper: Boolean;
  Digits, S: string;
  DecPt, L, VStart, VEnd, Exp, P: Int64;
  Mode: Integer;
begin
  if (Prec > DtoStrPrecMax) or (Prec < -DtoStrPrecMax) then
    raise VmCore.ValueErr('precision too big');
  Upper := Code in ['E', 'F', 'G'];
  Alt := (Flags and cDtsfAlt) <> 0;
  AddDot0 := (Flags and cDtsfAddDot0) <> 0;
  { infinity and NaN have no digits; the sign of a NaN is ignored }
  if IsNanOf(V) or IsInfOf(V) then
  begin
    if IsNanOf(V) then
      Result := 'nan'
    else if SignBitOf(V) then
      Result := '-inf'
    else
      Result := 'inf';
    if Upper then
      Result := UpperCase(Result);
    Exit;
  end;
  Neg := SignBitOf(V);
  P := Prec;
  case Code of
    'e', 'E':
      begin
        Mode := 2;
        P := Prec + 1;
      end;
    'f', 'F':
      Mode := 3;
    'g', 'G':
      begin
        Mode := 2;
        if P = 0 then
          P := 1;
      end;
    'r':
      begin
        Mode := 0;
        if Prec <> 0 then
          raise VmCore.SystemErr('bad argument to internal function');
      end;
  else
    raise VmCore.SystemErr('bad argument to internal function');
  end;
  if V = 0.0 then
  begin
    Digits := '0';
    DecPt := 1;
  end
  else
    case Mode of
      0:
        ReprDigits(V, Neg, Digits, DecPt);
      2:
        SignifDigits(Abs(V), P, Digits, DecPt);
    else
      PastPointDigits(Abs(V), P, Digits, DecPt);
    end;
  if ((Flags and cDtsfNoNeg0) <> 0) and Neg and (Digits = '0') then
    Neg := False;
  { the assembly of format_float_short }
  L := Length(Digits);
  UseExp := False;
  VEnd := L;
  case Code of
    'e', 'E':
      begin
        UseExp := True;
        VEnd := P;
      end;
    'f', 'F':
      VEnd := DecPt + P;
    'g', 'G':
      begin
        if AddDot0 then
        begin
          if (DecPt <= -4) or (DecPt > P - 1) then
            UseExp := True;
        end
        else if (DecPt <= -4) or (DecPt > P) then
          UseExp := True;
        if Alt then
          VEnd := P;
      end;
    'r':
      if (DecPt <= -4) or (DecPt > 16) then
        UseExp := True;
  end;
  Exp := 0;
  if UseExp then
  begin
    Exp := DecPt - 1;
    DecPt := 1;
  end;
  if DecPt <= 0 then
    VStart := DecPt - 1
  else
    VStart := 0;
  if (not UseExp) and AddDot0 then
  begin
    if VEnd < DecPt + 1 then
      VEnd := DecPt + 1;
  end
  else if VEnd < DecPt then
    VEnd := DecPt;
  S := '';
  if Neg then
    S := '-';
  if DecPt <= 0 then
    S := S + RepeatText('0', DecPt - VStart) + '.' +
      RepeatText('0', -DecPt)
  else
    S := S + RepeatText('0', -VStart);
  if (DecPt > 0) and (DecPt <= L) then
    S := S + Copy(Digits, 1, Integer(DecPt)) + '.' +
      Copy(Digits, Integer(DecPt) + 1, Integer(L - DecPt))
  else
    S := S + Digits;
  if L < DecPt then
    S := S + RepeatText('0', DecPt - L) + '.' +
      RepeatText('0', VEnd - DecPt)
  else
    S := S + RepeatText('0', VEnd - L);
  if (S <> '') and (S[Length(S)] = '.') and not Alt then
    SetLength(S, Length(S) - 1);
  if UseExp then
  begin
    if Upper then
      S := S + 'E'
    else
      S := S + 'e';
    S := S + ExpText(Exp);
  end;
  Result := S;
end;

{ ---- the format specifier of formatter_unicode.c ---- }

type
  { InternalFormatSpec }
  TFmtSpec = record
    FillCp: Integer;
    Align: Integer;
    Alternate: Boolean;
    NoNeg0: Boolean;
    Sign: Integer;
    Width: Int64;
    Thousands: Integer;
    Precision: Int64;
    Typ: Integer;
  end;

function IsAlignToken(C: Integer): Boolean;
begin
  Result := (C = Ord('<')) or (C = Ord('>')) or (C = Ord('=')) or
    (C = Ord('^'));
end;

function IsSignElement(C: Integer): Boolean;
begin
  Result := (C = Ord(' ')) or (C = Ord('+')) or (C = Ord('-'));
end;

{ unknown_presentation_type }
procedure UnknownPresentationType(Typ: Integer; const TypeName: string);
var
  Name: string;
begin
  Name := Copy(TypeName, 1, 200);
  if (Typ > 32) and (Typ < 128) then
    raise VmCore.ValueErr('Unknown format code ''' + CpText(Typ) +
      ''' for object of type ''' + Name + '''')
  else
    raise VmCore.ValueErr('Unknown format code ''\x' + HexOfCp(Typ) +
      ''' for object of type ''' + Name + '''');
end;

{ invalid_thousands_separator_type }
procedure InvalidThousandsType(Sep, Typ: Integer);
begin
  if (Typ > 32) and (Typ < 128) then
    raise VmCore.ValueErr('Cannot specify ''' + CpText(Sep) +
      ''' with ''' + CpText(Typ) + '''.')
  else
    raise VmCore.ValueErr('Cannot specify ''' + CpText(Sep) +
      ''' with ''\x' + HexOfCp(Typ) + '''.');
end;

{ get_integer of formatter_unicode.c: the decimal digits at Pos, which
  it advances; returns how many it consumed }
function GetSpecInteger(const Cps: TIntArray; var Pos: Int64;
  EndPos: Int64; out Value: Int64): Int64;
var
  Acc, Digit: Int64;
begin
  Acc := 0;
  Result := 0;
  while Pos < EndPos do
  begin
    Digit := CpDecimal(Cps[Pos]);
    if Digit < 0 then
      Break;
    if Acc > (High(Int64) - Digit) div 10 then
      raise VmCore.ValueErr('Too many decimal digits in format string');
    Acc := Acc * 10 + Digit;
    Inc(Pos);
    Inc(Result);
  end;
  Value := Acc;
end;

{ parse_internal_render_format_spec }
procedure ParseFmtSpec(const Spec: string; DefaultTyp, DefaultAlign: Integer;
  const TypeName: string; out Fmt: TFmtSpec);
var
  Cps: TIntArray;
  Pos, EndPos, Consumed: Int64;
  AlignSpecified, FillSpecified: Boolean;
begin
  Cps := PyStr.CodePoints(Spec);
  EndPos := Length(Cps);
  Pos := 0;
  AlignSpecified := False;
  FillSpecified := False;
  Fmt.FillCp := Ord(' ');
  Fmt.Align := DefaultAlign;
  Fmt.Alternate := False;
  Fmt.NoNeg0 := False;
  Fmt.Sign := 0;
  Fmt.Width := -1;
  Fmt.Thousands := LT_NONE;
  Fmt.Precision := -1;
  Fmt.Typ := DefaultTyp;
  { the fill character and the alignment }
  if (EndPos - Pos >= 2) and IsAlignToken(Cps[Pos + 1]) then
  begin
    Fmt.Align := Cps[Pos + 1];
    Fmt.FillCp := Cps[Pos];
    FillSpecified := True;
    AlignSpecified := True;
    Inc(Pos, 2);
  end
  else if (EndPos - Pos >= 1) and IsAlignToken(Cps[Pos]) then
  begin
    Fmt.Align := Cps[Pos];
    AlignSpecified := True;
    Inc(Pos);
  end;
  { the sign }
  if (EndPos - Pos >= 1) and IsSignElement(Cps[Pos]) then
  begin
    Fmt.Sign := Cps[Pos];
    Inc(Pos);
  end;
  { z }
  if (EndPos - Pos >= 1) and (Cps[Pos] = Ord('z')) then
  begin
    Fmt.NoNeg0 := True;
    Inc(Pos);
  end;
  { # }
  if (EndPos - Pos >= 1) and (Cps[Pos] = Ord('#')) then
  begin
    Fmt.Alternate := True;
    Inc(Pos);
  end;
  { the 0 of 0-padding }
  if (not FillSpecified) and (EndPos - Pos >= 1) and
    (Cps[Pos] = Ord('0')) then
  begin
    Fmt.FillCp := Ord('0');
    if (not AlignSpecified) and (DefaultAlign = Ord('>')) then
      Fmt.Align := Ord('=');
    Inc(Pos);
  end;
  { the width }
  Consumed := GetSpecInteger(Cps, Pos, EndPos, Fmt.Width);
  if Consumed = 0 then
    Fmt.Width := -1;
  { the thousands separators }
  if (EndPos - Pos > 0) and (Cps[Pos] = Ord(',')) then
  begin
    Fmt.Thousands := LT_DEFAULT;
    Inc(Pos);
  end;
  if (EndPos - Pos > 0) and (Cps[Pos] = Ord('_')) then
  begin
    if Fmt.Thousands <> LT_NONE then
      raise VmCore.ValueErr('Cannot specify both '','' and ''_''.');
    Fmt.Thousands := LT_UNDERSCORE;
    Inc(Pos);
  end;
  if (EndPos - Pos > 0) and (Cps[Pos] = Ord(',')) then
    if Fmt.Thousands = LT_UNDERSCORE then
      raise VmCore.ValueErr('Cannot specify both '','' and ''_''.');
  { the precision }
  if (EndPos - Pos > 0) and (Cps[Pos] = Ord('.')) then
  begin
    Inc(Pos);
    Consumed := GetSpecInteger(Cps, Pos, EndPos, Fmt.Precision);
    if Consumed = 0 then
      raise VmCore.ValueErr('Format specifier missing precision');
  end;
  { the type }
  if EndPos - Pos > 1 then
    raise VmCore.ValueErr('Invalid format specifier ''' + Spec +
      ''' for object of type ''' + Copy(TypeName, 1, 200) + '''');
  if EndPos - Pos = 1 then
  begin
    Fmt.Typ := Cps[Pos];
    Inc(Pos);
  end;
  { what the thousands separator may stand with }
  if Fmt.Thousands <> LT_NONE then
    case Fmt.Typ of
      Ord('d'), Ord('e'), Ord('f'), Ord('g'), Ord('E'), Ord('G'),
        Ord('%'), Ord('F'), 0:
        { these are allowed, see PEP 378 }
        ;
      Ord('b'), Ord('o'), Ord('x'), Ord('X'):
        if Fmt.Thousands = LT_UNDERSCORE then
          { every four digits, not every three, in bin/oct/hex }
          Fmt.Thousands := LT_UNDER_FOUR
        else
          InvalidThousandsType(Fmt.Thousands, Fmt.Typ);
    else
      InvalidThousandsType(Fmt.Thousands, Fmt.Typ);
    end;
end;

{ ---- the locale and the grouping of numbers ---- }

type
  { LocaleInfo }
  TLocaleInfo = record
    DecimalPoint: string;
    ThousandsSep: string;
    { the grouping bytes: #0 repeats the previous, #127 stops }
    Grouping: string;
  end;

{ get_locale_info; the current locale is the C locale, which CPython
  keeps unless a program calls locale.setlocale }
procedure GetLocaleInfo(Kind: Integer; out Loc: TLocaleInfo);
begin
  case Kind of
    LT_DEFAULT:
      begin
        Loc.DecimalPoint := '.';
        Loc.ThousandsSep := ',';
        Loc.Grouping := Chr(3) + Chr(0);
      end;
    LT_UNDERSCORE:
      begin
        Loc.DecimalPoint := '.';
        Loc.ThousandsSep := '_';
        Loc.Grouping := Chr(3) + Chr(0);
      end;
    LT_UNDER_FOUR:
      begin
        Loc.DecimalPoint := '.';
        Loc.ThousandsSep := '_';
        Loc.Grouping := Chr(4) + Chr(0);
      end;
    LT_CURRENT:
      begin
        Loc.DecimalPoint := '.';
        Loc.ThousandsSep := '';
        Loc.Grouping := Chr(0);
      end;
  else
    begin
      Loc.DecimalPoint := '.';
      Loc.ThousandsSep := '';
      Loc.Grouping := Chr(127);
    end;
  end;
end;

{ GroupGenerator of localeutil.h }
type
  TGroupGen = record
    Grp: string;
    Prev: Integer;
    I: Integer;
  end;

procedure GroupGenInit(var G: TGroupGen; const Grp: string);
begin
  G.Grp := Grp;
  G.Prev := 0;
  G.I := 1;
end;

{ the next grouping width, or 0 at the end }
function GroupGenNext(var G: TGroupGen): Int64;
var
  C: Integer;
begin
  C := Ord(G.Grp[G.I]);
  if C = 0 then
    Result := G.Prev
  else if C = 127 then
    Result := 0
  else
  begin
    G.Prev := C;
    Inc(G.I);
    Result := C;
  end;
end;

{ the number of characters the grouped digits take }
function GroupCount(NDigits, MinWidth: Int64;
  const Loc: TLocaleInfo): Int64;
var
  G: TGroupGen;
  Remaining, MinW, Len, NZeros, NChars, SepLen: Int64;
  UseSep, Broken: Boolean;
begin
  MinW := MinWidth;
  if MinW < 0 then
    MinW := 0;
  SepLen := Length(Loc.ThousandsSep);
  Remaining := NDigits;
  UseSep := False;
  Broken := False;
  Result := 0;
  GroupGenInit(G, Loc.Grouping);
  Len := GroupGenNext(G);
  while Len > 0 do
  begin
    Len := MinI64(Len, MaxI64(MaxI64(Remaining, MinW), 1));
    NZeros := MaxI64(0, Len - Remaining);
    NChars := MaxI64(0, MinI64(Remaining, Len));
    if UseSep then
      Result := Result + SepLen;
    Result := Result + NZeros + NChars;
    UseSep := True;
    Remaining := Remaining - NChars;
    MinW := MinW - Len;
    if (Remaining <= 0) and (MinW <= 0) then
    begin
      Broken := True;
      Break;
    end;
    MinW := MinW - SepLen;
    Len := GroupGenNext(G);
  end;
  if not Broken then
  begin
    Len := MaxI64(MaxI64(Remaining, MinW), 1);
    NZeros := MaxI64(0, Len - Remaining);
    NChars := MaxI64(0, MinI64(Remaining, Len));
    if UseSep then
      Result := Result + SepLen;
    Result := Result + NZeros + NChars;
  end;
end;

{ the digits with the grouping characters inserted }
function GroupText(const Digits: string; NDigits, MinWidth: Int64;
  const Loc: TLocaleInfo): string;
var
  G: TGroupGen;
  Remaining, MinW, Len, NZeros, NChars, SepLen, Pos: Int64;
  UseSep, Broken: Boolean;
  Parts: array of string;
  NParts, I: Integer;
  Piece: string;
begin
  MinW := MinWidth;
  if MinW < 0 then
    MinW := 0;
  SepLen := Length(Loc.ThousandsSep);
  Remaining := NDigits;
  Pos := NDigits;
  UseSep := False;
  Broken := False;
  NParts := 0;
  Parts := nil;
  GroupGenInit(G, Loc.Grouping);
  Len := GroupGenNext(G);
  while Len > 0 do
  begin
    Len := MinI64(Len, MaxI64(MaxI64(Remaining, MinW), 1));
    NZeros := MaxI64(0, Len - Remaining);
    NChars := MaxI64(0, MinI64(Remaining, Len));
    Piece := RepeatText('0', NZeros) +
      Copy(Digits, Integer(Pos - NChars + 1), Integer(NChars));
    if UseSep then
      Piece := Piece + Loc.ThousandsSep;
    SetLength(Parts, NParts + 1);
    Parts[NParts] := Piece;
    Inc(NParts);
    UseSep := True;
    Remaining := Remaining - NChars;
    Pos := Pos - NChars;
    MinW := MinW - Len;
    if (Remaining <= 0) and (MinW <= 0) then
    begin
      Broken := True;
      Break;
    end;
    MinW := MinW - SepLen;
    Len := GroupGenNext(G);
  end;
  if not Broken then
  begin
    Len := MaxI64(MaxI64(Remaining, MinW), 1);
    NZeros := MaxI64(0, Len - Remaining);
    NChars := MaxI64(0, MinI64(Remaining, Len));
    Piece := RepeatText('0', NZeros) +
      Copy(Digits, Integer(Pos - NChars + 1), Integer(NChars));
    if UseSep then
      Piece := Piece + Loc.ThousandsSep;
    SetLength(Parts, NParts + 1);
    Parts[NParts] := Piece;
    Inc(NParts);
  end;
  Result := '';
  for I := NParts - 1 downto 0 do
    Result := Result + Parts[I];
end;

{ ---- the widths of a number ---- }

type
  { NumberFieldWidths }
  TNumWidths = record
    NLPadding, NPrefix, NSPadding, NRPadding: Int64;
    Sign: Integer;
    NSign: Int64;
    NGrouped, NDecimal, NRemainder: Int64;
    NDigits, NMinWidth: Int64;
  end;

{ calc_number_widths; returns the total width }
function CalcNumberWidths(NPrefix: Int64; SignCp: Integer;
  NStart, NEnd, NRemainder: Int64; HasDecimal: Boolean;
  const Loc: TLocaleInfo; const Fmt: TFmtSpec;
  out W: TNumWidths): Int64;
var
  NNonDigit, NPadding: Int64;
begin
  W.NDigits := NEnd - NStart - NRemainder;
  if HasDecimal then
    Dec(W.NDigits);
  W.NLPadding := 0;
  W.NPrefix := NPrefix;
  if HasDecimal then
    W.NDecimal := Length(Loc.DecimalPoint)
  else
    W.NDecimal := 0;
  W.NRemainder := NRemainder;
  W.NSPadding := 0;
  W.NRPadding := 0;
  W.Sign := 0;
  W.NSign := 0;
  case Fmt.Sign of
    Ord('+'):
      begin
        W.NSign := 1;
        if SignCp = Ord('-') then
          W.Sign := Ord('-')
        else
          W.Sign := Ord('+');
      end;
    Ord(' '):
      begin
        W.NSign := 1;
        if SignCp = Ord('-') then
          W.Sign := Ord('-')
        else
          W.Sign := Ord(' ');
      end;
  else
    if SignCp = Ord('-') then
    begin
      W.NSign := 1;
      W.Sign := Ord('-');
    end;
  end;
  NNonDigit := W.NSign + W.NPrefix + W.NDecimal + W.NRemainder;
  if (Fmt.FillCp = Ord('0')) and (Fmt.Align = Ord('=')) then
    W.NMinWidth := Fmt.Width - NNonDigit
  else
    W.NMinWidth := 0;
  if W.NDigits = 0 then
    W.NGrouped := 0
  else
    W.NGrouped := GroupCount(W.NDigits, W.NMinWidth, Loc);
  NPadding := Fmt.Width - (NNonDigit + W.NGrouped);
  if NPadding > 0 then
    case Fmt.Align of
      Ord('<'):
        W.NRPadding := NPadding;
      Ord('^'):
        begin
          W.NLPadding := NPadding div 2;
          W.NRPadding := NPadding - W.NLPadding;
        end;
      Ord('='):
        W.NSPadding := NPadding;
      Ord('>'):
        W.NLPadding := NPadding;
    end;
  Result := W.NLPadding + W.NSign + W.NPrefix + W.NSPadding +
    W.NGrouped + W.NDecimal + W.NRemainder + W.NRPadding;
end;

{ calc_padding }
procedure CalcPadding(NChars, Width: Int64; Align: Integer;
  out LPad, RPad, Total: Int64);
begin
  if Width >= 0 then
  begin
    if NChars > Width then
      Total := NChars
    else
      Total := Width;
  end
  else
    Total := NChars;
  case Align of
    Ord('>'):
      LPad := Total - NChars;
    Ord('^'):
      LPad := (Total - NChars) div 2;
  else
    LPad := 0;
  end;
  RPad := Total - NChars - LPad;
end;

{ fill_number: the composed text of a number }
function FillNumber(const W: TNumWidths; const Digits: string;
  DPos: Int64; const Prefix: string; PPos: Int64; const Fill: string;
  const Loc: TLocaleInfo; ToUpper, HasDecimal: Boolean): string;
var
  Out, Piece, Grouped: string;
  RemStart: Int64;
begin
  Out := '';
  if W.NLPadding > 0 then
    Out := RepeatText(Fill, W.NLPadding);
  if W.NSign = 1 then
    Out := Out + CpText(W.Sign);
  if W.NPrefix > 0 then
  begin
    Piece := Copy(Prefix, Integer(PPos) + 1, Integer(W.NPrefix));
    if ToUpper then
      Piece := UpperCase(Piece);
    Out := Out + Piece;
  end;
  if W.NSPadding > 0 then
    Out := Out + RepeatText(Fill, W.NSPadding);
  if W.NDigits <> 0 then
  begin
    Grouped := GroupText(Copy(Digits, Integer(DPos) + 1,
      Integer(W.NDigits)), W.NDigits, W.NMinWidth, Loc);
    if ToUpper then
      Grouped := UpperCase(Grouped);
    Out := Out + Grouped;
  end;
  if W.NDecimal > 0 then
    Out := Out + Loc.DecimalPoint;
  if W.NRemainder > 0 then
  begin
    RemStart := DPos + W.NDigits;
    if HasDecimal then
      Inc(RemStart);
    Out := Out + PyStr.Slice(Digits, Integer(RemStart),
      Integer(RemStart + W.NRemainder));
  end;
  if W.NRPadding > 0 then
    Out := Out + RepeatText(Fill, W.NRPadding);
  Result := Out;
end;

{ parse_number: where the digits end, and what follows them }
procedure ParseNumber(const Buf: string; Index, NDigits: Int64;
  out NRemainder: Int64; out HasDecimal: Boolean);
var
  Pos, EndPos, RemStart: Int64;
begin
  Pos := Index;
  EndPos := Index + NDigits;
  while (Pos < EndPos) and (Buf[Pos + 1] >= '0') and
    (Buf[Pos + 1] <= '9') do
    Inc(Pos);
  HasDecimal := (Pos < EndPos) and (Buf[Pos + 1] = '.');
  RemStart := Pos;
  if HasDecimal then
    Inc(RemStart);
  NRemainder := EndPos - RemStart;
end;

{ ---- the text of an int ---- }

{ long_to_decimal_string_internal: the decimal text, with the digit
  limit of sys.set_int_max_str_digits }
function IntTextOf(O: TVmObj): string;
var
  I: TVmInt;
  Nd: Integer;
begin
  I := TVmInt(O);
  if I.IsBig then
    Result := BigNum.BigToString(I.Big)
  else
    Result := IntToStr(I.V);
  Nd := Length(Result);
  if (Nd > 0) and (Result[1] = '-') then
    Dec(Nd);
  if (Nd > 640) and (VmNum.IntMaxStrDigits > 0) and
    (Nd > VmNum.IntMaxStrDigits) then
    raise VmCore.ValueErr(Format('Exceeds the limit (%d digits) for ' +
      'integer string conversion; use sys.set_int_max_str_digits() ' +
      'to increase the limit', [VmNum.IntMaxStrDigits]));
end;

{ the prefix of a binary base }
function BasePrefix(Base: Integer): string;
begin
  case Base of
    2:
      Result := '0b';
    8:
      Result := '0o';
  else
    Result := '0x';
  end;
end;

{ _PyLong_Format: the text of an int in a base; the binary bases
  always carry their prefix, as long_format_binary writes it with
  alternate = 1 }
function LongFormatBase(V: TVmObj; Base: Integer;
  Alternate: Boolean): string;
var
  I: TVmInt;
  B: TBigNum;
  S: string;
begin
  if Base = 10 then
    Exit(IntTextOf(V));
  I := TVmInt(V);
  if I.IsBig then
    B := I.Big
  else
    B := BigNum.BigFromInt64(I.V);
  S := BigNum.BigToStringBase(B, Base);
  if Alternate then
  begin
    if (S <> '') and (S[1] = '-') then
      S := '-' + BasePrefix(Base) + Copy(S, 2, Length(S))
    else
      S := BasePrefix(Base) + S;
  end;
  Result := S;
end;

{ PyObject_Format }
function FormatValue(O: TVmObj; const Spec: string): TRef;
var
  M, R, SRef: TRef;
begin
  try
    { the fast path for the common types }
    if Spec = '' then
    begin
      if O.Typ = tyStr then
        Exit(O);
      if O.Typ = tyInt then
        Exit(VmCore.Str(O));
    end;
    M := VmCore.LookupSpecial(O, '__format__');
    if M = nil then
      raise VmCore.TypeErr('Type ' + Copy(O.Typ.Name, 1, 100) +
        ' doesn''t define __format__');
    SRef := VmCore.NewStr(Spec);
    R := VmCore.Call1(Ob(M), Ob(SRef));
    if not VmCore.IsStr(Ob(R)) then
      raise VmCore.TypeErr('__format__ must return a str, not ' +
        Copy(Ob(R).Typ.Name, 1, 200));
    Result := R;
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ ---- the internals of formatter_unicode.c ---- }

{ format_string_internal }
function FormatStringInternal(const Value: string;
  const Fmt: TFmtSpec): string;
var
  Len, LPad, RPad, Total: Int64;
  Fill: string;
begin
  if Fmt.Sign <> 0 then
  begin
    if Fmt.Sign = Ord(' ') then
      raise VmCore.ValueErr('Space not allowed in string format ' +
        'specifier')
    else
      raise VmCore.ValueErr('Sign not allowed in string format ' +
        'specifier');
  end;
  if Fmt.NoNeg0 then
    raise VmCore.ValueErr('Negative zero coercion (z) not allowed in ' +
      'string format specifier');
  if Fmt.Alternate then
    raise VmCore.ValueErr('Alternate form (#) not allowed in string ' +
      'format specifier');
  if Fmt.Align = Ord('=') then
    raise VmCore.ValueErr('''='' alignment not allowed in string ' +
      'format specifier');
  Len := PyStr.Len(Value);
  if ((Fmt.Width = -1) or (Fmt.Width <= Len)) and
    ((Fmt.Precision = -1) or (Fmt.Precision >= Len)) then
    Exit(Value);
  if (Fmt.Precision >= 0) and (Len > Fmt.Precision) then
    Len := Fmt.Precision;
  CalcPadding(Len, Fmt.Width, Fmt.Align, LPad, RPad, Total);
  CheckBig(Total);
  Fill := CpText(Fmt.FillCp);
  Result := RepeatText(Fill, LPad) + PyStr.Slice(Value, 0, Integer(Len)) +
    RepeatText(Fill, RPad);
end;

{ format_long_internal }
function FormatLongInternal(V: TVmObj; const Fmt: TFmtSpec): string;
var
  Loc: TLocaleInfo;
  W: TNumWidths;
  Tmp, Fill: string;
  INumChars, NDigits, NPrefix, Prefix, NRemainder, NTotal: Int64;
  SignCp, Base, Skip: Integer;
  X: Int64;
  I: TVmInt;
begin
  if Fmt.Precision <> -1 then
    raise VmCore.ValueErr('Precision not allowed in integer format ' +
      'specifier');
  if Fmt.NoNeg0 then
    raise VmCore.ValueErr('Negative zero coercion (z) not allowed in ' +
      'integer format specifier');
  SignCp := 0;
  NPrefix := 0;
  Prefix := 0;
  INumChars := 0;
  NRemainder := 0;
  NDigits := 0;
  Tmp := '';
  if Fmt.Typ = Ord('c') then
  begin
    if Fmt.Sign <> 0 then
      raise VmCore.ValueErr('Sign not allowed with integer format ' +
        'specifier ''c''');
    if Fmt.Alternate then
      raise VmCore.ValueErr('Alternate form (#) not allowed with ' +
        'integer format specifier ''c''');
    { PyLong_AsLong, read directly }
    I := TVmInt(V);
    if I.IsBig then
      raise VmCore.OverflowErr('Python int too large to convert to C ' +
        'long');
    X := I.V;
    if (X < 0) or (X > MaxCp) then
      raise VmCore.OverflowErr('%c arg not in range(0x110000)');
    Tmp := CpText(Integer(X));
    NDigits := 1;
    NRemainder := 1;
  end
  else
  begin
    case Fmt.Typ of
      Ord('b'):
        begin
          Base := 2;
          Skip := 2;
        end;
      Ord('o'):
        begin
          Base := 8;
          Skip := 2;
        end;
      Ord('x'), Ord('X'):
        begin
          Base := 16;
          Skip := 2;
        end;
    else
      Base := 10;
      Skip := 0;
    end;
    if Fmt.Alternate then
      NPrefix := Skip;
    Tmp := LongFormatBase(V, Base, True);
    NDigits := Length(Tmp);
    if (Tmp <> '') and (Tmp[1] = '-') then
    begin
      SignCp := Ord('-');
      Prefix := 1;
      Inc(Skip);
    end;
    NDigits := NDigits - Skip;
    INumChars := Skip;
  end;
  if Fmt.Typ = Ord('n') then
    GetLocaleInfo(LT_CURRENT, Loc)
  else
    GetLocaleInfo(Fmt.Thousands, Loc);
  NTotal := CalcNumberWidths(NPrefix, SignCp, INumChars,
    INumChars + NDigits, NRemainder, False, Loc, Fmt, W);
  CheckBig(NTotal);
  Fill := CpText(Fmt.FillCp);
  Result := FillNumber(W, Tmp, INumChars, Tmp, Prefix, Fill, Loc,
    Fmt.Typ = Ord('X'), False);
end;

{ format_float_internal }
function FormatFloatInternal(V: Double; const Fmt: TFmtSpec): string;
var
  Loc: TLocaleInfo;
  W: TNumWidths;
  Buf, Fill: string;
  Prec, DefaultPrec, NDigits, Index, NRemainder, NTotal: Int64;
  HasDecimal, AddPct: Boolean;
  SignCp, Typ, Flags: Integer;
  Val: Double;
begin
  if Fmt.Precision > High(Integer) then
    raise VmCore.ValueErr('precision too big');
  Prec := Fmt.Precision;
  Flags := 0;
  if Fmt.Alternate then
    Flags := Flags or cDtsfAlt;
  if Fmt.NoNeg0 then
    Flags := Flags or cDtsfNoNeg0;
  Typ := Fmt.Typ;
  DefaultPrec := 6;
  if Typ = 0 then
  begin
    { omitted type: like repr, else like 'g' with a point }
    Flags := Flags or cDtsfAddDot0;
    Typ := Ord('r');
    DefaultPrec := 0;
  end;
  if Typ = Ord('n') then
    Typ := Ord('g');
  Val := V;
  AddPct := False;
  if Typ = Ord('%') then
  begin
    Typ := Ord('f');
    Val := V * 100.0;
    AddPct := True;
  end;
  if Prec < 0 then
    Prec := DefaultPrec
  else if Typ = Ord('r') then
    Typ := Ord('g');
  Buf := DoubleToStr(Val, Chr(Typ), Prec, Flags);
  NDigits := Length(Buf);
  if AddPct then
  begin
    Buf := Buf + '%';
    Inc(NDigits);
  end;
  if (Fmt.Sign <> Ord('+')) and (Fmt.Sign <> Ord(' ')) and
    (Fmt.Width = -1) and (Fmt.Typ <> Ord('n')) and
    (Fmt.Thousands = LT_NONE) then
    Exit(Buf);
  Index := 0;
  SignCp := 0;
  if (Buf <> '') and (Buf[1] = '-') then
  begin
    SignCp := Ord('-');
    Index := 1;
    Dec(NDigits);
  end;
  ParseNumber(Buf, Index, NDigits, NRemainder, HasDecimal);
  if Fmt.Typ = Ord('n') then
    GetLocaleInfo(LT_CURRENT, Loc)
  else
    GetLocaleInfo(Fmt.Thousands, Loc);
  NTotal := CalcNumberWidths(0, SignCp, Index, Index + NDigits,
    NRemainder, HasDecimal, Loc, Fmt, W);
  CheckBig(NTotal);
  Fill := CpText(Fmt.FillCp);
  Result := FillNumber(W, Buf, Index, '', 0, Fill, Loc, False,
    HasDecimal);
end;

{ format_complex_internal }
function FormatComplexInternal(Re, Im: Double;
  const Fmt: TFmtSpec): string;
var
  Loc: TLocaleInfo;
  ReW, ImW: TNumWidths;
  ReBuf, ImBuf, Fill: string;
  Prec, DefaultPrec: Int64;
  ReDigits, ImDigits, ReRem, ImRem: Int64;
  ReTotal, ImTotal, N, LPad, RPad, Total: Int64;
  ReHasDec, ImHasDec, AddParens, SkipRe: Boolean;
  Typ, Flags, ReIndex, ImIndex, ReSign, ImSign: Integer;
  TmpFmt: TFmtSpec;
begin
  if Fmt.Precision > High(Integer) then
    raise VmCore.ValueErr('precision too big');
  Prec := Fmt.Precision;
  if Fmt.FillCp = Ord('0') then
    raise VmCore.ValueErr('Zero padding is not allowed in complex ' +
      'format specifier');
  if Fmt.Align = Ord('=') then
    raise VmCore.ValueErr('''='' alignment flag is not allowed in ' +
      'complex format specifier');
  Flags := 0;
  if Fmt.Alternate then
    Flags := Flags or cDtsfAlt;
  if Fmt.NoNeg0 then
    Flags := Flags or cDtsfNoNeg0;
  Typ := Fmt.Typ;
  DefaultPrec := 6;
  AddParens := False;
  SkipRe := False;
  if Typ = 0 then
  begin
    { omitted type: like str(self) }
    Typ := Ord('r');
    DefaultPrec := 0;
    if (Re = 0.0) and not SignBitOf(Re) then
      SkipRe := True
    else
      AddParens := True;
  end;
  if Typ = Ord('n') then
    Typ := Ord('g');
  if Prec < 0 then
    Prec := DefaultPrec
  else if Typ = Ord('r') then
    Typ := Ord('g');
  ReBuf := DoubleToStr(Re, Chr(Typ), Prec, Flags);
  ImBuf := DoubleToStr(Im, Chr(Typ), Prec, Flags);
  ReDigits := Length(ReBuf);
  ImDigits := Length(ImBuf);
  ReIndex := 0;
  ImIndex := 0;
  ReSign := 0;
  ImSign := 0;
  if (ReBuf <> '') and (ReBuf[1] = '-') then
  begin
    ReSign := Ord('-');
    ReIndex := 1;
    Dec(ReDigits);
  end;
  if (ImBuf <> '') and (ImBuf[1] = '-') then
  begin
    ImSign := Ord('-');
    ImIndex := 1;
    Dec(ImDigits);
  end;
  ParseNumber(ReBuf, ReIndex, ReDigits, ReRem, ReHasDec);
  ParseNumber(ImBuf, ImIndex, ImDigits, ImRem, ImHasDec);
  if Fmt.Typ = Ord('n') then
    GetLocaleInfo(LT_CURRENT, Loc)
  else
    GetLocaleInfo(Fmt.Thousands, Loc);
  { the padding is done later, around the whole number }
  TmpFmt := Fmt;
  TmpFmt.FillCp := 0;
  TmpFmt.Align := Ord('<');
  TmpFmt.Width := -1;
  ReTotal := CalcNumberWidths(0, ReSign, ReIndex, ReIndex + ReDigits,
    ReRem, ReHasDec, Loc, TmpFmt, ReW);
  if not SkipRe then
    TmpFmt.Sign := Ord('+');
  ImTotal := CalcNumberWidths(0, ImSign, ImIndex, ImIndex + ImDigits,
    ImRem, ImHasDec, Loc, TmpFmt, ImW);
  if SkipRe then
    ReTotal := 0;
  N := ReTotal + ImTotal + 1;
  if AddParens then
    N := N + 2;
  CalcPadding(N, Fmt.Width, Fmt.Align, LPad, RPad, Total);
  CheckBig(Total);
  Fill := CpText(Fmt.FillCp);
  Result := RepeatText(Fill, LPad);
  if AddParens then
    Result := Result + '(';
  if not SkipRe then
    Result := Result + FillNumber(ReW, ReBuf, ReIndex, '', 0, '', Loc,
      False, ReHasDec);
  Result := Result + FillNumber(ImW, ImBuf, ImIndex, '', 0, '', Loc,
    False, ImHasDec);
  Result := Result + 'j';
  if AddParens then
    Result := Result + ')';
  Result := Result + RepeatText(Fill, RPad);
end;

{ ---- the __format__ entry points of formatter_unicode.c ---- }

{ _PyUnicode_FormatAdvancedWriter, with the type name for the errors }
function FormatStrWork(const S, Spec: string;
  const TypeName: string): string;
var
  Fmt: TFmtSpec;
begin
  if Spec = '' then
    Exit(S);
  ParseFmtSpec(Spec, Ord('s'), Ord('<'), TypeName, Fmt);
  if Fmt.Typ = Ord('s') then
    Exit(FormatStringInternal(S, Fmt));
  UnknownPresentationType(Fmt.Typ, TypeName);
  Result := '';
end;

{ the same with the object, so that an error names a subclass }
function FormatStrSpecOf(S: TVmObj; const Spec: string): string;
begin
  try
    if Spec = '' then
    begin
      if S.Typ = tyStr then
        Exit(TextOf(S));
      Exit(VmCore.StrS(S));
    end;
    if S.Typ = tyStr then
      Result := FormatStrWork(TextOf(S), Spec, 'str')
    else
      Result := FormatStrWork(TextOf(S), Spec, S.Typ.Name);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ _PyUnicode_FormatAdvancedWriter }
function FormatStrSpec(const S, Spec: string): string;
begin
  try
    Result := FormatStrWork(S, Spec, 'str');
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ _PyLong_FormatAdvancedWriter }
function FormatIntWork(O: TVmObj; const Spec: string): string;
var
  Fmt: TFmtSpec;
  Val: Double;
begin
  if Spec = '' then
  begin
    if O.Typ = tyInt then
      Exit(IntTextOf(O));
    Exit(VmCore.StrS(O));
  end;
  ParseFmtSpec(Spec, Ord('d'), Ord('>'), O.Typ.Name, Fmt);
  case Fmt.Typ of
    Ord('b'), Ord('c'), Ord('d'), Ord('o'), Ord('x'), Ord('X'),
      Ord('n'):
      Result := FormatLongInternal(O, Fmt);
    Ord('e'), Ord('E'), Ord('f'), Ord('F'), Ord('g'), Ord('G'),
      Ord('%'):
      begin
        { convert to float }
        Val := VmCore.FloatVal(O);
        Result := FormatFloatInternal(Val, Fmt);
      end;
  else
    UnknownPresentationType(Fmt.Typ, O.Typ.Name);
    Result := '';
  end;
end;

{ int.__format__ and the FormatIntHook of VmNum }
function FormatIntSpec(O: TVmObj; const Spec: string): string;
begin
  try
    Result := FormatIntWork(O, Spec);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ _PyFloat_FormatAdvancedWriter }
function FormatFloatWork(V: Double; const Spec: string;
  const TypeName: string): string;
var
  Fmt: TFmtSpec;
begin
  if Spec = '' then
    Exit(Json.PythonFloatRepr(V));
  ParseFmtSpec(Spec, 0, Ord('>'), TypeName, Fmt);
  case Fmt.Typ of
    0, Ord('e'), Ord('E'), Ord('f'), Ord('F'), Ord('g'), Ord('G'),
      Ord('n'), Ord('%'):
      Result := FormatFloatInternal(V, Fmt);
  else
    UnknownPresentationType(Fmt.Typ, TypeName);
    Result := '';
  end;
end;

{ float.__format__ }
function FormatFloatSpec(V: Double; const Spec: string): string;
begin
  try
    Result := FormatFloatWork(V, Spec, 'float');
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ the FormatFloatHook of VmNum, with the object for the errors }
function FloatHook(O: TVmObj; const Spec: string): string;
begin
  try
    Result := FormatFloatWork(TVmFloat(O).V, Spec, O.Typ.Name);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ _PyComplex_FormatAdvancedWriter }
function FormatComplexWork(Re, Im: Double; const Spec: string;
  const TypeName: string): string;
var
  Fmt: TFmtSpec;
begin
  if Spec = '' then
    Exit(VmNum.ComplexText(Re, Im));
  ParseFmtSpec(Spec, 0, Ord('>'), TypeName, Fmt);
  case Fmt.Typ of
    0, Ord('e'), Ord('E'), Ord('f'), Ord('F'), Ord('g'), Ord('G'),
      Ord('n'):
      Result := FormatComplexInternal(Re, Im, Fmt);
  else
    UnknownPresentationType(Fmt.Typ, TypeName);
    Result := '';
  end;
end;

{ complex.__format__ }
function FormatComplexSpec(Re, Im: Double; const Spec: string): string;
begin
  try
    Result := FormatComplexWork(Re, Im, Spec, 'complex');
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ the FormatComplexHook of VmNum, with the object for the errors }
function ComplexHook(O: TVmObj; const Spec: string): string;
var
  C: TVmComplex;
begin
  C := TVmComplex(O);
  try
    Result := FormatComplexWork(C.Re, C.Im, Spec, O.Typ.Name);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ ---- the % formatting of a str, PyUnicode_Format ---- }

const
  { the flags of the % formatting, pycore_format.h }
  cFLeft = 1;
  cFSign = 2;
  cFBlank = 4;
  cFAlt = 8;
  cFZero = 16;

type
  { the state of PyUnicode_Format }
  TPctCtx = record
    Args: TVmObj;
    ArgsRef: TRef;
    ArgLen: Int64;
    ArgIdx: Int64;
    Dict: TVmObj;
    Cps: TIntArray;
    Len: Int64;
    Pos: Int64;
    Exhausted: Boolean;
    Out: string;
  end;

{ PyMapping_Check, with the seam for a dict whose subscript slot VmSeq
  has not registered yet }
function IsMappingSeam(O: TVmObj): Boolean;
begin
  if O is TVmDict then
    Exit(True);
  Result := O.Typ.S[mpSub] <> nil;
end;

{ PyObject_GetItem, with the same seam }
function GetItemSeam(O, K: TVmObj): TRef;
var
  V: TVmObj;
begin
  if (O is TVmDict) and (O.Typ.S[mpSub] = nil) then
  begin
    V := TVmDict(O).Get(K);
    if V = nil then
      raise VmCore.KeyErr(K);
    Result := V;
    Exit;
  end;
  Result := VmCore.GetItem(O, K);
end;

{ a read of the format; -1 when it is exhausted }
function PctRead(var C: TPctCtx): Integer;
begin
  if C.Pos >= C.Len then
  begin
    C.Exhausted := True;
    Exit(-1);
  end;
  Result := C.Cps[C.Pos];
  Inc(C.Pos);
end;

{ the char after '%', without consuming it }
function PctPeek(const C: TPctCtx): Integer;
begin
  if C.Pos >= C.Len then
    Exit(-1);
  Result := C.Cps[C.Pos];
end;

{ unicode_format_getnextarg }
function PctNextArg(var C: TPctCtx): TVmObj;
var
  I: Int64;
begin
  if C.ArgIdx < C.ArgLen then
  begin
    I := C.ArgIdx;
    Inc(C.ArgIdx);
    if C.ArgLen < 0 then
      Exit(C.Args);
    Exit(TVmTuple(C.Args).Item(Integer(I)));
  end;
  raise VmCore.TypeErr('not enough arguments for format string');
end;

{ the width of '*': PyLong_AsSsize_t, read directly from the int }
function PctWidthOf(V: TVmObj): Int64;
var
  I: TVmInt;
begin
  I := TVmInt(V);
  if I.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'ssize_t');
  Result := I.V;
end;

{ the precision of '*': _PyLong_AsInt, read directly from the int }
function PctPrecOf(V: TVmObj): Integer;
var
  I: TVmInt;
  X: Int64;
begin
  I := TVmInt(V);
  if I.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  X := I.V;
  if (X < Low(Integer)) or (X > High(Integer)) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Integer(X);
end;

{ unicode_format_arg_parse }
procedure PctParseArg(var C: TPctCtx; out Ch: Integer; out Flags: Integer;
  out Width: Int64; out Prec: Integer);
var
  KeyStart, KeyLen, PCount: Int64;
  KeyRef: TRef;
  V: TVmObj;
  D: Integer;
begin
  Flags := 0;
  Width := -1;
  Prec := -1;
  Ch := PctPeek(C);
  if Ch = Ord('(') then
  begin
    { the argument comes from a mapping: "%(name)s" }
    if C.Dict = nil then
      raise VmCore.TypeErr('format requires a mapping');
    Inc(C.Pos);
    KeyStart := C.Pos;
    PCount := 1;
    while (PCount > 0) and (C.Pos < C.Len) do
    begin
      Ch := C.Cps[C.Pos];
      Inc(C.Pos);
      if Ch = Ord(')') then
        Dec(PCount)
      else if Ch = Ord('(') then
        Inc(PCount);
    end;
    KeyLen := C.Pos - KeyStart - 1;
    if PCount > 0 then
      raise VmCore.ValueErr('incomplete format key');
    KeyRef := NewStrOf(CpRange(C.Cps, KeyStart, KeyLen));
    C.ArgsRef := GetItemSeam(C.Dict, Ob(KeyRef));
    C.Args := Ob(C.ArgsRef);
    C.ArgLen := -1;
    C.ArgIdx := -2;
  end;
  { the flags }
  while True do
  begin
    Ch := PctRead(C);
    if C.Exhausted then
      Break;
    case Ch of
      Ord('-'):
        Flags := Flags or cFLeft;
      Ord('+'):
        Flags := Flags or cFSign;
      Ord(' '):
        Flags := Flags or cFBlank;
      Ord('#'):
        Flags := Flags or cFAlt;
      Ord('0'):
        Flags := Flags or cFZero;
    else
      Break;
    end;
  end;
  { the width }
  if Ch = Ord('*') then
  begin
    V := PctNextArg(C);
    if not (V is TVmInt) then
      raise VmCore.TypeErr('* wants int');
    Width := PctWidthOf(V);
    if Width < 0 then
    begin
      Flags := Flags or cFLeft;
      Width := -Width;
    end;
    Ch := PctRead(C);
  end
  else if (Ch >= Ord('0')) and (Ch <= Ord('9')) then
  begin
    Width := Ch - Ord('0');
    while True do
    begin
      Ch := PctRead(C);
      if C.Exhausted then
        Break;
      if (Ch < Ord('0')) or (Ch > Ord('9')) then
        Break;
      D := Ch - Ord('0');
      if Width > (High(Int64) - D) div 10 then
        raise VmCore.ValueErr('width too big');
      Width := Width * 10 + D;
    end;
  end;
  { the precision }
  if Ch = Ord('.') then
  begin
    Prec := 0;
    Ch := PctRead(C);
    if Ch = Ord('*') then
    begin
      V := PctNextArg(C);
      if not (V is TVmInt) then
        raise VmCore.TypeErr('* wants int');
      Prec := PctPrecOf(V);
      if Prec < 0 then
        Prec := 0;
      Ch := PctRead(C);
    end
    else if (Ch >= Ord('0')) and (Ch <= Ord('9')) then
    begin
      Prec := Ch - Ord('0');
      while True do
      begin
        Ch := PctRead(C);
        if C.Exhausted then
          Break;
        if (Ch < Ord('0')) or (Ch > Ord('9')) then
          Break;
        D := Ch - Ord('0');
        if Prec > (High(Integer) - D) div 10 then
          raise VmCore.ValueErr('precision too big');
        Prec := Prec * 10 + D;
      end;
    end;
  end;
  { "h", "l" and "L" are ignored }
  if not C.Exhausted then
    if (Ch = Ord('h')) or (Ch = Ord('l')) or (Ch = Ord('L')) then
      Ch := PctRead(C);
  if C.Exhausted then
    raise VmCore.ValueErr('incomplete format');
end;

{ PyNumber_Check }
function IsNumberObj(O: TVmObj): Boolean;
begin
  Result := (O.Typ.S[nbIndex] <> nil) or (O.Typ.S[nbInt] <> nil) or
    (O.Typ.S[nbFloat] <> nil) or (O is TVmComplex);
end;

{ PyNumber_Long, as far as the % formatting can reach it: the operand
  has passed PyNumber_Check }
function NumberLongOf(O: TVmObj): TRef;
var
  R, F: TRef;
  Fn: CodePointer;
  C: TVmInt;
begin
  if O is TVmInt then
  begin
    C := TVmInt(O);
    if O.Typ = tyInt then
      Exit(O);
    { long___int__ of a subclass gives an exact int }
    if C.IsBig then
      Exit(VmCore.NewBig(C.Big))
    else
      Exit(VmCore.NewInt(C.V));
  end;
  Fn := O.Typ.S[nbInt];
  if Fn <> nil then
  begin
    R := TUnaryFn(Fn)(O);
    if Ob(R).Typ = tyInt then
      Exit(R);
    if not (Ob(R) is TVmInt) then
      raise VmCore.TypeErr('__int__ returned non-int (type ' +
        Ob(R).Typ.Name + ')');
    if VmTypes.WarnHook <> nil then
      VmTypes.WarnHook(VmCore.exDeprecationWarning,
        '__int__ returned non-int (type ' + Ob(R).Typ.Name + ').  ' +
        'The ability to return an instance of a strict subclass of ' +
        'int is deprecated, and may be removed in a future version ' +
        'of Python.');
    C := TVmInt(Ob(R));
    if C.IsBig then
      Exit(VmCore.NewBig(C.Big))
    else
      Exit(VmCore.NewInt(C.V));
  end;
  if VmCore.HasIndex(O) then
  begin
    R := VmCore.Index(O);
    if Ob(R).Typ = tyInt then
      Exit(R);
    C := TVmInt(Ob(R));
    if C.IsBig then
      Exit(VmCore.NewBig(C.Big))
    else
      Exit(VmCore.NewInt(C.V));
  end;
  F := VmCore.LookupSpecial(O, '__trunc__');
  if F <> nil then
  begin
    if VmTypes.WarnHook <> nil then
      VmTypes.WarnHook(VmCore.exDeprecationWarning,
        'The delegation of int() to __trunc__ is deprecated.');
    R := VmCore.Call0(Ob(F));
    if Ob(R).Typ = tyInt then
      Exit(R);
    if Ob(R) is TVmInt then
    begin
      C := TVmInt(Ob(R));
      if C.IsBig then
        Exit(VmCore.NewBig(C.Big))
      else
        Exit(VmCore.NewInt(C.V));
    end;
    if not VmCore.HasIndex(Ob(R)) then
      raise VmCore.TypeErr('__trunc__ returned non-Integral (type ' +
        Ob(R).Typ.Name + ')');
    Result := NumberLongOf(Ob(R));
    Exit;
  end;
  raise VmCore.TypeErr('int() argument must be a string, a bytes-like ' +
    'object or a real number, not ''' + O.Typ.Name + '''');
end;

{ the wrongtype error of mainformatlong }
procedure PctWrongType(V: TVmObj; Ch: Integer);
begin
  if (Ch = Ord('o')) or (Ch = Ord('x')) or (Ch = Ord('X')) then
    raise VmCore.TypeErr('%' + CpText(Ch) + ' format: an integer is ' +
      'required, not ' + Copy(V.Typ.Name, 1, 200))
  else
    raise VmCore.TypeErr('%' + CpText(Ch) + ' format: a real number ' +
      'is required, not ' + Copy(V.Typ.Name, 1, 200));
end;

{ _PyUnicode_FormatLong }
function FormatLongPct(V: TVmObj; Alt: Boolean; Prec: Integer;
  Typ: Char): string;
var
  T: string;
  R: TRef;
  IdxObj: TVmObj;
  Sign: Boolean;
  NumNon, NumDig, I: Integer;
begin
  if Prec > High(Integer) - 3 then
    raise VmCore.OverflowErr('precision too large');
  { PyNumber_ToBase: the index, then _PyLong_Format with the prefix }
  if V is TVmInt then
    IdxObj := V
  else
  begin
    R := VmCore.Index(V);
    IdxObj := Ob(R);
  end;
  case Typ of
    'o':
      T := LongFormatBase(IdxObj, 8, True);
    'x', 'X':
      T := LongFormatBase(IdxObj, 16, True);
  else
    T := LongFormatBase(IdxObj, 10, True);
  end;
  Sign := (T <> '') and (T[1] = '-');
  NumNon := 0;
  if Typ in ['o', 'x', 'X'] then
    NumNon := 2;
  if Sign then
    Inc(NumNon);
  NumDig := Length(T) - NumNon;
  if not Alt and (Typ in ['o', 'x', 'X']) then
  begin
    { the base marker goes unless # was given }
    Dec(NumNon, 2);
    if Sign then
      T := '-' + Copy(T, 4, Length(T))
    else
      T := Copy(T, 3, Length(T));
  end;
  if Prec > NumDig then
  begin
    { leading zeros to meet the precision }
    if Sign then
      T := '-' + Copy(T, 2, NumNon - 1) +
        RepeatText('0', Prec - NumDig) +
        Copy(T, NumNon + 1, Length(T))
    else
      T := Copy(T, 1, NumNon) + RepeatText('0', Prec - NumDig) +
        Copy(T, NumNon + 1, Length(T));
  end;
  if Typ = 'X' then
    for I := 1 to Length(T) do
      if (T[I] >= 'a') and (T[I] <= 'x') then
        T[I] := Chr(Ord(T[I]) - Ord('a') + Ord('A'));
  Result := T;
end;

{ mainformatlong }
procedure MainFormatLong(V: TVmObj; Ch, Flags: Integer; Width: Int64;
  Prec: Integer; out Str: string; out Written: Boolean; var Out: string);
var
  Base: Integer;
  R: TRef;
  IdxObj: TVmObj;
begin
  Written := False;
  Str := '';
  if not IsNumberObj(V) then
    PctWrongType(V, Ch);
  if V is TVmInt then
    IdxObj := V
  else
  begin
    try
      if (Ch = Ord('o')) or (Ch = Ord('x')) or (Ch = Ord('X')) then
        R := VmCore.Index(V)
      else
        R := NumberLongOf(V);
    except
      on E: EVmError do
      begin
        if VmCore.ErrIs(E, VmCore.exTypeError) then
          PctWrongType(V, Ch);
        raise;
      end;
    end;
    IdxObj := Ob(R);
  end;
  if (V.Typ = tyInt) and (Width = -1) and (Prec = -1) and
    ((Flags and (cFSign or cFBlank)) = 0) and (Ch <> Ord('X')) then
  begin
    { the fast path: _PyLong_FormatWriter }
    case Ch of
      Ord('o'):
        Base := 8;
      Ord('x'), Ord('X'):
        Base := 16;
    else
      Base := 10;
    end;
    Out := Out + LongFormatBase(V, Base, (Flags and cFAlt) <> 0);
    Written := True;
    Exit;
  end;
  Str := FormatLongPct(IdxObj, (Flags and cFAlt) <> 0, Prec, Chr(Ch));
end;

{ formatfloat of unicodeobject.c }
function FormatFloatPct(V: TVmObj; Code: Char; Flags: Integer;
  Prec: Integer): string;
var
  X: Double;
  P, F: Integer;
begin
  X := VmCore.FloatVal(V);
  P := Prec;
  if P < 0 then
    P := 6;
  F := 0;
  if (Flags and cFAlt) <> 0 then
    F := cDtsfAlt;
  Result := DoubleToStr(X, Code, P, F);
end;

{ formatchar of unicodeobject.c: the code point of '%c' }
function FormatCharPct(V: TVmObj): Integer;
var
  R: TRef;
  I: TVmInt;
  X: Int64;
begin
  if VmCore.IsStr(V) then
  begin
    if TVmStr(V).Len = 1 then
      Exit(TVmStr(V).Cps[0]);
    raise VmCore.TypeErr('%c requires int or char');
  end;
  if V is TVmInt then
    I := TVmInt(V)
  else
  begin
    try
      R := VmCore.Index(V);
    except
      on E: EVmError do
      begin
        if VmCore.ErrIs(E, VmCore.exTypeError) then
          raise VmCore.TypeErr('%c requires int or char');
        raise;
      end;
    end;
    I := TVmInt(Ob(R));
  end;
  if I.IsBig then
    raise VmCore.OverflowErr('%c arg not in range(0x110000)');
  X := I.V;
  if (X < 0) or (X > MaxCp) then
    raise VmCore.OverflowErr('%c arg not in range(0x110000)');
  Result := Integer(X);
end;

{ unicode_format_arg_output }
procedure PctOutput(var C: TPctCtx; const Str: string; Ch, Flags: Integer;
  Width: Int64; Prec: Integer; Sign: Boolean);
var
  Len, PIndex, SubLen: Int64;
  SignCp, FillCp: Integer;
  Fill: string;
begin
  FillCp := Ord(' ');
  if Sign and ((Flags and cFZero) <> 0) then
    FillCp := Ord('0');
  Fill := Chr(FillCp);
  Len := PyStr.Len(Str);
  if ((Width = -1) or (Width <= Len)) and
    ((Prec = -1) or (Prec >= Len)) and
    ((Flags and (cFSign or cFBlank)) = 0) then
  begin
    C.Out := C.Out + Str;
    Exit;
  end;
  CheckBig(Width);
  { the precision truncates "s", "r" and "a" }
  if ((Ch = Ord('s')) or (Ch = Ord('r')) or (Ch = Ord('a'))) and
    (Prec >= 0) and (Len > Prec) then
    Len := Prec;
  PIndex := 0;
  SignCp := 0;
  if Sign then
  begin
    if (Str <> '') and ((Str[1] = '-') or (Str[1] = '+')) then
    begin
      SignCp := Ord(Str[1]);
      Dec(Len);
      PIndex := 1;
    end
    else if (Flags and cFSign) <> 0 then
      SignCp := Ord('+')
    else if (Flags and cFBlank) <> 0 then
      SignCp := Ord(' ')
    else
      Sign := False;
  end;
  if Width < Len then
    Width := Len;
  { the sign }
  if Sign then
  begin
    if FillCp <> Ord(' ') then
      C.Out := C.Out + Chr(SignCp);
    if Width > Len then
      Dec(Width);
  end;
  { the numeric prefix of "x", "X" and "o" with # }
  if ((Flags and cFAlt) <> 0) and ((Ch = Ord('x')) or
    (Ch = Ord('X')) or (Ch = Ord('o'))) then
  begin
    if FillCp <> Ord(' ') then
    begin
      C.Out := C.Out + '0' + Chr(Ch);
      Inc(PIndex, 2);
    end;
    Dec(Width, 2);
    if Width < 0 then
      Width := 0;
    Dec(Len, 2);
  end;
  { pad left }
  if (Width > Len) and ((Flags and cFLeft) = 0) then
  begin
    SubLen := Width - Len;
    C.Out := C.Out + RepeatText(Fill, SubLen);
    Width := Len;
  end;
  { with spaces the sign and the prefix come after the padding }
  if FillCp = Ord(' ') then
  begin
    if Sign then
      C.Out := C.Out + Chr(SignCp);
    if ((Flags and cFAlt) <> 0) and ((Ch = Ord('x')) or
      (Ch = Ord('X')) or (Ch = Ord('o'))) then
    begin
      C.Out := C.Out + '0' + Chr(Ch);
      Inc(PIndex, 2);
    end;
  end;
  { the characters }
  if Len > 0 then
    C.Out := C.Out + PyStr.Slice(Str, Integer(PIndex),
      Integer(PIndex + Len));
  { pad right }
  if Width > Len then
    C.Out := C.Out + RepeatText(' ', Width - Len);
end;

{ unicode_format_arg_format and unicode_format_arg }
procedure PctFormatOne(var C: TPctCtx);
var
  Ch, Flags, Prec, Cp: Integer;
  Width: Int64;
  V: TVmObj;
  Str: string;
  Sign, Written: Boolean;
begin
  Ch := PctPeek(C);
  if Ch = Ord('%') then
  begin
    Inc(C.Pos);
    C.Out := C.Out + '%';
    Exit;
  end;
  PctParseArg(C, Ch, Flags, Width, Prec);
  V := PctNextArg(C);
  Sign := False;
  Written := False;
  Str := '';
  case Ch of
    Ord('s'), Ord('r'), Ord('a'):
      begin
        if (V.Typ = tyInt) and (Width = -1) and (Prec = -1) then
        begin
          { the fast path: _PyLong_FormatWriter }
          C.Out := C.Out + LongFormatBase(V, 10,
            (Flags and cFAlt) <> 0);
          Written := True;
        end
        else if (V.Typ = tyStr) and (Ch = Ord('s')) then
          Str := TextOf(V)
        else if Ch = Ord('s') then
          Str := VmCore.StrS(V)
        else if Ch = Ord('r') then
          Str := VmCore.ReprS(V)
        else
          Str := TextOf(Ob(AsciiOf(V)));
      end;
    Ord('i'), Ord('d'), Ord('u'), Ord('o'), Ord('x'), Ord('X'):
      begin
        MainFormatLong(V, Ch, Flags, Width, Prec, Str, Written, C.Out);
        Sign := True;
      end;
    Ord('e'), Ord('E'), Ord('f'), Ord('F'), Ord('g'), Ord('G'):
      begin
        if (Width = -1) and (Prec = -1) and
          ((Flags and (cFSign or cFBlank)) = 0) then
        begin
          { the fast path }
          C.Out := C.Out + FormatFloatPct(V, Chr(Ch), Flags, Prec);
          Written := True;
        end
        else
        begin
          Sign := True;
          Str := FormatFloatPct(V, Chr(Ch), Flags, Prec);
        end;
      end;
    Ord('c'):
      begin
        Cp := FormatCharPct(V);
        if (Width = -1) and (Prec = -1) then
        begin
          { the fast path }
          C.Out := C.Out + CpText(Cp);
          Written := True;
        end
        else
          Str := CpText(Cp);
      end;
  else
    if (Ch >= 31) and (Ch <= 126) then
      raise VmCore.ValueErr('unsupported format character ''' +
        CpText(Ch) + ''' (0x' + HexOfCp(Ch) + ') at index ' +
        IntToStr(C.Pos - 1))
    else
      raise VmCore.ValueErr('unsupported format character ''?'' (0x' +
        HexOfCp(Ch) + ') at index ' + IntToStr(C.Pos - 1));
  end;
  if not Written then
    PctOutput(C, Str, Ch, Flags, Width, Prec, Sign);
  if (C.Dict <> nil) and (C.ArgIdx < C.ArgLen) then
    raise VmCore.TypeErr('not all arguments converted during string ' +
      'formatting');
end;

{ PyUnicode_Format }
function PercentStr(const Fmt: string; Args: TVmObj): TRef;
var
  C: TPctCtx;
  Start: Int64;
begin
  try
    C.Args := Args;
    C.ArgsRef := nil;
    C.Dict := nil;
    C.Out := '';
    C.Exhausted := False;
    C.Cps := PyStr.CodePoints(Fmt);
    C.Len := Length(C.Cps);
    C.Pos := 0;
    if Args is TVmTuple then
    begin
      C.ArgLen := TVmTuple(Args).Count;
      C.ArgIdx := 0;
    end
    else
    begin
      C.ArgLen := -1;
      C.ArgIdx := -2;
    end;
    if IsMappingSeam(Args) and not (Args is TVmTuple) and
      not VmCore.IsStr(Args) then
      C.Dict := Args;
    while C.Pos < C.Len do
    begin
      if C.Cps[C.Pos] <> Ord('%') then
      begin
        Start := C.Pos;
        while (C.Pos < C.Len) and (C.Cps[C.Pos] <> Ord('%')) do
          Inc(C.Pos);
        C.Out := C.Out + CpRange(C.Cps, Start, C.Pos - Start);
      end
      else
      begin
        Inc(C.Pos);
        PctFormatOne(C);
      end;
    end;
    if (C.ArgIdx < C.ArgLen) and (C.Dict = nil) then
      raise VmCore.TypeErr('not all arguments converted during string ' +
        'formatting');
    Result := NewStrOf(C.Out);
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ ---- the % formatting of bytes, _PyBytes_FormatEx ---- }

type
  { the state of _PyBytes_FormatEx }
  TPctBCtx = record
    Args: TVmObj;
    ArgsRef: TRef;
    ArgLen: Int64;
    ArgIdx: Int64;
    Dict: TVmObj;
    Fmt: RawByteString;
    Len: Int64;
    Pos: Int64;
    Exhausted: Boolean;
    Out: RawByteString;
  end;

{ a read of the format as a signed char, as C reads it }
function BRead(var C: TPctBCtx): Integer;
var
  B: Integer;
begin
  if C.Pos >= C.Len then
  begin
    C.Exhausted := True;
    Exit(-1);
  end;
  B := Byte(C.Fmt[C.Pos + 1]);
  Inc(C.Pos);
  if B >= 128 then
    Result := B - 256
  else
    Result := B;
end;

{ the byte after '%', without consuming it }
function BPeek(const C: TPctBCtx): Integer;
var
  B: Integer;
begin
  if C.Pos >= C.Len then
    Exit(-1);
  B := Byte(C.Fmt[C.Pos + 1]);
  if B >= 128 then
    Result := B - 256
  else
    Result := B;
end;

{ getnextarg of bytesobject.c }
function BNextArg(var C: TPctBCtx): TVmObj;
var
  I: Int64;
begin
  if C.ArgIdx < C.ArgLen then
  begin
    I := C.ArgIdx;
    Inc(C.ArgIdx);
    if C.ArgLen < 0 then
      Exit(C.Args);
    Exit(TVmTuple(C.Args).Item(Integer(I)));
  end;
  raise VmCore.TypeErr('not enough arguments for format string');
end;

{ is the object a bytearray }
function IsByteArrayObj(O: TVmObj): Boolean;
begin
  Result := (O is TVmBytes) and (O.Typ.Name = 'bytearray');
end;

{ format_obj of bytesobject.c: the bytes of v for '%s' and '%b' }
function BFormatObj(V: TVmObj): RawByteString;
var
  F, R: TRef;
  Buf: TBufInfo;
begin
  if VmCore.IsBytes(V) then
    Exit(TVmBytes(V).S);
  if IsByteArrayObj(V) then
    Exit(TVmBytes(V).S);
  F := VmCore.LookupSpecial(V, '__bytes__');
  if F <> nil then
  begin
    R := VmCore.Call0(Ob(F));
    if not VmCore.IsBytes(Ob(R)) then
      raise VmCore.TypeErr('__bytes__ returned non-bytes (type ' +
        Copy(Ob(R).Typ.Name, 1, 200) + ')');
    Exit(TVmBytes(Ob(R)).S);
  end;
  if VmCore.GetBuffer(V, Buf) then
  begin
    SetLength(Result, Buf.Len);
    if Buf.Len > 0 then
      Move(Buf.P^, Result[1], Buf.Len);
    Exit;
  end;
  raise VmCore.TypeErr('%b requires a bytes-like object, or an object ' +
    'that implements __bytes__, not ''' + Copy(V.Typ.Name, 1, 100) +
    '''');
end;

{ byte_converter of bytesobject.c: the byte of '%c' }
function BByteConv(V: TVmObj): Byte;
var
  R: TRef;
  I: TVmInt;
  X: Int64;
begin
  if VmCore.IsBytes(V) and (Length(TVmBytes(V).S) = 1) then
    Exit(Byte(TVmBytes(V).S[1]));
  if IsByteArrayObj(V) and (Length(TVmBytes(V).S) = 1) then
    Exit(Byte(TVmBytes(V).S[1]));
  if V is TVmInt then
    I := TVmInt(V)
  else
  begin
    try
      R := VmCore.Index(V);
    except
      on EVmError do
        raise VmCore.TypeErr('%c requires an integer in range(256) ' +
          'or a single byte');
    end;
    I := TVmInt(Ob(R));
  end;
  if I.IsBig then
    raise VmCore.OverflowErr('%c arg not in range(256)');
  X := I.V;
  if (X < 0) or (X > 255) then
    raise VmCore.OverflowErr('%c arg not in range(256)');
  Result := Byte(X);
end;

{ formatlong of bytesobject.c }
function BFormatLong(V: TVmObj; Flags: Integer; Prec: Integer;
  Typ: Char): string;
var
  R: TRef;
begin
  if Typ = 'i' then
    Typ := 'd';
  if V is TVmInt then
    Exit(FormatLongPct(V, (Flags and cFAlt) <> 0, Prec, Typ));
  if IsNumberObj(V) then
  begin
    R := nil;
    try
      if (Typ = 'o') or (Typ = 'x') or (Typ = 'X') then
        R := VmCore.Index(V)
      else
        R := NumberLongOf(V);
    except
      on E: EVmError do
        if not VmCore.ErrIs(E, VmCore.exTypeError) then
          raise;
    end;
    if R <> nil then
      Exit(FormatLongPct(Ob(R), (Flags and cFAlt) <> 0, Prec, Typ));
  end;
  if (Typ = 'o') or (Typ = 'x') or (Typ = 'X') then
    raise VmCore.TypeErr('%' + Typ + ' format: an integer is required, ' +
      'not ' + Copy(V.Typ.Name, 1, 200))
  else
    raise VmCore.TypeErr('%' + Typ + ' format: a real number is ' +
      'required, not ' + Copy(V.Typ.Name, 1, 200));
end;

{ formatfloat of bytesobject.c }
function BFormatFloat(V: TVmObj; Flags: Integer; Prec: Integer;
  Typ: Char): string;
var
  X: Double;
  P, F: Integer;
begin
  try
    X := VmCore.FloatVal(V);
  except
    on EVmError do
      raise VmCore.TypeErr('float argument required, not ' +
        Copy(V.Typ.Name, 1, 200));
  end;
  P := Prec;
  if P < 0 then
    P := 6;
  F := 0;
  if (Flags and cFAlt) <> 0 then
    F := cDtsfAlt;
  Result := DoubleToStr(X, Typ, P, F);
end;

{ the parse of one argument of _PyBytes_FormatEx }
procedure BParseArg(var C: TPctBCtx; out Ch: Integer; out Flags: Integer;
  out Width: Int64; out Prec: Integer);
var
  KeyStart, KeyLen, PCount: Int64;
  KeyRef: TRef;
  V: TVmObj;
  D: Integer;
begin
  Flags := 0;
  Width := -1;
  Prec := -1;
  Ch := BPeek(C);
  if Ch = Ord('(') then
  begin
    if C.Dict = nil then
      raise VmCore.TypeErr('format requires a mapping');
    Inc(C.Pos);
    KeyStart := C.Pos;
    PCount := 1;
    while (PCount > 0) and (C.Pos < C.Len) do
    begin
      Ch := BRead(C);
      if Ch = Ord(')') then
        Dec(PCount)
      else if Ch = Ord('(') then
        Inc(PCount);
    end;
    KeyLen := C.Pos - KeyStart - 1;
    if PCount > 0 then
      raise VmCore.ValueErr('incomplete format key');
    { the key is a bytes object }
    KeyRef := VmCore.NewBytes(Copy(C.Fmt, KeyStart + 1,
      Integer(KeyLen)));
    C.ArgsRef := GetItemSeam(C.Dict, Ob(KeyRef));
    C.Args := Ob(C.ArgsRef);
    C.ArgLen := -1;
    C.ArgIdx := -2;
  end;
  { the flags }
  while True do
  begin
    Ch := BRead(C);
    if C.Exhausted then
      Break;
    case Ch of
      Ord('-'):
        Flags := Flags or cFLeft;
      Ord('+'):
        Flags := Flags or cFSign;
      Ord(' '):
        Flags := Flags or cFBlank;
      Ord('#'):
        Flags := Flags or cFAlt;
      Ord('0'):
        Flags := Flags or cFZero;
    else
      Break;
    end;
  end;
  { the width }
  if Ch = Ord('*') then
  begin
    V := BNextArg(C);
    if not (V is TVmInt) then
      raise VmCore.TypeErr('* wants int');
    Width := PctWidthOf(V);
    if Width < 0 then
    begin
      Flags := Flags or cFLeft;
      Width := -Width;
    end;
    Ch := BRead(C);
  end
  else if (Ch >= Ord('0')) and (Ch <= Ord('9')) then
  begin
    Width := Ch - Ord('0');
    while True do
    begin
      Ch := BRead(C);
      if C.Exhausted then
        Break;
      if (Ch < Ord('0')) or (Ch > Ord('9')) then
        Break;
      D := Ch - Ord('0');
      if Width > (High(Int64) - D) div 10 then
        raise VmCore.ValueErr('width too big');
      Width := Width * 10 + D;
    end;
  end;
  { the precision }
  if Ch = Ord('.') then
  begin
    Prec := 0;
    Ch := BRead(C);
    if Ch = Ord('*') then
    begin
      V := BNextArg(C);
      if not (V is TVmInt) then
        raise VmCore.TypeErr('* wants int');
      Prec := PctPrecOf(V);
      if Prec < 0 then
        Prec := 0;
      Ch := BRead(C);
    end
    else if (Ch >= Ord('0')) and (Ch <= Ord('9')) then
    begin
      Prec := Ch - Ord('0');
      while True do
      begin
        Ch := BRead(C);
        if C.Exhausted then
          Break;
        if (Ch < Ord('0')) or (Ch > Ord('9')) then
          Break;
        D := Ch - Ord('0');
        if Prec > (High(Integer) - D) div 10 then
          raise VmCore.ValueErr('prec too big');
        Prec := Prec * 10 + D;
      end;
    end;
  end;
  { "h", "l" and "L" are ignored }
  if not C.Exhausted then
    if (Ch = Ord('h')) or (Ch = Ord('l')) or (Ch = Ord('L')) then
      Ch := BRead(C);
  if C.Exhausted then
    raise VmCore.ValueErr('incomplete format');
end;

{ one argument of _PyBytes_FormatEx, with its output }
procedure BFormatOne(var C: TPctBCtx);
var
  Ch, Flags, Prec, Sign, Base: Integer;
  Width: Int64;
  V: TVmObj;
  PBuf: RawByteString;
  PIndex, PLen, SubLen: Int64;
  Fill: Char;
  B: Byte;
  R: TRef;
begin
  Ch := BPeek(C);
  if Ch = Ord('%') then
  begin
    Inc(C.Pos);
    C.Out := C.Out + '%';
    Exit;
  end;
  BParseArg(C, Ch, Flags, Width, Prec);
  V := BNextArg(C);
  Sign := 0;
  Fill := ' ';
  PBuf := '';
  PIndex := 0;
  PLen := 0;
  case Ch of
    Ord('r'), Ord('a'):
      begin
        R := AsciiOf(V);
        PBuf := TextOf(Ob(R));
        PLen := Length(PBuf);
        if (Prec >= 0) and (PLen > Prec) then
          PLen := Prec;
      end;
    Ord('s'), Ord('b'):
      begin
        PBuf := BFormatObj(V);
        PLen := Length(PBuf);
        if (Prec >= 0) and (PLen > Prec) then
          PLen := Prec;
      end;
    Ord('i'), Ord('d'), Ord('u'), Ord('o'), Ord('x'), Ord('X'):
      begin
        if (V.Typ = tyInt) and (Width = -1) and (Prec = -1) and
          ((Flags and (cFSign or cFBlank)) = 0) and
          (Ch <> Ord('X')) then
        begin
          { the fast path: _PyLong_FormatBytesWriter }
          case Ch of
            Ord('o'):
              Base := 8;
            Ord('x'), Ord('X'):
              Base := 16;
          else
            Base := 10;
          end;
          C.Out := C.Out + LongFormatBase(V, Base,
            (Flags and cFAlt) <> 0);
          Exit;
        end;
        PBuf := BFormatLong(V, Flags, Prec, Chr(Ch));
        PLen := Length(PBuf);
        Sign := 1;
        if (Flags and cFZero) <> 0 then
          Fill := '0';
      end;
    Ord('e'), Ord('E'), Ord('f'), Ord('F'), Ord('g'), Ord('G'):
      begin
        if (Width = -1) and (Prec = -1) and
          ((Flags and (cFSign or cFBlank)) = 0) then
        begin
          { the fast path }
          C.Out := C.Out + BFormatFloat(V, Flags, Prec, Chr(Ch));
          Exit;
        end;
        PBuf := BFormatFloat(V, Flags, Prec, Chr(Ch));
        PLen := Length(PBuf);
        Sign := 1;
        if (Flags and cFZero) <> 0 then
          Fill := '0';
      end;
    Ord('c'):
      begin
        B := BByteConv(V);
        if Width = -1 then
        begin
          { the fast path }
          C.Out := C.Out + Chr(B);
          Exit;
        end;
        PBuf := Chr(B);
        PLen := 1;
      end;
  else
    if Ch < 0 then
      { a byte >= $80 is negative in the signed char of the C code, and
        the %c of the PyErr_Format that builds the message cannot take a
        negative ordinal: its OverflowError replaces the ValueError }
      raise VmCore.OverflowErr('character argument not in ' +
        'range(0x110000)')
    else
      raise VmCore.ValueErr('unsupported format character ''' +
        Chr(Ch) + ''' (0x' + HexOfCp(Ch) + ') at index ' +
        IntToStr(C.Pos - 1));
  end;
  { the sign }
  if Sign <> 0 then
  begin
    if (PLen > 0) and ((PBuf[PIndex + 1] = '-') or
      (PBuf[PIndex + 1] = '+')) then
    begin
      Sign := Ord(PBuf[PIndex + 1]);
      Inc(PIndex);
      Dec(PLen);
    end
    else if (Flags and cFSign) <> 0 then
      Sign := Ord('+')
    else if (Flags and cFBlank) <> 0 then
      Sign := Ord(' ')
    else
      Sign := 0;
  end;
  if Width < PLen then
    Width := PLen;
  CheckBig(Width);
  { the sign }
  if Sign <> 0 then
  begin
    if Fill <> ' ' then
      C.Out := C.Out + Chr(Sign);
    if Width > PLen then
      Dec(Width);
  end;
  { the numeric prefix of "o", "x" and "X" with # }
  if ((Flags and cFAlt) <> 0) and ((Ch = Ord('o')) or
    (Ch = Ord('x')) or (Ch = Ord('X'))) then
  begin
    if Fill <> ' ' then
    begin
      C.Out := C.Out + PBuf[PIndex + 1] + PBuf[PIndex + 2];
      Inc(PIndex, 2);
    end;
    Dec(Width, 2);
    if Width < 0 then
      Width := 0;
    Dec(PLen, 2);
  end;
  { pad left }
  if (Width > PLen) and ((Flags and cFLeft) = 0) then
  begin
    SubLen := Width - PLen;
    C.Out := C.Out + RepeatText(Fill, SubLen);
    Width := PLen;
  end;
  { with spaces the sign and the prefix come after the padding }
  if Fill = ' ' then
  begin
    if Sign <> 0 then
      C.Out := C.Out + Chr(Sign);
    if ((Flags and cFAlt) <> 0) and ((Ch = Ord('o')) or
      (Ch = Ord('x')) or (Ch = Ord('X'))) then
    begin
      C.Out := C.Out + PBuf[PIndex + 1] + PBuf[PIndex + 2];
      Inc(PIndex, 2);
    end;
  end;
  { the bytes }
  if PLen > 0 then
    C.Out := C.Out + Copy(PBuf, PIndex + 1, Integer(PLen));
  { pad right }
  if Width > PLen then
    C.Out := C.Out + RepeatText(' ', Width - PLen);
  if (C.Dict <> nil) and (C.ArgIdx < C.ArgLen) then
    raise VmCore.TypeErr('not all arguments converted during bytes ' +
      'formatting');
end;

{ _PyBytes_FormatEx with use_bytearray = 0 }
function PercentBytes(const Fmt: RawByteString; Args: TVmObj):
  RawByteString;
var
  C: TPctBCtx;
  Start: Int64;
begin
  try
    C.Args := Args;
    C.ArgsRef := nil;
    C.Dict := nil;
    C.Out := '';
    C.Exhausted := False;
    C.Fmt := Fmt;
    C.Len := Length(Fmt);
    C.Pos := 0;
    if Args is TVmTuple then
    begin
      C.ArgLen := TVmTuple(Args).Count;
      C.ArgIdx := 0;
    end
    else
    begin
      C.ArgLen := -1;
      C.ArgIdx := -2;
    end;
    if IsMappingSeam(Args) and not (Args is TVmTuple) and
      not VmCore.IsBytes(Args) and not VmCore.IsStr(Args) and
      not IsByteArrayObj(Args) then
      C.Dict := Args;
    while C.Pos < C.Len do
    begin
      if C.Fmt[C.Pos + 1] <> '%' then
      begin
        Start := C.Pos;
        while (C.Pos < C.Len) and (C.Fmt[C.Pos + 1] <> '%') do
          Inc(C.Pos);
        C.Out := C.Out + Copy(C.Fmt, Start + 1,
          Integer(C.Pos - Start));
      end
      else
      begin
        Inc(C.Pos);
        BFormatOne(C);
      end;
    end;
    if (C.ArgIdx < C.ArgLen) and (C.Dict = nil) then
      raise VmCore.TypeErr('not all arguments converted during bytes ' +
        'formatting');
    Result := C.Out;
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ ---- str.format and the _string functions, unicode_format.h ---- }

const
  { the auto numbering states }
  ANS_INIT = 0;
  ANS_AUTO = 1;
  ANS_MANUAL = 2;

type
  { keeps track of the auto numbering, and which number field we're on }
  TAutoNumber = record
    State: Integer;
    FieldNumber: Int64;
  end;
  PAutoNumber = ^TAutoNumber;

  { what MarkupIterator_next gives: ranges into the code points }
  TMarkupItem = record
    LitFirst, LitLast: Int64;
    FieldPresent: Boolean;
    NameFirst, NameLast: Int64;
    HasSpec: Boolean;
    SpecFirst, SpecLast: Int64;
    Conversion: Integer;
    SpecExpanding: Boolean;
  end;

  { formatteriterobject }
  TVmFormatIter = class(TVmObj)
  public
    Str: TRef;
    Pos: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { fieldnameiterobject }
  TVmFieldNameIter = class(TVmObj)
  public
    Str: TRef;
    Index: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyFormatterIter, tyFieldNameIter: TVmType;

procedure TVmFormatIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  V(Ob(Str));
end;

procedure TVmFormatIter.ClearRefs;
begin
  inherited ClearRefs;
  Str := nil;
end;

procedure TVmFieldNameIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  V(Ob(Str));
end;

procedure TVmFieldNameIter.ClearRefs;
begin
  inherited ClearRefs;
  Str := nil;
end;

{ get_integer: the value of the code points [First, Last), or -1 when
  they are not a decimal number }
function GetFieldInteger(const Cps: TIntArray; First, Last: Int64): Int64;
var
  Acc, Digit: Int64;
  I: Int64;
begin
  if First >= Last then
    Exit(-1);
  Acc := 0;
  for I := First to Last - 1 do
  begin
    Digit := CpDecimal(Cps[I]);
    if Digit < 0 then
      Exit(-1);
    if Acc > (High(Int64) - Digit) div 10 then
      raise VmCore.ValueErr('Too many decimal digits in format string');
    Acc := Acc * 10 + Digit;
  end;
  Result := Acc;
end;

{ autonumber_state_error }
procedure AutoNumberStateError(State: Integer; FieldNameIsEmpty: Boolean);
begin
  if State = ANS_MANUAL then
  begin
    if FieldNameIsEmpty then
      raise VmCore.ValueErr('cannot switch from manual field ' +
        'specification to automatic field numbering');
  end
  else if not FieldNameIsEmpty then
    raise VmCore.ValueErr('cannot switch from automatic field numbering ' +
      'to manual field specification');
end;

{ parse_field: the field name, the conversion and the format spec;
  Pos is left after the closing brace }
procedure ParseField(const Cps: TIntArray; var Pos: Int64; Last: Int64;
  var Item: TMarkupItem);
var
  C: Integer;
  Count: Int64;
begin
  Item.NameFirst := Pos;
  C := 0;
  { the field name, until the end or a ':' or '!' }
  while Pos < Last do
  begin
    C := Cps[Pos];
    Inc(Pos);
    case C of
      Ord('{'):
        raise VmCore.ValueErr('unexpected ''{'' in field name');
      Ord('['):
        while (Pos < Last) and (Cps[Pos] <> Ord(']')) do
          Inc(Pos);
      Ord('}'), Ord(':'), Ord('!'):
        Break;
    end;
  end;
  Item.NameLast := Pos - 1;
  if (C = Ord('!')) or (C = Ord(':')) then
  begin
    { a conversion specifier and/or a format spec }
    if C = Ord('!') then
    begin
      if Pos >= Last then
        raise VmCore.ValueErr('end of string while looking for ' +
          'conversion specifier');
      Item.Conversion := Cps[Pos];
      Inc(Pos);
      if Pos < Last then
      begin
        C := Cps[Pos];
        Inc(Pos);
        if C = Ord('}') then
          Exit;
        if C <> Ord(':') then
          raise VmCore.ValueErr('expected '':'' after conversion ' +
            'specifier');
      end;
    end;
    Item.HasSpec := True;
    Item.SpecFirst := Pos;
    Count := 1;
    while Pos < Last do
    begin
      C := Cps[Pos];
      Inc(Pos);
      if C = Ord('{') then
      begin
        Item.SpecExpanding := True;
        Inc(Count);
      end
      else if C = Ord('}') then
      begin
        Dec(Count);
        if Count = 0 then
        begin
          Item.SpecLast := Pos - 1;
          Exit;
        end;
      end;
    end;
    raise VmCore.ValueErr('unmatched ''{'' in format spec');
  end
  else if C <> Ord('}') then
    raise VmCore.ValueErr('expected ''}'' before end of string');
end;

{ MarkupIterator_next: 1 at the end, 2 with an item }
function MarkupNext(const Cps: TIntArray; var Pos: Int64; Last: Int64;
  out Item: TMarkupItem): Integer;
var
  Start, Len: Int64;
  C: Integer;
  AtEnd, MarkupFollows: Boolean;
begin
  Item.LitFirst := 0;
  Item.LitLast := 0;
  Item.FieldPresent := False;
  Item.NameFirst := 0;
  Item.NameLast := 0;
  Item.HasSpec := False;
  Item.SpecFirst := 0;
  Item.SpecLast := 0;
  Item.Conversion := 0;
  Item.SpecExpanding := False;
  if Pos >= Last then
    Exit(1);
  Start := Pos;
  C := 0;
  MarkupFollows := False;
  { the literal text, until a brace }
  while Pos < Last do
  begin
    C := Cps[Pos];
    Inc(Pos);
    if (C = Ord('{')) or (C = Ord('}')) then
    begin
      MarkupFollows := True;
      Break;
    end;
  end;
  AtEnd := Pos >= Last;
  Len := Pos - Start;
  if C = Ord('}') then
  begin
    if AtEnd then
      raise VmCore.ValueErr('Single ''}'' encountered in format string');
    if Cps[Pos] <> Ord('}') then
      raise VmCore.ValueErr('Single ''}'' encountered in format string');
  end;
  if AtEnd and (C = Ord('{')) then
    raise VmCore.ValueErr('Single ''{'' encountered in format string');
  if not AtEnd then
  begin
    if Cps[Pos] = C then
    begin
      { an escaped brace: the literal keeps one of them }
      Inc(Pos);
      MarkupFollows := False;
    end
    else
      { the brace begins the markup and is not literal }
      Dec(Len);
  end;
  Item.LitFirst := Start;
  Item.LitLast := Start + Len;
  if not MarkupFollows then
    Exit(2);
  Item.FieldPresent := True;
  ParseField(Cps, Pos, Last, Item);
  Result := 2;
end;

{ field_name_split: PartFirst/PartLast are the part before the first
  '.' or '[', FirstIdx its value as an integer or -1, RestIndex where
  the iterator of the rest starts }
procedure FieldNameSplitF(const Cps: TIntArray; First, Last: Int64;
  out PartFirst, PartLast, FirstIdx, RestIndex: Int64;
  AutoNumber: PAutoNumber);
var
  I: Int64;
  C: Integer;
  FieldNameIsEmpty, UsingNumeric: Boolean;
begin
  { the part up to the first '.' or '[' }
  I := First;
  while I < Last do
  begin
    C := Cps[I];
    Inc(I);
    if (C = Ord('[')) or (C = Ord('.')) then
    begin
      Dec(I);
      Break;
    end;
  end;
  PartFirst := First;
  PartLast := I;
  RestIndex := I;
  FirstIdx := GetFieldInteger(Cps, PartFirst, PartLast);
  FieldNameIsEmpty := PartFirst >= PartLast;
  UsingNumeric := FieldNameIsEmpty or (FirstIdx <> -1);
  if AutoNumber <> nil then
  begin
    if (AutoNumber^.State = ANS_INIT) and UsingNumeric then
      if FieldNameIsEmpty then
        AutoNumber^.State := ANS_AUTO
      else
        AutoNumber^.State := ANS_MANUAL;
    if UsingNumeric then
      AutoNumberStateError(AutoNumber^.State, FieldNameIsEmpty);
    if FieldNameIsEmpty then
    begin
      FirstIdx := AutoNumber^.FieldNumber;
      AutoNumber^.FieldNumber := AutoNumber^.FieldNumber + 1;
    end;
  end;
end;

{ FieldNameIterator_next: 1 at the end, 2 with a value }
function FieldNext(const Cps: TIntArray; var Index: Int64; Last: Int64;
  out IsAttr: Boolean; out NameIdx: Int64;
  out NameFirst, NameLast: Int64): Integer;
var
  C: Integer;
  BracketSeen: Boolean;
begin
  if Index >= Last then
    Exit(1);
  C := Cps[Index];
  Inc(Index);
  case C of
    Ord('.'):
      begin
        { an attribute: everything until '.' or '[' }
        IsAttr := True;
        NameFirst := Index;
        while Index < Last do
        begin
          C := Cps[Index];
          Inc(Index);
          if (C = Ord('[')) or (C = Ord('.')) then
          begin
            Dec(Index);
            Break;
          end;
        end;
        NameLast := Index;
        NameIdx := -1;
      end;
    Ord('['):
      begin
        { an item: everything until ']' }
        IsAttr := False;
        NameFirst := Index;
        BracketSeen := False;
        while Index < Last do
        begin
          C := Cps[Index];
          Inc(Index);
          if C = Ord(']') then
          begin
            BracketSeen := True;
            Break;
          end;
        end;
        if not BracketSeen then
          raise VmCore.ValueErr('Missing '']'' in format string');
        NameLast := Index - 1;
        NameIdx := GetFieldInteger(Cps, NameFirst, NameLast);
      end;
  else
    raise VmCore.ValueErr('Only ''.'' or ''['' may follow '']'' in ' +
      'format field specifier');
  end;
  if NameFirst = NameLast then
    raise VmCore.ValueErr('Empty attribute in format string');
  Result := 2;
end;

{ get_field_object: the object inside the braces, before the format
  spec }
function GetFieldObject(const Cps: TIntArray; First, Last: Int64;
  Args, Kwargs: TVmObj; AutoNumber: PAutoNumber): TRef;
var
  PartFirst, PartLast, FirstIdx, RestIndex: Int64;
  Index, NameIdx, NameFirst, NameLast: Int64;
  IsAttr: Boolean;
  Obj, Tmp, Key: TRef;
  Ok: Integer;
  O: TVmObj;
begin
  FieldNameSplitF(Cps, First, Last, PartFirst, PartLast, FirstIdx,
    RestIndex, AutoNumber);
  if FirstIdx = -1 then
  begin
    { look up in kwargs }
    Key := NewStrOf(CpRange(Cps, PartFirst, PartLast - PartFirst));
    if Kwargs = nil then
      raise VmCore.KeyErr(Ob(Key));
    Obj := GetItemSeam(Kwargs, Ob(Key));
  end
  else
  begin
    { look up in args }
    if Args = nil then
      raise VmCore.ValueErr('Format string contains positional fields');
    try
      Obj := VmCore.SeqItem(Args, FirstIdx);
    except
      on EVmError do
        raise VmCore.IndexErr(Format('Replacement index %d out of ' +
          'range for positional args tuple', [FirstIdx]));
    end;
  end;
  { the rest of the field name }
  Index := RestIndex;
  while True do
  begin
    Ok := FieldNext(Cps, Index, Last, IsAttr, NameIdx, NameFirst,
      NameLast);
    if Ok = 1 then
      Break;
    O := Ob(Obj);
    Key := NewStrOf(CpRange(Cps, NameFirst, NameLast - NameFirst));
    if IsAttr then
      Tmp := VmCore.GetAttr(O, Ob(Key))
    else if NameIdx = -1 then
      Tmp := GetItemSeam(O, Ob(Key))
    else if not (O is TVmDict) and (O.Typ.S[sqItem] <> nil) then
      Tmp := VmCore.SeqItem(O, NameIdx)
    else
      Tmp := GetItemSeam(O, Ob(VmCore.NewInt(NameIdx)));
    Obj := Tmp;
  end;
  Result := Obj;
end;

{ do_conversion: the !r, !s and !a conversions }
function DoConversion(Obj: TVmObj; Conversion: Integer): TRef;
begin
  case Conversion of
    Ord('r'):
      Result := VmCore.Repr(Obj);
    Ord('s'):
      Result := VmCore.Str(Obj);
    Ord('a'):
      Result := AsciiOf(Obj);
  else
    if (Conversion > 32) and (Conversion < 127) then
      raise VmCore.ValueErr('Unknown conversion specifier ' +
        CpText(Conversion))
    else
      raise VmCore.ValueErr('Unknown conversion specifier \x' +
        HexOfCp(Conversion));
  end;
end;

{ render_field: fieldobj.__format__(format_spec), with the fast path
  for the types whose formatter is known exactly }
function RenderField(FieldObj: TVmObj; const Spec: string): string;
var
  R: TRef;
  C: VmNum.TVmComplex;
begin
  if FieldObj.Typ = tyStr then
    Exit(FormatStrSpec(TextOf(FieldObj), Spec));
  if FieldObj.Typ = tyInt then
    Exit(FormatIntSpec(FieldObj, Spec));
  if FieldObj.Typ = tyFloat then
    Exit(FormatFloatSpec(TVmFloat(FieldObj).V, Spec));
  if FieldObj.Typ = VmNum.tyComplex then
  begin
    C := VmNum.TVmComplex(FieldObj);
    Exit(FormatComplexSpec(C.Re, C.Im, Spec));
  end;
  R := FormatValue(FieldObj, Spec);
  Result := TextOf(Ob(R));
end;

{ output_markup }
function OutputMarkup(const Cps: TIntArray; const Item: TMarkupItem;
  Args, Kwargs: TVmObj; Depth: Integer;
  AutoNumber: PAutoNumber): string; forward;

{ build_string }
function BuildString(const Cps: TIntArray; First, Last: Int64;
  Args, Kwargs: TVmObj; Depth: Integer;
  AutoNumber: PAutoNumber): string;
var
  Pos: Int64;
  Item: TMarkupItem;
  R: Integer;
  Acc: string;
begin
  if Depth <= 0 then
    raise VmCore.ValueErr('Max string recursion exceeded');
  Acc := '';
  Pos := First;
  while True do
  begin
    R := MarkupNext(Cps, Pos, Last, Item);
    if R = 1 then
      Break;
    if Item.LitLast > Item.LitFirst then
      Acc := Acc + CpRange(Cps, Item.LitFirst,
        Item.LitLast - Item.LitFirst);
    if Item.FieldPresent then
      Acc := Acc + OutputMarkup(Cps, Item, Args, Kwargs, Depth,
        AutoNumber);
  end;
  Result := Acc;
end;

{ output_markup: one field with its conversion and format spec }
function OutputMarkup(const Cps: TIntArray; const Item: TMarkupItem;
  Args, Kwargs: TVmObj; Depth: Integer;
  AutoNumber: PAutoNumber): string;
var
  FieldObj, Tmp: TRef;
  Spec: string;
begin
  FieldObj := GetFieldObject(Cps, Item.NameFirst, Item.NameLast, Args,
    Kwargs, AutoNumber);
  if Item.Conversion <> 0 then
  begin
    Tmp := DoConversion(Ob(FieldObj), Item.Conversion);
    FieldObj := Tmp;
  end;
  if Item.SpecExpanding then
    { the format spec is itself a format string }
    Spec := BuildString(Cps, Item.SpecFirst, Item.SpecLast, Args, Kwargs,
      Depth - 1, AutoNumber)
  else if Item.HasSpec then
    Spec := CpRange(Cps, Item.SpecFirst, Item.SpecLast - Item.SpecFirst)
  else
    Spec := '';
  Result := RenderField(Ob(FieldObj), Spec);
end;

{ do_string_format }
function DoStringFormat(S: TVmObj; Args, Kwargs: TVmObj): TRef;
var
  Cps: TIntArray;
  AutoNumber: TAutoNumber;
begin
  try
    Cps := TVmStr(S).Cps;
    AutoNumber.State := ANS_INIT;
    AutoNumber.FieldNumber := 0;
    Result := NewStrOf(BuildString(Cps, 0, Length(Cps), Args, Kwargs, 2,
      @AutoNumber));
  except
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
end;

{ str.format }
function StrFormatMethod(S: TVmObj; const A: TArgs): TRef;
var
  Refs: TRefs;
  I: Integer;
  ArgsRef, KwRef: TRef;
  D: TVmDict;
begin
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  ArgsRef := VmCore.NewTuple(Refs);
  KwRef := nil;
  if A.NKw > 0 then
  begin
    KwRef := VmCore.NewDict;
    D := VmCore.DictOf(KwRef);
    for I := 0 to A.NKw - 1 do
      D.Put(A.Kw.Item(I), A.Arg(A.N + I));
  end;
  Result := DoStringFormat(S, Ob(ArgsRef), Ob(KwRef));
end;

{ str.format_map }
function StrFormatMapMethod(S: TVmObj; const A: TArgs): TRef;
begin
  Result := DoStringFormat(S, nil, A.Arg(0));
end;

{ formatteriter_next: (literal, field_name, format_spec, conversion) }
function FormatIterNext(S: TVmObj): TRef;
var
  It: TVmFormatIter;
  Cps: TIntArray;
  Item: TMarkupItem;
  R: Integer;
  Lit, Name, Spec, Conv: TRef;
  Refs: TRefs;
begin
  It := TVmFormatIter(S);
  Cps := TVmStr(Ob(It.Str)).Cps;
  R := MarkupNext(Cps, It.Pos, Length(Cps), Item);
  if R = 1 then
    Exit(nil);
  Lit := NewStrOf(CpRange(Cps, Item.LitFirst,
    Item.LitLast - Item.LitFirst));
  if Item.FieldPresent then
    Name := NewStrOf(CpRange(Cps, Item.NameFirst,
      Item.NameLast - Item.NameFirst))
  else
    Name := VmCore.None;
  if Item.FieldPresent then
  begin
    if Item.HasSpec then
      Spec := NewStrOf(CpRange(Cps, Item.SpecFirst,
        Item.SpecLast - Item.SpecFirst))
    else
      Spec := VmCore.NewStr('');
  end
  else
    Spec := VmCore.None;
  if Item.Conversion = 0 then
    Conv := VmCore.None
  else
    Conv := NewStrOf(CpText(Item.Conversion));
  SetLength(Refs, 4);
  Refs[0] := Lit;
  Refs[1] := Name;
  Refs[2] := Spec;
  Refs[3] := Conv;
  Result := VmCore.NewTuple(Refs);
end;

{ fieldnameiter_next: (is_attr, value) }
function FieldNameIterNext(S: TVmObj): TRef;
var
  It: TVmFieldNameIter;
  Cps: TIntArray;
  IsAttr: Boolean;
  NameIdx, NameFirst, NameLast: Int64;
  R: Integer;
  Refs: TRefs;
begin
  It := TVmFieldNameIter(S);
  Cps := TVmStr(Ob(It.Str)).Cps;
  R := FieldNext(Cps, It.Index, Length(Cps), IsAttr, NameIdx, NameFirst,
    NameLast);
  if R = 1 then
    Exit(nil);
  SetLength(Refs, 2);
  Refs[0] := VmCore.NewBool(IsAttr);
  if NameIdx <> -1 then
    Refs[1] := VmCore.NewInt(NameIdx)
  else
    Refs[1] := NewStrOf(CpRange(Cps, NameFirst, NameLast - NameFirst));
  Result := VmCore.NewTuple(Refs);
end;

{ formatter_parser of the _string module }
function FormatterParser(S: TVmObj): TRef;
var
  It: TVmFormatIter;
begin
  if not VmCore.IsStr(S) then
    raise VmCore.TypeErr('expected str, got ' + S.Typ.Name);
  It := TVmFormatIter.Create(tyFormatterIter);
  It.Str := S;
  It.Pos := 0;
  Result := It;
  It.Track;
end;

{ formatter_field_name_split of the _string module }
function FormatterFieldNameSplit(S: TVmObj): TRef;
var
  Cps: TIntArray;
  PartFirst, PartLast, FirstIdx, RestIndex: Int64;
  It: TVmFieldNameIter;
  Refs: TRefs;
begin
  if not VmCore.IsStr(S) then
    raise VmCore.TypeErr('expected str, got ' + S.Typ.Name);
  Cps := TVmStr(S).Cps;
  FieldNameSplitF(Cps, 0, Length(Cps), PartFirst, PartLast, FirstIdx,
    RestIndex, nil);
  It := TVmFieldNameIter.Create(tyFieldNameIter);
  It.Str := S;
  It.Index := RestIndex;
  SetLength(Refs, 2);
  if FirstIdx <> -1 then
    Refs[0] := VmCore.NewInt(FirstIdx)
  else
    Refs[0] := NewStrOf(CpRange(Cps, PartFirst, PartLast - PartFirst));
  Refs[1] := It;
  Result := VmCore.NewTuple(Refs);
  It.Track;
end;

{ ---- the beginning of the format part ---- }

procedure InitFormat;
var
  T: TVmType;
begin
  { str.format and str.format_map }
  VmCore.AddMethod(tyStr, 'format', @StrFormatMethod, mkAny);
  VmCore.AddMethod(tyStr, 'format_map', @StrFormatMapMethod, mkOne);
  VmCore.TypeModified(tyStr);
  { the hooks of VmNum }
  VmNum.FormatIntHook := @FormatIntSpec;
  VmNum.FormatFloatHook := @FloatHook;
  VmNum.FormatComplexHook := @ComplexHook;
  { the iterators of the _string functions }
  tyFormatterIter := VmCore.NewStatic('formatteriterator', nil,
    TVmFormatIter, []);
  T := tyFormatterIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @FormatIterNext;
  VmCore.ReadyType(T);
  tyFieldNameIter := VmCore.NewStatic('fieldnameiterator', nil,
    TVmFieldNameIter, []);
  T := tyFieldNameIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @FieldNameIterNext;
  VmCore.ReadyType(T);
end;

function BytesRepr(const S: RawByteString): string;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function BytesOf(O: TVmObj): RawByteString;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function NewByteArray(const S: RawByteString): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

function NewMemoryView(O: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

end.
