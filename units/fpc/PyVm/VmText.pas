unit VmText;

{ VmText - str, bytes, bytearray and memoryview of the virtual machine, and
  the format mini-language.

  A translation of Objects/unicodeobject.c, bytesobject.c, bytes_methods.c,
  bytearrayobject.c, memoryobject.c, Python/formatter_unicode.c and
  Objects/stringlib/unicode_format.h of CPython v3.12.13. The texts are in
  UTF-8; the units PyStr, StringX and Codecs do the work where they can.

  Adaptations:
  - This part writes the type str. InitBytes, InitByteArray, InitMemoryView
    and InitFormat are empty for now, and the routines of those parts keep
    their "not written" bodies. str.format and str.format_map belong to the
    format part and are not registered yet; __format__ with a non-empty spec
    and the % operator call FormatStrSpec and PercentStr, which raise
    SystemError('not written') until that part is written, as an unwritten
    unit does.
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
  StrUtils, PyErrors, PyStr, StringX, Codecs, VmTypes, VmSeq;

const
  { the highest code point }
  MaxCp = $10FFFF;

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
  Result := NewStrOf(FormatStrSpec(TextOf(S), TextOf(Spec)));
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

procedure InitFormat;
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

function FormatValue(O: TVmObj; const Spec: string): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

function FormatIntSpec(O: TVmObj; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function FormatFloatSpec(V: Double; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function FormatComplexSpec(Re, Im: Double; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function FormatStrSpec(const S, Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
end;

function PercentStr(const Fmt: string; Args: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

function PercentBytes(const Fmt: RawByteString; Args: TVmObj): RawByteString;
begin
  raise VmCore.SystemErr('not written');
  Result := '';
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
