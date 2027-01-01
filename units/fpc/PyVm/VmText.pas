unit VmText;

{ VmText - str, bytes, bytearray and memoryview of the virtual machine, and
  the format mini-language.

  A translation of Objects/unicodeobject.c, bytesobject.c, bytes_methods.c,
  bytearrayobject.c, memoryobject.c, Python/formatter_unicode.c and
  Objects/stringlib/unicode_format.h of CPython v3.12.13. The texts are in
  UTF-8; the units PyStr, StringX and Codecs do the work where they can. }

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

var
  tyByteArray, tyMemoryView, tyStrIter, tyBytesIter,
    tyByteArrayIter: TVmType;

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
procedure InitText;

implementation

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
end;

function FormatIntSpec(O: TVmObj; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
end;

function FormatFloatSpec(V: Double; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
end;

function FormatComplexSpec(Re, Im: Double; const Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
end;

function FormatStrSpec(const S, Spec: string): string;
begin
  raise VmCore.SystemErr('not written');
end;

function PercentStr(const Fmt: string; Args: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function PercentBytes(const Fmt: RawByteString; Args: TVmObj): RawByteString;
begin
  raise VmCore.SystemErr('not written');
end;

function StrRepr(const S: string): string;
begin
  raise VmCore.SystemErr('not written');
end;

function AsciiOf(O: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function BytesRepr(const S: RawByteString): string;
begin
  raise VmCore.SystemErr('not written');
end;

function BytesOf(O: TVmObj): RawByteString;
begin
  raise VmCore.SystemErr('not written');
end;

function EncodeStr(S: TVmObj; const Encoding, Errors: string): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function DecodeBytes(const B: RawByteString; const Encoding,
  Errors: string): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewByteArray(const S: RawByteString): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewMemoryView(O: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function JoinStr(Sep, Items: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitText;
begin
  raise VmCore.SystemErr('not written');
end;

end.
