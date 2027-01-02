unit VmText;

{ VmText - str, bytes, bytearray and memoryview of the virtual machine, and
  the format mini-language.

  A translation of Objects/unicodeobject.c, bytesobject.c, bytes_methods.c,
  bytearrayobject.c, memoryobject.c, Python/formatter_unicode.c and
  Objects/stringlib/unicode_format.h of CPython v3.12.13. The texts are in
  UTF-8; the units PyStr, StringX and Codecs do the work where they can.

  Adaptations:
  - The unit writes the types str, bytes, bytearray and memoryview with
    their methods and iterators, and the whole format part; InitStr,
    InitBytes, InitByteArray, InitMemoryView and InitFormat register
    them, and NewBytes, BytesOf, BytesRepr, NewByteArray and
    NewMemoryView make the objects.
  - The bytes and bytearray parts translate bytesobject.c,
    bytes_methods.c, bytearrayobject.c and the stringlib headers those
    files include. The searches are naive scans, not the Two-Way
    algorithm of fastsearch.h, and the bloom filters are not ported;
    both give the same results. The 512-byte threshold of
    _PyBytesWriter, above which the C code over-allocates, is not
    modeled; the over-allocation shows only in __alloc__. A join whose
    sequence changes size during the iteration raises no RuntimeError
    here. The bytes_warning config (-b) does not exist, so str(bytes)
    never warns.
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
    the repr of the bytes, which the bytes part provides.
  - A bytes object keeps the empty and the 256 one-byte singletons of
    CHARACTERS; VmCore.NewBytes does not, so the singletons exist only
    on the paths of this unit.
  - The buffer protocol has no flags: PyBUF_SIMPLE, PyBUF_FULL_RO and
    the rest are not modeled. The sBuffer slot of a memoryview is
    PyBUF_SIMPLE, which needs a C-contiguous view and gives the physical
    bytes; the readers that CPython serves with PyBUF_FULL_RO (bytes(mv),
    bytearray(mv), a bytearray slice assignment, %s and %b) take the
    logical C order through MvToContiguous. A transient GetBuffer does
    not count as an export, except the self-export of
    bytearray += memoryview(ba) and the protection of bytes.join.
  - A memoryview has no managed buffer: TVmMemoryView.Obj is always the
    root exporter (a bytes or a bytearray), a chained view copies the
    view fields, and the Views counter of the root counts the live
    views, which is what makes the resize check give "Existing exports
    of data: object cannot be re-sized". There are no suboffsets and no
    restricted views; the per-view export count is not tracked, so the
    "memoryview has %zd exported buffers" error of release is
    unreachable. memory_richcompare unpacks and compares directly
    instead of falling back to the struct module. A weak reference to
    a memoryview is not supported (tfWeak is not set).
  - __alloc__ and __sizeof__ model ob_alloc with Alloc and LogOffset; a
    bytearray that fails to build from a list keeps the zero fill of
    its allocation instead of the garbage of the C code. }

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
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { PyByteArrayObject: a TVmBytes with the allocation that
    bytearrayobject.c keeps; LogOffset is the logical start of the data
    inside the allocation (ob_start - ob_bytes) }
  TVmByteArray = class(TVmBytes)
  public
    Alloc, LogOffset: Int64;
  end;

  { memoryiterobject: the iterator of a memoryview; Seq is nil when it is
    through }
  TVmMemIter = class(TVmObj)
  public
    Seq: TRef;
    Index, Len: Int64;
    Fmt: string;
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
  { _PyMemoryIter_Type: the iterator of a memoryview }
  tyMemoryIter: TVmType;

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
{ the singleton of one byte, CHARACTERS of bytesobject.c }
function ByteCharOf(C: Byte): TRef;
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
  Math, MathX, BigNum, UnicodeDataX, PyHash;

const
  { the highest code point }
  MaxCp = $10FFFF;

{ the format part, whose body is at the end of the unit; str.__format__ of
  the first part calls it with the object, so that an error names the type
  of a subclass }
function FormatStrSpecOf(S: TVmObj; const Spec: string): string; forward;

{ BufferOf is defined with the bytes part, below the str part that calls
  it for str(x, encoding) }
function BufferOf(O: TVmObj): RawByteString; forward;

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
  { stringlib_parse_args_finds of find.h, for a METH_VARARGS method:
    the keyword error of cfunction_call_varargs says the bare ml_name }
  if A.NKw > 0 then
    VmCore.CheckNoKw(Name, A);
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
  VmCore.PyVisit(V, Seq);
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
    Result := VmCore.Tuple2(Ob(F),
      Ob(VmCore.Tuple1(Ob(VmCore.EmptyStr))));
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
      try
        B := BufferOf(X);
      except
        on EVmError do
          raise VmCore.TypeErr('decoding to str: need a bytes-like ' +
            'object, ' + Copy(X.Typ.Name, 1, 80) + ' found');
      end;
      if B = '' then
        R := VmCore.NewStr('')
      else
        R := DecodeBytes(B, Enc, Err);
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
  tyStrIter.BasicSize := 32;
  T := tyStrIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StrIterNext;
  VmCore.AddMethod(T, '__length_hint__', @StrIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @StrIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @StrIterSetState, mkOne);
  VmCore.ReadyType(T);
  tyStrAsciiIter := VmCore.NewStatic('str_ascii_iterator', nil, TVmStrIter,
    []);
  tyStrAsciiIter.BasicSize := 32;
  T := tyStrAsciiIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StrIterNext;
  VmCore.AddMethod(T, '__length_hint__', @StrIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @StrIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @StrIterSetState, mkOne);
  VmCore.ReadyType(T);
end;

{ ==== the low level of memoryview: Objects/memoryobject.c ==== }

{ CHECK_RELEASED }
procedure MvCheckReleased(MV: TVmMemoryView);
begin
  if MV.Released then
    raise VmCore.ValueErr('operation forbidden on released memoryview ' +
      'object');
end;

{ the data of the root exporter plus the offset of the view }
function MvPtr(MV: TVmMemoryView): PByte;
var
  Buf: TBufInfo;
begin
  if MV.ByteLen = 0 then
    Exit(nil);
  if not VmCore.GetBuffer(Ob(MV.Obj), Buf) then
    raise VmCore.SystemErr('memoryview: the exporter has no buffer');
  Result := PByte(PtrUInt(Buf.P) + PtrUInt(MV.Offset));
end;

{ _IsCContiguous of abstract.c; a view here never has suboffsets }
function MvCContiguous(MV: TVmMemoryView): Boolean;
var
  I, N: Integer;
  Sd, Dim: Int64;
begin
  N := Length(MV.Shape);
  if (MV.ByteLen = 0) or (N = 0) then
    Exit(True);
  Sd := MV.ItemSize;
  for I := N - 1 downto 0 do
  begin
    Dim := MV.Shape[I];
    if (Dim > 1) and (MV.Strides[I] <> Sd) then
      Exit(False);
    Sd := Sd * Dim;
  end;
  Result := True;
end;

{ _IsFortranContiguous of abstract.c }
function MvFContiguous(MV: TVmMemoryView): Boolean;
var
  I, N: Integer;
  Sd, Dim: Int64;
begin
  N := Length(MV.Shape);
  if (MV.ByteLen = 0) or (N = 0) then
    Exit(True);
  Sd := MV.ItemSize;
  for I := 0 to N - 1 do
  begin
    Dim := MV.Shape[I];
    if (Dim > 1) and (MV.Strides[I] <> Sd) then
      Exit(False);
    Sd := Sd * Dim;
  end;
  Result := True;
end;

{ the physical bytes of a view, as a PyBUF_SIMPLE request gets them }

{ ==== memoryview: Objects/memoryobject.c ==== }

{ a pointer Off bytes ahead of P; negative offsets wrap, as in C }
function MvAt(P: PByte; Off: Int64): PByte; inline;
begin
  Result := PByte(PtrUInt(P) + PtrUInt(Off));
end;

{ init_flags of memoryobject.c: the C bit of the flags of a view. This is
  not _IsCContiguous: for one dimension the flags take the fast test
  MV_CONTIGUOUS_NDIM1, so a view of length 0 whose stride is not the
  itemsize is not C-contiguous here, while _IsCContiguous says it is. }
function MvFlagsC(MV: TVmMemoryView): Boolean;
var
  N: Integer;
begin
  N := Length(MV.Shape);
  if N = 0 then
    Exit(True);
  if N = 1 then
    Exit((MV.Shape[0] = 1) or (MV.Strides[0] = MV.ItemSize));
  Result := MvCContiguous(MV);
end;

{ the Fortran bit of init_flags }
function MvFlagsF(MV: TVmMemoryView): Boolean;
var
  N: Integer;
begin
  N := Length(MV.Shape);
  if N = 0 then
    Exit(True);
  if N = 1 then
    Exit((MV.Shape[0] = 1) or (MV.Strides[0] = MV.ItemSize));
  Result := MvFContiguous(MV);
end;

{ zero_in_shape of memoryobject.c }
function MvZeroInShape(MV: TVmMemoryView): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(MV.Shape) do
    if MV.Shape[I] = 0 then
      Exit(True);
  Result := False;
end;

{ get_native_fmtchar of memoryobject.c: the itemsize of a native single
  character format with an optional '@', or -1 when it is not one }
function MvFmtSize(const Fmt: string; out C: Char): Int64;
var
  F: string;
begin
  C := #0;
  F := Fmt;
  if (Length(F) > 0) and (F[1] = '@') then
    Delete(F, 1, 1);
  if Length(F) <> 1 then
    Exit(-1);
  C := F[1];
  case C of
    'c', 'b', 'B', '?':
      Result := 1;
    'h', 'H', 'e':
      Result := 2;
    'i', 'I', 'f':
      Result := 4;
    'l', 'L', 'q', 'Q', 'n', 'N', 'd', 'P':
      Result := 8;
  else
    Result := -1;
  end;
end;

{ IS_BYTE_FORMAT of memoryobject.c }
function MvIsByteFmt(C: Char): Boolean; inline;
begin
  Result := (C = 'b') or (C = 'B') or (C = 'c');
end;

{ adjust_fmt of memoryobject.c: the one character of the format, without
  the '@'; a longer format is not supported }
function MvAdjustFmt(MV: TVmMemoryView): string;
var
  F: string;
begin
  F := MV.Fmt;
  if (Length(F) > 0) and (F[1] = '@') then
    Delete(F, 1, 1);
  if Length(F) = 1 then
    Exit(F);
  raise VmCore.ErrOf(VmCore.exNotImplementedError,
    'memoryview: unsupported format ' + MV.Fmt);
end;

{ a double from its bits, for the infinities and NaNs of the half float }
{ a double from its bits; MvDblNeg sets the sign bit }
function MvDblBits(Bits: QWord): Double;
begin
  Move(Bits, Result, 8);
end;

function MvDblNeg(Bits: QWord): QWord; inline;
begin
  Result := Bits or (QWord(1) shl 63);
end;

{ PyFloat_Unpack2 of floatobject.c, little endian }
function MvUnpack2(P: PByte): Double;
var
  B0, B1: Byte;
  Sign: Boolean;
  E: Integer;
  F: UInt32;
  X: Double;
begin
  B0 := P[0];
  B1 := P[1];
  Sign := (B1 and $80) <> 0;
  E := (B1 and $7C) shr 2;
  F := (UInt32(B1 and $03) shl 8) or UInt32(B0);
  if E = $1F then
  begin
    if F = 0 then
    begin
      if Sign then
        Exit(MvDblBits(MvDblNeg($7FF0000000000000)))
      else
        Exit(MvDblBits($7FF0000000000000));
    end;
    if Sign then
      Exit(MvDblBits(MvDblNeg($7FF8000000000000)))
    else
      Exit(MvDblBits($7FF8000000000000));
  end;
  X := F / 1024.0;
  if E = 0 then
    E := -14
  else
  begin
    X := X + 1.0;
    E := E - 15;
  end;
  X := MathX.Ldexp(X, E);
  if Sign then
    X := -X;
  Result := X;
end;

{ PyFloat_Pack2 of floatobject.c, little endian; the OverflowError of the
  C code is raised here and fixed by the caller, as pack_single does }
procedure MvPack2(X: Double; P: PByte);
var
  Inx: QWord;
  Sign: Boolean;
  E: Integer;
  F: Double;
  B: UInt32;
  Bits: QWord;
begin
  Move(X, Inx, 8);
  Sign := (Inx shr 63) <> 0;
  if X = 0.0 then
  begin
    E := 0;
    B := 0;
  end
  else if Math.IsInfinite(X) then
  begin
    E := $1F;
    B := 0;
  end
  else if Math.IsNan(X) then
  begin
    E := $1F;
    B := 512;
  end
  else
  begin
    if Sign then
      X := -X;
    MathX.Frexp(X, F, E);
    if (F < 0.5) or (F >= 1.0) then
      raise VmCore.SystemErr('frexp() result out of range');
    F := F * 2.0;
    Dec(E);
    if E >= 16 then
      raise VmCore.OverflowErr('float too large to pack with e format')
    else if E < -25 then
    begin
      F := 0.0;
      E := 0;
    end
    else if E < -14 then
    begin
      F := MathX.Ldexp(F, 14 + E);
      E := 0;
    end
    else
    begin
      E := E + 15;
      F := F - 1.0;
    end;
    F := F * 1024.0;
    B := Trunc(F);
    if (F - B > 0.5) or ((F - B = 0.5) and (B mod 2 = 1)) then
    begin
      Inc(B);
      if B = 1024 then
      begin
        B := 0;
        Inc(E);
        if E = 31 then
          raise VmCore.OverflowErr(
            'float too large to pack with e format');
      end;
    end;
  end;
  Bits := (QWord(B) and $3FF) or (QWord(E and $1F) shl 10) or
    (QWord(Ord(Sign)) shl 15);
  P[0] := Byte(Bits and $FF);
  P[1] := Byte((Bits shr 8) and $FF);
end;

{ type_error_int and value_error_int of memoryobject.c }
procedure MvTypeErrInt(const Fmt: string);
begin
  raise VmCore.TypeErr('memoryview: invalid type for format ''' + Fmt +
    '''');
end;

procedure MvValueErrInt(const Fmt: string);
begin
  raise VmCore.ValueErr('memoryview: invalid value for format ''' + Fmt +
    '''');
end;

{ fix_error_int of memoryobject.c: re-raise E as the type or the value
  message of the format, or let it through }
procedure MvFixIntError(E: EVmError; const Fmt: string);
begin
  if VmCore.ErrIs(E, VmCore.exTypeError) then
    MvTypeErrInt(Fmt)
  else if VmCore.ErrIs(E, VmCore.exOverflowError) or
    VmCore.ErrIs(E, VmCore.exValueError) then
    MvValueErrInt(Fmt)
  else
    raise E;
end;

{ an unsigned 64 bit value of a big int; False when it is negative or does
  not fit into 64 bits }
function MvBigUInt64(const B: TBigNum; out V: UInt64): Boolean;
var
  S: string;
  Code: Integer;
begin
  if B.Negative then
    Exit(False);
  S := BigNum.BigToString(B);
  Val(S, V, Code);
  Result := Code = 0;
end;

{ unpack_single of memoryobject.c: the object of the item at P }
function MvUnpackSingle(MV: TVmMemoryView; P: PByte;
  const Fmt: string): TRef;
var
  C: Char;
  B: Byte;
  W: Word;
  DW: LongWord;
  Q: QWord;
  SI: SmallInt;
  LI: LongInt;
  I64: Int64;
  Sgl: Single;
  Dbl: Double;
begin
  if MV <> nil then
    MvCheckReleased(MV);
  C := Fmt[1];
  case C of
    'B':
      Exit(VmCore.NewInt(P[0]));
    'b':
      Exit(VmCore.NewInt(ShortInt(P[0])));
    'h':
      begin
        Move(P^, SI, 2);
        Exit(VmCore.NewInt(SI));
      end;
    'H':
      begin
        Move(P^, W, 2);
        Exit(VmCore.NewInt(W));
      end;
    'i':
      begin
        Move(P^, LI, 4);
        Exit(VmCore.NewInt(LI));
      end;
    'I':
      begin
        Move(P^, DW, 4);
        Exit(VmCore.NewInt(DW));
      end;
    'l', 'q', 'n':
      begin
        Move(P^, I64, 8);
        Exit(VmCore.NewInt(I64));
      end;
    'L', 'Q', 'N', 'P':
      begin
        Move(P^, Q, 8);
        if Q <= QWord(High(Int64)) then
          Exit(VmCore.NewInt(Int64(Q)));
        Exit(VmCore.NewBig(BigNum.BigFromUInt64(Q)));
      end;
    '?':
      Exit(VmCore.NewBool(P[0] <> 0));
    'f':
      begin
        Move(P^, Sgl, 4);
        Exit(VmCore.NewFloat(Sgl));
      end;
    'd':
      begin
        Move(P^, Dbl, 8);
        Exit(VmCore.NewFloat(Dbl));
      end;
    'e':
      Exit(VmCore.NewFloat(MvUnpack2(P)));
    'c':
      begin
        B := P[0];
        Exit(VmCore.NewBytes(Chr(B) + ''));
      end;
  else
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'memoryview: format ' + Fmt + ' not supported');
  end;
end;

{ the signed conversion of pack_single: _PyNumber_Index, the released
  re-check and the range check of the format; errors are fixed }
function MvPackSigned(MV: TVmMemoryView; Item: TVmObj; const Fmt: string;
  Lo, Hi: Int64): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := nil;
  try
    R := VmCore.Index(Item);
  except
    on E: EVmError do
      MvFixIntError(E, Fmt);
  end;
  V := TVmInt(Ob(R));
  MvCheckReleased(MV);
  if V.IsBig then
    MvValueErrInt(Fmt);
  if (V.V < Lo) or (V.V > Hi) then
    MvValueErrInt(Fmt);
  Result := V.V;
end;

{ the unsigned conversion of pack_single, with the range check of the
  format }
function MvPackUnsigned(MV: TVmMemoryView; Item: TVmObj; const Fmt: string;
  Hi: UInt64): UInt64;
var
  R: TRef;
  V: TVmInt;
  U: UInt64;
begin
  R := nil;
  U := 0;
  try
    R := VmCore.Index(Item);
  except
    on E: EVmError do
      MvFixIntError(E, Fmt);
  end;
  V := TVmInt(Ob(R));
  MvCheckReleased(MV);
  if V.IsBig then
  begin
    if not MvBigUInt64(V.Big, U) then
      MvValueErrInt(Fmt);
  end
  else
  begin
    if V.V < 0 then
      MvValueErrInt(Fmt);
    U := UInt64(V.V);
  end;
  if U > Hi then
    MvValueErrInt(Fmt);
  Result := U;
end;

{ the float conversion of pack_single: PyFloat_AsDouble, fixed }
function MvPackFloat(MV: TVmMemoryView; Item: TVmObj;
  const Fmt: string): Double;
var
  D: Double;
begin
  D := 0;
  try
    D := VmCore.FloatVal(Item);
  except
    on E: EVmError do
      MvFixIntError(E, Fmt);
  end;
  MvCheckReleased(MV);
  Result := D;
end;

{ pack_single of memoryobject.c: write the item at P in the format }
procedure MvPackSingle(MV: TVmMemoryView; P: PByte; Item: TVmObj;
  const Fmt: string);
var
  C: Char;
  LD: Int64;
  LU: UInt64;
  D: Double;
  Sgl: Single;
  Q: QWord;
  V: TVmInt;
  B: TBigNum;
  BoolV: Byte;
begin
  C := Fmt[1];
  case C of
    'b':
      begin
        LD := MvPackSigned(MV, Item, Fmt, -128, 127);
        P[0] := Byte(LD);
      end;
    'h':
      begin
        LD := MvPackSigned(MV, Item, Fmt, -32768, 32767);
        Move(LD, P^, 2);
      end;
    'i':
      begin
        LD := MvPackSigned(MV, Item, Fmt, Low(LongInt), High(LongInt));
        Move(LD, P^, 4);
      end;
    'l', 'q', 'n':
      begin
        LD := MvPackSigned(MV, Item, Fmt, Low(Int64), High(Int64));
        Move(LD, P^, 8);
      end;
    'B':
      begin
        LU := MvPackUnsigned(MV, Item, Fmt, 255);
        P[0] := Byte(LU);
      end;
    'H':
      begin
        LU := MvPackUnsigned(MV, Item, Fmt, 65535);
        Move(LU, P^, 2);
      end;
    'I':
      begin
        LU := MvPackUnsigned(MV, Item, Fmt, High(LongWord));
        Move(LU, P^, 4);
      end;
    'L', 'Q', 'N':
      begin
        LU := MvPackUnsigned(MV, Item, Fmt, High(UInt64));
        Move(LU, P^, 8);
      end;
    'f':
      begin
        D := MvPackFloat(MV, Item, Fmt);
        Sgl := D;
        Move(Sgl, P^, 4);
      end;
    'd':
      begin
        D := MvPackFloat(MV, Item, Fmt);
        Move(D, P^, 8);
      end;
    'e':
      begin
        D := MvPackFloat(MV, Item, Fmt);
        try
          MvPack2(D, P);
        except
          on E: EVmError do
            MvFixIntError(E, Fmt);
        end;
      end;
    '?':
      begin
        { PyObject_IsTrue: its error is preserved, not fixed }
        if VmCore.Truth(Item) then
          BoolV := 1
        else
          BoolV := 0;
        MvCheckReleased(MV);
        P[0] := BoolV;
      end;
    'c':
      begin
        if not VmCore.IsBytes(Item) then
          MvTypeErrInt(Fmt);
        if Length(TVmBytes(Item).S) <> 1 then
          MvValueErrInt(Fmt);
        P[0] := Byte(TVmBytes(Item).S[1]);
      end;
    'P':
      begin
        { PyLong_AsVoidPtr: an int that fits into 64 bits signed or
          unsigned; a negative one keeps its two's complement bits }
        if not (Item is TVmInt) then
          MvTypeErrInt(Fmt);
        V := TVmInt(Item);
        MvCheckReleased(MV);
        Q := 0;
        if V.IsBig then
        begin
          if V.Big.Negative then
          begin
            if BigNum.BigCompare(V.Big,
              BigNum.BigNeg(BigNum.BigFromUInt64(UInt64(1) shl 63))) < 0
            then
              MvValueErrInt(Fmt);
            B := BigNum.BigAnd(V.Big,
              BigNum.BigFromUInt64(High(UInt64)));
            if not MvBigUInt64(B, Q) then
              MvValueErrInt(Fmt);
          end
          else if not MvBigUInt64(V.Big, Q) then
            MvValueErrInt(Fmt);
        end
        else
          Q := QWord(V.V);
        Move(Q, P^, 8);
      end;
  else
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'memoryview: format ' + Fmt + ' not supported');
  end;
end;

{ mbuf_add_view of memoryobject.c with the view of another memoryview as
  the source: a new view of the same root exporter, which gains one more
  export }
function MvNewView(Src: TVmMemoryView): TVmMemoryView;
var
  MV: TVmMemoryView;
  N: Integer;
begin
  MV := TVmMemoryView.Create(Src.Typ);
  MV.Obj := Src.Obj;
  MV.Offset := Src.Offset;
  MV.ByteLen := Src.ByteLen;
  MV.ItemSize := Src.ItemSize;
  MV.Fmt := Src.Fmt;
  MV.ReadOnly := Src.ReadOnly;
  MV.Released := False;
  MV.HashDone := False;
  N := Length(Src.Shape);
  SetLength(MV.Shape, N);
  if N > 0 then
    Move(Src.Shape[0], MV.Shape[0], N * SizeOf(Int64));
  SetLength(MV.Strides, N);
  if N > 0 then
    Move(Src.Strides[0], MV.Strides[0], N * SizeOf(Int64));
  if (Src.Obj <> nil) and (Ob(Src.Obj) is TVmBytes) then
    Inc(TVmBytes(Ob(Src.Obj)).Views);
  Result := MV;
end;

{ PyMemoryView_FromObject: a new view of the object. A memoryview gives a
  view of the same root exporter; any other exporter gives a 1-dim view of
  unsigned bytes. }
function MvFromObject(O: TVmObj): TRef;
var
  MV: TVmMemoryView;
  Buf: TBufInfo;
begin
  if O is TVmMemoryView then
  begin
    MvCheckReleased(TVmMemoryView(O));
    Exit(MvNewView(TVmMemoryView(O)));
  end;
  if not VmCore.GetBuffer(O, Buf) then
    raise VmCore.TypeErr('memoryview: a bytes-like object is required, ' +
      'not ''' + Copy(O.Typ.Name, 1, 200) + '''');
  MV := TVmMemoryView.Create(tyMemoryView);
  MV.Obj := O;
  MV.Offset := 0;
  MV.ByteLen := Buf.Len;
  MV.ItemSize := 1;
  MV.Fmt := 'B';
  MV.ReadOnly := Buf.ReadOnly;
  MV.Released := False;
  MV.HashDone := False;
  SetLength(MV.Shape, 1);
  MV.Shape[0] := Buf.Len;
  SetLength(MV.Strides, 1);
  MV.Strides[0] := 1;
  if O is TVmBytes then
    Inc(TVmBytes(O).Views);
  Result := MV;
end;

function MvSimpleBytes(MV: TVmMemoryView): RawByteString;
var
  P: PByte;
begin
  MvCheckReleased(MV);
  if not MvFlagsC(MV) then
    raise VmCore.ErrOf(VmCore.exBufferError,
      'memoryview: underlying buffer is not C-contiguous');
  SetLength(Result, MV.ByteLen);
  if MV.ByteLen > 0 then
  begin
    P := MvPtr(MV);
    Move(P^, Result[1], MV.ByteLen);
  end;
end;

{ init_strides_from_shape }
procedure MvCStrides(const Shape: TInt64Array; ItemSize: Int64;
  out Strides: TInt64Array);
var
  I, N: Integer;
begin
  N := Length(Shape);
  SetLength(Strides, N);
  if N = 0 then
    Exit;
  Strides[N - 1] := ItemSize;
  for I := N - 2 downto 0 do
    Strides[I] := Strides[I + 1] * Shape[I + 1];
end;

{ init_fortran_strides_from_shape }
procedure MvFStrides(const Shape: TInt64Array; ItemSize: Int64;
  out Strides: TInt64Array);
var
  I, N: Integer;
begin
  N := Length(Shape);
  SetLength(Strides, N);
  if N = 0 then
    Exit;
  Strides[0] := ItemSize;
  for I := 1 to N - 1 do
    Strides[I] := Strides[I - 1] * Shape[I - 1];
end;

{ copy_rec of memoryobject.c: the view is read through its own strides
  and written into Dest at the offsets that DStrides give }
procedure MvCopyRec(MV: TVmMemoryView; SrcOff: Int64; Dim: Integer;
  const DStrides: TInt64Array; var Dest: RawByteString; DestOff: Int64);
var
  I, N: Int64;
  P: PByte;
begin
  P := MvPtr(MV);
  if Dim = High(MV.Shape) then
  begin
    N := MV.Shape[Dim];
    if (MV.Strides[Dim] = MV.ItemSize) and
      (DStrides[Dim] = MV.ItemSize) then
    begin
      if N * MV.ItemSize > 0 then
        Move(P[SrcOff], Dest[DestOff + 1], N * MV.ItemSize);
    end
    else
      for I := 0 to N - 1 do
      begin
        if MV.ItemSize > 0 then
          Move(P[SrcOff], Dest[DestOff + 1], MV.ItemSize);
        Inc(SrcOff, MV.Strides[Dim]);
        Inc(DestOff, DStrides[Dim]);
      end;
    Exit;
  end;
  for I := 0 to MV.Shape[Dim] - 1 do
  begin
    MvCopyRec(MV, SrcOff, Dim + 1, DStrides, Dest, DestOff);
    Inc(SrcOff, MV.Strides[Dim]);
    Inc(DestOff, DStrides[Dim]);
  end;
end;

{ PyBuffer_ToContiguous: the bytes of the view in C, F or A order }
function MvToContiguous(MV: TVmMemoryView; Order: Char): RawByteString;
var
  DStrides: TInt64Array;
  DestOff: Int64;
  P: PByte;
begin
  MvCheckReleased(MV);
  SetLength(Result, MV.ByteLen);
  if MV.ByteLen = 0 then
    Exit;
  if ((Order = 'A') and (MvCContiguous(MV) or MvFContiguous(MV))) or
    ((Order = 'C') and MvCContiguous(MV)) or
    ((Order = 'F') and MvFContiguous(MV)) then
  begin
    P := MvPtr(MV);
    Move(P^, Result[1], MV.ByteLen);
    Exit;
  end;
  if Order = 'F' then
    MvFStrides(MV.Shape, MV.ItemSize, DStrides)
  else
    MvCStrides(MV.Shape, MV.ItemSize, DStrides);
  DestOff := 0;
  MvCopyRec(MV, 0, 0, DStrides, Result, DestOff);
end;

{ ==== bytes and bytearray: the shared byte work ==== }

type
  { the pieces of a split }
  TRawArray = array of RawByteString;

var
  { CHARACTERS of bytesobject.c: the singletons of one byte }
  ByteChars: array[0..255] of TRef;

{ a new bytes object, always, as a direct malloc gives one }
function NewBytesRaw(const S: RawByteString): TRef;
var
  O: TVmBytes;
begin
  O := TVmBytes.Create(tyBytes);
  O.S := S;
  Result := O;
end;

{ PyBytes_FromStringAndSize with a text: the empty singleton, the
  one-byte singletons, else a new object }
function NewBytesExact(const S: RawByteString): TRef;
begin
  if S = '' then
    Exit(VmCore.NewBytes(''));
  if Length(S) = 1 then
    Exit(ByteChars[Ord(S[1])]);
  Result := VmCore.NewBytes(S);
end;

{ PyBytes_FromStringAndSize(NULL, n): the empty singleton, else a new
  object, also for one byte }
function NewBytesNull(const S: RawByteString): TRef;
begin
  if S = '' then
    Exit(VmCore.NewBytes(''));
  Result := NewBytesRaw(S);
end;

{ STRINGLIB_NEW of the stringlib include that matches the type of S:
  PyByteArray_FromStringAndSize for a bytearray (always a fresh
  object), PyBytes_FromStringAndSize(NULL, n) for a bytes }
function NewLikeB(S: TVmObj; const Out: RawByteString): TRef;
begin
  if S is TVmByteArray then
    Result := NewByteArray(Out)
  else
    Result := NewBytesNull(Out);
end;

{ the same with the data pointer of FromStringAndSize: for a bytes
  this keeps the empty and one-byte singletons }
function NewExactLikeB(S: TVmObj; const Out: RawByteString): TRef;
begin
  if S is TVmByteArray then
    Result := NewByteArray(Out)
  else
    Result := NewBytesExact(Out);
end;

{ the byte at the 0-based position I }
function BAt(const S: RawByteString; I: Int64): Byte; inline;
begin
  Result := Ord(S[I + 1]);
end;

{ S[Start..Start+N) }
function BCopy(const S: RawByteString; Start, N: Int64): RawByteString;
begin
  SetLength(Result, N);
  if N > 0 then
    Move(S[Start + 1], Result[1], N);
end;

{ memcmp of N bytes at A[AOff] and B[BOff]: the difference of the first
  pair that differs, else 0 }
function BMemCmp(const A: RawByteString; AOff: Int64;
  const B: RawByteString; BOff: Int64; N: Int64): Int64;
var
  I: Int64;
  D: Integer;
begin
  for I := 0 to N - 1 do
  begin
    D := BAt(A, AOff + I) - BAt(B, BOff + I);
    if D <> 0 then
      Exit(D);
  end;
  Result := 0;
end;

{ Py_ISSPACE of ctype.h }
function IsBSpace(C: Byte): Boolean; inline;
begin
  Result := (C = 32) or ((C >= 9) and (C <= 13));
end;

{ the ctype tests of the C locale, which is what bytes uses }
function IsBAlpha(C: Byte): Boolean; inline;
begin
  Result := ((C >= 65) and (C <= 90)) or ((C >= 97) and (C <= 122));
end;

function IsBDigit(C: Byte): Boolean; inline;
begin
  Result := (C >= 48) and (C <= 57);
end;

function IsBLower(C: Byte): Boolean; inline;
begin
  Result := (C >= 97) and (C <= 122);
end;

function IsBUpper(C: Byte): Boolean; inline;
begin
  Result := (C >= 65) and (C <= 90);
end;

{ Py_TOLOWER and Py_TOUPPER }
function ToBLower(C: Byte): Byte; inline;
begin
  if IsBUpper(C) then
    Result := C + 32
  else
    Result := C;
end;

function ToBUpper(C: Byte): Byte; inline;
begin
  if IsBLower(C) then
    Result := C - 32
  else
    Result := C;
end;

{ STRINGLIB_ISLINEBREAK of stringlib }
function IsBLineBreak(C: Byte): Boolean; inline;
begin
  Result := (C = 10) or (C = 13);
end;

{ memchr: is C in Set_ }
function BInSet(C: Byte; const Set_: RawByteString): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(Set_) do
    if Ord(Set_[I]) = C then
      Exit(True);
  Result := False;
end;

{ _PyLong_DigitValue, as fromhex reads it: 0..15 for a hex digit, else
  a value of 16 or more }
function HexDigitValue(C: Integer): Integer;
begin
  if (C >= 48) and (C <= 57) then
    Result := C - 48
  else if (C >= 97) and (C <= 102) then
    Result := C - 97 + 10
  else if (C >= 65) and (C <= 70) then
    Result := C - 65 + 10
  else
    Result := 99;
end;

{ stringlib_find_slice: the leftmost place of Sub in S[Start..Stop), or
  -1; an empty Sub is found at Start. Start and Stop are adjusted }
function BFind(const S, Sub: RawByteString; Start, Stop: Int64): Int64;
var
  I, LSub: Int64;
begin
  LSub := Length(Sub);
  if Stop - Start < LSub then
    Exit(-1);
  if LSub = 0 then
    Exit(Start);
  for I := Start to Stop - LSub do
    if BMemCmp(S, I, Sub, 0, LSub) = 0 then
      Exit(I);
  Result := -1;
end;

{ stringlib_rfind_slice: the rightmost place of Sub in S[Start..Stop),
  or -1; an empty Sub is found at Stop }
function BRFind(const S, Sub: RawByteString; Start, Stop: Int64): Int64;
var
  I, LSub: Int64;
begin
  LSub := Length(Sub);
  if Stop - Start < LSub then
    Exit(-1);
  if LSub = 0 then
    Exit(Stop);
  for I := Stop - LSub downto Start do
    if BMemCmp(S, I, Sub, 0, LSub) = 0 then
      Exit(I);
  Result := -1;
end;

{ stringlib_count: the non-overlapping occurrences of Sub in
  S[Start..Stop), at most MaxCount; an empty Sub counts Stop-Start+1
  places }
function BCount(const S, Sub: RawByteString; Start, Stop,
  MaxCount: Int64): Int64;
var
  I, LSub, N: Int64;
begin
  if Stop < Start then
    Exit(0);
  LSub := Length(Sub);
  if LSub = 0 then
  begin
    N := Stop - Start + 1;
    if N > MaxCount then
      N := MaxCount;
    Exit(N);
  end;
  Result := 0;
  I := Start;
  while (Result < MaxCount) and (I <= Stop - LSub) do
  begin
    if BMemCmp(S, I, Sub, 0, LSub) = 0 then
    begin
      Inc(Result);
      Inc(I, LSub);
    end
    else
      Inc(I);
  end;
end;

{ countchar of transmogrify.h }
function CountCharB(const B: RawByteString; C: Byte;
  MaxCount: Int64): Int64;
var
  I, L: Int64;
begin
  L := Length(B);
  Result := 0;
  I := 0;
  while I < L do
  begin
    if BAt(B, I) = C then
    begin
      Inc(Result);
      if Result >= MaxCount then
        Break;
    end;
    Inc(I);
  end;
end;

{ PyNumber_AsSsize_t(item, NULL): __index__, clipped to the Int64 range
  on overflow; an error of __index__ propagates }
function ArgSsizeClip(O: TVmObj): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(Ob(R));
  if not V.IsBig then
    Exit(V.V);
  if V.Big.Negative then
    Exit(Low(Int64));
  Result := High(Int64);
end;

{ PyNumber_AsSsize_t(item, PyExc_IndexError) }
function ArgIndexErr(O: TVmObj): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(Ob(R));
  if not V.IsBig then
    Exit(V.V);
  raise VmCore.IndexErr('cannot fit ''' + Copy(O.Typ.Name, 1, 200) +
    ''' into an index-sized integer');
end;

{ _getbytevalue of bytearrayobject.c: an int in range(0, 256) }
function ArgByteValue(O: TVmObj): Integer;
var
  I: Int64;
begin
  I := ArgSsizeClip(O);
  if (I < 0) or (I > 255) then
    raise VmCore.ValueErr('byte must be in range(0, 256)');
  Result := Integer(I);
end;

{ PyObject_GetBuffer with PyBUF_SIMPLE: the bytes of O, or the TypeError
  of abstract.c }
function BufferOf(O: TVmObj): RawByteString;
var
  Buf: TBufInfo;
begin
  if O is TVmMemoryView then
    Exit(MvSimpleBytes(TVmMemoryView(O)));
  if VmCore.GetBuffer(O, Buf) then
  begin
    if VmCore.IsBytes(O) then
      Exit(TVmBytes(O).S);
    SetLength(Result, Buf.Len);
    if Buf.Len > 0 then
      Move(Buf.P^, Result[1], Buf.Len);
    Exit;
  end;
  raise VmCore.TypeErr('a bytes-like object is required, not ''' +
    Copy(O.Typ.Name, 1, 100) + '''');
end;

{ the bytes of a bytes-like object, or the TypeError of abstract.c }
function BytesOf(O: TVmObj): RawByteString;
begin
  Result := BufferOf(O);
end;

{ PyBytes_Repr with smartquotes; StringX.PythonReprBytes is the same
  text }
function BytesRepr(const S: RawByteString): string;
begin
  Result := StringX.PythonReprBytes(S);
end;

{ CHARACTERS of bytesobject.c }
function ByteCharOf(C: Byte): TRef;
begin
  Result := ByteChars[C];
end;

{ _PyArg_BadArgument of getargs.c }
procedure BadArgument(const Fn, Display, Expected: string; Arg: TVmObj);
var
  NotName: string;
begin
  if Arg = VmCore.NoneO then
    NotName := 'None'
  else
    NotName := Copy(Arg.Typ.Name, 1, 50);
  raise VmCore.TypeErr(Format('%s() %s must be %s, not %s',
    [Copy(Fn, 1, 200), Copy(Display, 1, 200), Copy(Expected, 1, 50),
    NotName]));
end;

{ the Py_buffer clinic converter: GetBuffer and the contiguity check of
  the wrapper }
function ContigBufferOf(O: TVmObj; const Fn, Display: string):
  RawByteString;
begin
  Result := BufferOf(O);
  if O is TVmMemoryView then
    if not MvCContiguous(TVmMemoryView(O)) then
      BadArgument(Fn, Display, 'contiguous buffer', O);
end;

{ _PyArg_UnpackKeywords of getargs.c, as the clinic wrappers call it.
  Names are all the parameters, the first PosOnly are positional only,
  MinPos are required by position and MaxPos is the most that may come
  by position; the result has nil for an argument not given }
function ClinicArgs(const Fn: string; const A: TArgs;
  const Names: array of string; MinPos, MaxPos, PosOnly: Integer): TObjs;
var
  I, J, MaxArgs, MinPosOnly, Left, NKw: Integer;
  K: string;
  V: TVmObj;
  Found: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  MaxArgs := Length(Names);
  MinPosOnly := MinPos;
  if PosOnly < MinPosOnly then
    MinPosOnly := PosOnly;
  NKw := A.NKw;
  if A.N + NKw > MaxArgs then
  begin
    K := '';
    if A.N = 0 then
      K := 'keyword ';
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fn, MaxArgs, K, VmCore.Plural(MaxArgs),
      A.N + NKw]));
  end;
  if A.N > MaxPos then
  begin
    if MaxPos = 0 then
      raise VmCore.TypeErr(Fn + '() takes no positional arguments');
    K := 'at most';
    if MinPos >= MaxPos then
      K := 'exactly';
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fn, K, MaxPos, VmCore.Plural(MaxPos),
      A.N]));
  end;
  if A.N < MinPosOnly then
  begin
    K := 'at least';
    if MinPosOnly >= MaxPos then
      K := 'exactly';
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fn, K, MinPosOnly,
      VmCore.Plural(MinPosOnly), A.N]));
  end;
  for I := 0 to A.N - 1 do
    Result[I] := A.Arg(I);
  Left := NKw;
  I := A.N;
  if I < PosOnly then
    I := PosOnly;
  while I < MaxArgs do
  begin
    V := nil;
    if Left > 0 then
    begin
      K := Names[I];
      for J := 0 to NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = K then
        begin
          V := A.Arg(A.N + J);
          Dec(Left);
          Break;
        end;
    end
    else if I >= MinPos then
      Break;
    Result[I] := V;
    if V = nil then
      if I < MinPos then
        raise VmCore.TypeErr(Format('%s() missing required argument ' +
          '''%s'' (pos %d)', [Fn, Names[I], I + 1]));
    Inc(I);
  end;
  if Left > 0 then
  begin
    { given by name and by position }
    for I := PosOnly to A.N - 1 do
      for J := 0 to NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
          raise VmCore.TypeErr(Format('argument for %s() given by name ' +
            '(''%s'') and position (%d)', [Fn, Names[I], I + 1]));
    { an invalid keyword }
    for J := 0 to NKw - 1 do
    begin
      K := VmCore.SOf(A.Kw.Item(J));
      Found := False;
      for I := PosOnly to MaxArgs - 1 do
        if Names[I] = K then
        begin
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
          'argument for ' + Fn + '()');
    end;
  end;
end;

{ PySequence_Fast of abstract.c: an exact tuple or list itself, else the
  list of the iteration; a TypeError of the iteration becomes Msg }
function FastRefs(Items: TVmObj; const Msg: string): TRefs;
var
  It, R: TRef;
  N: Integer;
begin
  if Items.Typ = tyTuple then
    Exit(TVmTuple(Items).A);
  if Items.Typ = tyList then
  begin
    Result := Copy(TVmList(Items).A, 0, TVmList(Items).Count);
    Exit;
  end;
  try
    It := VmCore.Iter(Items);
  except
    on E: EVmError do
    begin
      if not VmCore.ErrIs(E, VmCore.exTypeError) then
        raise;
      raise VmCore.TypeErr(Msg);
    end;
  end;
  Result := nil;
  N := 0;
  while True do
  begin
    R := VmCore.IterNext(Ob(It));
    if R = nil then
      Break;
    if N = Length(Result) then
      SetLength(Result, N + N div 2 + 8);
    Result[N] := R;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ stringlib_parse_args_finds of find.h for bytes: "O|OO:name" }
procedure ParseFindArgsB(const TypeName, Name: string; const A: TArgs;
  out Sub: TVmObj; out Start, Stop: Int64);
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw(Name, A);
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

{ parse_args_finds_byte of bytes_methods.c: the first argument is a
  buffer (SubObj) or a byte (IsByte and ByteVal) }
procedure ParseFindByte(const TypeName, Name: string; const A: TArgs;
  out SubObj: TVmObj; out ByteVal: Byte; out IsByte: Boolean;
  out Start, Stop: Int64);
var
  O: TVmObj;
  I: Int64;
begin
  ParseFindArgsB(TypeName, Name, A, O, Start, Stop);
  IsByte := False;
  ByteVal := 0;
  SubObj := nil;
  if O.Typ.S[sBuffer] <> nil then
  begin
    SubObj := O;
    Exit;
  end;
  if not VmCore.HasIndex(O) then
    raise VmCore.TypeErr('argument should be integer or bytes-like ' +
      'object, not ''' + Copy(O.Typ.Name, 1, 200) + '''');
  I := ArgSsizeClip(O);
  if (I < 0) or (I > 255) then
    raise VmCore.ValueErr('byte must be in range(0, 256)');
  IsByte := True;
  ByteVal := Byte(I);
end;

{ find_internal of bytes_methods.c; Dir > 0: find, else rfind }
function FindInternalB(const TypeName, Name: string; S: TVmObj;
  const A: TArgs; Dir: Integer): Int64;
var
  B, Sub: RawByteString;
  SubObj: TVmObj;
  ByteVal: Byte;
  IsByte: Boolean;
  Start, Stop: Int64;
begin
  B := TVmBytes(S).S;
  ParseFindByte(TypeName, Name, A, SubObj, ByteVal, IsByte, Start, Stop);
  if IsByte then
    Sub := Chr(ByteVal)
  else
    Sub := BufferOf(SubObj);
  AdjustRange(Length(B), Start, Stop);
  if Dir > 0 then
    Result := BFind(B, Sub, Start, Stop)
  else
    Result := BRFind(B, Sub, Start, Stop);
end;

{ tailmatch of bytes_methods.c on texts; Direction < 0: startswith }
function TailMatchB(const B, Sub: RawByteString; Start, Stop: Int64;
  Direction: Integer): Boolean;
var
  L, SLen: Int64;
begin
  L := Length(B);
  SLen := Length(Sub);
  AdjustRange(L, Start, Stop);
  if Direction < 0 then
  begin
    if Start > L - SLen then
      Exit(False);
  end
  else
  begin
    if (Stop - Start < SLen) or (Start > L) then
      Exit(False);
    if Stop - SLen > Start then
      Start := Stop - SLen;
  end;
  if Stop - Start < SLen then
    Exit(False);
  Result := BMemCmp(B, Start, Sub, 0, SLen) = 0;
end;

{ tailmatch on the object; the TypeError comes from BufferOf }
function TailMatchObjB(const B: RawByteString; SubObj: TVmObj;
  Start, Stop: Int64; Direction: Integer): Boolean;
var
  Sub: RawByteString;
begin
  Sub := BufferOf(SubObj);
  Result := TailMatchB(B, Sub, Start, Stop, Direction);
end;

{ _Py_bytes_tailmatch }
function TailMatchArgB(const TypeName, Name: string; S: TVmObj;
  const A: TArgs; Direction: Integer): TRef;
var
  B: RawByteString;
  SubObj: TVmObj;
  Start, Stop: Int64;
  T: TVmTuple;
  I: Integer;
  Found: Boolean;
begin
  B := TVmBytes(S).S;
  ParseFindArgsB(TypeName, Name, A, SubObj, Start, Stop);
  if SubObj is TVmTuple then
  begin
    T := TVmTuple(SubObj);
    for I := 0 to T.Count - 1 do
      if TailMatchObjB(B, T.Item(I), Start, Stop, Direction) then
        Exit(VmCore.NewBool(True));
    Exit(VmCore.NewBool(False));
  end;
  try
    Found := TailMatchObjB(B, SubObj, Start, Stop, Direction);
  except
    on E: EVmError do
    begin
      if not VmCore.ErrIs(E, VmCore.exTypeError) then
        raise;
      raise VmCore.TypeErr(Name + ' first arg must be bytes or a tuple ' +
        'of bytes, not ' + Copy(SubObj.Typ.Name, 1, 200));
    end;
  end;
  Result := VmCore.NewBool(Found);
end;

{ ---- the slots of bytes ---- }

{ bytes_repr }
function BytesReprSlot(S: TVmObj): TRef;
begin
  Result := NewStrOf(BytesRepr(TVmBytes(S).S));
end;

{ bytes_str: the bytes_warning config is 0, there is no warning }
function BytesStrSlot(S: TVmObj): TRef;
begin
  Result := BytesReprSlot(S);
end;

{ bytes_length }
function BytesLenSlot(S: TVmObj): Int64;
begin
  Result := Length(TVmBytes(S).S);
end;

{ bytes_hash }
function BytesHashSlot(S: TVmObj): Int64;
var
  O: TVmBytes;
begin
  O := TVmBytes(S);
  if not O.FHashed then
  begin
    O.FHash := PyHash.HashBytes(BytesOfText(O.S));
    O.FHashed := True;
  end;
  Result := O.FHash;
end;

{ bytes_item: sq_item, with the index already adjusted by SeqItem }
function BytesGetItem(S: TVmObj; I: Int64): TRef;
var
  B: RawByteString;
begin
  B := TVmBytes(S).S;
  if (I < 0) or (I >= Length(B)) then
    raise VmCore.IndexErr('index out of range');
  Result := VmCore.NewInt(BAt(B, I));
end;

{ bytes_subscript: mp_subscript }
function BytesSubscript(S, Item: TVmObj): TRef;
var
  B, Out: RawByteString;
  I, L, Start, Stop, Step, N, J: Int64;
  SL: TVmSlice;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  if VmCore.HasIndex(Item) then
  begin
    I := ArgIndexErr(Item);
    if I < 0 then
      Inc(I, L);
    if (I < 0) or (I >= L) then
      raise VmCore.IndexErr('index out of range');
    Exit(VmCore.NewInt(BAt(B, I)));
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    VmSeq.SliceIndices(SL, L, Start, Stop, Step, N);
    if N <= 0 then
      Exit(VmCore.NewBytes(''));
    if (Start = 0) and (Step = 1) and (N = L) and (S.Typ = tyBytes) then
      Exit(S);
    if Step = 1 then
      Exit(NewBytesExact(BCopy(B, Start, N)));
    { the general case: FromStringAndSize(NULL, N) and fill }
    SetLength(Out, N);
    J := Start;
    for I := 0 to N - 1 do
    begin
      Out[I + 1] := B[J + 1];
      Inc(J, Step);
    end;
    Exit(NewBytesNull(Out));
  end;
  raise VmCore.TypeErr('byte indices must be integers or slices, not ' +
    Copy(Item.Typ.Name, 1, 200));
end;

{ _Py_bytes_contains }
function BytesContains(S, Arg: TVmObj): Boolean;
var
  B, Sub: RawByteString;
  R: TRef;
  V: TVmInt;
  I: Int64;
  Ok: Boolean;
begin
  B := TVmBytes(S).S;
  { PyNumber_AsSsize_t(arg, NULL): an error is cleared and the buffer
    path follows }
  Ok := False;
  I := 0;
  if VmCore.HasIndex(Arg) then
  begin
    try
      R := VmCore.Index(Arg);
      V := TVmInt(Ob(R));
      Ok := True;
      if V.IsBig then
      begin
        if V.Big.Negative then
          I := Low(Int64)
        else
          I := High(Int64);
      end
      else
        I := V.V;
    except
      on EVmError do
        Ok := False;
    end;
  end;
  if Ok then
  begin
    if (I < 0) or (I >= 256) then
      raise VmCore.ValueErr('byte must be in range(0, 256)');
    Exit(BInSet(Byte(I), B));
  end;
  Sub := BufferOf(Arg);
  Result := BFind(B, Sub, 0, Length(B)) >= 0;
end;

{ bytes_concat }
function BytesConcat(A, B: TVmObj): TRef;
var
  VA, VB, Out: RawByteString;
begin
  try
    VA := BufferOf(A);
    VB := BufferOf(B);
  except
    on EVmError do
      raise VmCore.TypeErr('can''t concat ' + Copy(B.Typ.Name, 1, 100) +
        ' to ' + Copy(A.Typ.Name, 1, 100));
  end;
  { the end cases of the C code }
  if (VA = '') and (B.Typ = tyBytes) then
    Exit(B);
  if (VB = '') and (A.Typ = tyBytes) then
    Exit(A);
  SetLength(Out, Length(VA) + Length(VB));
  if Length(VA) > 0 then
    Move(VA[1], Out[1], Length(VA));
  if Length(VB) > 0 then
    Move(VB[1], Out[Length(VA) + 1], Length(VB));
  Result := NewBytesNull(Out);
end;

{ _PyBytes_Repeat }
function RepeatBytes(const S: RawByteString; N: Int64): RawByteString;
var
  I, J, BL: Int64;
begin
  BL := Length(S);
  SetLength(Result, N);
  if (BL = 0) or (N = 0) then
    Exit;
  I := 0;
  while I < N do
  begin
    J := BL;
    if J > N - I then
      J := N - I;
    Move(S[1], Result[I + 1], J);
    Inc(I, J);
  end;
end;

{ bytes_repeat }
function BytesRepeat(S: TVmObj; N: Int64): TRef;
var
  B: RawByteString;
  L, Size: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  if N < 0 then
    N := 0;
  if (N > 0) and (L > High(Int64) div N) then
    raise VmCore.OverflowErr('repeated bytes are too long');
  Size := L * N;
  if (Size = L) and (S.Typ = tyBytes) then
    Exit(S);
  CheckBig(Size);
  Result := NewBytesRaw(RepeatBytes(B, Size));
end;

{ bytes_richcompare }
function BytesRich(A, B: TVmObj; Op: Integer): TRef;
var
  SA, SB: RawByteString;
  LA, LB, MinL, C: Int64;
  Eq: Boolean;
begin
  if not (VmCore.IsBytes(A) and VmCore.IsBytes(B)) then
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
  SA := TVmBytes(A).S;
  SB := TVmBytes(B).S;
  LA := Length(SA);
  LB := Length(SB);
  if (Op = opEq) or (Op = opNe) then
  begin
    { bytes_compare_eq }
    Eq := (LA = LB) and (BMemCmp(SA, 0, SB, 0, LA) = 0);
    if Op = opNe then
      Eq := not Eq;
    Exit(VmCore.NewBool(Eq));
  end;
  MinL := LA;
  if LB < MinL then
    MinL := LB;
  C := 0;
  if MinL > 0 then
  begin
    C := BAt(SA, 0) - BAt(SB, 0);
    if C = 0 then
      C := BMemCmp(SA, 0, SB, 0, MinL);
  end;
  if C <> 0 then
    case Op of
      opLt:
        Exit(VmCore.NewBool(C < 0));
      opLe:
        Exit(VmCore.NewBool(C <= 0));
      opGt:
        Exit(VmCore.NewBool(C > 0));
    else
      Exit(VmCore.NewBool(C >= 0));
    end;
  case Op of
    opLt:
      Exit(VmCore.NewBool(LA < LB));
    opLe:
      Exit(VmCore.NewBool(LA <= LB));
    opGt:
      Exit(VmCore.NewBool(LA > LB));
  else
    Exit(VmCore.NewBool(LA >= LB));
  end;
end;

{ bytes_mod: the % operator, whose body is PercentBytes of the format
  part }
function BytesMod(A, B: TVmObj): TRef;
begin
  if not VmCore.IsBytes(A) then
    Exit(VmCore.NotImpl);
  Result := NewBytesExact(PercentBytes(TVmBytes(A).S, B));
end;

{ bytes_buffer_getbuffer }
function BytesBuffer(S: TVmObj; out B: TBufInfo): Boolean;
var
  O: TVmBytes;
begin
  O := TVmBytes(S);
  B.Len := Length(O.S);
  B.ReadOnly := True;
  if B.Len > 0 then
    B.P := @O.S[1]
  else
    B.P := nil;
  Result := True;
end;

{ ---- the methods of bytes ---- }

{ the ctype tests of bytes_methods.c; Empty is the result for an empty
  bytes object }
function CtypeTestB(S: TVmObj; Kind: Integer): TRef;
var
  B: RawByteString;
  I, L: Int64;
  C: Byte;
  Cased, PrevCased: Boolean;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  case Kind of
    0:  { isspace }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        for I := 0 to L - 1 do
          if not IsBSpace(BAt(B, I)) then
            Exit(VmCore.NewBool(False));
        Exit(VmCore.NewBool(True));
      end;
    1:  { isalpha }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        for I := 0 to L - 1 do
          if not IsBAlpha(BAt(B, I)) then
            Exit(VmCore.NewBool(False));
        Exit(VmCore.NewBool(True));
      end;
    2:  { isdigit }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        for I := 0 to L - 1 do
          if not IsBDigit(BAt(B, I)) then
            Exit(VmCore.NewBool(False));
        Exit(VmCore.NewBool(True));
      end;
    3:  { isalnum }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        for I := 0 to L - 1 do
        begin
          C := BAt(B, I);
          if not (IsBAlpha(C) or IsBDigit(C)) then
            Exit(VmCore.NewBool(False));
        end;
        Exit(VmCore.NewBool(True));
      end;
    4:  { isascii: true for an empty bytes object }
      begin
        for I := 0 to L - 1 do
          if BAt(B, I) >= 128 then
            Exit(VmCore.NewBool(False));
        Exit(VmCore.NewBool(True));
      end;
    5:  { islower }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        Cased := False;
        for I := 0 to L - 1 do
        begin
          C := BAt(B, I);
          if IsBUpper(C) then
            Exit(VmCore.NewBool(False));
          if not Cased and IsBLower(C) then
            Cased := True;
        end;
        Exit(VmCore.NewBool(Cased));
      end;
    6:  { isupper }
      begin
        if L = 0 then
          Exit(VmCore.NewBool(False));
        Cased := False;
        for I := 0 to L - 1 do
        begin
          C := BAt(B, I);
          if IsBLower(C) then
            Exit(VmCore.NewBool(False));
          if not Cased and IsBUpper(C) then
            Cased := True;
        end;
        Exit(VmCore.NewBool(Cased));
      end;
  else
    { istitle }
    if L = 0 then
      Exit(VmCore.NewBool(False));
    Cased := False;
    PrevCased := False;
    for I := 0 to L - 1 do
    begin
      C := BAt(B, I);
      if IsBUpper(C) then
      begin
        if PrevCased then
          Exit(VmCore.NewBool(False));
        PrevCased := True;
        Cased := True;
      end
      else if IsBLower(C) then
      begin
        if not PrevCased then
          Exit(VmCore.NewBool(False));
        PrevCased := True;
        Cased := True;
      end
      else
        PrevCased := False;
    end;
    Exit(VmCore.NewBool(Cased));
  end;
end;

function BytesIsspace(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 0);
end;

function BytesIsalpha(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 1);
end;

function BytesIsdigit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 2);
end;

function BytesIsalnum(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 3);
end;

function BytesIsascii(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 4);
end;

function BytesIslower(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 5);
end;

function BytesIsupper(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 6);
end;

function BytesIstitle(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CtypeTestB(S, 7);
end;

{ _Py_bytes_lower and _Py_bytes_upper }
function CaseMapB(S: TVmObj; Up: Boolean): TRef;
var
  B, Out: RawByteString;
  I, L: Int64;
  C: Byte;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  SetLength(Out, L);
  for I := 0 to L - 1 do
  begin
    C := BAt(B, I);
    if Up then
      C := ToBUpper(C)
    else
      C := ToBLower(C);
    Out[I + 1] := Chr(C);
  end;
  Result := NewLikeB(S, Out);
end;

function BytesLower(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CaseMapB(S, False);
end;

function BytesUpper(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CaseMapB(S, True);
end;

{ _Py_bytes_title }
function BytesTitle(S: TVmObj; const A: TArgs): TRef;
var
  B, Out: RawByteString;
  I, L: Int64;
  C: Byte;
  PrevCased: Boolean;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  SetLength(Out, L);
  PrevCased := False;
  for I := 0 to L - 1 do
  begin
    C := BAt(B, I);
    if IsBLower(C) then
    begin
      if not PrevCased then
        C := ToBUpper(C);
      PrevCased := True;
    end
    else if IsBUpper(C) then
    begin
      if PrevCased then
        C := ToBLower(C);
      PrevCased := True;
    end
    else
      PrevCased := False;
    Out[I + 1] := Chr(C);
  end;
  Result := NewLikeB(S, Out);
end;

{ _Py_bytes_capitalize }
function BytesCapitalize(S: TVmObj; const A: TArgs): TRef;
var
  B, Out: RawByteString;
  I, L: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  SetLength(Out, L);
  if L > 0 then
  begin
    Out[1] := Chr(ToBUpper(BAt(B, 0)));
    for I := 1 to L - 1 do
      Out[I + 1] := Chr(ToBLower(BAt(B, I)));
  end;
  Result := NewLikeB(S, Out);
end;

{ _Py_bytes_swapcase }
function BytesSwapCase(S: TVmObj; const A: TArgs): TRef;
var
  B, Out: RawByteString;
  I, L: Int64;
  C: Byte;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  SetLength(Out, L);
  for I := 0 to L - 1 do
  begin
    C := BAt(B, I);
    if IsBLower(C) then
      C := ToBUpper(C)
    else if IsBUpper(C) then
      C := ToBLower(C);
    Out[I + 1] := Chr(C);
  end;
  Result := NewLikeB(S, Out);
end;

{ stringlib_expandtabs }
function ExpandTabsB(const B: RawByteString; TabSize: Integer):
  RawByteString;
var
  K, L, Done, Col, Add, Q, W: Int64;
  C: Byte;
begin
  L := Length(B);
  { the first pass: the size of the output }
  Done := 0;
  Col := 0;
  for K := 0 to L - 1 do
  begin
    C := BAt(B, K);
    if C = 9 then
    begin
      if TabSize > 0 then
      begin
        Add := TabSize - (Col mod TabSize);
        Inc(Col, Add);
      end;
    end
    else
    begin
      Inc(Col);
      if (C = 10) or (C = 13) then
      begin
        Inc(Done, Col);
        Col := 0;
      end;
    end;
  end;
  Inc(Done, Col);
  CheckBig(Done);
  SetLength(Result, Done);
  { the second pass: the copy }
  Q := 0;
  Col := 0;
  for K := 0 to L - 1 do
  begin
    C := BAt(B, K);
    if C = 9 then
    begin
      if TabSize > 0 then
      begin
        Add := TabSize - (Col mod TabSize);
        for W := 1 to Add do
        begin
          Result[Q + 1] := ' ';
          Inc(Q);
        end;
        Inc(Col, Add);
      end;
    end
    else
    begin
      Result[Q + 1] := Chr(C);
      Inc(Q);
      Inc(Col);
      if (C = 10) or (C = 13) then
        Col := 0;
    end;
  end;
end;

{ stringlib_expandtabs: clinic tabsize: int = 8 }
function BytesExpandTabs(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  TabSize: Integer;
begin
  Args := ClinicArgs('expandtabs', A, ['tabsize'], 0, 1, 0);
  TabSize := 8;
  if Args[0] <> nil then
    TabSize := ArgCInt(Args[0]);
  Result := NewLikeB(S, ExpandTabsB(TVmBytes(S).S, TabSize));
end;

{ return_self of transmogrify.h: the same object for an exact bytes, a
  copy for a subclass }
function ReturnSelfB(S: TVmObj): TRef;
begin
  if S is TVmByteArray then
    Exit(NewByteArray(TVmBytes(S).S));
  if S.Typ = tyBytes then
    Exit(S);
  Result := NewBytesExact(TVmBytes(S).S);
end;

{ pad of transmogrify.h }
function PadB(S: TVmObj; Left, Right: Int64; Fill: Byte): TRef;
var
  B, Out: RawByteString;
  L: Int64;
begin
  if Left < 0 then
    Left := 0;
  if Right < 0 then
    Right := 0;
  if (Left = 0) and (Right = 0) then
    Exit(ReturnSelfB(S));
  B := TVmBytes(S).S;
  L := Length(B);
  CheckBig(Left + L + Right);
  SetLength(Out, Left + L + Right);
  if Left > 0 then
    FillChar(Out[1], Left, Fill);
  if L > 0 then
    Move(B[1], Out[Left + 1], L);
  if Right > 0 then
    FillChar(Out[Left + L + 1], Right, Fill);
  Result := NewLikeB(S, Out);
end;

{ the fillchar converter of ljust, rjust and center }
function FillByteOf(O: TVmObj; const Name: string): Byte;
var
  B: RawByteString;
begin
  if VmCore.IsBytes(O) then
  begin
    B := TVmBytes(O).S;
    if Length(B) = 1 then
      Exit(BAt(B, 0));
  end
  else if O is TVmByteArray then
  begin
    B := BufferOf(O);
    if Length(B) = 1 then
      Exit(BAt(B, 0));
  end;
  BadArgument(Name, 'argument 2', 'a byte string of length 1', O);
  Result := 0;
end;

{ stringlib_ljust_impl }
function BytesLjust(S: TVmObj; const A: TArgs): TRef;
var
  Width: Int64;
  Fill: Byte;
begin
  Width := ArgSsizeT(A.Arg(0));
  Fill := 32;
  if A.N = 2 then
    Fill := FillByteOf(A.Arg(1), 'ljust');
  if Length(TVmBytes(S).S) >= Width then
    Exit(ReturnSelfB(S));
  Result := PadB(S, 0, Width - Length(TVmBytes(S).S), Fill);
end;

{ stringlib_rjust_impl }
function BytesRjust(S: TVmObj; const A: TArgs): TRef;
var
  Width: Int64;
  Fill: Byte;
begin
  Width := ArgSsizeT(A.Arg(0));
  Fill := 32;
  if A.N = 2 then
    Fill := FillByteOf(A.Arg(1), 'rjust');
  if Length(TVmBytes(S).S) >= Width then
    Exit(ReturnSelfB(S));
  Result := PadB(S, Width - Length(TVmBytes(S).S), 0, Fill);
end;

{ stringlib_center_impl }
function BytesCenter(S: TVmObj; const A: TArgs): TRef;
var
  Width, Marg, Left: Int64;
  Fill: Byte;
begin
  Width := ArgSsizeT(A.Arg(0));
  Fill := 32;
  if A.N = 2 then
    Fill := FillByteOf(A.Arg(1), 'center');
  if Length(TVmBytes(S).S) >= Width then
    Exit(ReturnSelfB(S));
  Marg := Width - Length(TVmBytes(S).S);
  Left := Marg div 2 + (Marg and Width and 1);
  Result := PadB(S, Left, Marg - Left, Fill);
end;

{ stringlib_zfill_impl }
function BytesZfill(S: TVmObj; const A: TArgs): TRef;
var
  Width, Fill: Int64;
  B, Out: RawByteString;
begin
  Width := ArgSsizeT(A.Arg(0));
  B := TVmBytes(S).S;
  if Length(B) >= Width then
    Exit(ReturnSelfB(S));
  Fill := Width - Length(B);
  CheckBig(Width);
  SetLength(Out, Width);
  FillChar(Out[1], Fill, Ord('0'));
  if Length(B) > 0 then
  begin
    Move(B[1], Out[Fill + 1], Length(B));
    { move the sign to the beginning }
    if (Out[Fill + 1] = '+') or (Out[Fill + 1] = '-') then
    begin
      Out[1] := Out[Fill + 1];
      Out[Fill + 1] := '0';
    end;
  end;
  Result := NewLikeB(S, Out);
end;

{ ---- strip.h of bytesobject.c ---- }

{ do_xstrip: strip with a set of bytes; StripType is 0 left, 1 right,
  2 both }
function XStripB(S: TVmObj; const Sep: RawByteString;
  StripType: Integer): TRef;
var
  B: RawByteString;
  I, J, L: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  I := 0;
  if StripType <> 1 then
    while I < L do
    begin
      if not BInSet(BAt(B, I), Sep) then
        Break;
      Inc(I);
    end;
  J := L;
  if StripType <> 0 then
  begin
    while True do
    begin
      Dec(J);
      if J < I then
        Break;
      if not BInSet(BAt(B, J), Sep) then
        Break;
    end;
    Inc(J);
  end;
  if (I = 0) and (J = L) and (S.Typ = tyBytes) then
    Exit(S);
  Result := NewExactLikeB(S, BCopy(B, I, J - I));
end;

{ do_strip: strip ASCII whitespace }
function WhitespaceStripB(S: TVmObj; StripType: Integer): TRef;
var
  B: RawByteString;
  I, J, L: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  I := 0;
  if StripType <> 1 then
    while I < L do
    begin
      if not IsBSpace(BAt(B, I)) then
        Break;
      Inc(I);
    end;
  J := L;
  if StripType <> 0 then
  begin
    while True do
    begin
      Dec(J);
      if J < I then
        Break;
      if not IsBSpace(BAt(B, J)) then
        Break;
    end;
    Inc(J);
  end;
  if (I = 0) and (J = L) and (S.Typ = tyBytes) then
    Exit(S);
  Result := NewExactLikeB(S, BCopy(B, I, J - I));
end;

{ do_argstrip }
function ArgStripB(S: TVmObj; const A: TArgs; StripType: Integer): TRef;
var
  O: TVmObj;
begin
  if A.N = 0 then
    Exit(WhitespaceStripB(S, StripType));
  O := A.Arg(0);
  if O = VmCore.NoneO then
    Exit(WhitespaceStripB(S, StripType));
  Result := XStripB(S, BufferOf(O), StripType);
end;

function BytesStrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ArgStripB(S, A, 2);
end;

function BytesLstrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ArgStripB(S, A, 0);
end;

function BytesRstrip(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ArgStripB(S, A, 1);
end;

{ ---- split.h ---- }

{ SPLIT_ADD: a piece as a new bytes object }
function PieceRef(S: TVmObj; const B: RawByteString; Left,
  Right: Int64): TRef;
begin
  Result := NewExactLikeB(S, BCopy(B, Left, Right - Left));
end;

{ the collected pieces as a list }
function ListOfRefs(const Refs: TRefs; N: Int64): TRef;
var
  R2: TRefs;
begin
  R2 := Copy(Refs, 0, N);
  Result := VmCore.ListOf(R2);
end;

{ stringlib_split_whitespace }
function SplitWhitespaceB(S: TVmObj; MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, L, N: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Refs := nil;
  N := 0;
  I := 0;
  J := 0;
  while MaxCount > 0 do
  begin
    Dec(MaxCount);
    while I < L do
    begin
      if not IsBSpace(BAt(B, I)) then
        Break;
      Inc(I);
    end;
    if I = L then
      Break;
    J := I;
    Inc(I);
    while I < L do
    begin
      if IsBSpace(BAt(B, I)) then
        Break;
      Inc(I);
    end;
    if (J = 0) and (I = L) and (S.Typ = tyBytes) then
    begin
      { no whitespace: the object itself is the only piece }
      SetLength(Refs, 1);
      Refs[0] := S;
      Exit(VmCore.ListOf(Refs));
    end;
    SetLength(Refs, N + 1);
    Refs[N] := PieceRef(S, B, J, I);
    Inc(N);
  end;
  if I < L then
  begin
    while I < L do
    begin
      if not IsBSpace(BAt(B, I)) then
        Break;
      Inc(I);
    end;
    if I <> L then
    begin
      SetLength(Refs, N + 1);
      Refs[N] := PieceRef(S, B, I, L);
      Inc(N);
    end;
  end;
  Result := ListOfRefs(Refs, N);
end;

{ stringlib_split_char }
function SplitCharB(S: TVmObj; C: Byte; MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, L, N: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Refs := nil;
  N := 0;
  I := 0;
  J := 0;
  while (J < L) and (MaxCount > 0) do
  begin
    Dec(MaxCount);
    while J < L do
    begin
      if BAt(B, J) = C then
      begin
        SetLength(Refs, N + 1);
        Refs[N] := PieceRef(S, B, I, J);
        Inc(N);
        Inc(J);
        I := J;
        Break;
      end;
      Inc(J);
    end;
    if J >= L then
      Break;
  end;
  if (N = 0) and (S.Typ = tyBytes) then
  begin
    { the separator is not in the object }
    SetLength(Refs, 1);
    Refs[0] := S;
    Exit(VmCore.ListOf(Refs));
  end;
  SetLength(Refs, N + 1);
  Refs[N] := PieceRef(S, B, I, L);
  Inc(N);
  Result := ListOfRefs(Refs, N);
end;

{ stringlib_split }
function SplitB(S: TVmObj; const Sep: RawByteString;
  MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, L, LSep, N, Pos: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LSep := Length(Sep);
  if LSep = 0 then
    raise VmCore.ValueErr('empty separator');
  if LSep = 1 then
    Exit(SplitCharB(S, BAt(Sep, 0), MaxCount));
  Refs := nil;
  N := 0;
  I := 0;
  J := 0;
  while MaxCount > 0 do
  begin
    Dec(MaxCount);
    Pos := BFind(B, Sep, I, L);
    if Pos < 0 then
      Break;
    J := Pos;
    SetLength(Refs, N + 1);
    Refs[N] := PieceRef(S, B, I, J);
    Inc(N);
    I := J + LSep;
  end;
  if (N = 0) and (S.Typ = tyBytes) then
  begin
    SetLength(Refs, 1);
    Refs[0] := S;
    Exit(VmCore.ListOf(Refs));
  end;
  SetLength(Refs, N + 1);
  Refs[N] := PieceRef(S, B, I, L);
  Inc(N);
  Result := ListOfRefs(Refs, N);
end;

{ reverse the collected pieces, as PyList_Reverse does }
procedure ReverseRefs(var Refs: TRefs; N: Int64);
var
  K: Int64;
  T: TRef;
begin
  for K := 0 to N div 2 - 1 do
  begin
    T := Refs[K];
    Refs[K] := Refs[N - 1 - K];
    Refs[N - 1 - K] := T;
  end;
end;

{ stringlib_rsplit_whitespace }
function RSplitWhitespaceB(S: TVmObj; MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, L, N: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Refs := nil;
  N := 0;
  I := L - 1;
  J := L - 1;
  while MaxCount > 0 do
  begin
    Dec(MaxCount);
    while I >= 0 do
    begin
      if not IsBSpace(BAt(B, I)) then
        Break;
      Dec(I);
    end;
    if I < 0 then
      Break;
    J := I;
    Dec(I);
    while I >= 0 do
    begin
      if IsBSpace(BAt(B, I)) then
        Break;
      Dec(I);
    end;
    if (J = L - 1) and (I < 0) and (S.Typ = tyBytes) then
    begin
      SetLength(Refs, 1);
      Refs[0] := S;
      Exit(VmCore.ListOf(Refs));
    end;
    SetLength(Refs, N + 1);
    Refs[N] := PieceRef(S, B, I + 1, J + 1);
    Inc(N);
  end;
  if I >= 0 then
  begin
    while I >= 0 do
    begin
      if not IsBSpace(BAt(B, I)) then
        Break;
      Dec(I);
    end;
    if I >= 0 then
    begin
      SetLength(Refs, N + 1);
      Refs[N] := PieceRef(S, B, 0, I + 1);
      Inc(N);
    end;
  end;
  ReverseRefs(Refs, N);
  Result := ListOfRefs(Refs, N);
end;

{ stringlib_rsplit_char }
function RSplitCharB(S: TVmObj; C: Byte; MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, L, N: Int64;
  Matched: Boolean;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Refs := nil;
  N := 0;
  I := L - 1;
  J := L - 1;
  while (I >= 0) and (MaxCount > 0) do
  begin
    Dec(MaxCount);
    Matched := False;
    while I >= 0 do
    begin
      if BAt(B, I) = C then
      begin
        SetLength(Refs, N + 1);
        Refs[N] := PieceRef(S, B, I + 1, J + 1);
        Inc(N);
        Dec(I);
        J := I;
        Matched := True;
        Break;
      end;
      Dec(I);
    end;
    if not Matched then
      Break;
  end;
  if (N = 0) and (S.Typ = tyBytes) then
  begin
    SetLength(Refs, 1);
    Refs[0] := S;
    Exit(VmCore.ListOf(Refs));
  end;
  SetLength(Refs, N + 1);
  Refs[N] := PieceRef(S, B, 0, J + 1);
  Inc(N);
  ReverseRefs(Refs, N);
  Result := ListOfRefs(Refs, N);
end;

{ stringlib_rsplit }
function RSplitB(S: TVmObj; const Sep: RawByteString;
  MaxCount: Int64): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  L, LSep, J, N, Pos: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LSep := Length(Sep);
  if LSep = 0 then
    raise VmCore.ValueErr('empty separator');
  if LSep = 1 then
    Exit(RSplitCharB(S, BAt(Sep, 0), MaxCount));
  Refs := nil;
  N := 0;
  J := L;
  while MaxCount > 0 do
  begin
    Dec(MaxCount);
    Pos := BRFind(B, Sep, 0, J);
    if Pos < 0 then
      Break;
    SetLength(Refs, N + 1);
    Refs[N] := PieceRef(S, B, Pos + LSep, J);
    Inc(N);
    J := Pos;
  end;
  if (N = 0) and (S.Typ = tyBytes) then
  begin
    SetLength(Refs, 1);
    Refs[0] := S;
    Exit(VmCore.ListOf(Refs));
  end;
  SetLength(Refs, N + 1);
  Refs[N] := PieceRef(S, B, 0, J);
  Inc(N);
  ReverseRefs(Refs, N);
  Result := ListOfRefs(Refs, N);
end;

{ stringlib_splitlines }
function SplitLinesB(S: TVmObj; KeepEnds: Boolean): TRef;
var
  B: RawByteString;
  Refs: TRefs;
  I, J, Eol, L, N: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Refs := nil;
  N := 0;
  I := 0;
  J := 0;
  while I < L do
  begin
    while I < L do
    begin
      if IsBLineBreak(BAt(B, I)) then
        Break;
      Inc(I);
    end;
    Eol := I;
    if I < L then
    begin
      if (BAt(B, I) = 13) and (I + 1 < L) and (BAt(B, I + 1) = 10) then
        Inc(I, 2)
      else
        Inc(I);
      if KeepEnds then
        Eol := I;
    end;
    if (J = 0) and (Eol = L) and (S.Typ = tyBytes) then
    begin
      { no line break: the object itself is the only piece }
      SetLength(Refs, 1);
      Refs[0] := S;
      Exit(VmCore.ListOf(Refs));
    end;
    SetLength(Refs, N + 1);
    Refs[N] := PieceRef(S, B, J, Eol);
    Inc(N);
    J := I;
  end;
  Result := ListOfRefs(Refs, N);
end;

{ bytes_split_impl and bytes_rsplit_impl }
function SplitMethodB(S: TVmObj; const A: TArgs; const Name: string;
  R: Boolean): TRef;
var
  Args: TObjs;
  MaxSplit: Int64;
  Sep: RawByteString;
begin
  Args := ClinicArgs(Name, A, ['sep', 'maxsplit'], 0, 2, 0);
  MaxSplit := -1;
  if Args[1] <> nil then
    MaxSplit := ArgSsizeT(Args[1]);
  if MaxSplit < 0 then
    MaxSplit := High(Int64);
  if (Args[0] = nil) or (Args[0] = VmCore.NoneO) then
  begin
    if R then
      Exit(RSplitWhitespaceB(S, MaxSplit));
    Exit(SplitWhitespaceB(S, MaxSplit));
  end;
  Sep := BufferOf(Args[0]);
  if R then
    Result := RSplitB(S, Sep, MaxSplit)
  else
    Result := SplitB(S, Sep, MaxSplit);
end;

function BytesSplit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SplitMethodB(S, A, 'split', False);
end;

function BytesRSplit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SplitMethodB(S, A, 'rsplit', True);
end;

{ bytes_splitlines_impl: clinic keepends: bool = False }
function BytesSplitlines(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  KeepEnds: Boolean;
begin
  Args := ClinicArgs('splitlines', A, ['keepends'], 0, 1, 0);
  KeepEnds := False;
  if Args[0] <> nil then
    KeepEnds := VmCore.Truth(Args[0]);
  Result := SplitLinesB(S, KeepEnds);
end;

{ ---- partition.h ---- }

{ stringlib_partition }
function PartitionB(S: TVmObj; SepObj: TVmObj;
  const Sep: RawByteString): TRef;
var
  B: RawByteString;
  Pos, L, LSep: Int64;
  Refs: TRefs;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LSep := Length(Sep);
  if LSep = 0 then
    raise VmCore.ValueErr('empty separator');
  Pos := BFind(B, Sep, 0, L);
  SetLength(Refs, 3);
  if Pos < 0 then
  begin
    if S is TVmByteArray then
    begin
      Refs[0] := NewByteArray(B);
      Refs[1] := NewByteArray('');
      Refs[2] := NewByteArray('');
    end
    else
    begin
      Refs[0] := S;
      Refs[1] := VmCore.NewBytes('');
      Refs[2] := VmCore.NewBytes('');
    end;
  end
  else
  begin
    Refs[0] := NewExactLikeB(S, BCopy(B, 0, Pos));
    Refs[1] := SepObj;
    Refs[2] := NewExactLikeB(S, BCopy(B, Pos + LSep, L - Pos - LSep));
  end;
  Result := VmCore.NewTuple(Refs);
end;

{ stringlib_rpartition }
function RPartitionB(S: TVmObj; SepObj: TVmObj;
  const Sep: RawByteString): TRef;
var
  B: RawByteString;
  Pos, L, LSep: Int64;
  Refs: TRefs;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LSep := Length(Sep);
  if LSep = 0 then
    raise VmCore.ValueErr('empty separator');
  Pos := BRFind(B, Sep, 0, L);
  SetLength(Refs, 3);
  if Pos < 0 then
  begin
    if S is TVmByteArray then
    begin
      Refs[0] := NewByteArray('');
      Refs[1] := NewByteArray('');
      Refs[2] := NewByteArray(B);
    end
    else
    begin
      Refs[0] := VmCore.NewBytes('');
      Refs[1] := VmCore.NewBytes('');
      Refs[2] := S;
    end;
  end
  else
  begin
    Refs[0] := NewExactLikeB(S, BCopy(B, 0, Pos));
    Refs[1] := SepObj;
    Refs[2] := NewExactLikeB(S, BCopy(B, Pos + LSep, L - Pos - LSep));
  end;
  Result := VmCore.NewTuple(Refs);
end;

{ bytes_partition_impl and bytes_rpartition_impl }
function BytesPartition(S: TVmObj; const A: TArgs): TRef;
var
  Sep: RawByteString;
begin
  Sep := ContigBufferOf(A.Arg(0), 'partition', 'argument');
  Result := PartitionB(S, A.Arg(0), Sep);
end;

function BytesRpartition(S: TVmObj; const A: TArgs): TRef;
var
  Sep: RawByteString;
begin
  Sep := ContigBufferOf(A.Arg(0), 'rpartition', 'argument');
  Result := RPartitionB(S, A.Arg(0), Sep);
end;

{ ---- join.h ---- }

{ stringlib_bytes_join; Mutable is False for bytes and True for
  bytearray }
function JoinB(S: TVmObj; const A: TArgs; Mutable: Boolean): TRef;
var
  Sep, Out: RawByteString;
  Parts: TRawArray;
  Items: TRefs;
  I, N, Total, L, Pos: Int64;
  O: TVmObj;
begin
  Sep := TVmBytes(S).S;
  Items := FastRefs(A.Arg(0), 'can only join an iterable');
  N := Length(Items);
  if N = 0 then
  begin
    if Mutable then
      Exit(NewByteArray(''))
    else
      Exit(VmCore.NewBytes(''));
  end;
  if (N = 1) and not Mutable and (Ob(Items[0]).Typ = tyBytes) then
    Exit(Items[0]);
  { the pre-pass: the bytes of every item and the total size }
  SetLength(Parts, N);
  Total := 0;
  for I := 0 to N - 1 do
  begin
    O := Ob(Items[I]);
    try
      Parts[I] := BufferOf(O);
    except
      on EVmError do
        raise VmCore.TypeErr(Format('sequence item %d: expected a ' +
          'bytes-like object, %s found', [I, Copy(O.Typ.Name, 1, 80)]));
    end;
    Inc(Total, Length(Parts[I]));
    if I <> 0 then
      Inc(Total, Length(Sep));
  end;
  CheckBig(Total);
  SetLength(Out, Total);
  Pos := 0;
  for I := 0 to N - 1 do
  begin
    if I <> 0 then
    begin
      if Length(Sep) > 0 then
        Move(Sep[1], Out[Pos + 1], Length(Sep));
      Inc(Pos, Length(Sep));
    end;
    L := Length(Parts[I]);
    if L > 0 then
      Move(Parts[I][1], Out[Pos + 1], L);
    Inc(Pos, L);
  end;
  if Mutable then
    Result := NewByteArray(Out)
  else
    Result := NewBytesNull(Out);
end;

{ bytes_join }
function BytesJoin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := JoinB(S, A, False);
end;

{ ---- replace.h of transmogrify.h ---- }

{ stringlib_replace_interleave: len(from) = 0, len(to) >= 1 }
function ReplaceInterleaveB(S: TVmObj; const To_: RawByteString;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, LTo, Count, I, Pos: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LTo := Length(To_);
  { 1 at the end plus 1 after every character }
  if MaxCount <= L then
    Count := MaxCount
  else
    Count := L + 1;
  CheckBig(Count * LTo + L);
  SetLength(Out, Count * LTo + L);
  Pos := 0;
  if LTo > 1 then
  begin
    Move(To_[1], Out[1], LTo);
    Inc(Pos, LTo);
    Dec(Count);
    for I := 0 to Count - 1 do
    begin
      Out[Pos + 1] := B[I + 1];
      Inc(Pos);
      Move(To_[1], Out[Pos + 1], LTo);
      Inc(Pos, LTo);
    end;
  end
  else
  begin
    Out[1] := To_[1];
    Inc(Pos);
    Dec(Count);
    for I := 0 to Count - 1 do
    begin
      Out[Pos + 1] := B[I + 1];
      Inc(Pos);
      Out[Pos + 1] := To_[1];
      Inc(Pos);
    end;
  end;
  { the rest of the original string }
  if L - Count > 0 then
    Move(B[Count + 1], Out[Pos + 1], L - Count);
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_delete_single_character }
function ReplaceDeleteCharB(S: TVmObj; FromC: Byte;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, Count, I, J, Start: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  Count := CountCharB(B, FromC, MaxCount);
  if Count = 0 then
    Exit(ReturnSelfB(S));
  SetLength(Out, L - Count);
  J := 0;
  Start := 0;
  while Count > 0 do
  begin
    Dec(Count);
    I := Start;
    while I < L do
    begin
      if BAt(B, I) = FromC then
        Break;
      Inc(I);
    end;
    if I >= L then
      Break;
    if I - Start > 0 then
      Move(B[Start + 1], Out[J + 1], I - Start);
    Inc(J, I - Start);
    Start := I + 1;
  end;
  if L - Start > 0 then
    Move(B[Start + 1], Out[J + 1], L - Start);
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_delete_substring }
function ReplaceDeleteSubB(S: TVmObj; const From: RawByteString;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, LFrom, Count, Start, Pos, J: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LFrom := Length(From);
  Count := BCount(B, From, 0, L, MaxCount);
  if Count = 0 then
    Exit(ReturnSelfB(S));
  SetLength(Out, L - Count * LFrom);
  J := 0;
  Start := 0;
  while Count > 0 do
  begin
    Dec(Count);
    Pos := BFind(B, From, Start, L);
    if Pos < 0 then
      Break;
    if Pos - Start > 0 then
      Move(B[Start + 1], Out[J + 1], Pos - Start);
    Inc(J, Pos - Start);
    Start := Pos + LFrom;
  end;
  if L - Start > 0 then
    Move(B[Start + 1], Out[J + 1], L - Start);
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_single_character_in_place }
function ReplaceInPlaceCharB(S: TVmObj; FromC, ToC: Byte;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, I, Start: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  I := 0;
  while I < L do
  begin
    if BAt(B, I) = FromC then
      Break;
    Inc(I);
  end;
  if I >= L then
    Exit(ReturnSelfB(S));
  Out := BCopy(B, 0, L);
  Out[I + 1] := Chr(ToC);
  Start := I + 1;
  while True do
  begin
    Dec(MaxCount);
    if MaxCount <= 0 then
      Break;
    I := Start;
    while I < L do
    begin
      if BAt(B, I) = FromC then
        Break;
      Inc(I);
    end;
    if I >= L then
      Break;
    Out[I + 1] := Chr(ToC);
    Start := I + 1;
  end;
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_substring_in_place }
function ReplaceInPlaceSubB(S: TVmObj; const From, To_: RawByteString;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, LFrom, Pos, Start: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LFrom := Length(From);
  Pos := BFind(B, From, 0, L);
  if Pos < 0 then
    Exit(ReturnSelfB(S));
  Out := BCopy(B, 0, L);
  Move(To_[1], Out[Pos + 1], LFrom);
  Start := Pos + LFrom;
  while True do
  begin
    Dec(MaxCount);
    if MaxCount <= 0 then
      Break;
    Pos := BFind(B, From, Start, L);
    if Pos < 0 then
      Break;
    Move(To_[1], Out[Pos + 1], LFrom);
    Start := Pos + LFrom;
  end;
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_single_character: len(from) = 1, len(to) >= 2 }
function ReplaceCharB(S: TVmObj; FromC: Byte; const To_: RawByteString;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, LTo, Count, Start, I, J: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LTo := Length(To_);
  Count := CountCharB(B, FromC, MaxCount);
  if Count = 0 then
    Exit(ReturnSelfB(S));
  CheckBig(L + Count * (LTo - 1));
  SetLength(Out, L + Count * (LTo - 1));
  J := 0;
  Start := 0;
  while Count > 0 do
  begin
    Dec(Count);
    I := Start;
    while I < L do
    begin
      if BAt(B, I) = FromC then
        Break;
      Inc(I);
    end;
    if I >= L then
      Break;
    if I = Start then
    begin
      Move(To_[1], Out[J + 1], LTo);
      Inc(J, LTo);
      Inc(Start);
    end
    else
    begin
      Move(B[Start + 1], Out[J + 1], I - Start);
      Inc(J, I - Start);
      Move(To_[1], Out[J + 1], LTo);
      Inc(J, LTo);
      Start := I + 1;
    end;
  end;
  if L - Start > 0 then
    Move(B[Start + 1], Out[J + 1], L - Start);
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace_substring: len(from) >= 2, len(to) >= 1 }
function ReplaceSubB(S: TVmObj; const From, To_: RawByteString;
  MaxCount: Int64): TRef;
var
  B, Out: RawByteString;
  L, LFrom, LTo, Count, Start, Pos, J: Int64;
begin
  B := TVmBytes(S).S;
  L := Length(B);
  LFrom := Length(From);
  LTo := Length(To_);
  Count := BCount(B, From, 0, L, MaxCount);
  if Count = 0 then
    Exit(ReturnSelfB(S));
  CheckBig(L + Count * (LTo - LFrom));
  SetLength(Out, L + Count * (LTo - LFrom));
  J := 0;
  Start := 0;
  while Count > 0 do
  begin
    Dec(Count);
    Pos := BFind(B, From, Start, L);
    if Pos < 0 then
      Break;
    if Pos = Start then
    begin
      Move(To_[1], Out[J + 1], LTo);
      Inc(J, LTo);
      Inc(Start, LFrom);
    end
    else
    begin
      Move(B[Start + 1], Out[J + 1], Pos - Start);
      Inc(J, Pos - Start);
      Move(To_[1], Out[J + 1], LTo);
      Inc(J, LTo);
      Start := Pos + LFrom;
    end;
  end;
  if L - Start > 0 then
    Move(B[Start + 1], Out[J + 1], L - Start);
  Result := NewLikeB(S, Out);
end;

{ stringlib_replace }
function ReplaceB(S: TVmObj; const From, To_: RawByteString;
  MaxCount: Int64): TRef;
var
  L, LFrom, LTo: Int64;
begin
  L := Length(TVmBytes(S).S);
  LFrom := Length(From);
  LTo := Length(To_);
  if L < LFrom then
    Exit(ReturnSelfB(S));
  if MaxCount < 0 then
    MaxCount := High(Int64)
  else if MaxCount = 0 then
    Exit(ReturnSelfB(S));
  if LFrom = 0 then
  begin
    if LTo = 0 then
      Exit(ReturnSelfB(S));
    Exit(ReplaceInterleaveB(S, To_, MaxCount));
  end;
  if LTo = 0 then
  begin
    if LFrom = 1 then
      Exit(ReplaceDeleteCharB(S, BAt(From, 0), MaxCount));
    Exit(ReplaceDeleteSubB(S, From, MaxCount));
  end;
  if LFrom = LTo then
  begin
    if LFrom = 1 then
      Exit(ReplaceInPlaceCharB(S, BAt(From, 0), BAt(To_, 0), MaxCount));
    Exit(ReplaceInPlaceSubB(S, From, To_, MaxCount));
  end;
  if LFrom = 1 then
    Exit(ReplaceCharB(S, BAt(From, 0), To_, MaxCount));
  Result := ReplaceSubB(S, From, To_, MaxCount);
end;

{ bytes_replace_impl }
function BytesReplace(S: TVmObj; const A: TArgs): TRef;
var
  From, To_: RawByteString;
  Count: Int64;
begin
  From := ContigBufferOf(A.Arg(0), 'replace', 'argument 1');
  To_ := ContigBufferOf(A.Arg(1), 'replace', 'argument 2');
  Count := -1;
  if A.N = 3 then
    Count := ArgSsizeT(A.Arg(2));
  Result := ReplaceB(S, From, To_, Count);
end;

{ ---- translate ---- }

{ bytes_translate_impl }
function BytesTranslate(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  TableObj, DelObj: TVmObj;
  B, Table, Del, Out: RawByteString;
  Trans: array[0..255] of Integer;
  I, InLen, OutLen: Int64;
  C, T: Integer;
  Changed, HasTable: Boolean;
begin
  Args := ClinicArgs('translate', A, ['table', 'delete'], 1, 2, 1);
  TableObj := Args[0];
  DelObj := Args[1];
  B := TVmBytes(S).S;
  InLen := Length(B);
  { the table: bytes, None for the identity, or a buffer }
  HasTable := True;
  if TableObj = VmCore.NoneO then
  begin
    HasTable := False;
    Table := '';
  end
  else if VmCore.IsBytes(TableObj) then
    Table := TVmBytes(TableObj).S
  else
    Table := BufferOf(TableObj);
  if HasTable and (Length(Table) <> 256) then
    raise VmCore.ValueErr('translation table must be 256 characters ' +
      'long');
  { the bytes to delete; nil when the argument was not given }
  if DelObj = nil then
    Del := ''
  else if VmCore.IsBytes(DelObj) then
    Del := TVmBytes(DelObj).S
  else
    Del := BufferOf(DelObj);
  SetLength(Out, InLen);
  if (Length(Del) = 0) and HasTable then
  begin
    { no deletions: the faster code }
    Changed := False;
    for I := 0 to InLen - 1 do
    begin
      C := BAt(B, I);
      T := BAt(Table, C);
      Out[I + 1] := Chr(T);
      if T <> C then
        Changed := True;
    end;
    if not Changed and (S.Typ = tyBytes) then
      Exit(S);
    Exit(NewBytesNull(BCopy(Out, 0, InLen)));
  end;
  { the general code }
  for I := 0 to 255 do
    if HasTable then
      Trans[I] := BAt(Table, I)
    else
      Trans[I] := I;
  for I := 0 to Length(Del) - 1 do
    Trans[BAt(Del, I)] := -1;
  OutLen := 0;
  Changed := False;
  for I := 0 to InLen - 1 do
  begin
    C := BAt(B, I);
    T := Trans[C];
    if T <> -1 then
    begin
      Out[OutLen + 1] := Chr(T);
      Inc(OutLen);
      if T <> C then
        Changed := True;
    end
    else
      Changed := True;
  end;
  if not Changed and (S.Typ = tyBytes) then
    Exit(S);
  { _PyBytes_Resize to the size that was written }
  Result := NewBytesNull(BCopy(Out, 0, OutLen));
end;

{ _Py_bytes_maketrans }
function BytesMakeTrans(S: TVmObj; const A: TArgs): TRef;
var
  Frm, To_, Out: RawByteString;
  I: Integer;
begin
  Frm := ContigBufferOf(A.Arg(0), 'maketrans', 'argument 1');
  To_ := ContigBufferOf(A.Arg(1), 'maketrans', 'argument 2');
  if Length(Frm) <> Length(To_) then
    raise VmCore.ValueErr('maketrans arguments must have same length');
  SetLength(Out, 256);
  for I := 0 to 255 do
    Out[I + 1] := Chr(I);
  for I := 0 to Length(Frm) - 1 do
    Out[BAt(Frm, I) + 1] := To_[I + 1];
  Result := NewBytesNull(Out);
end;

{ ---- fromhex and hex ---- }

{ _PyBytes_FromHex with use_bytearray = 0 }
function ParseHexArg(const A: TArgs): RawByteString; forward;

function BytesFromHex(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmType;
  Out: RawByteString;
  R: TRef;
begin
  T := TVmType(S);
  Out := ParseHexArg(A);
  R := NewBytesExact(Out);
  if T <> tyBytes then
    R := VmCore.Call1(T, Ob(R));
  Result := R;
end;

{ _Py_strhex_impl with return_bytes = 0 }
function StrHexOf(const B: RawByteString; Sep: TVmObj;
  BytesPerSep: Integer): string;
var
  SepChar: Byte;
  AbsBps, ResultLen, I, J, Chunks, Chunk, K, L: Int64;
  C: Byte;
  Hex: string;
  Seplen: Int64;
begin
  L := Length(B);
  SepChar := 0;
  if Sep <> nil then
  begin
    Seplen := VmCore.LenOf(Sep);
    if Seplen <> 1 then
      raise VmCore.ValueErr('sep must be length 1.');
    if VmCore.IsStr(Sep) then
    begin
      if MaxCpOf(Sep) > 255 then
        raise VmCore.ValueErr('sep must be ASCII.');
      SepChar := Byte(TVmStr(Sep).Cps[0]);
    end
    else if VmCore.IsBytes(Sep) then
      SepChar := BAt(TVmBytes(Sep).S, 0)
    else
      raise VmCore.TypeErr('sep must be str or bytes.');
    if SepChar > 127 then
      raise VmCore.ValueErr('sep must be ASCII.');
  end
  else
    BytesPerSep := 0;
  AbsBps := Abs(BytesPerSep);
  ResultLen := 0;
  if (BytesPerSep <> 0) and (L > 0) then
    ResultLen := (L - 1) div AbsBps;
  Inc(ResultLen, L * 2);
  if AbsBps >= L then
  begin
    BytesPerSep := 0;
    AbsBps := 0;
  end;
  CheckBig(ResultLen);
  SetLength(Result, ResultLen);
  Hex := '0123456789abcdef';
  if BytesPerSep = 0 then
  begin
    J := 0;
    for I := 0 to L - 1 do
    begin
      C := BAt(B, I);
      Result[J + 1] := Hex[(C shr 4) + 1];
      Result[J + 2] := Hex[(C and 15) + 1];
      Inc(J, 2);
    end;
  end
  else if BytesPerSep < 0 then
  begin
    { positive values count from the right; negative from the left }
    Chunks := (L - 1) div AbsBps;
    I := 0;
    J := 0;
    for Chunk := 0 to Chunks - 1 do
    begin
      for K := 0 to AbsBps - 1 do
      begin
        C := BAt(B, I);
        Inc(I);
        Result[J + 1] := Hex[(C shr 4) + 1];
        Result[J + 2] := Hex[(C and 15) + 1];
        Inc(J, 2);
      end;
      Result[J + 1] := Chr(SepChar);
      Inc(J);
    end;
    while I < L do
    begin
      C := BAt(B, I);
      Inc(I);
      Result[J + 1] := Hex[(C shr 4) + 1];
      Result[J + 2] := Hex[(C and 15) + 1];
      Inc(J, 2);
    end;
  end
  else
  begin
    Chunks := (L - 1) div AbsBps;
    I := L - 1;
    J := ResultLen - 1;
    for Chunk := 0 to Chunks - 1 do
    begin
      for K := 0 to AbsBps - 1 do
      begin
        C := BAt(B, I);
        Dec(I);
        Result[J + 1] := Hex[(C and 15) + 1];
        Dec(J);
        Result[J + 1] := Hex[(C shr 4) + 1];
        Dec(J);
      end;
      Result[J + 1] := Chr(SepChar);
      Dec(J);
    end;
    while I >= 0 do
    begin
      C := BAt(B, I);
      Dec(I);
      Result[J + 1] := Hex[(C and 15) + 1];
      Dec(J);
      Result[J + 1] := Hex[(C shr 4) + 1];
      Dec(J);
    end;
  end;
end;

{ bytes_hex_impl: clinic sep: object = NULL, bytes_per_sep: int = 1 }
function BytesHex(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  Bps: Integer;
begin
  Args := ClinicArgs('hex', A, ['sep', 'bytes_per_sep'], 0, 2, 0);
  Bps := 1;
  if Args[1] <> nil then
    Bps := ArgCInt(Args[1]);
  Result := NewStrOf(StrHexOf(TVmBytes(S).S, Args[0], Bps));
end;

{ ---- decode ---- }

{ bytes_decode_impl }
function BytesDecode(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  Enc, Err: string;
begin
  Args := ClinicArgs('decode', A, ['encoding', 'errors'], 0, 2, 0);
  Enc := 'utf-8';
  Err := 'strict';
  if Args[0] <> nil then
  begin
    if not VmCore.IsStr(Args[0]) then
      BadArgument('decode', 'argument ''encoding''', 'str', Args[0]);
    Enc := TextOf(Args[0]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if Args[1] <> nil then
  begin
    if not VmCore.IsStr(Args[1]) then
      BadArgument('decode', 'argument ''errors''', 'str', Args[1]);
    Err := TextOf(Args[1]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  Result := DecodeBytes(TVmBytes(S).S, Enc, Err);
end;

{ ---- removeprefix and removesuffix ---- }

{ bytes_removeprefix_impl }
function BytesRemovePrefix(S: TVmObj; const A: TArgs): TRef;
var
  B, Prefix: RawByteString;
  L, LPre: Int64;
begin
  Prefix := ContigBufferOf(A.Arg(0), 'removeprefix', 'argument');
  B := TVmBytes(S).S;
  L := Length(B);
  LPre := Length(Prefix);
  if (L >= LPre) and (LPre > 0) and
    (BMemCmp(B, 0, Prefix, 0, LPre) = 0) then
    Exit(NewExactLikeB(S, BCopy(B, LPre, L - LPre)));
  Result := ReturnSelfB(S);
end;

{ bytes_removesuffix_impl }
function BytesRemoveSuffix(S: TVmObj; const A: TArgs): TRef;
var
  B, Suffix: RawByteString;
  L, LSuf: Int64;
begin
  Suffix := ContigBufferOf(A.Arg(0), 'removesuffix', 'argument');
  B := TVmBytes(S).S;
  L := Length(B);
  LSuf := Length(Suffix);
  if (L >= LSuf) and (LSuf > 0) and
    (BMemCmp(B, L - LSuf, Suffix, 0, LSuf) = 0) then
    Exit(NewExactLikeB(S, BCopy(B, 0, L - LSuf)));
  Result := ReturnSelfB(S);
end;

{ ---- find, index, count, startswith, endswith ---- }

function BytesFind(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(FindInternalB('bytes', 'find', S, A, 1));
end;

function BytesIndex(S: TVmObj; const A: TArgs): TRef;
var
  R: Int64;
begin
  R := FindInternalB('bytes', 'index', S, A, 1);
  if R = -1 then
    raise VmCore.ValueErr('subsection not found');
  Result := VmCore.NewInt(R);
end;

function BytesRfind(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(FindInternalB('bytes', 'rfind', S, A, -1));
end;

function BytesRindex(S: TVmObj; const A: TArgs): TRef;
var
  R: Int64;
begin
  R := FindInternalB('bytes', 'rindex', S, A, -1);
  if R = -1 then
    raise VmCore.ValueErr('subsection not found');
  Result := VmCore.NewInt(R);
end;

{ _Py_bytes_count }
function BytesCount(S: TVmObj; const A: TArgs): TRef;
var
  B, Sub: RawByteString;
  SubObj: TVmObj;
  ByteVal: Byte;
  IsByte: Boolean;
  Start, Stop: Int64;
begin
  B := TVmBytes(S).S;
  ParseFindByte('bytes', 'count', A, SubObj, ByteVal, IsByte, Start,
    Stop);
  if IsByte then
    Sub := Chr(ByteVal)
  else
    Sub := BufferOf(SubObj);
  AdjustRange(Length(B), Start, Stop);
  Result := VmCore.NewInt(BCount(B, Sub, Start, Stop, High(Int64)));
end;

function BytesStartswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMatchArgB('bytes', 'startswith', S, A, -1);
end;

function BytesEndswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMatchArgB('bytes', 'endswith', S, A, 1);
end;

{ ---- the last methods ---- }

{ bytes_getnewargs }
function BytesGetNewArgs(S: TVmObj; const A: TArgs): TRef;
var
  Refs: TRefs;
begin
  SetLength(Refs, 1);
  Refs[0] := NewBytesExact(TVmBytes(S).S);
  Result := VmCore.NewTuple(Refs);
end;

{ bytes___bytes___impl }
function BytesBytes(S: TVmObj; const A: TArgs): TRef;
begin
  if S.Typ = tyBytes then
    Exit(S);
  Result := NewBytesExact(TVmBytes(S).S);
end;

{ ---- the constructor ---- }

{ _PyBytes_FromList }
function BytesFromList(X: TVmObj): TRef;
var
  L: TVmList;
  I, N, V: Int64;
  Out: RawByteString;
  R: TRef;
  IV: TVmInt;
begin
  L := TVmList(X);
  N := L.Count;
  CheckBig(N);
  SetLength(Out, N);
  for I := 0 to N - 1 do
  begin
    R := VmCore.Index(L.Item(I));
    IV := TVmInt(Ob(R));
    if IV.IsBig then
      if IV.Big.Negative then
        V := Low(Int64)
      else
        V := High(Int64)
    else
      V := IV.V;
    if (V < 0) or (V >= 256) then
      raise VmCore.ValueErr('bytes must be in range(0, 256)');
    Out[I + 1] := Chr(V);
  end;
  Result := NewBytesExact(Out);
end;

{ _PyBytes_FromTuple }
function BytesFromTuple(X: TVmObj): TRef;
var
  T: TVmTuple;
  I, N, V: Int64;
  Out: RawByteString;
  R: TRef;
  IV: TVmInt;
begin
  T := TVmTuple(X);
  N := T.Count;
  CheckBig(N);
  SetLength(Out, N);
  for I := 0 to N - 1 do
  begin
    R := VmCore.Index(T.Item(I));
    IV := TVmInt(Ob(R));
    if IV.IsBig then
      if IV.Big.Negative then
        V := Low(Int64)
      else
        V := High(Int64)
    else
      V := IV.V;
    if (V < 0) or (V >= 256) then
      raise VmCore.ValueErr('bytes must be in range(0, 256)');
    Out[I + 1] := Chr(V);
  end;
  Result := NewBytesNull(Out);
end;

{ _PyBytes_FromIterator }
function BytesFromIter(It: TVmObj): TRef;
var
  Out: RawByteString;
  N, Cap, V: Int64;
  R: TRef;
  IV: TVmInt;
begin
  Out := '';
  N := 0;
  Cap := 0;
  while True do
  begin
    R := VmCore.IterNext(It);
    if R = nil then
      Break;
    IV := TVmInt(Ob(VmCore.Index(Ob(R))));
    if IV.IsBig then
      if IV.Big.Negative then
        V := Low(Int64)
      else
        V := High(Int64)
    else
      V := IV.V;
    if (V < 0) or (V >= 256) then
      raise VmCore.ValueErr('bytes must be in range(0, 256)');
    if N = Cap then
    begin
      Cap := Cap + Cap div 2 + 8;
      SetLength(Out, Cap);
    end;
    Out[N + 1] := Chr(V);
    Inc(N);
  end;
  SetLength(Out, N);
  Result := NewBytesExact(Out);
end;

{ PyBytes_FromObject }
function BytesFromObject(X: TVmObj): TRef;
var
  It: TRef;
  B: RawByteString;
begin
  if X.Typ = tyBytes then
    Exit(X);
  if X.Typ.S[sBuffer] <> nil then
  begin
    { _PyBytes_FromBuffer: the bytes in C order }
    if X is TVmMemoryView then
      B := MvToContiguous(TVmMemoryView(X), 'C')
    else
      B := BufferOf(X);
    Exit(NewBytesNull(B));
  end;
  if X.Typ = tyList then
    Exit(BytesFromList(X));
  if X.Typ = tyTuple then
    Exit(BytesFromTuple(X));
  if not VmCore.IsStr(X) then
  begin
    try
      It := VmCore.Iter(X);
    except
      on E: EVmError do
      begin
        if not VmCore.ErrIs(E, VmCore.exTypeError) then
          raise;
        It := nil;
      end;
    end;
    if It <> nil then
      Exit(BytesFromIter(Ob(It)));
  end;
  raise VmCore.TypeErr('cannot convert ''' + Copy(X.Typ.Name, 1, 200) +
    ''' object to bytes');
end;

{ bytes_subtype_new: a plain bytes, copied into an instance of T }
function BytesSubtypeNew(T: TVmType; R: TRef): TRef;
var
  O: TVmBytes;
begin
  Result := VmCore.Alloc(T);
  O := TVmBytes(Ob(Result));
  O.S := TVmBytes(Ob(R)).S;
end;

{ PyNumber_AsSsize_t(x, PyExc_OverflowError) }
function ArgSsizeOverflow(O: TVmObj): Int64;
var
  R: TRef;
  V: TVmInt;
begin
  R := VmCore.Index(O);
  V := TVmInt(Ob(R));
  if not V.IsBig then
    Exit(V.V);
  raise VmCore.OverflowErr('cannot fit ''' + Copy(O.Typ.Name, 1, 200) +
    ''' into an index-sized integer');
end;

{ bytes_new_impl }
function BytesNew(T: TVmType; const A: TArgs): TRef;
var
  Args: TObjs;
  X: TVmObj;
  Enc, Err: string;
  HasEnc, HasErr: Boolean;
  R: TRef;
  Size: Int64;
  B: RawByteString;
begin
  Args := ClinicArgs('bytes', A, ['source', 'encoding', 'errors'],
    0, 3, 0);
  X := Args[0];
  HasEnc := Args[1] <> nil;
  HasErr := Args[2] <> nil;
  Enc := '';
  Err := '';
  if HasEnc then
  begin
    if not VmCore.IsStr(Args[1]) then
      BadArgument('bytes', 'argument ''encoding''', 'str', Args[1]);
    Enc := TextOf(Args[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if HasErr then
  begin
    if not VmCore.IsStr(Args[2]) then
      BadArgument('bytes', 'argument ''errors''', 'str', Args[2]);
    Err := TextOf(Args[2]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if X = nil then
  begin
    if HasEnc then
      raise VmCore.TypeErr('encoding without a string argument');
    if HasErr then
      raise VmCore.TypeErr('errors without a string argument');
    R := VmCore.NewBytes('');
  end
  else if HasEnc then
  begin
    { encode via the codec registry }
    if not VmCore.IsStr(X) then
      raise VmCore.TypeErr('encoding without a string argument');
    if not HasErr then
      Err := 'strict';
    R := EncodeStr(X, Enc, Err);
  end
  else if HasErr then
  begin
    if VmCore.IsStr(X) then
      raise VmCore.TypeErr('string argument without an encoding')
    else
      raise VmCore.TypeErr('errors without a string argument');
  end
  else
  begin
    R := VmCore.LookupSpecial(X, '__bytes__');
    if R <> nil then
    begin
      R := VmCore.Call0(Ob(R));
      if not VmCore.IsBytes(Ob(R)) then
        raise VmCore.TypeErr('__bytes__ returned non-bytes (type ' +
          Copy(Ob(R).Typ.Name, 1, 200) + ')');
    end
    else if VmCore.IsStr(X) then
      raise VmCore.TypeErr('string argument without an encoding')
    else if VmCore.HasIndex(X) then
    begin
      { is it an integer? }
      try
        Size := ArgSsizeOverflow(X);
        if Size < 0 then
          raise VmCore.ValueErr('negative count');
        CheckBig(Size);
        { _PyBytes_FromSize(size, 1): calloc, so zero-filled }
        SetLength(B, Size);
        if Size > 0 then
          FillChar(B[1], Size, 0);
        R := NewBytesNull(B);
      except
        on E: EVmError do
        begin
          if not VmCore.ErrIs(E, VmCore.exTypeError) then
            raise;
          { fall through to PyBytes_FromObject }
          R := BytesFromObject(X);
        end;
      end;
    end
    else
      R := BytesFromObject(X);
  end;
  if T <> tyBytes then
    R := BytesSubtypeNew(T, R);
  Result := R;
end;

{ ---- the iterator of a bytes ---- }

{ bytes_iter }
function BytesIter(S: TVmObj): TRef;
var
  It: TVmStrIter;
begin
  It := TVmStrIter.Create(tyBytesIter);
  It.Seq := S;
  It.Index := 0;
  Result := It;
  It.Track;
end;

{ striter_next }
function BytesIterNext(S: TVmObj): TRef;
var
  It: TVmStrIter;
  Seq: TVmBytes;
begin
  It := TVmStrIter(S);
  if It.Seq = nil then
    Exit(nil);
  Seq := TVmBytes(Ob(It.Seq));
  if It.Index < Length(Seq.S) then
  begin
    Result := VmCore.NewInt(BAt(Seq.S, It.Index));
    Inc(It.Index);
    Exit;
  end;
  It.Seq := nil;
  Result := nil;
end;

{ striter_len }
function BytesIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStrIter;
  L: Int64;
begin
  It := TVmStrIter(S);
  L := 0;
  if It.Seq <> nil then
    L := Length(TVmBytes(Ob(It.Seq)).S) - It.Index;
  Result := VmCore.NewInt(L);
end;

{ striter_reduce }
function BytesIterReduce(S: TVmObj; const A: TArgs): TRef;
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
    Result := VmCore.Tuple2(Ob(F), Ob(VmCore.Tuple1(Ob(VmCore.EmptyTuple))));
end;

{ striter_setstate }
function BytesIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStrIter;
  Idx, L: Int64;
begin
  It := TVmStrIter(S);
  Idx := ArgLongDirect(A.Arg(0));
  if It.Seq <> nil then
  begin
    L := Length(TVmBytes(Ob(It.Seq)).S);
    if Idx < 0 then
      Idx := 0
    else if Idx > L then
      Idx := L;
    It.Index := Idx;
  end;
  Result := VmCore.None;
end;

{ ---- the beginning ---- }

procedure InitBytes;
var
  T: TVmType;
  I: Integer;
  O: TVmBytes;
begin
  { CHARACTERS: the singletons of one byte }
  for I := 0 to 255 do
  begin
    O := TVmBytes.Create(tyBytes);
    O.S := Chr(I);
    ByteChars[I] := O;
  end;
  T := tyBytes;
  T.S[sRepr] := @BytesReprSlot;
  T.S[sStr] := @BytesStrSlot;
  T.S[sHash] := @BytesHashSlot;
  T.S[sRich] := @BytesRich;
  T.S[sqLen] := @BytesLenSlot;
  T.S[mpLen] := @BytesLenSlot;
  T.S[sqItem] := @BytesGetItem;
  T.S[mpSub] := @BytesSubscript;
  T.S[sqContains] := @BytesContains;
  T.S[sqConcat] := @BytesConcat;
  T.S[sqRepeat] := @BytesRepeat;
  T.S[nbMod] := @BytesMod;
  T.S[sIter] := @BytesIter;
  T.S[sNew] := @BytesNew;
  T.S[sBuffer] := @BytesBuffer;
  VmCore.AddMethod(T, '__getnewargs__', @BytesGetNewArgs, mkNoArgs);
  VmCore.AddMethod(T, '__bytes__', @BytesBytes, mkNoArgs);
  VmCore.AddMethod(T, 'capitalize', @BytesCapitalize, mkNoArgs);
  VmCore.AddMethod(T, 'center', @BytesCenter, mkPos, 1, 2);
  VmCore.AddMethod(T, 'count', @BytesCount, mkAny);
  VmCore.AddMethod(T, 'decode', @BytesDecode, mkAny);
  VmCore.AddMethod(T, 'endswith', @BytesEndswith, mkAny);
  VmCore.AddMethod(T, 'expandtabs', @BytesExpandTabs, mkAny);
  VmCore.AddMethod(T, 'find', @BytesFind, mkAny);
  VmCore.AddClassMethod(T, 'fromhex', @BytesFromHex, mkOne);
  VmCore.AddMethod(T, 'hex', @BytesHex, mkAny);
  VmCore.AddMethod(T, 'index', @BytesIndex, mkAny);
  VmCore.AddMethod(T, 'isalnum', @BytesIsalnum, mkNoArgs);
  VmCore.AddMethod(T, 'isalpha', @BytesIsalpha, mkNoArgs);
  VmCore.AddMethod(T, 'isascii', @BytesIsascii, mkNoArgs);
  VmCore.AddMethod(T, 'isdigit', @BytesIsdigit, mkNoArgs);
  VmCore.AddMethod(T, 'islower', @BytesIslower, mkNoArgs);
  VmCore.AddMethod(T, 'isspace', @BytesIsspace, mkNoArgs);
  VmCore.AddMethod(T, 'istitle', @BytesIstitle, mkNoArgs);
  VmCore.AddMethod(T, 'isupper', @BytesIsupper, mkNoArgs);
  VmCore.AddMethod(T, 'join', @BytesJoin, mkOne);
  VmCore.AddMethod(T, 'ljust', @BytesLjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'lower', @BytesLower, mkNoArgs);
  VmCore.AddMethod(T, 'lstrip', @BytesLstrip, mkPos, 0, 1);
  VmCore.AddStatic(T, 'maketrans', @BytesMakeTrans, mkPos, 2, 2);
  VmCore.AddMethod(T, 'partition', @BytesPartition, mkOne);
  VmCore.AddMethod(T, 'replace', @BytesReplace, mkPos, 2, 3);
  VmCore.AddMethod(T, 'removeprefix', @BytesRemovePrefix, mkOne);
  VmCore.AddMethod(T, 'removesuffix', @BytesRemoveSuffix, mkOne);
  VmCore.AddMethod(T, 'rfind', @BytesRfind, mkAny);
  VmCore.AddMethod(T, 'rindex', @BytesRindex, mkAny);
  VmCore.AddMethod(T, 'rjust', @BytesRjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'rpartition', @BytesRpartition, mkOne);
  VmCore.AddMethod(T, 'rsplit', @BytesRSplit, mkAny);
  VmCore.AddMethod(T, 'rstrip', @BytesRstrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'split', @BytesSplit, mkAny);
  VmCore.AddMethod(T, 'splitlines', @BytesSplitlines, mkAny);
  VmCore.AddMethod(T, 'startswith', @BytesStartswith, mkAny);
  VmCore.AddMethod(T, 'strip', @BytesStrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'swapcase', @BytesSwapCase, mkNoArgs);
  VmCore.AddMethod(T, 'title', @BytesTitle, mkNoArgs);
  VmCore.AddMethod(T, 'translate', @BytesTranslate, mkAny);
  VmCore.AddMethod(T, 'upper', @BytesUpper, mkNoArgs);
  VmCore.AddMethod(T, 'zfill', @BytesZfill, mkOne);
  T.Doc := 'bytes(iterable_of_ints) -> bytes'#10 +
    'bytes(string, encoding[, errors]) -> bytes'#10 +
    'bytes(bytes_or_buffer) -> immutable copy of bytes_or_buffer'#10 +
    'bytes(int) -> bytes object of size given by the parameter '#10 +
    'initialized with null bytes'#10 +
    'bytes() -> empty bytes object'#10#10 +
    'Construct an immutable array of bytes from:'#10 +
    '  - an iterable yielding integers in range(256)'#10 +
    '  - a text string encoded using the specified encoding'#10 +
    '  - any object implementing the buffer API.'#10 +
    '  - an integer';
  VmCore.ReadyType(T);
  { the iterator of a bytes }
  tyBytesIter := VmCore.NewStatic('bytes_iterator', nil, TVmStrIter, []);
  tyBytesIter.BasicSize := 32;
  T := tyBytesIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @BytesIterNext;
  VmCore.AddMethod(T, '__length_hint__', @BytesIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @BytesIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @BytesIterSetState, mkOne);
  VmCore.ReadyType(T);
end;


{ ---- bytearray: bytearrayobject.c ---- }

function IsNumberObj(O: TVmObj): Boolean; forward;

{ PyByteArray_FromStringAndSize: a fresh bytearray of the exact type.
  The allocation is size + 1, or 0 for an empty one. The text is
  copied, because Pascal strings share their data and a bytearray is
  mutated in place. }
function NewByteArray(const S: RawByteString): TRef;
var
  O: TVmByteArray;
begin
  O := TVmByteArray.Create(tyByteArray);
  SetLength(O.S, Length(S));
  if Length(S) > 0 then
    Move(S[1], O.S[1], Length(S));
  if Length(S) = 0 then
    O.Alloc := 0
  else
    O.Alloc := Length(S) + 1;
  O.LogOffset := 0;
  Result := O;
end;

{ _canresize of bytearrayobject.c }
procedure BACanResize(O: TVmByteArray);
begin
  if O.Views > 0 then
    raise VmCore.ErrOf(VmCore.exBufferError,
      'Existing exports of data: object cannot be re-sized');
end;

{ PyByteArray_Resize: the allocation strategy. O.S must still hold the
  old text; the caller installs the new text afterwards. Only Alloc
  and LogOffset are computed here, exactly as the C code computes
  ob_alloc and ob_start - ob_bytes; the data moves with the Pascal
  string. }
procedure BAResize(O: TVmByteArray; NewSize: Int64);
var
  Alloc, Off, Size, Extra: Int64;
begin
  if NewSize = Length(O.S) then
    Exit;
  BACanResize(O);
  CheckBig(NewSize);
  Alloc := O.Alloc;
  Off := O.LogOffset;
  Size := NewSize;
  if Size + Off + 1 <= Alloc then
  begin
    if Size >= Alloc div 2 then
      Exit;  { minor change inside the buffer: quick exit }
    Alloc := Size + 1;  { major downsize: realloc below }
  end
  else if Size * 8 <= Alloc * 9 then
  begin
    { moderate upsize, overallocated as list_resize does }
    Extra := 6;
    if Size < 9 then
      Extra := 3;
    Alloc := Size + (Size shr 3) + Extra;
  end
  else
    Alloc := Size + 1;  { major upsize: exact }
  CheckBig(Alloc);
  { the realloc path resets the logical start to the buffer start }
  O.Alloc := Alloc;
  O.LogOffset := 0;
end;

{ bytearray_setslice_linear: replace O.S[Lo..Hi) with Bytes. Lo and Hi
  are already clamped. }
procedure BASetsliceLinear(O: TVmByteArray; Lo, Hi: Int64;
  const Bytes: RawByteString);
var
  B, NewText: RawByteString;
  Growth, OldOff, OldAlloc: Int64;
begin
  B := O.S;
  Growth := Length(Bytes) - (Hi - Lo);
  if Growth < 0 then
  begin
    BACanResize(O);
    OldOff := O.LogOffset;
    OldAlloc := O.Alloc;
    if Lo = 0 then
      { shrink the buffer by advancing its logical start }
      O.LogOffset := OldOff - Growth;
    try
      BAResize(O, Length(B) + Growth);
    except
      O.LogOffset := OldOff;
      O.Alloc := OldAlloc;
      raise;
    end;
  end
  else if Growth > 0 then
  begin
    if Length(B) > High(Int64) - Growth then
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
    BAResize(O, Length(B) + Growth);
  end;
  NewText := Copy(B, 1, Lo) + Bytes + Copy(B, Hi + 1, Length(B) - Hi);
  O.S := NewText;
end;

{ bytearray_setslice: delete O.S[Lo..Hi) when Values is nil, else
  replace it with the buffer of Values }
procedure BASetslice(O: TVmByteArray; Lo, Hi: Int64; Values: TVmObj);
var
  Bytes: RawByteString;
  V: TVmObj;
begin
  if Values = O then
  begin
    { make a copy and call this function recursively }
    V := Ob(NewByteArray(O.S));
    BASetslice(O, Lo, Hi, V);
    Exit;
  end;
  if Values = nil then
    Bytes := ''
  else
  begin
    try
      Bytes := BufferOf(Values);
    except
      on EVmError do
        raise VmCore.TypeErr('can''t set bytearray slice from ' +
          Copy(Values.Typ.Name, 1, 100));
    end;
  end;
  if Lo < 0 then
    Lo := 0;
  if Hi < Lo then
    Hi := Lo;
  if Hi > Length(O.S) then
    Hi := Length(O.S);
  BASetsliceLinear(O, Lo, Hi, Bytes);
end;

{ ---- the slots of bytearray ---- }

{ bytearray_repr, without the smart quotes of bytes_repr }
function BAReprText(O: TVmByteArray): string;
var
  B: RawByteString;
  I, L, P: Int64;
  C: Byte;
  Quote: Char;
  Name: string;
  Hex: string;
begin
  Name := O.Typ.Name;
  B := O.S;
  L := Length(B);
  if L > (High(Int64) - 6 - Length(Name)) div 4 then
    raise VmCore.OverflowErr('bytearray object is too large to make repr');
  { the quote: single is preferred; a double quote keeps it single, a
    single quote before any double quote switches to double }
  Quote := '''';
  for I := 0 to L - 1 do
  begin
    C := BAt(B, I);
    if C = Ord('"') then
    begin
      Quote := '''';
      Break;
    end
    else if C = Ord('''') then
      Quote := '"';
  end;
  Hex := '0123456789abcdef';
  SetLength(Result, Length(Name) + 4 + L * 4 + 2);
  P := 1;
  for I := 1 to Length(Name) do
  begin
    Result[P] := Name[I];
    Inc(P);
  end;
  Result[P] := '('; Inc(P);
  Result[P] := 'b'; Inc(P);
  Result[P] := Quote; Inc(P);
  for I := 0 to L - 1 do
  begin
    C := BAt(B, I);
    if (C = Ord('''')) or (C = Ord('\')) then
    begin
      Result[P] := '\'; Inc(P);
      Result[P] := Chr(C); Inc(P);
    end
    else if C = 9 then
    begin
      Result[P] := '\'; Inc(P); Result[P] := 't'; Inc(P);
    end
    else if C = 10 then
    begin
      Result[P] := '\'; Inc(P); Result[P] := 'n'; Inc(P);
    end
    else if C = 13 then
    begin
      Result[P] := '\'; Inc(P); Result[P] := 'r'; Inc(P);
    end
    else if C = 0 then
    begin
      Result[P] := '\'; Inc(P); Result[P] := 'x'; Inc(P);
      Result[P] := '0'; Inc(P); Result[P] := '0'; Inc(P);
    end
    else if (C < 32) or (C >= 127) then
    begin
      Result[P] := '\'; Inc(P); Result[P] := 'x'; Inc(P);
      Result[P] := Hex[(C shr 4) + 1]; Inc(P);
      Result[P] := Hex[(C and 15) + 1]; Inc(P);
    end
    else
    begin
      Result[P] := Chr(C); Inc(P);
    end;
  end;
  Result[P] := Quote; Inc(P);
  Result[P] := ')'; Inc(P);
  SetLength(Result, P - 1);
end;

{ bytearray_repr as a slot }
function BAReprSlot(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr(BAReprText(TVmByteArray(S)));
end;

{ the result of a comparison of two integers, as Py_RETURN_RICHCOMPARE }
function RichOfCmp(C: Int64; Op: Integer): TRef;
begin
  case Op of
    opEq: Result := VmCore.NewBool(C = 0);
    opNe: Result := VmCore.NewBool(C <> 0);
    opLt: Result := VmCore.NewBool(C < 0);
    opLe: Result := VmCore.NewBool(C <= 0);
    opGt: Result := VmCore.NewBool(C > 0);
  else
    Result := VmCore.NewBool(C >= 0);
  end;
end;

{ bytearray_richcompare: both sides must support the buffer protocol }
function BARich(A, B: TVmObj; Op: Integer): TRef;
var
  SA, SB: RawByteString;
  LA, LB, MinL, C: Int64;
begin
  if (A.Typ.S[sBuffer] = nil) or (B.Typ.S[sBuffer] = nil) then
    Exit(VmCore.NotImpl);
  try
    SA := BufferOf(A);
  except
    on EVmError do
      Exit(VmCore.NotImpl);
  end;
  try
    SB := BufferOf(B);
  except
    on EVmError do
      Exit(VmCore.NotImpl);
  end;
  LA := Length(SA);
  LB := Length(SB);
  if (LA <> LB) and ((Op = opEq) or (Op = opNe)) then
    Exit(VmCore.NewBool(Op = opNe));
  MinL := LA;
  if LB < MinL then
    MinL := LB;
  C := 0;
  if MinL > 0 then
    C := BMemCmp(SA, 0, SB, 0, MinL);
  if C <> 0 then
    Exit(RichOfCmp(C, Op));
  Exit(RichOfCmp(LA - LB, Op));
end;

{ bytearray_getitem: sq_item }
function BAGetItem(S: TVmObj; I: Int64): TRef;
var
  B: RawByteString;
begin
  B := TVmByteArray(S).S;
  if (I < 0) or (I >= Length(B)) then
    raise VmCore.IndexErr('bytearray index out of range');
  Result := VmCore.NewInt(BAt(B, I));
end;

{ bytearray_subscript: mp_subscript; a slice is always a new bytearray }
function BASubscript(S, Item: TVmObj): TRef;
var
  B, Out: RawByteString;
  I, L, Start, Stop, Step, N, J, K: Int64;
  SL: TVmSlice;
begin
  B := TVmByteArray(S).S;
  L := Length(B);
  if VmCore.HasIndex(Item) then
  begin
    I := ArgIndexErr(Item);
    if I < 0 then
      Inc(I, L);
    if (I < 0) or (I >= L) then
      raise VmCore.IndexErr('bytearray index out of range');
    Exit(VmCore.NewInt(BAt(B, I)));
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    VmSeq.SliceIndices(SL, L, Start, Stop, Step, N);
    if N <= 0 then
      Exit(NewByteArray(''));
    if Step = 1 then
      Exit(NewByteArray(BCopy(B, Start, N)));
    SetLength(Out, N);
    J := Start;
    for K := 0 to N - 1 do
    begin
      Out[K + 1] := B[J + 1];
      Inc(J, Step);
    end;
    Exit(NewByteArray(Out));
  end;
  raise VmCore.TypeErr('bytearray indices must be integers or slices, ' +
    'not ' + Copy(Item.Typ.Name, 1, 200));
end;

{ bytearray_setitem: sq_ass_item }
procedure BASetItem(S: TVmObj; I: Int64; V: TVmObj);
var
  O: TVmByteArray;
  IVal: Integer;
begin
  O := TVmByteArray(S);
  IVal := -1;
  { GH-91153: the value is converted before the size check }
  if V <> nil then
    IVal := ArgByteValue(V);
  if I < 0 then
    Inc(I, Length(O.S));
  if (I < 0) or (I >= Length(O.S)) then
    raise VmCore.IndexErr('bytearray index out of range');
  if V = nil then
  begin
    BASetslice(O, I, I + 1, nil);
    Exit;
  end;
  O.S[I + 1] := Chr(IVal);
end;

{ bytearray_ass_subscript: mp_ass_subscript; V is nil for a deletion }
procedure BAAssSub(S, K, V: TVmObj);
var
  O: TVmByteArray;
  B, Bytes, NewText: RawByteString;
  I, Start, Stop, Step, SliceLen, Needed, J, Cur, Pos: Int64;
  IVal: Integer;
  Values: TVmObj;
  SL: TVmSlice;
begin
  O := TVmByteArray(S);
  B := O.S;
  Start := 0;
  Stop := 0;
  Step := 1;
  SliceLen := 0;
  if VmCore.HasIndex(K) then
  begin
    I := ArgIndexErr(K);
    IVal := -1;
    { GH-91153: the value is converted before the size check }
    if V <> nil then
      IVal := ArgByteValue(V);
    if I < 0 then
      Inc(I, Length(B));
    if (I < 0) or (I >= Length(B)) then
      raise VmCore.IndexErr('bytearray index out of range');
    if V = nil then
    begin
      { fall through to the slice assignment }
      Start := I;
      Stop := I + 1;
      Step := 1;
      SliceLen := 1;
    end
    else
    begin
      O.S[I + 1] := Chr(IVal);
      Exit;
    end;
  end
  else if K is TVmSlice then
  begin
    SL := TVmSlice(K);
    VmSeq.SliceIndices(SL, Length(B), Start, Stop, Step, SliceLen);
  end
  else
    raise VmCore.TypeErr('bytearray indices must be integers or ' +
      'slices, not ' + Copy(K.Typ.Name, 1, 200));
  if V = nil then
  begin
    Bytes := '';
    Needed := 0;
  end
  else if (V = S) or not (V is TVmByteArray) then
  begin
    if IsNumberObj(V) or VmCore.IsStr(V) then
      raise VmCore.TypeErr('can assign only bytes, buffers, or ' +
        'iterables of ints in range(0, 256)');
    { make a copy and call this function recursively }
    Values := Ob(VmCore.Call1(tyByteArray, V));
    BAAssSub(S, K, Values);
    Exit;
  end
  else
  begin
    Bytes := TVmByteArray(V).S;
    Needed := Length(Bytes);
  end;
  { make sure b[5:2] = ... inserts before 5, not before 2 }
  if ((Step < 0) and (Start < Stop)) or
    ((Step > 0) and (Start > Stop)) then
    Stop := Start;
  if Step = 1 then
  begin
    BASetsliceLinear(O, Start, Stop, Bytes);
    Exit;
  end;
  if Needed = 0 then
  begin
    { delete the extended slice }
    BACanResize(O);
    if SliceLen = 0 then
      Exit;
    if Step < 0 then
    begin
      Stop := Start + 1;
      Start := Stop + Step * (SliceLen - 1) - 1;
      Step := -Step;
    end;
    { the kept bytes, in one pass }
    SetLength(NewText, Length(B) - SliceLen);
    J := 0;
    Cur := 0;
    for I := 0 to SliceLen - 1 do
    begin
      Pos := Start + I * Step;
      while Cur < Pos do
      begin
        NewText[J + 1] := B[Cur + 1];
        Inc(J);
        Inc(Cur);
      end;
      Inc(Cur);
    end;
    while Cur < Length(B) do
    begin
      NewText[J + 1] := B[Cur + 1];
      Inc(J);
      Inc(Cur);
    end;
    BAResize(O, Length(B) - SliceLen);
    O.S := NewText;
    Exit;
  end;
  { assign the extended slice }
  if Needed <> SliceLen then
    raise VmCore.ValueErr(Format('attempt to assign bytes of size %d ' +
      'to extended slice of size %d', [Needed, SliceLen]));
  for J := 0 to SliceLen - 1 do
    O.S[Start + J * Step + 1] := Bytes[J + 1];
end;

{ PyByteArray_Concat: sq_concat; the result is always a new bytearray }
function BAConcat(A, B: TVmObj): TRef;
var
  VA, VB: RawByteString;
begin
  try
    VA := BufferOf(A);
    VB := BufferOf(B);
  except
    on EVmError do
      raise VmCore.TypeErr('can''t concat ' + Copy(B.Typ.Name, 1, 100) +
        ' to ' + Copy(A.Typ.Name, 1, 100));
  end;
  if Length(VA) > High(Int64) - Length(VB) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  Result := NewByteArray(VA + VB);
end;

{ bytearray_repeat: sq_repeat; always a new bytearray, MemoryError on
  an overflow }
function BARepeat(S: TVmObj; N: Int64): TRef;
var
  B: RawByteString;
  L, Size: Int64;
begin
  B := TVmByteArray(S).S;
  if N < 0 then
    N := 0;
  L := Length(B);
  if (N > 0) and (L > High(Int64) div N) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  Size := L * N;
  CheckBig(Size);
  Result := NewByteArray(RepeatBytes(B, Size));
end;

{ bytearray_iconcat: sq_inplace_concat }
function BAIConcat(A, B: TVmObj): TRef;
var
  O: TVmByteArray;
  VB, NewText: RawByteString;
  Size: Int64;
  SelfExport: Boolean;
begin
  O := TVmByteArray(A);
  try
    VB := BufferOf(B);
  except
    on EVmError do
      raise VmCore.TypeErr('can''t concat ' + Copy(B.Typ.Name, 1, 100) +
        ' to ' + Copy(A.Typ.Name, 1, 100));
  end;
  Size := Length(O.S);
  if Size > High(Int64) - Length(VB) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  { PyObject_GetBuffer exports the argument; when it is the bytearray
    itself the export blocks the resize below, as in the C code }
  SelfExport := B = A;
  if SelfExport then
    Inc(O.Views);
  try
    NewText := O.S + VB;
    BAResize(O, Size + Length(VB));
    O.S := NewText;
  finally
    if SelfExport then
      Dec(O.Views);
  end;
  Result := A;
end;

{ bytearray_irepeat: sq_inplace_repeat }
function BAIRepeat(S: TVmObj; N: Int64): TRef;
var
  O: TVmByteArray;
  B: RawByteString;
  L, Size: Int64;
begin
  O := TVmByteArray(S);
  if N < 0 then
    N := 0
  else if N = 1 then
    Exit(S);
  L := Length(O.S);
  if (N > 0) and (L > High(Int64) div N) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  Size := L * N;
  CheckBig(Size);
  B := RepeatBytes(O.S, Size);
  BAResize(O, Size);
  O.S := B;
  Result := S;
end;

{ bytearray_mod: nb_remainder, with use_bytearray = 1 }
function BAMod(A, B: TVmObj): TRef;
begin
  if not (A is TVmByteArray) then
    Exit(VmCore.NotImpl);
  Result := NewByteArray(PercentBytes(TVmBytes(A).S, B));
end;

{ bytearray_getbuffer: writable. The export count is not incremented
  here; only a memoryview holds an export (see the header). }
function BABuffer(S: TVmObj; out B: TBufInfo): Boolean;
var
  O: TVmByteArray;
begin
  O := TVmByteArray(S);
  { the buffer is written through the pointer, so the string must not
    share its data with a bytes object, as BufferOf gives it }
  UniqueString(O.S);
  B.Len := Length(O.S);
  B.ReadOnly := False;
  if B.Len > 0 then
    B.P := @O.S[1]
  else
    B.P := nil;
  Result := True;
end;


{ ---- the constructor of bytearray ---- }

{ PyType_GenericNew: an empty bytearray of the wanted type; the
  arguments are ignored, bytearray___init__ does the work }
function BANew(T: TVmType; const A: TArgs): TRef;
var
  O: TVmByteArray;
begin
  O := TVmByteArray.Create(T);
  O.S := '';
  O.Alloc := 0;
  O.LogOffset := 0;
  Result := O;
end;

{ append one byte to O; with room in the buffer this grows without a
  resize, as the slowpath of bytearray___init___impl does }
procedure BAAppendByte(O: TVmByteArray; V: Byte);
var
  B: RawByteString;
  N: Int64;
begin
  N := Length(O.S);
  if N = High(Int64) then
    raise VmCore.OverflowErr('cannot add more objects to bytearray');
  if N + 1 < O.Alloc then
  begin
    SetLength(O.S, N + 1);
    O.S[N + 1] := Chr(V);
    Exit;
  end;
  B := O.S + Chr(V);
  BAResize(O, N + 1);
  O.S := B;
end;

{ bytearray_iconcat on a raw text: append with the resize }
procedure BAAppendBytes(O: TVmByteArray; const B: RawByteString);
var
  NewText: RawByteString;
  Size: Int64;
begin
  Size := Length(O.S);
  if Size > High(Int64) - Length(B) then
    raise VmCore.ErrOf(VmCore.exMemoryError, '');
  NewText := O.S + B;
  BAResize(O, Size + Length(B));
  O.S := NewText;
end;

{ the slowpath of bytearray___init___impl: the iterator }
procedure BAInitSlow(O: TVmByteArray; X: TVmObj);
var
  It, R: TRef;
  Item: TVmObj;
  Value: Integer;
begin
  try
    It := VmCore.Iter(X);
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exTypeError) then
        raise VmCore.TypeErr('cannot convert ''' +
          Copy(X.Typ.Name, 1, 200) + ''' object to bytearray');
      raise;
    end;
  end;
  while True do
  begin
    R := VmCore.IterNext(Ob(It));
    if R = nil then
      Break;
    Item := Ob(R);
    Value := ArgByteValue(Item);
    BAAppendByte(O, Byte(Value));
  end;
end;

{ bytearray___init___impl }
procedure BAInit(S: TVmObj; const A: TArgs);
var
  O: TVmByteArray;
  Args: TObjs;
  X, Item: TVmObj;
  Enc, Err: string;
  B: RawByteString;
  HasEnc, HasErr, HasCount: Boolean;
  Count, I, N: Int64;
  R: TRef;
  Value: Integer;
  L: TVmList;
  Tup: TVmTuple;
begin
  O := TVmByteArray(S);
  Args := ClinicArgs('bytearray', A, ['source', 'encoding', 'errors'],
    0, 3, 0);
  X := Args[0];
  HasEnc := Args[1] <> nil;
  HasErr := Args[2] <> nil;
  Enc := '';
  Err := 'strict';
  if HasEnc then
  begin
    if not VmCore.IsStr(Args[1]) then
      BadArgument('bytearray', 'argument ''encoding''', 'str', Args[1]);
    Enc := TextOf(Args[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  if HasErr then
  begin
    if not VmCore.IsStr(Args[2]) then
      BadArgument('bytearray', 'argument ''errors''', 'str', Args[2]);
    Err := TextOf(Args[2]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  { empty previous contents, first of all }
  if Length(O.S) <> 0 then
  begin
    BAResize(O, 0);
    O.S := '';
  end;
  if X = nil then
  begin
    if HasEnc then
      raise VmCore.TypeErr('encoding without a string argument');
    if HasErr then
      raise VmCore.TypeErr('errors without a string argument');
    Exit;
  end;
  if VmCore.IsStr(X) then
  begin
    { encode via the codec registry, then append }
    if not HasEnc then
      raise VmCore.TypeErr('string argument without an encoding');
    R := EncodeStr(X, Enc, Err);
    BAAppendBytes(O, TVmBytes(Ob(R)).S);
    Exit;
  end;
  if HasEnc then
    raise VmCore.TypeErr('encoding without a string argument');
  if HasErr then
    raise VmCore.TypeErr('errors without a string argument');
  { is it an integer? }
  HasCount := False;
  Count := 0;
  if VmCore.HasIndex(X) then
  begin
    try
      Count := ArgSsizeOverflow(X);
      HasCount := True;
    except
      on E: EVmError do
        if not VmCore.ErrIs(E, VmCore.exTypeError) then
          raise;
    end;
  end;
  if HasCount then
  begin
    if Count < 0 then
      raise VmCore.ValueErr('negative count');
    if Count > 0 then
    begin
      CheckBig(Count);
      BAResize(O, Count);
      SetLength(B, Count);
      FillChar(B[1], Count, 0);
      O.S := B;
    end;
    Exit;
  end;
  { use the buffer API }
  if X.Typ.S[sBuffer] <> nil then
  begin
    if X is TVmMemoryView then
      B := MvToContiguous(TVmMemoryView(X), 'C')
    else
      B := BufferOf(X);
    BAResize(O, Length(B));
    O.S := B;
    Exit;
  end;
  { an exact list or tuple of exact ints }
  if (X.Typ = tyList) or (X.Typ = tyTuple) then
  begin
    if X.Typ = tyList then
    begin
      L := TVmList(X);
      N := L.Count;
    end
    else
    begin
      Tup := TVmTuple(X);
      N := Tup.Count;
    end;
    CheckBig(N);
    BAResize(O, N);
    SetLength(B, N);
    if N > 0 then
      FillChar(B[1], N, 0);
    O.S := B;
    for I := 0 to N - 1 do
    begin
      if X.Typ = tyList then
        Item := L.Item(I)
      else
        Item := Tup.Item(I);
      if Item.Typ <> tyInt then
      begin
        { not an exact int: resize to 0 and go through the slowpath }
        BAResize(O, 0);
        O.S := '';
        BAInitSlow(O, X);
        Exit;
      end;
      Value := ArgByteValue(Item);
      O.S[I + 1] := Chr(Value);
    end;
    Exit;
  end;
  BAInitSlow(O, X);
end;

{ ---- the methods of bytearray ---- }

{ bytearray_clear_impl }
function BAClear(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
begin
  O := TVmByteArray(S);
  BAResize(O, 0);
  O.S := '';
  Result := VmCore.None;
end;

{ bytearray_copy_impl }
function BACopy(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewByteArray(TVmByteArray(S).S);
end;

{ bytearray_append_impl }
function BAAppend(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  N: Int64;
  V: Integer;
  B: RawByteString;
begin
  O := TVmByteArray(S);
  V := ArgByteValue(A.Arg(0));
  N := Length(O.S);
  if N = High(Int64) then
    raise VmCore.OverflowErr('cannot add more objects to bytearray');
  B := O.S + Chr(V);
  BAResize(O, N + 1);
  O.S := B;
  Result := VmCore.None;
end;

{ bytearray_insert_impl }
function BAInsert(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  N, Index: Int64;
  V: Integer;
  B: RawByteString;
begin
  O := TVmByteArray(S);
  Index := ArgSsizeT(A.Arg(0));
  V := ArgByteValue(A.Arg(1));
  N := Length(O.S);
  if N = High(Int64) then
    raise VmCore.OverflowErr('cannot add more objects to bytearray');
  if Index < 0 then
  begin
    Inc(Index, N);
    if Index < 0 then
      Index := 0;
  end;
  if Index > N then
    Index := N;
  B := Copy(O.S, 1, Index) + Chr(V) + Copy(O.S, Index + 1, N - Index);
  BAResize(O, N + 1);
  O.S := B;
  Result := VmCore.None;
end;

{ bytearray_extend }
function BAExtend(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  X, Item: TVmObj;
  It, R, Temp: TRef;
  B: RawByteString;
  Value: Integer;
begin
  O := TVmByteArray(S);
  X := A.Arg(0);
  { the setslice code only accepts something supporting the buffer }
  if X.Typ.S[sBuffer] <> nil then
  begin
    BASetslice(O, Length(O.S), Length(O.S), X);
    Exit(VmCore.None);
  end;
  try
    It := VmCore.Iter(X);
  except
    on E: EVmError do
    begin
      if VmCore.ErrIs(E, VmCore.exTypeError) then
        raise VmCore.TypeErr('can''t extend bytearray with ' +
          Copy(X.Typ.Name, 1, 100));
      raise;
    end;
  end;
  { collect the items, then append them through setslice, as the C
    code does with its temporary bytearray }
  B := '';
  while True do
  begin
    R := VmCore.IterNext(Ob(It));
    if R = nil then
      Break;
    Item := Ob(R);
    Value := ArgByteValue(Item);
    B := B + Chr(Value);
  end;
  Temp := NewByteArray(B);
  BASetslice(O, Length(O.S), Length(O.S), Ob(Temp));
  Result := VmCore.None;
end;

{ bytearray_pop_impl }
function BAPop(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  N, Index: Int64;
  V: Byte;
  B: RawByteString;
begin
  O := TVmByteArray(S);
  N := Length(O.S);
  Index := -1;
  if A.N = 1 then
    Index := ArgSsizeT(A.Arg(0));
  if N = 0 then
    raise VmCore.IndexErr('pop from empty bytearray');
  if Index < 0 then
    Inc(Index, N);
  if (Index < 0) or (Index >= N) then
    raise VmCore.IndexErr('pop index out of range');
  BACanResize(O);
  V := BAt(O.S, Index);
  B := Copy(O.S, 1, Index) + Copy(O.S, Index + 2, N - Index - 1);
  BAResize(O, N - 1);
  O.S := B;
  Result := VmCore.NewInt(V);
end;

{ bytearray_remove_impl }
function BARemove(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  N, Where: Int64;
  V: Integer;
  B: RawByteString;
begin
  O := TVmByteArray(S);
  V := ArgByteValue(A.Arg(0));
  N := Length(O.S);
  Where := BFind(O.S, Chr(V), 0, N);
  if Where < 0 then
    raise VmCore.ValueErr('value not found in bytearray');
  BACanResize(O);
  B := Copy(O.S, 1, Where) + Copy(O.S, Where + 2, N - Where - 1);
  BAResize(O, N - 1);
  O.S := B;
  Result := VmCore.None;
end;

{ bytearray_reverse_impl: in place, no resize and no export check }
function BAReverse(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
  I, J, N: Int64;
  C: Char;
begin
  O := TVmByteArray(S);
  N := Length(O.S);
  J := N div 2;
  for I := 0 to J - 1 do
  begin
    C := O.S[I + 1];
    O.S[I + 1] := O.S[N - I];
    O.S[N - I] := C;
  end;
  Result := VmCore.None;
end;

{ bytearray_alloc }
function BAAlloc(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(TVmByteArray(S).Alloc);
end;

{ bytearray_sizeof_impl: _PyObject_SIZE is 56 for a bytearray, also
  for a subclass }
function BASizeof(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(56 + TVmByteArray(S).Alloc);
end;

{ _common_reduce of bytearrayobject.c }
function BAReduceCommon(S: TVmObj; Proto: Integer): TRef;
var
  O: TVmByteArray;
  State: TRef;
  Refs: TRefs;
begin
  O := TVmByteArray(S);
  { _PyObject_GetState: the instance dict when there is one }
  State := VmCore.None;
  if O.FDict <> nil then
    State := O.FDict;
  SetLength(Refs, 3);
  Refs[0] := S.Typ;
  Refs[2] := State;
  if Length(O.S) = 0 then
    Refs[1] := VmCore.EmptyTuple
  else if Proto < 3 then
    { the str based reduction for backwards compatibility }
    Refs[1] := VmCore.Tuple2(Ob(DecodeBytes(O.S, 'latin-1', 'strict')),
      Ob(VmCore.NewStr('latin-1')))
  else
    { the byte based reduction; y# makes a bytes object }
    Refs[1] := VmCore.Tuple1(Ob(NewBytesExact(O.S)));
  Result := VmCore.NewTuple(Refs);
end;

{ bytearray_reduce_impl }
function BAReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BAReduceCommon(S, 2);
end;

{ bytearray_reduce_ex_impl }
function BAReduceEx(S: TVmObj; const A: TArgs): TRef;
var
  Proto: Integer;
begin
  Proto := 0;
  if A.N = 1 then
    Proto := ArgCInt(A.Arg(0));
  Result := BAReduceCommon(S, Proto);
end;

{ bytearray_translate_impl: never returns self, and the result is
  resized down to the size that was written }
function BATranslate(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  TableObj, DelObj: TVmObj;
  B, Table, Del, Out: RawByteString;
  Trans: array[0..255] of Integer;
  I, InLen, OutLen: Int64;
  C, T: Integer;
  HasTable: Boolean;
  R: TRef;
  O: TVmByteArray;
begin
  Args := ClinicArgs('translate', A, ['table', 'delete'], 1, 2, 1);
  TableObj := Args[0];
  DelObj := Args[1];
  B := TVmByteArray(S).S;
  InLen := Length(B);
  HasTable := True;
  if TableObj = VmCore.NoneO then
  begin
    HasTable := False;
    Table := '';
  end
  else if VmCore.IsBytes(TableObj) then
    Table := TVmBytes(TableObj).S
  else
    Table := BufferOf(TableObj);
  if HasTable and (Length(Table) <> 256) then
    raise VmCore.ValueErr('translation table must be 256 characters ' +
      'long');
  if DelObj = nil then
    Del := ''
  else if VmCore.IsBytes(DelObj) then
    Del := TVmBytes(DelObj).S
  else
    Del := BufferOf(DelObj);
  SetLength(Out, InLen);
  if (Length(Del) = 0) and HasTable then
  begin
    { no deletions: the faster code, no resize down }
    for I := 0 to InLen - 1 do
    begin
      C := BAt(B, I);
      Out[I + 1] := Chr(BAt(Table, C));
    end;
    Exit(NewByteArray(Out));
  end;
  for I := 0 to 255 do
    if HasTable then
      Trans[I] := BAt(Table, I)
    else
      Trans[I] := I;
  for I := 0 to Length(Del) - 1 do
    Trans[BAt(Del, I)] := -1;
  OutLen := 0;
  for I := 0 to InLen - 1 do
  begin
    C := BAt(B, I);
    T := Trans[C];
    if T <> -1 then
    begin
      Out[OutLen + 1] := Chr(T);
      Inc(OutLen);
    end;
  end;
  { FromStringAndSize(NULL, InLen), then resized down to OutLen }
  R := NewByteArray(Out);
  O := TVmByteArray(Ob(R));
  if InLen > 0 then
  begin
    BAResize(O, OutLen);
    O.S := BCopy(Out, 0, OutLen);
  end;
  Result := R;
end;

{ the hex parsing of _PyBytes_FromHex, shared by bytes and bytearray }
function ParseHexArg(const A: TArgs): RawByteString;
var
  Cps: TIntArray;
  I, L, Pos: Int64;
  Top, Bot: Integer;
  Out: RawByteString;
begin
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument('fromhex', 'argument', 'str', A.Arg(0));
  Cps := TVmStr(A.Arg(0)).Cps;
  L := Length(Cps);
  { the first non-ASCII character is the error }
  for I := 0 to L - 1 do
    if Cps[I] >= 128 then
      raise VmCore.ValueErr(Format('non-hexadecimal number found in ' +
        'fromhex() arg at position %d', [I]));
  SetLength(Out, L div 2);
  Pos := 0;
  I := 0;
  while I < L do
  begin
    if IsBSpace(Cps[I]) then
    begin
      while I < L do
      begin
        if not IsBSpace(Cps[I]) then
          Break;
        Inc(I);
      end;
      if I >= L then
        Break;
    end;
    Top := HexDigitValue(Cps[I]);
    if Top >= 16 then
      raise VmCore.ValueErr(Format('non-hexadecimal number found in ' +
        'fromhex() arg at position %d', [I]));
    Inc(I);
    if I >= L then
      raise VmCore.ValueErr(Format('non-hexadecimal number found in ' +
        'fromhex() arg at position %d', [I]));
    Bot := HexDigitValue(Cps[I]);
    if Bot >= 16 then
      raise VmCore.ValueErr(Format('non-hexadecimal number found in ' +
        'fromhex() arg at position %d', [I]));
    Inc(I);
    Out[Pos + 1] := Chr((Top shl 4) + Bot);
    Inc(Pos);
  end;
  SetLength(Out, Pos);
  Result := Out;
end;

{ bytearray_fromhex_impl }
function BAFromHex(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmType;
  R: TRef;
begin
  T := TVmType(S);
  R := NewByteArray(ParseHexArg(A));
  if T <> tyByteArray then
    R := VmCore.Call1(T, Ob(R));
  Result := R;
end;

{ bytearray_partition and bytearray_rpartition: the separator is
  copied into a bytearray first, and the middle of the result is that
  copy }
function BAPartition(S: TVmObj; const A: TArgs): TRef;
var
  Sep: RawByteString;
  SepObj: TRef;
begin
  Sep := ContigBufferOf(A.Arg(0), 'partition', 'argument');
  SepObj := NewByteArray(Sep);
  Result := PartitionB(S, Ob(SepObj), Sep);
end;

function BARpartition(S: TVmObj; const A: TArgs): TRef;
var
  Sep: RawByteString;
  SepObj: TRef;
begin
  Sep := ContigBufferOf(A.Arg(0), 'rpartition', 'argument');
  SepObj := NewByteArray(Sep);
  Result := RPartitionB(S, Ob(SepObj), Sep);
end;

{ bytearray_join: self is exported while the iterable is consumed }
function BAJoin(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmByteArray;
begin
  O := TVmByteArray(S);
  Inc(O.Views);
  try
    Result := JoinB(S, A, True);
  finally
    Dec(O.Views);
  end;
end;

{ ---- the find family, with the bytearray name ---- }

function BAFind(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(FindInternalB('bytearray', 'find', S, A, 1));
end;

function BAIndex(S: TVmObj; const A: TArgs): TRef;
var
  R: Int64;
begin
  R := FindInternalB('bytearray', 'index', S, A, 1);
  if R = -1 then
    raise VmCore.ValueErr('subsection not found');
  Result := VmCore.NewInt(R);
end;

function BARfind(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(FindInternalB('bytearray', 'rfind', S, A, -1));
end;

function BARindex(S: TVmObj; const A: TArgs): TRef;
var
  R: Int64;
begin
  R := FindInternalB('bytearray', 'rindex', S, A, -1);
  if R = -1 then
    raise VmCore.ValueErr('subsection not found');
  Result := VmCore.NewInt(R);
end;

function BACount(S: TVmObj; const A: TArgs): TRef;
var
  B, Sub: RawByteString;
  SubObj: TVmObj;
  ByteVal: Byte;
  IsByte: Boolean;
  Start, Stop: Int64;
begin
  B := TVmByteArray(S).S;
  ParseFindByte('bytearray', 'count', A, SubObj, ByteVal, IsByte, Start,
    Stop);
  if IsByte then
    Sub := Chr(ByteVal)
  else
    Sub := BufferOf(SubObj);
  AdjustRange(Length(B), Start, Stop);
  Result := VmCore.NewInt(BCount(B, Sub, Start, Stop, High(Int64)));
end;

function BAStartswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMatchArgB('bytearray', 'startswith', S, A, -1);
end;

function BAEndswith(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TailMatchArgB('bytearray', 'endswith', S, A, 1);
end;

{ bytearray_iter }
function BAIter(S: TVmObj): TRef;
var
  It: TVmStrIter;
begin
  It := TVmStrIter.Create(tyByteArrayIter);
  It.Seq := S;
  It.Index := 0;
  Result := It;
  It.Track;
end;

{ ---- the beginning ---- }

procedure InitByteArray;
var
  T: TVmType;
begin
  tyByteArray := VmCore.NewStatic('bytearray', tyObject, TVmByteArray,
    [tfBase, tfItems]);
  tyByteArray.Flags := tyByteArray.Flags - [tfGC];
  T := tyByteArray;
  T.S[sRepr] := @BAReprSlot;
  T.S[sStr] := @BAReprSlot;
  T.S[sHash] := @VmCore.HashNotImpl;
  T.S[sRich] := @BARich;
  T.S[sqLen] := @BytesLenSlot;
  T.S[mpLen] := @BytesLenSlot;
  T.S[sqItem] := @BAGetItem;
  T.S[mpSub] := @BASubscript;
  T.S[sqAss] := @BASetItem;
  T.S[mpAss] := @BAAssSub;
  T.S[sqContains] := @BytesContains;
  T.S[sqConcat] := @BAConcat;
  T.S[sqRepeat] := @BARepeat;
  T.S[sqIConcat] := @BAIConcat;
  T.S[sqIRepeat] := @BAIRepeat;
  T.S[nbMod] := @BAMod;
  T.S[sIter] := @BAIter;
  T.S[sNew] := @BANew;
  T.S[sInit] := @BAInit;
  T.S[sBuffer] := @BABuffer;
  VmCore.AddMethod(T, '__alloc__', @BAAlloc, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @BAReduce, mkNoArgs);
  VmCore.AddMethod(T, '__reduce_ex__', @BAReduceEx, mkPos, 0, 1);
  VmCore.AddMethod(T, '__sizeof__', @BASizeof, mkNoArgs);
  VmCore.AddMethod(T, 'append', @BAAppend, mkOne);
  VmCore.AddMethod(T, 'capitalize', @BytesCapitalize, mkNoArgs);
  VmCore.AddMethod(T, 'center', @BytesCenter, mkPos, 1, 2);
  VmCore.AddMethod(T, 'clear', @BAClear, mkNoArgs);
  VmCore.AddMethod(T, 'copy', @BACopy, mkNoArgs);
  VmCore.AddMethod(T, 'count', @BACount, mkAny);
  VmCore.AddMethod(T, 'decode', @BytesDecode, mkAny);
  VmCore.AddMethod(T, 'endswith', @BAEndswith, mkAny);
  VmCore.AddMethod(T, 'expandtabs', @BytesExpandTabs, mkAny);
  VmCore.AddMethod(T, 'extend', @BAExtend, mkOne);
  VmCore.AddMethod(T, 'find', @BAFind, mkAny);
  VmCore.AddClassMethod(T, 'fromhex', @BAFromHex, mkOne);
  VmCore.AddMethod(T, 'hex', @BytesHex, mkAny);
  VmCore.AddMethod(T, 'index', @BAIndex, mkAny);
  VmCore.AddMethod(T, 'insert', @BAInsert, mkPos, 2, 2);
  VmCore.AddMethod(T, 'isalnum', @BytesIsalnum, mkNoArgs);
  VmCore.AddMethod(T, 'isalpha', @BytesIsalpha, mkNoArgs);
  VmCore.AddMethod(T, 'isascii', @BytesIsascii, mkNoArgs);
  VmCore.AddMethod(T, 'isdigit', @BytesIsdigit, mkNoArgs);
  VmCore.AddMethod(T, 'islower', @BytesIslower, mkNoArgs);
  VmCore.AddMethod(T, 'isspace', @BytesIsspace, mkNoArgs);
  VmCore.AddMethod(T, 'istitle', @BytesIstitle, mkNoArgs);
  VmCore.AddMethod(T, 'isupper', @BytesIsupper, mkNoArgs);
  VmCore.AddMethod(T, 'join', @BAJoin, mkOne);
  VmCore.AddMethod(T, 'ljust', @BytesLjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'lower', @BytesLower, mkNoArgs);
  VmCore.AddMethod(T, 'lstrip', @BytesLstrip, mkPos, 0, 1);
  VmCore.AddStatic(T, 'maketrans', @BytesMakeTrans, mkPos, 2, 2);
  VmCore.AddMethod(T, 'partition', @BAPartition, mkOne);
  VmCore.AddMethod(T, 'pop', @BAPop, mkPos, 0, 1);
  VmCore.AddMethod(T, 'remove', @BARemove, mkOne);
  VmCore.AddMethod(T, 'replace', @BytesReplace, mkPos, 2, 3);
  VmCore.AddMethod(T, 'removeprefix', @BytesRemovePrefix, mkOne);
  VmCore.AddMethod(T, 'removesuffix', @BytesRemoveSuffix, mkOne);
  VmCore.AddMethod(T, 'reverse', @BAReverse, mkNoArgs);
  VmCore.AddMethod(T, 'rfind', @BARfind, mkAny);
  VmCore.AddMethod(T, 'rindex', @BARindex, mkAny);
  VmCore.AddMethod(T, 'rjust', @BytesRjust, mkPos, 1, 2);
  VmCore.AddMethod(T, 'rpartition', @BARpartition, mkOne);
  VmCore.AddMethod(T, 'rsplit', @BytesRSplit, mkAny);
  VmCore.AddMethod(T, 'rstrip', @BytesRstrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'split', @BytesSplit, mkAny);
  VmCore.AddMethod(T, 'splitlines', @BytesSplitlines, mkAny);
  VmCore.AddMethod(T, 'startswith', @BAStartswith, mkAny);
  VmCore.AddMethod(T, 'strip', @BytesStrip, mkPos, 0, 1);
  VmCore.AddMethod(T, 'swapcase', @BytesSwapCase, mkNoArgs);
  VmCore.AddMethod(T, 'title', @BytesTitle, mkNoArgs);
  VmCore.AddMethod(T, 'translate', @BATranslate, mkAny);
  VmCore.AddMethod(T, 'upper', @BytesUpper, mkNoArgs);
  VmCore.AddMethod(T, 'zfill', @BytesZfill, mkOne);
  T.Doc := 'bytearray(iterable_of_ints) -> bytearray'#10 +
    'bytearray(string, encoding[, errors]) -> bytearray'#10 +
    'bytearray(bytes_or_buffer) -> mutable copy of bytes_or_buffer'#10 +
    'bytearray(int) -> bytes array of size given by the parameter '#10 +
    'initialized with null bytes'#10 +
    'bytearray() -> empty bytes array'#10#10 +
    'Construct a mutable bytearray object from:'#10 +
    '  - an iterable yielding integers in range(256)'#10 +
    '  - a text string encoded using the specified encoding'#10 +
    '  - a bytes or a buffer object'#10 +
    '  - any object implementing the buffer API.'#10 +
    '  - an integer';
  VmCore.ReadyType(T);
  { the iterator of a bytearray }
  tyByteArrayIter := VmCore.NewStatic('bytearray_iterator', nil,
    TVmStrIter, []);
  tyByteArrayIter.BasicSize := 32;
  T := tyByteArrayIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @BytesIterNext;
  VmCore.AddMethod(T, '__length_hint__', @BytesIterLen, mkNoArgs);
  VmCore.AddMethod(T, '__reduce__', @BytesIterReduce, mkNoArgs);
  VmCore.AddMethod(T, '__setstate__', @BytesIterSetState, mkOne);
  VmCore.ReadyType(T);
end;


{ one side of a comparison or a copy: the data pointer and the logical
  structure of a view, or of a plain exporter as a 1-dim byte view }
type
  TMvSide = record
    Ptr: PByte;
    ItemSize: Int64;
    Fmt: string;
    Shape, Strides: TInt64Array;
    MV: TVmMemoryView;
  end;

{ the format without the '@' }
function MvFmtChar(const Fmt: string): string;
begin
  Result := Fmt;
  if (Length(Result) > 0) and (Result[1] = '@') then
    Delete(Result, 1, 1);
end;

procedure MvSideOfView(MV: TVmMemoryView; out Side: TMvSide);
begin
  Side.Ptr := MvPtr(MV);
  Side.ItemSize := MV.ItemSize;
  Side.Fmt := MV.Fmt;
  Side.Shape := MV.Shape;
  Side.Strides := MV.Strides;
  Side.MV := MV;
end;

{ lookup_dimension of memoryobject.c: the offset change of one index }
function MvLookupDim(MV: TVmMemoryView; Dim: Integer; Idx: Int64): Int64;
var
  N: Int64;
begin
  N := MV.Shape[Dim];
  if Idx < 0 then
    Inc(Idx, N);
  if (Idx < 0) or (Idx >= N) then
    raise VmCore.IndexErr(Format('index out of bounds on dimension %d',
      [Dim + 1]));
  Result := MV.Strides[Dim] * Idx;
end;

{ ptr_from_tuple of memoryobject.c: the offset of the item at the tuple }
function MvOffsetTuple(MV: TVmMemoryView; T: TVmTuple): Int64;
var
  N, I: Integer;
  Off: Int64;
begin
  N := T.Count;
  if N > Length(MV.Shape) then
    raise VmCore.TypeErr(Format('cannot index %d-dimension view with ' +
      '%d-element tuple', [Length(MV.Shape), N]));
  Off := 0;
  for I := 0 to N - 1 do
    Inc(Off, MvLookupDim(MV, I, ArgIndexErr(Ob(T.A[I]))));
  Result := Off;
end;

{ is_multiindex and is_multislice of memoryobject.c }
function MvIsMultiIndex(Key: TVmObj): Boolean;
var
  T: TVmTuple;
  I: Integer;
begin
  if not (Key is TVmTuple) then
    Exit(False);
  T := TVmTuple(Key);
  for I := 0 to T.Count - 1 do
    if not VmCore.HasIndex(Ob(T.A[I])) then
      Exit(False);
  Result := True;
end;

function MvIsMultiSlice(Key: TVmObj): Boolean;
var
  T: TVmTuple;
  I: Integer;
begin
  if not (Key is TVmTuple) then
    Exit(False);
  T := TVmTuple(Key);
  if T.Count = 0 then
    Exit(False);
  for I := 0 to T.Count - 1 do
    if not (Ob(T.A[I]) is TVmSlice) then
      Exit(False);
  Result := True;
end;

{ memory_item of memoryobject.c; also the sq_item slot }
function MvItem(S: TVmObj; I: Int64): TRef;
var
  MV: TVmMemoryView;
  Fmt: string;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Fmt := MvAdjustFmt(MV);
  if Length(MV.Shape) = 0 then
    raise VmCore.TypeErr('invalid indexing of 0-dim memory');
  if Length(MV.Shape) = 1 then
    Exit(MvUnpackSingle(MV, MvAt(MvPtr(MV), MvLookupDim(MV, 0, I)), Fmt));
  raise VmCore.ErrOf(VmCore.exNotImplementedError,
    'multi-dimensional sub-views are not implemented');
end;

{ memory_item_multi of memoryobject.c }
function MvItemMulti(MV: TVmMemoryView; Key: TVmObj): TRef;
var
  Fmt: string;
  Off: Int64;
begin
  MvCheckReleased(MV);
  Fmt := MvAdjustFmt(MV);
  if TVmTuple(Key).Count < Length(MV.Shape) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'sub-views are not implemented');
  Off := MvOffsetTuple(MV, TVmTuple(Key));
  Result := MvUnpackSingle(MV, MvAt(MvPtr(MV), Off), Fmt);
end;

{ memory_subscript of memoryobject.c; also the mp_subscript slot }
function MvSubscript(S, Key: TVmObj): TRef;
var
  MV, New: TVmMemoryView;
  SL: TVmSlice;
  Start, Stop, Step, N: Int64;
  I: Integer;
  Fmt: string;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  if Length(MV.Shape) = 0 then
  begin
    if (Key is TVmTuple) and (TVmTuple(Key).Count = 0) then
    begin
      Fmt := MvAdjustFmt(MV);
      Exit(MvUnpackSingle(MV, MvPtr(MV), Fmt));
    end;
    if Key = VmCore.EllipsisO then
      Exit(S);
    raise VmCore.TypeErr('invalid indexing of 0-dim memory');
  end;
  if VmCore.HasIndex(Key) then
    Exit(MvItem(S, ArgIndexErr(Key)));
  if Key is TVmSlice then
  begin
    { mbuf_add_view, init_slice on the first dimension, init_len }
    SL := TVmSlice(Key);
    New := MvNewView(MV);
    VmSeq.SliceIndices(SL, MV.Shape[0], Start, Stop, Step, N);
    New.Offset := MV.Offset + MV.Strides[0] * Start;
    New.Shape[0] := N;
    New.Strides[0] := MV.Strides[0] * Step;
    New.ByteLen := New.ItemSize;
    for I := 0 to High(New.Shape) do
      New.ByteLen := New.ByteLen * New.Shape[I];
    Exit(New);
  end;
  if MvIsMultiIndex(Key) then
    Exit(MvItemMulti(MV, Key));
  if MvIsMultiSlice(Key) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'multi-dimensional slicing is not implemented');
  raise VmCore.TypeErr('memoryview: invalid slice key');
end;

{ memory_length of memoryobject.c; the sq_length and mp_length slot }
function MvLength(S: TVmObj): Int64;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  if Length(MV.Shape) = 0 then
    raise VmCore.TypeErr('0-dim memory has no length');
  Result := MV.Shape[0];
end;

{ equiv_format and equiv_shape of memoryobject.c }
function MvEquivFormat(const DA, SA: TMvSide): Boolean;
begin
  Result := (MvFmtChar(DA.Fmt) = MvFmtChar(SA.Fmt)) and
    (DA.ItemSize = SA.ItemSize);
end;

function MvEquivShape(const DA, SA: TMvSide): Boolean;
var
  I: Integer;
begin
  if Length(DA.Shape) <> Length(SA.Shape) then
    Exit(False);
  for I := 0 to High(DA.Shape) do
  begin
    if DA.Shape[I] <> SA.Shape[I] then
      Exit(False);
    if DA.Shape[I] = 0 then
      Break;
  end;
  Result := True;
end;

{ the one-dimensional slice assignment of memory_ass_sub: copy_single with
  the temp buffer of copy_base, so overlapping sources are safe }
procedure MvAssignSlice(MV: TVmMemoryView; Key: TVmObj; V: TVmObj);
var
  SL: TVmSlice;
  Start, Stop, Step, N: Int64;
  Src, Dest: TMvSide;
  B, Temp: RawByteString;
  I, DOff: Int64;
begin
  SL := TVmSlice(Key);
  VmSeq.SliceIndices(SL, MV.Shape[0], Start, Stop, Step, N);
  { the rvalue must be an exporter; the error of GetBuffer propagates }
  if V is TVmMemoryView then
  begin
    MvCheckReleased(TVmMemoryView(V));
    MvSideOfView(TVmMemoryView(V), Src);
  end
  else
  begin
    B := BufferOf(V);
    Src.ItemSize := 1;
    Src.Fmt := 'B';
    SetLength(Src.Shape, 1);
    Src.Shape[0] := Length(B);
    SetLength(Src.Strides, 1);
    Src.Strides[0] := 1;
    Src.MV := nil;
    if Length(B) > 0 then
      Src.Ptr := @B[1]
    else
      Src.Ptr := nil;
  end;
  Dest.Ptr := MvAt(MvPtr(MV), MV.Strides[0] * Start);
  Dest.ItemSize := MV.ItemSize;
  Dest.Fmt := MV.Fmt;
  SetLength(Dest.Shape, 1);
  Dest.Shape[0] := N;
  SetLength(Dest.Strides, 1);
  Dest.Strides[0] := MV.Strides[0] * Step;
  Dest.MV := MV;
  if not MvEquivFormat(Dest, Src) or not MvEquivShape(Dest, Src) then
    raise VmCore.ValueErr('memoryview assignment: lvalue and rvalue ' +
      'have different structures');
  SetLength(Temp, N * Dest.ItemSize);
  for I := 0 to N - 1 do
    if Dest.ItemSize > 0 then
      Move(MvAt(Src.Ptr, I * Src.Strides[0])^,
        Temp[I * Dest.ItemSize + 1], Dest.ItemSize);
  if Dest.Strides[0] = Dest.ItemSize then
  begin
    if N * Dest.ItemSize > 0 then
      Move(Temp[1], Dest.Ptr^, N * Dest.ItemSize);
  end
  else
  begin
    DOff := 0;
    for I := 0 to N - 1 do
    begin
      if Dest.ItemSize > 0 then
        Move(Temp[I * Dest.ItemSize + 1], MvAt(Dest.Ptr, DOff)^,
          Dest.ItemSize);
      Inc(DOff, Dest.Strides[0]);
    end;
  end;
end;

{ memory_ass_sub of memoryobject.c; the mp_ass_sub script slot; V is nil
  for a deletion }
procedure MvAssSub(S, Key, V: TVmObj);
var
  MV: TVmMemoryView;
  Fmt: string;
  N: Integer;
  Off: Int64;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Fmt := MvAdjustFmt(MV);
  if MV.ReadOnly then
    raise VmCore.TypeErr('cannot modify read-only memory');
  if V = nil then
    raise VmCore.TypeErr('cannot delete memory');
  N := Length(MV.Shape);
  if N = 0 then
  begin
    if (Key = VmCore.EllipsisO) or
      ((Key is TVmTuple) and (TVmTuple(Key).Count = 0)) then
    begin
      MvPackSingle(MV, MvPtr(MV), V, Fmt);
      Exit;
    end;
    raise VmCore.TypeErr('invalid indexing of 0-dim memory');
  end;
  if VmCore.HasIndex(Key) then
  begin
    if N > 1 then
      raise VmCore.ErrOf(VmCore.exNotImplementedError,
        'sub-views are not implemented');
    Off := MvLookupDim(MV, 0, ArgIndexErr(Key));
    MvPackSingle(MV, MvAt(MvPtr(MV), Off), V, Fmt);
    Exit;
  end;
  if (Key is TVmSlice) and (N = 1) then
  begin
    MvAssignSlice(MV, Key, V);
    Exit;
  end;
  if MvIsMultiIndex(Key) then
  begin
    if TVmTuple(Key).Count < N then
      raise VmCore.ErrOf(VmCore.exNotImplementedError,
        'sub-views are not implemented');
    Off := MvOffsetTuple(MV, TVmTuple(Key));
    MvPackSingle(MV, MvAt(MvPtr(MV), Off), V, Fmt);
    Exit;
  end;
  if (Key is TVmSlice) or MvIsMultiSlice(Key) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'memoryview slice assignments are currently restricted to ndim = 1');
  raise VmCore.TypeErr('memoryview: invalid slice key');
end;

{ tolist_base and tolist_rec of memoryobject.c }
function MvToListRec(MV: TVmMemoryView; P: PByte; Dim: Integer;
  Off: Int64; const Fmt: string): TRef;
var
  Refs: TRefs;
  I, N, O2: Int64;
begin
  N := MV.Shape[Dim];
  SetLength(Refs, N);
  O2 := Off;
  for I := 0 to N - 1 do
  begin
    if Dim = High(MV.Shape) then
      Refs[I] := MvUnpackSingle(MV, MvAt(P, O2), Fmt)
    else
      Refs[I] := MvToListRec(MV, P, Dim + 1, O2, Fmt);
    Inc(O2, MV.Strides[Dim]);
  end;
  Result := VmCore.ListOf(Refs);
end;

{ memoryview_tolist_impl }
function MvToList(S: TVmObj; const A: TArgs): TRef;
var
  MV: TVmMemoryView;
  Fmt: string;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Fmt := MvAdjustFmt(MV);
  if Length(MV.Shape) = 0 then
    Exit(MvUnpackSingle(MV, MvPtr(MV), Fmt));
  Result := MvToListRec(MV, MvPtr(MV), 0, 0, Fmt);
end;

{ memoryview_tobytes_impl, after the clinic wrapper }
function MvToBytes(S: TVmObj; const A: TArgs): TRef;
var
  MV: TVmMemoryView;
  Objs: TObjs;
  O: TVmObj;
  Order: string;
  Ord: Char;
begin
  MV := TVmMemoryView(S);
  Objs := ClinicArgs('tobytes', A, ['order'], 0, 1, 0);
  O := Objs[0];
  Ord := 'C';
  if O <> nil then
  begin
    if O = VmCore.NoneO then
      Ord := 'C'
    else if VmCore.IsStr(O) then
    begin
      Order := TextOf(O);
      if Pos(#0, Order) > 0 then
        raise VmCore.ValueErr('embedded null character');
      if Order = 'F' then
        Ord := 'F'
      else if Order = 'A' then
        Ord := 'A'
      else if Order <> 'C' then
        raise VmCore.ValueErr('order must be ''C'', ''F'' or ''A''');
    end
    else
      BadArgument('tobytes', 'argument ''order''', 'str or None', O);
  end;
  MvCheckReleased(MV);
  Result := NewBytesNull(MvToContiguous(MV, Ord));
end;

{ memoryview_hex_impl, after the clinic wrapper }
function MvHex(S: TVmObj; const A: TArgs): TRef;
var
  MV: TVmMemoryView;
  Objs: TObjs;
  Bps: Integer;
begin
  MV := TVmMemoryView(S);
  Objs := ClinicArgs('hex', A, ['sep', 'bytes_per_sep'], 0, 2, 0);
  Bps := 1;
  if Objs[1] <> nil then
    Bps := ArgCInt(Objs[1]);
  MvCheckReleased(MV);
  Result := NewStrOf(StrHexOf(MvToContiguous(MV, 'C'), Objs[0], Bps));
end;

{ the count and the items of the shape argument of cast }
function MvShapeCount(O: TVmObj): Integer;
begin
  if O is TVmList then
    Result := TVmList(O).Count
  else
    Result := TVmTuple(O).Count;
end;

function MvShapeItem(O: TVmObj; I: Integer): TVmObj;
begin
  if O is TVmList then
    Result := Ob(TVmList(O).A[I])
  else
    Result := Ob(TVmTuple(O).A[I]);
end;

{ memoryview_cast_impl, after the clinic wrapper }
function MvCast(S: TVmObj; const A: TArgs): TRef;
var
  MV, New: TVmMemoryView;
  Objs: TObjs;
  FmtObj, ShapeObj, Item: TVmObj;
  AFmt: TRef;
  FmtStr: string;
  DestC, SrcC: Char;
  DestSize, SrcSize, NDim, Len, X: Int64;
  I: Integer;
  Shape: TInt64Array;
  NonByteSrc: Boolean;
begin
  MV := TVmMemoryView(S);
  Objs := ClinicArgs('cast', A, ['format', 'shape'], 1, 2, 0);
  FmtObj := Objs[0];
  ShapeObj := Objs[1];
  if not VmCore.IsStr(FmtObj) then
    BadArgument('cast', 'argument ''format''', 'str', FmtObj);
  MvCheckReleased(MV);
  if not MvFlagsC(MV) then
    raise VmCore.TypeErr('memoryview: casts are restricted to ' +
      'C-contiguous views');
  if ((ShapeObj <> nil) or (Length(MV.Shape) <> 1)) and
    MvZeroInShape(MV) then
    raise VmCore.TypeErr('memoryview: cannot cast view with zeros in ' +
      'shape or strides');
  NDim := 1;
  if ShapeObj <> nil then
  begin
    if not (ShapeObj is TVmList) and not (ShapeObj is TVmTuple) then
      raise VmCore.TypeErr('shape must be a list or a tuple');
    NDim := MvShapeCount(ShapeObj);
    if NDim > 64 then
      raise VmCore.ValueErr('memoryview: number of dimensions must not ' +
        'exceed 64');
    if (Length(MV.Shape) <> 1) and (NDim <> 1) then
      raise VmCore.TypeErr('memoryview: cast must be 1D -> ND or ND -> 1D');
  end;
  { cast_to_1D }
  AFmt := EncodeStr(FmtObj, 'ascii', 'strict');
  FmtStr := string(TVmBytes(Ob(AFmt)).S);
  DestSize := MvFmtSize(FmtStr, DestC);
  if DestSize < 0 then
    raise VmCore.ValueErr('memoryview: destination format must be a ' +
      'native single character format prefixed with an optional ''@''');
  SrcSize := MvFmtSize(MV.Fmt, SrcC);
  NonByteSrc := (SrcSize < 0) or not MvIsByteFmt(SrcC);
  if NonByteSrc and not MvIsByteFmt(DestC) then
    raise VmCore.TypeErr('memoryview: cannot cast between two non-byte ' +
      'formats');
  if MV.ByteLen mod DestSize <> 0 then
    raise VmCore.TypeErr('memoryview: length is not a multiple of itemsize');
  { cast_to_ND }
  if ShapeObj <> nil then
  begin
    if NDim = 0 then
      Len := DestSize
    else
    begin
      Len := DestSize;
      SetLength(Shape, NDim);
      for I := 0 to NDim - 1 do
      begin
        Item := MvShapeItem(ShapeObj, I);
        if not (Item is TVmInt) then
          raise VmCore.TypeErr('memoryview.cast(): elements of shape ' +
            'must be integers');
        X := ArgSsizeT(Item);
        if X <= 0 then
          raise VmCore.ValueErr('memoryview.cast(): elements of shape ' +
            'must be integers > 0');
        if X > High(Int64) div Len then
          raise VmCore.ValueErr('memoryview.cast(): product(shape) > ' +
            'SSIZE_MAX');
        Len := Len * X;
        Shape[I] := X;
      end;
    end;
    if MV.ByteLen <> Len then
      raise VmCore.TypeErr('memoryview: product(shape) * itemsize != ' +
        'buffer size');
  end;
  New := MvNewView(MV);
  New.Fmt := FmtStr;
  New.ItemSize := DestSize;
  if ShapeObj = nil then
  begin
    SetLength(New.Shape, 1);
    New.Shape[0] := MV.ByteLen div DestSize;
    SetLength(New.Strides, 1);
    New.Strides[0] := DestSize;
  end
  else if NDim = 0 then
  begin
    SetLength(New.Shape, 0);
    SetLength(New.Strides, 0);
  end
  else
  begin
    New.Shape := Copy(Shape);
    MvCStrides(Shape, DestSize, New.Strides);
  end;
  Result := New;
end;

{ memoryview_toreadonly_impl }
function MvToReadOnly(S: TVmObj; const A: TArgs): TRef;
var
  MV, New: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  New := MvNewView(MV);
  New.ReadOnly := True;
  Result := New;
end;

{ memoryview_release_impl; the export count of a view is not tracked, see
  the header, so the BufferError of the C code cannot occur here }
function MvRelease(S: TVmObj; const A: TArgs): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  if not MV.Released then
  begin
    MV.Released := True;
    if (MV.Obj <> nil) and (Ob(MV.Obj) is TVmBytes) then
      Dec(TVmBytes(Ob(MV.Obj)).Views);
  end;
  Result := VmCore.None;
end;

{ memory_enter and memory_exit }
function MvEnter(S: TVmObj; const A: TArgs): TRef;
begin
  MvCheckReleased(TVmMemoryView(S));
  Result := S;
end;

function MvExit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := MvRelease(S, A);
end;

{ memoryview__from_flags_impl, after the clinic wrapper }
function MvFromFlags(S: TVmObj; const A: TArgs): TRef;
var
  Objs: TObjs;
  Flags: Integer;
  O: TVmObj;
  Buf: TBufInfo;
begin
  Objs := ClinicArgs('_from_flags', A, ['object', 'flags'], 2, 2, 0);
  O := Objs[0];
  Flags := ArgCInt(Objs[1]);
  if not (O is TVmMemoryView) and ((Flags and 1) <> 0) then
  begin
    { PyBUF_WRITABLE: the exporter must be writable; a memoryview argument
      never reaches its getbuffer, as in the C code }
    if VmCore.GetBuffer(O, Buf) and Buf.ReadOnly then
      raise VmCore.ErrOf(VmCore.exBufferError, 'Object is not writable.');
  end;
  Result := MvFromObject(O);
end;

{ the clinic wrapper of memoryview.__new__, which is tp_new }
function MvNew(T: TVmType; const A: TArgs): TRef;
var
  Objs: TObjs;
begin
  Objs := ClinicArgs('memoryview', A, ['object'], 1, 1, 0);
  Result := MvFromObject(Objs[0]);
end;

{ memory_repr }
function MvRepr(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  if MV.Released then
    Result := NewStrOf('<released memory at ' + VmTypes.Hex(Pointer(MV)) +
      '>')
  else
    Result := NewStrOf('<memory at ' + VmTypes.Hex(Pointer(MV)) + '>');
end;

{ unpack_cmp of memoryobject.c: the typed comparison of two items in the
  same native format }
function MvUnpackCmp(P, Q: PByte; C: Char): Boolean;
var
  SI1, SI2: SmallInt;
  LI1, LI2: LongInt;
  I1, I2: Int64;
  W1, W2: Word;
  DW1, DW2: LongWord;
  Q1, Q2: QWord;
  S1, S2: Single;
  D1, D2: Double;
begin
  case C of
    'B', 'c', '?':
      Result := P[0] = Q[0];
    'b':
      Result := ShortInt(P[0]) = ShortInt(Q[0]);
    'h':
      begin
        Move(P^, SI1, 2);
        Move(Q^, SI2, 2);
        Result := SI1 = SI2;
      end;
    'H':
      begin
        Move(P^, W1, 2);
        Move(Q^, W2, 2);
        Result := W1 = W2;
      end;
    'i':
      begin
        Move(P^, LI1, 4);
        Move(Q^, LI2, 4);
        Result := LI1 = LI2;
      end;
    'I':
      begin
        Move(P^, DW1, 4);
        Move(Q^, DW2, 4);
        Result := DW1 = DW2;
      end;
    'l', 'q', 'n':
      begin
        Move(P^, I1, 8);
        Move(Q^, I2, 8);
        Result := I1 = I2;
      end;
    'L', 'Q', 'N', 'P':
      begin
        Move(P^, Q1, 8);
        Move(Q^, Q2, 8);
        Result := Q1 = Q2;
      end;
    'f':
      begin
        Move(P^, S1, 4);
        Move(Q^, S2, 4);
        Result := S1 = S2;
      end;
    'd':
      begin
        Move(P^, D1, 8);
        Move(Q^, D2, 8);
        Result := D1 = D2;
      end;
    'e':
      Result := MvUnpack2(P) = MvUnpack2(Q);
  else
    Result := False;
  end;
end;

{ cmp_base and cmp_rec of memoryobject.c, for one native format }
function MvCmpRawRec(const VA, VB: TMvSide; Dim: Integer;
  OffA, OffB: Int64; C: Char): Boolean;
var
  I, N, DA, DB: Int64;
begin
  N := VA.Shape[Dim];
  DA := OffA;
  DB := OffB;
  if Dim = High(VA.Shape) then
  begin
    for I := 0 to N - 1 do
    begin
      if not MvUnpackCmp(MvAt(VA.Ptr, DA), MvAt(VB.Ptr, DB), C) then
        Exit(False);
      Inc(DA, VA.Strides[Dim]);
      Inc(DB, VB.Strides[Dim]);
    end;
    Exit(True);
  end;
  for I := 0 to N - 1 do
  begin
    if not MvCmpRawRec(VA, VB, Dim + 1, DA, DB, C) then
      Exit(False);
    Inc(DA, VA.Strides[Dim]);
    Inc(DB, VB.Strides[Dim]);
  end;
  Result := True;
end;

{ struct_unpack_cmp and the recursion over it: both items are unpacked and
  compared as objects, as the struct module path of the C code does }
function MvCmpUnpackRec(const VA, VB: TMvSide; Dim: Integer;
  OffA, OffB: Int64; const FA, FB: string): Boolean;
var
  I, N, DA, DB: Int64;
  RA, RB: TRef;
begin
  N := VA.Shape[Dim];
  DA := OffA;
  DB := OffB;
  if Dim = High(VA.Shape) then
  begin
    for I := 0 to N - 1 do
    begin
      RA := MvUnpackSingle(VA.MV, MvAt(VA.Ptr, DA), FA);
      RB := MvUnpackSingle(VB.MV, MvAt(VB.Ptr, DB), FB);
      if not VmCore.EqBool(Ob(RA), Ob(RB)) then
        Exit(False);
      Inc(DA, VA.Strides[Dim]);
      Inc(DB, VB.Strides[Dim]);
    end;
    Exit(True);
  end;
  for I := 0 to N - 1 do
  begin
    if not MvCmpUnpackRec(VA, VB, Dim + 1, DA, DB, FA, FB) then
      Exit(False);
    Inc(DA, VA.Strides[Dim]);
    Inc(DB, VB.Strides[Dim]);
  end;
  Result := True;
end;

{ the comparison of two sides with the same logical structure }
function MvSidesEqual(const VA, VB: TMvSide): Boolean;
var
  CA, CB: Char;
  SA, SB: Int64;
  FA, FB: string;
  RA, RB: TRef;
begin
  if not MvEquivShape(VA, VB) then
    Exit(False);
  SA := MvFmtSize(VA.Fmt, CA);
  SB := MvFmtSize(VB.Fmt, CB);
  if (SA < 0) or (SB < 0) then
    Exit(False);
  FA := MvFmtChar(VA.Fmt);
  FB := MvFmtChar(VB.Fmt);
  if CA <> CB then
  begin
    if Length(VA.Shape) = 0 then
    begin
      RA := MvUnpackSingle(VA.MV, VA.Ptr, FA);
      RB := MvUnpackSingle(VB.MV, VB.Ptr, FB);
      Exit(VmCore.EqBool(Ob(RA), Ob(RB)));
    end;
    Exit(MvCmpUnpackRec(VA, VB, 0, 0, 0, FA, FB));
  end;
  if Length(VA.Shape) = 0 then
    Exit(MvUnpackCmp(VA.Ptr, VB.Ptr, CA));
  Result := MvCmpRawRec(VA, VB, 0, 0, 0, CA);
end;

{ the boolean of a comparison }
function MvCmpResult(Equal: Boolean; Op: Integer): TRef;
begin
  if (Equal and (Op = VmCore.opEq)) or
    (not Equal and (Op = VmCore.opNe)) then
    Result := VmCore.NewBool(True)
  else
    Result := VmCore.NewBool(False);
end;

{ memory_richcompare }
function MvRich(A, B: TVmObj; Op: Integer): TRef;
var
  VA, VB: TVmMemoryView;
  SA, SB: TMvSide;
  Buf: TBufInfo;
  BBytes: RawByteString;
  Equal: Boolean;
begin
  if (Op <> VmCore.opEq) and (Op <> VmCore.opNe) then
    Exit(VmCore.NotImpl);
  VA := TVmMemoryView(A);
  if VA.Released then
    Exit(MvCmpResult(A = B, Op));
  MvSideOfView(VA, SA);
  if B is TVmMemoryView then
  begin
    VB := TVmMemoryView(B);
    if VB.Released then
      Exit(MvCmpResult(A = B, Op));
    MvSideOfView(VB, SB);
  end
  else
  begin
    { PyObject_GetBuffer(w, PyBUF_FULL_RO); any error is cleared and the
      comparison is NotImplemented }
    try
      if not VmCore.GetBuffer(B, Buf) then
        Exit(VmCore.NotImpl);
    except
      on EVmError do
        Exit(VmCore.NotImpl);
    end;
    SetLength(BBytes, Buf.Len);
    if Buf.Len > 0 then
      Move(Buf.P^, BBytes[1], Buf.Len);
    SB.ItemSize := 1;
    SB.Fmt := 'B';
    SetLength(SB.Shape, 1);
    SB.Shape[0] := Buf.Len;
    SetLength(SB.Strides, 1);
    SB.Strides[0] := 1;
    SB.MV := nil;
    if Buf.Len > 0 then
      SB.Ptr := @BBytes[1]
    else
      SB.Ptr := nil;
  end;
  Equal := MvSidesEqual(SA, SB);
  Result := MvCmpResult(Equal, Op);
end;

{ memory_hash }
function MvHash(S: TVmObj): Int64;
var
  MV: TVmMemoryView;
  C: Char;
  Size: Int64;
  B: RawByteString;
begin
  MV := TVmMemoryView(S);
  if MV.HashDone then
    Exit(MV.HashV);
  MvCheckReleased(MV);
  if not MV.ReadOnly then
    raise VmCore.ValueErr('cannot hash writable memoryview object');
  Size := MvFmtSize(MV.Fmt, C);
  if (Size < 0) or not MvIsByteFmt(C) then
    raise VmCore.ValueErr('memoryview: hashing is restricted to formats ' +
      '''B'', ''b'' or ''c''');
  { the hash of the exporter keeps its own error, as in the C code }
  if MV.Obj <> nil then
    VmCore.HashOf(Ob(MV.Obj));
  if MvFlagsC(MV) then
    B := MvSimpleBytes(MV)
  else
    B := MvToContiguous(MV, 'C');
  MV.HashV := PyHash.HashBytes(BytesOfText(B));
  MV.HashDone := True;
  Result := MV.HashV;
end;

{ the getters of memoryobject.c, each after CHECK_RELEASED }
function MvGetObj(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  if MV.Obj = nil then
    Result := VmCore.None
  else
    Result := MV.Obj;
end;

function MvGetNbytes(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewInt(MV.ByteLen);
end;

function MvGetReadonly(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewBool(MV.ReadOnly);
end;

function MvGetItemsize(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewInt(MV.ItemSize);
end;

function MvGetFormat(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := NewStrOf(MV.Fmt);
end;

function MvGetNdim(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewInt(Length(MV.Shape));
end;

{ _IntTupleFromSsizet }
function MvIntTuple(const V: TInt64Array): TRef;
var
  Refs: TRefs;
  I: Integer;
begin
  SetLength(Refs, Length(V));
  for I := 0 to High(V) do
    Refs[I] := VmCore.NewInt(V[I]);
  Result := VmCore.NewTuple(Refs);
end;

function MvGetShape(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := MvIntTuple(MV.Shape);
end;

function MvGetStrides(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := MvIntTuple(MV.Strides);
end;

function MvGetSuboffsets(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  { no view here has suboffsets }
  Result := VmCore.EmptyTuple;
end;

function MvGetCContig(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewBool(MvFlagsC(MV));
end;

function MvGetFContig(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewBool(MvFlagsF(MV));
end;

function MvGetContig(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  Result := VmCore.NewBool(MvFlagsC(MV) or MvFlagsF(MV));
end;

{ memory_iter }
function MvIterSlot(S: TVmObj): TRef;
var
  MV: TVmMemoryView;
  It: TVmMemIter;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  if Length(MV.Shape) = 0 then
    raise VmCore.TypeErr('invalid indexing of 0-dim memory');
  if Length(MV.Shape) <> 1 then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'multi-dimensional sub-views are not implemented');
  It := TVmMemIter.Create(tyMemoryIter);
  It.Seq := S;
  It.Index := 0;
  It.Len := MV.Shape[0];
  It.Fmt := MvAdjustFmt(MV);
  Result := It;
end;

{ memoryiter_next }
function MvIterNext(S: TVmObj): TRef;
var
  It: TVmMemIter;
  MV: TVmMemoryView;
  P: PByte;
begin
  It := TVmMemIter(S);
  if It.Seq = nil then
    Exit(nil);
  MV := TVmMemoryView(Ob(It.Seq));
  if It.Index < It.Len then
  begin
    MvCheckReleased(MV);
    P := MvAt(MvPtr(MV), MV.Strides[0] * It.Index);
    Inc(It.Index);
    Result := MvUnpackSingle(MV, P, It.Fmt);
    Exit;
  end;
  It.Seq := nil;
  Result := nil;
end;

{ memory_getbuf with a PyBUF_SIMPLE request: the physical bytes of a
  C-contiguous view }
function MvBuffer(S: TVmObj; out B: TBufInfo): Boolean;
var
  MV: TVmMemoryView;
begin
  MV := TVmMemoryView(S);
  MvCheckReleased(MV);
  if not MvFlagsC(MV) then
    raise VmCore.ErrOf(VmCore.exBufferError,
      'memoryview: underlying buffer is not C-contiguous');
  B.Len := MV.ByteLen;
  B.ReadOnly := MV.ReadOnly;
  if B.Len > 0 then
    B.P := MvPtr(MV)
  else
    B.P := nil;
  Result := True;
end;

procedure InitMemoryView;
var
  T: TVmType;
begin
  tyMemoryView := VmCore.NewStatic('memoryview', tyObject, TVmMemoryView,
    [tfSequence, tfWeak]);
  tyMemoryView.BasicSize := 168;
  T := tyMemoryView;
  T.S[sRepr] := @MvRepr;
  T.S[sHash] := @MvHash;
  T.S[sRich] := @MvRich;
  T.S[sqLen] := @MvLength;
  T.S[mpLen] := @MvLength;
  T.S[sqItem] := @MvItem;
  T.S[mpSub] := @MvSubscript;
  T.S[mpAss] := @MvAssSub;
  T.S[sIter] := @MvIterSlot;
  T.S[sNew] := @MvNew;
  T.S[sBuffer] := @MvBuffer;
  VmCore.AddMethod(T, 'release', @MvRelease, mkNoArgs);
  VmCore.AddMethod(T, 'tobytes', @MvToBytes, mkAny);
  VmCore.AddMethod(T, 'hex', @MvHex, mkAny);
  VmCore.AddMethod(T, 'tolist', @MvToList, mkNoArgs);
  VmCore.AddMethod(T, 'cast', @MvCast, mkAny);
  VmCore.AddMethod(T, 'toreadonly', @MvToReadOnly, mkNoArgs);
  VmCore.AddClassMethod(T, '_from_flags', @MvFromFlags, mkAny);
  VmCore.AddMethod(T, '__enter__', @MvEnter, mkNoArgs);
  VmCore.AddMethod(T, '__exit__', @MvExit, mkAny);
  VmCore.AddGet(T, 'obj', @MvGetObj);
  VmCore.AddGet(T, 'nbytes', @MvGetNbytes);
  VmCore.AddGet(T, 'readonly', @MvGetReadonly);
  VmCore.AddGet(T, 'itemsize', @MvGetItemsize);
  VmCore.AddGet(T, 'format', @MvGetFormat);
  VmCore.AddGet(T, 'ndim', @MvGetNdim);
  VmCore.AddGet(T, 'shape', @MvGetShape);
  VmCore.AddGet(T, 'strides', @MvGetStrides);
  VmCore.AddGet(T, 'suboffsets', @MvGetSuboffsets);
  VmCore.AddGet(T, 'c_contiguous', @MvGetCContig);
  VmCore.AddGet(T, 'f_contiguous', @MvGetFContig);
  VmCore.AddGet(T, 'contiguous', @MvGetContig);
  T.Doc := 'memoryview(object)'#10'--'#10#10 +
    'Create a new memoryview object which references the given object.';
  VmCore.ReadyType(T);
  { _PyMemoryIter_Type }
  tyMemoryIter := VmCore.NewStatic('memory_iterator', nil, TVmMemIter, []);
  tyMemoryIter.BasicSize := 48;
  T := tyMemoryIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @MvIterNext;
  VmCore.ReadyType(T);
end;


procedure InitText;
begin
  InitStr;
  InitBytes;
  InitByteArray;
  InitMemoryView;
  InitFormat;
end;

{ ---- the references of memoryview and its iterator ---- }

destructor TVmMemoryView.Destroy;
begin
  { a view that was not released holds an export of its root exporter }
  if not Released and (Obj <> nil) then
    Dec(TVmBytes(Ob(Obj)).Views);
  inherited Destroy;
end;

procedure TVmMemoryView.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Obj);
end;

procedure TVmMemoryView.ClearRefs;
begin
  inherited ClearRefs;
  Obj := nil;
end;

procedure TVmMemIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Seq);
end;

procedure TVmMemIter.ClearRefs;
begin
  inherited ClearRefs;
  Seq := nil;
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
  Result := (O is TVmByteArray) and (tyByteArray <> nil) and
    O.Typ.IsSub(tyByteArray);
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
  if V is TVmMemoryView then
    Exit(MvToContiguous(TVmMemoryView(V), 'C'));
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
  VmCore.PyVisit(V, Str);
end;

procedure TVmFormatIter.ClearRefs;
begin
  inherited ClearRefs;
  Str := nil;
end;

procedure TVmFieldNameIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Str);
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

function NewMemoryView(O: TVmObj): TRef;
begin
  Result := MvFromObject(O);
end;

end.
