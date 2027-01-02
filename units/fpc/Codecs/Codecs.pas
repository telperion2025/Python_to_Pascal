unit Codecs;

{ Codecs - Pascal port of Python's codecs module.

  Ported from CPython 3.12 Lib/codecs.py and the C
  built-in codecs: the codec registry (lookup with
  name normalization and search functions), encode/
  decode with strict/replace/ignore/backslashreplace/
  xmlcharrefreplace/surrogateescape error handling,
  incremental encoder/decoder objects with
  incomplete-sequence buffering, BOM constants, and
  built-in codecs utf-8, utf-8-sig, utf-16(-le/-be),
  utf-32(-le/-be), ascii, latin-1, cp1252, charmap,
  undefined, unicode_escape, raw-unicode-escape,
  utf-7, rot13, base64, hex, zlib.

  The streams of the module, such as StreamReader, open() and
  EncodedFile(), are in the unit CodecStreams.

  Documented gaps and adaptations:
  - The helpers for writing charmap codecs in Python
    (charmap_build, make_identity_dict, make_encoding_map) are
    not here: a TCharmapCodec is made from its decoding table.
  - Text is byte strings (UTF-8 assumed for str values);
    utf-16/32 codecs decode to UTF-8 strings.
  - UTF-8/16/32/7 decode error positions/reasons mirror
    CPython's readers incl. multi-byte spans and strict
    encode run grouping ('characters in position S-E').
  - namereplace and the \N escape of unicode_escape know all
    names when the program uses the unit UnicodeDataX. Without
    it namereplace is an error, and \N looks names up in the
    ReTables subset shared with the Re unit.
  - quopri/bz2/uu bytes codecs are registered (bz2 via
    dynamically loaded libbz2). Bytes-to-
    bytes codecs with errors <> 'strict' raise the same
    bare AssertionError as CPython's codec asserts.
  - Incremental encoders/decoders follow encodings/*.py:
    stateful UTF-8/16/32/7 and escape decoders buffer
    incomplete sequences; utf-16/utf-32/utf-8-sig settle
    or write the BOM on the first chunk only.
  - Error handling is checked against 4000 CPython 3.12.13
    goldens (codecs_goldens.inc, src/codecs_goldens.py).
  - Custom error handlers receive a TUnicodeErrorInfo
    record and return (replacement, new position).
  - rot13 is a text transform (str to str, both ways), as
    encodings/rot_13.py of CPython 3.12 makes it; it is not a text
    encoding. TRot13Codec is a TTextTransformCodec, and it is a
    TTextCodec too: CodecEncodeText gives the bytes of the
    transformed text and CodecDecodeBytes raises the TypeError of
    str.translate, as test_Codecs pins it. The machine looks for
    TTextTransformCodec first and uses Transform. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ECodecsError = class(Exception);
  ECodecsLookupError = class(ECodecsError);
  ECodecsUnicodeError = class(ECodecsError);
  ECodecsUnicodeDecodeError = class(ECodecsUnicodeError)
  public
    { the attributes start and end }
    StartPos, EndPos: Integer;
    constructor CreateAt(const Msg: string; AStart, AEnd: Integer);
  end;
  ECodecsUnicodeEncodeError = class(ECodecsUnicodeError);
  ECodecsTypeError = class(ECodecsError);
  ECodecsAssertionError = class(ECodecsError);
  ECodecsBinAsciiError = class(ECodecsError);
  ECodecsOSError = class(ECodecsError);
  ECodecsValueError = class(ECodecsError);
  ECodecsRuntimeError = class(ECodecsError);

  TUnicodeErrorInfo = record
    Encoding: string;
    InputText: string;
    InputBytes: TByteArray;
    StartPos: Integer;
    EndPos: Integer;
    Reason: string;
    IsDecode: Boolean;
  end;

  TErrorHandlerResult = record
    ReplacementText: string;
    ReplacementBytes: TByteArray;
    NewPosition: Integer;
  end;

  TErrorHandlerFunc = function(const Info: TUnicodeErrorInfo):
    TErrorHandlerResult of object;

  TCodec = class
  public
    function Name: string; virtual; abstract;
    function Aliases: TStringArray; virtual;
  end;

  TTextCodec = class(TCodec)
  public
    function EncodeText(const S: string;
      const Errors: string): TByteArray; virtual; abstract;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; virtual; abstract;
    function MakeIncrementalDecoder(
      const Errors: string): TObject; virtual;
    function MakeIncrementalEncoder(
      const Errors: string): TObject; virtual;
  end;

  TUtf8Codec = class(TTextCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TCharmapCodec = class(TTextCodec)
  private
    FName: string;
    FAliases: TStringArray;
    FDecodeMap: array[0..255] of Integer;
    FEncodeRev: array of Integer;
    FEncodeFor: array of Integer;
  public
    constructor Create(const AName: string;
      const ADecodeTable: array of Integer;
      const AAliases: TStringArray);
    function EncodeOne(Cp: Integer): Integer;
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TBytesCodec = class(TCodec)
  public
    function EncodeBytes(const B: TByteArray): TByteArray;
      virtual; abstract;
    function DecodeBytes(const B: TByteArray): TByteArray;
      virtual; abstract;
  end;

  { a text transform like rot13 of encodings/rot_13.py: it goes from
    str to str, both ways. It is a TTextCodec as well, so that the
    functions of this unit keep their pinned results for it
    (CodecEncodeText gives bytes, CodecDecodeBytes raises the
    TypeError of translate); the machine checks TTextTransformCodec
    before TTextCodec and uses Transform }
  TTextTransformCodec = class(TTextCodec)
  public
    function Transform(const S: string): string; virtual; abstract;
  end;

  TIncrementalDecoder = class
  public
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; virtual; abstract;
    procedure Reset; virtual; abstract;
    function GetState: TByteArray; virtual;
    procedure SetState(const State: TByteArray); virtual;
    { the integer half of getstate()/setstate()'s (buffer, flags) pair;
      SetState alone leaves it unchanged }
    function GetStateFlags: Int64; virtual;
    procedure SetStateFlags(Flags: Int64); virtual;
  end;

  TIncrementalEncoder = class
  public
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; virtual; abstract;
    procedure Reset; virtual; abstract;
    function GetState: TByteArray; virtual;
    procedure SetState(const State: TByteArray); virtual;
    { getstate()/setstate() of the encoders whose state is an integer:
      utf-16/utf-32 (0 = the BOM is written) and utf-8-sig }
    function GetStateFlags: Int64; virtual;
    procedure SetStateFlags(Flags: Int64); virtual;
  end;

  TCodecSearchFunc = function(const Name: string;
    out Codec: TCodec): Boolean of object;

function NormalizeEncodingName(const Name: string): string;
function LookupCodec(const Name: string): TCodec;
procedure RegisterSearchFunction(Func: TCodecSearchFunc);
{ codecs.unregister(); does nothing if Func is not registered }
procedure UnregisterSearchFunction(Func: TCodecSearchFunc);
procedure RegisterCodec(C: TCodec);
procedure RegisterErrorHandler(const Name: string;
  Func: TErrorHandlerFunc);
function LookupErrorHandler(const Name: string;
  out Func: TErrorHandlerFunc): Boolean;
{ the machine (VmModIo) sets this hook to call an error handler that
  is registered as a Python callable; it returns False when the name
  is unknown there too }
type
  TErrorHandlerHook = function(const Name: string;
    const Info: TUnicodeErrorInfo; out Res: TErrorHandlerResult): Boolean;
var
  ErrorHandlerHook: TErrorHandlerHook = nil;
{ the handler that Name names: the Pascal registry first, then the hook;
  False when neither knows the name }
function CallErrorHandler(const Name: string;
  const Info: TUnicodeErrorInfo; out Res: TErrorHandlerResult): Boolean;
function CheckErrors(const Errors: string): string;
function ApplyDecodeError(const EncName: string;
  const B: TByteArray; const Errors: string;
  ErrPos, ErrEnd: Integer; const Reason: string;
  var OutText: string): Integer;
function ApplyEncodeError(const EncName: string;
  const S: string; const Errors: string;
  Cp: Integer; CpIndex: Integer;
  var OutBytes: TByteArray): Boolean;
{ unicode_encode_call_errorhandler with the standard handlers for the
  unencodable run [CollStart, CollEnd) of S (code points Cps): raises
  for strict and for handlers that refuse the run, otherwise returns
  the resume position and the replacement as text or bytes }
function CallEncodeHandler(const EncName, Errors, Reason: string;
  const S: string; const Cps: TIntArray; CollStart, CollEnd: Integer;
  out RepText: string; out RepBytes: TByteArray;
  out IsBytes: Boolean): Integer;
procedure RaiseEncodeError(const Enc: string;
  Cp: Integer; Pos: Integer;
  const Reason: string);

function CodecEncodeText(const S: string;
  const Encoding: string = 'utf-8';
  const Errors: string = 'strict'): TByteArray;
function CodecDecodeBytes(const B: TByteArray;
  const Encoding: string = 'utf-8';
  const Errors: string = 'strict'): string;
function CodecEncodeBytes(const B: TByteArray;
  const Encoding: string;
  const Errors: string = 'strict'): TByteArray;
function CodecDecodeToBytes(const B: TByteArray;
  const Encoding: string;
  const Errors: string = 'strict'): TByteArray;
function GetIncrementalDecoder(
  const Encoding: string;
  const Errors: string = 'strict'): TIncrementalDecoder;
function GetIncrementalEncoder(
  const Encoding: string;
  const Errors: string = 'strict'): TIncrementalEncoder;

function BomUtf8: TByteArray;
function BomUtf16Le: TByteArray;
function BomUtf16Be: TByteArray;
function BomUtf32Le: TByteArray;
function BomUtf32Be: TByteArray;

implementation

uses
  StringX, ZlibCore, DynLibs, ReTables;

function LowerHex2(V: Integer): string;
const
  H: string = '0123456789abcdef';
begin
  { "and" binds stronger than "+", and strings start at 1 }
  Result := H[(V shr 4) and 15 + 1] + H[(V and 15) + 1];
end;

function HexN(V: Integer; Digits: Integer): string;
var
  I: Integer;
const
  H: string = '0123456789abcdef';
begin
  Result := '';
  for I := Digits - 1 downto 0 do
    Result := Result + H[(V shr (I * 4)) and 15 + 1];
end;

function Utf8OfCp(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    { two bytes: 110xxxxx 10xxxxxx }
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    { three bytes: 1110xxxx and two more }
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    { four bytes: 11110xxx and three more }
    Result := Chr($F0 or (Cp shr 18)) +
      Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F));
end;

procedure AppendUtf8(var B: TByteArray; Cp: Integer);
var
  S: string;
  I: Integer;
begin
  S := Utf8OfCp(Cp);
  for I := 1 to Length(S) do
  begin
    SetLength(B, Length(B) + 1);
    B[High(B)] := Byte(S[I]);
  end;
end;

procedure AppendBytesAll(var B: TByteArray;
  const Src: TByteArray);
var
  I: Integer;
begin
  for I := 0 to High(Src) do
  begin
    SetLength(B, Length(B) + 1);
    B[High(B)] := Src[I];
  end;
end;

procedure AppendTextBytes(var B: TByteArray;
  const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
  begin
    SetLength(B, Length(B) + 1);
    B[High(B)] := Byte(S[I]);
  end;
end;

function TextToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToText(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function CodepointsOf(const S: string): TIntArray;
var
  I, B0, Cp, L: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  { a byte that begins no complete sequence counts as one character itself }
  begin
    B0 := Byte(S[I]);
    Cp := B0;
    L := 1;
    { surrogates are allowed here, as a Python string may hold them }
    if (B0 >= $C2) and (B0 <= $DF) and (I + 1 <= Length(S)) and
      ((Byte(S[I + 1]) and $C0) = $80) then
    begin
      Cp := ((B0 and $1F) shl 6) or
        (Byte(S[I + 1]) and $3F);
      L := 2;
    end
    else if (B0 >= $E0) and (B0 <= $EF) and
      (I + 2 <= Length(S)) and
      ((Byte(S[I + 1]) and $C0) = $80) and
      ((Byte(S[I + 2]) and $C0) = $80) then
    begin
      Cp := ((B0 and $0F) shl 12) or
        ((Byte(S[I + 1]) and $3F) shl 6) or
        (Byte(S[I + 2]) and $3F);
      L := 3;
    end
    else if (B0 >= $F0) and (B0 <= $F4) and
      (I + 3 <= Length(S)) and
      ((Byte(S[I + 1]) and $C0) = $80) and
      ((Byte(S[I + 2]) and $C0) = $80) and
      ((Byte(S[I + 3]) and $C0) = $80) then
    begin
      Cp := ((B0 and $07) shl 18) or
        ((Byte(S[I + 1]) and $3F) shl 12) or
        ((Byte(S[I + 2]) and $3F) shl 6) or
        (Byte(S[I + 3]) and $3F);
      L := 4;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cp;
    Inc(I, L);
  end;
end;

function IsNaNBits(X: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(X, Bits, SizeOf(Bits));
  { also true for infinity: all bits of the exponent are set }
  Result := ((Bits shr 52) and $7FF) = $7FF;
end;

{ ---- error raising ---- }

constructor ECodecsUnicodeDecodeError.CreateAt(const Msg: string;
  AStart, AEnd: Integer);
begin
  inherited Create(Msg);
  StartPos := AStart;
  EndPos := AEnd;
end;

procedure RaiseDecodeError(const Enc: string;
  const B: TByteArray; StartPos, EndPos: Integer;
  const Reason: string);
var
  ByteVal: Integer;
begin
  ByteVal := 0;
  { the position may lie behind the last byte }
  if (StartPos >= 0) and (StartPos <= High(B)) then
    ByteVal := B[StartPos];
  { one byte is shown itself, more than one as a range }
  if EndPos - StartPos <= 1 then
    raise ECodecsUnicodeDecodeError.CreateAt(Format(
      '''%s'' codec can''t decode byte 0x%s in position %d: %s',
      [Enc, HexN(ByteVal, 2), StartPos, Reason]), StartPos, EndPos)
  else
    raise ECodecsUnicodeDecodeError.CreateAt(Format(
      '''%s'' codec can''t decode bytes in position %d-%d: %s',
      [Enc, StartPos, EndPos - 1, Reason]), StartPos, EndPos);
end;

function DefaultEncodeReason(const Enc: string): string;
begin
  if Enc = 'ascii' then
    Result := 'ordinal not in range(128)'
  else if Enc = 'latin-1' then
    Result := 'ordinal not in range(256)'
  else if (Enc = 'cp1252') or (Enc = 'charmap') then
    Result := 'character maps to <undefined>'
  else
    Result := 'ordinal not in range';
end;

function EncodeCharRepr(Cp: Integer): string;
begin
  { a lone surrogate has no valid UTF-8, so write the escape here }
  if (Cp >= $D800) and (Cp <= $DFFF) then
    Result := Chr(39) + '\u' + HexN(Cp, 4) + Chr(39)
  else
    Result := PythonAsciiStr(Utf8OfCp(Cp));
end;

procedure RaiseEncodeError(const Enc: string;
  Cp: Integer; Pos: Integer;
  const Reason: string);
begin
  raise ECodecsUnicodeEncodeError.Create(Format(
    '''%s'' codec can''t encode character %s in position %d: %s',
    [Enc, EncodeCharRepr(Cp), Pos, Reason]));
end;

procedure RaiseEncodeErrorRange(const Enc: string;
  StartPos, EndPos: Integer;
  const Reason: string);
begin
  raise ECodecsUnicodeEncodeError.Create(Format(
    '''%s'' codec can''t encode characters in position %d-%d: %s',
    [Enc, StartPos, EndPos, Reason]));
end;

function BackslashEscapeCp(Cp: Integer): string;
begin
  { the shortest form that fits, as in Python }
  if Cp < 256 then
    Result := '\x' + HexN(Cp, 2)
  else if Cp < $10000 then
    Result := '\u' + HexN(Cp, 4)
  else
    Result := '\U' + HexN(Cp, 8);
end;

{ PyCodec_NameReplaceErrors, with the names of the unit UnicodeDataX }
function NameEscapeCp(Cp: Integer): string;
begin
  Result := PyTypes.CharNameHook(Cp);
  if Result = '' then
    Result := BackslashEscapeCp(Cp)
  else
    Result := '\N{' + Result + '}';
end;

{ ---- handler registry ---- }

type
  { one code point for each of the 256 bytes, or -1 }
  TInt256Array = array of Integer;

  TErrorEntry = record
    Name: string;
    Func: TErrorHandlerFunc;
  end;

var
  GErrorHandlers: array of TErrorEntry;
  GSearchFuncs: array of TCodecSearchFunc;
  GCodecs: array of TCodec;

procedure RegisterErrorHandler(const Name: string;
  Func: TErrorHandlerFunc);
var
  I: Integer;
begin
  for I := 0 to High(GErrorHandlers) do
    { a second one with the same name replaces the first }
    if GErrorHandlers[I].Name = Name then
    begin
      GErrorHandlers[I].Func := Func;
      Exit;
    end;
  SetLength(GErrorHandlers, Length(GErrorHandlers) + 1);
  GErrorHandlers[High(GErrorHandlers)].Name := Name;
  GErrorHandlers[High(GErrorHandlers)].Func := Func;
end;

function LookupErrorHandler(const Name: string;
  out Func: TErrorHandlerFunc): Boolean;
var
  I: Integer;
begin
  Result := False;
  Func := nil;
  for I := 0 to High(GErrorHandlers) do
    if GErrorHandlers[I].Name = Name then
    begin
      Func := GErrorHandlers[I].Func;
      Exit(True);
    end;
end;

function IsPredefinedHandler(const Name: string): Boolean;
begin
  Result := (Name = 'strict') or (Name = 'ignore') or
    (Name = 'replace') or (Name = 'backslashreplace') or
    (Name = 'xmlcharrefreplace') or
    (Name = 'namereplace') or
    (Name = 'surrogateescape') or
    (Name = 'surrogatepass');
end;

function CheckErrors(const Errors: string): string;
begin
  { an unknown name shows only when an error comes up, as in Python }
  Result := Errors;

end;

{ the handler that Name names: the Pascal registry first, then the hook
  of the machine; False when neither knows the name }
function CallErrorHandler(const Name: string;
  const Info: TUnicodeErrorInfo; out Res: TErrorHandlerResult): Boolean;
var
  Func: TErrorHandlerFunc;
begin
  if LookupErrorHandler(Name, Func) then
  begin
    Res := Func(Info);
    Exit(True);
  end;
  if ErrorHandlerHook <> nil then
    Exit(ErrorHandlerHook(Name, Info, Res));
  Result := False;
end;

procedure RegisterSearchFunction(Func: TCodecSearchFunc);
begin
  SetLength(GSearchFuncs, Length(GSearchFuncs) + 1);
  GSearchFuncs[High(GSearchFuncs)] := Func;
end;

procedure UnregisterSearchFunction(Func: TCodecSearchFunc);
var
  I: Integer;
begin
  for I := 0 to High(GSearchFuncs) do
    if (TMethod(GSearchFuncs[I]).Code = TMethod(Func).Code) and
      (TMethod(GSearchFuncs[I]).Data = TMethod(Func).Data) then
    begin
      Delete(GSearchFuncs, I, 1);
      Exit;
    end;
end;

function NormalizeEncodingName(const Name: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  { lower case, and one underscore for each run of separators }
  for I := 1 to Length(Name) do
  begin
    C := Name[I];
    if C = '-' then
      C := '_'
    else if C = ' ' then
      C := '_'
    else if (C >= 'A') and (C <= 'Z') then
      C := Chr(Ord(C) + 32);
    if C = '_' then
    begin
      { no separator at the beginning }
      if Length(Result) = 0 then
        Continue;
      { not two in a row }
      if Result[Length(Result)] = '_' then
        Continue;
    end;
    Result := Result + C;
  end;
  { and none at the end }
  while (Length(Result) > 0) and
    (Result[Length(Result)] = '_') and
    (Length(Result) > 1) do
    SetLength(Result, Length(Result) - 1);
end;

procedure RegisterBuiltin(C: TCodec);
begin
  SetLength(GCodecs, Length(GCodecs) + 1);
  GCodecs[High(GCodecs)] := C;
end;

procedure RegisterCodec(C: TCodec);
begin
  RegisterBuiltin(C);
end;

function FlatEncodingName(const Name: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(Name) do
  begin
    C := Name[I];
    { here the separators vanish altogether }
    if (C = '-') or (C = '_') or (C = ' ') then
      Continue;
    if (C >= 'A') and (C <= 'Z') then
      C := Chr(Ord(C) + 32);
    Result := Result + C;
  end;
end;

type
  TCodecAlias = record
    Alias, Name: string;
  end;

const
  { the entries of encodings/aliases.py, and the modules of that package, that
    the codecs of this unit do not name themselves. The charmap codec without
    a table is latin-1 }
  MORE_ALIASES: array[0..25] of TCodecAlias = (
    (Alias: 'ansi_x3.4_1986'; Name: 'ascii'),
    (Alias: 'ansi_x3_4_1968'; Name: 'ascii'),
    (Alias: 'cp367'; Name: 'ascii'),
    (Alias: 'csascii'; Name: 'ascii'),
    (Alias: 'ibm367'; Name: 'ascii'),
    (Alias: 'iso_646.irv_1991'; Name: 'ascii'),
    (Alias: 'iso_ir_6'; Name: 'ascii'),
    (Alias: 'us'; Name: 'ascii'),
    (Alias: '1252'; Name: 'cp1252'),
    (Alias: 'charmap'; Name: 'latin-1'),
    (Alias: 'base64_codec'; Name: 'base64'),
    (Alias: 'bz2_codec'; Name: 'bz2'),
    (Alias: 'hex_codec'; Name: 'hex'),
    (Alias: 'quopri_codec'; Name: 'quopri'),
    (Alias: 'quoted_printable'; Name: 'quopri'),
    (Alias: 'quotedprintable'; Name: 'quopri'),
    (Alias: 'uu_codec'; Name: 'uu'),
    (Alias: 'zip'; Name: 'zlib'),
    (Alias: 'zlib_codec'; Name: 'zlib'),
    (Alias: 'u7'; Name: 'utf-7'),
    (Alias: 'unicode_1_1_utf_7'; Name: 'utf-7'),
    (Alias: 'unicodebigunmarked'; Name: 'utf-16-be'),
    (Alias: 'unicodelittleunmarked'; Name: 'utf-16-le'),
    (Alias: 'utf'; Name: 'utf-8'),
    (Alias: 'utf8_ucs2'; Name: 'utf-8'),
    (Alias: 'utf8_ucs4'; Name: 'utf-8'));

function LookupCodec(const Name: string): TCodec;
var
  Norm, Flat: string;
  I, J: Integer;
  Aliases: TStringArray;
  Found: TCodec;
begin
  Norm := NormalizeEncodingName(Name);
  { first the codecs of this unit and those that were registered }
  for I := 0 to High(GCodecs) do
  begin
    if NormalizeEncodingName(GCodecs[I].Name) = Norm then
      Exit(GCodecs[I]);
    Aliases := GCodecs[I].Aliases;
    for J := 0 to High(Aliases) do
      if NormalizeEncodingName(Aliases[J]) = Norm then
        Exit(GCodecs[I]);
  end;
  { the other names in Python's table }
  for I := 0 to High(MORE_ALIASES) do
    if MORE_ALIASES[I].Alias = Norm then
      for J := 0 to High(GCodecs) do
        if GCodecs[J].Name = MORE_ALIASES[I].Name then
          Exit(GCodecs[J]);
  { then the functions of the user }
  for I := 0 to High(GSearchFuncs) do
  begin
    Found := nil;
    if GSearchFuncs[I](Norm, Found) and (Found <> nil) then
      Exit(Found);
  end;
  { CPython-compatible fallback: separators '-', '_', ' '
    are insignificant (e.g. 'iso-8859-1' for 'iso8859-1') }
  Flat := FlatEncodingName(Name);
  for I := 0 to High(GCodecs) do
  begin
    if FlatEncodingName(GCodecs[I].Name) = Flat then
      Exit(GCodecs[I]);
    Aliases := GCodecs[I].Aliases;
    for J := 0 to High(Aliases) do
      if FlatEncodingName(Aliases[J]) = Flat then
        Exit(GCodecs[I]);
  end;
  for I := 0 to High(GSearchFuncs) do
  begin
    Found := nil;
    if GSearchFuncs[I](Flat, Found) and (Found <> nil) then
      Exit(Found);
  end;
  raise ECodecsLookupError.Create(Format(
    'unknown encoding: %s', [Name]));
end;

function TCodec.Aliases: TStringArray;
begin
  { most codecs have one name only }
  Result := nil;
end;

function TTextCodec.MakeIncrementalDecoder(
  const Errors: string): TObject;
begin
  { nil: the codec keeps nothing from one call to the next }
  Result := nil;
end;

function TTextCodec.MakeIncrementalEncoder(
  const Errors: string): TObject;
begin
  Result := nil;
end;

function TIncrementalDecoder.GetState: TByteArray;
begin
  { a codec without a buffer has an empty state }
  Result := nil;
end;

procedure TIncrementalDecoder.SetState(const State: TByteArray);
begin
end;

function TIncrementalEncoder.GetState: TByteArray;
begin
  Result := nil;
end;

procedure TIncrementalEncoder.SetState(const State: TByteArray);
begin
end;

function TIncrementalDecoder.GetStateFlags: Int64;
begin
  { as in Python, 0 is the state right after the start }
  Result := 0;
end;

procedure TIncrementalDecoder.SetStateFlags(Flags: Int64);
begin
end;

function TIncrementalEncoder.GetStateFlags: Int64;
begin
  Result := 0;
end;

procedure TIncrementalEncoder.SetStateFlags(Flags: Int64);
begin
end;

{ ---- decode/encode error application ---- }

{ codecs.c get_standard_encoding }
const
  encUnknown = 0;
  encUtf8 = 1;
  encUtf16Be = 2;
  encUtf16Le = 3;
  encUtf32Be = 4;
  encUtf32Le = 5;

function StandardEncoding(const Encoding: string;
  out ByteLength: Integer): Integer;
var
  E: string;
  P: Integer;

  function Ch(I: Integer): Char;
  begin
    if I <= Length(E) then
      Result := E[I]
    else
      Result := #0;
  end;

begin
  Result := encUnknown;
  ByteLength := 0;
  E := Encoding;
  { only names of the UTF family count; the case does not matter }
  if (LowerCase(Ch(1)) = 'u') and (LowerCase(Ch(2)) = 't') and
      (LowerCase(Ch(3)) = 'f') then
  begin
    P := 4;
    if (Ch(P) = '-') or (Ch(P) = '_') then
      { a separator is allowed but not needed }
      Inc(P);
    if (Ch(P) = '8') and (Ch(P + 1) = #0) then
    begin
      ByteLength := 3;
      Exit(encUtf8);
    end
    else if (Ch(P) = '1') and (Ch(P + 1) = '6') then
    begin
      Inc(P, 2);
      ByteLength := 2;
      if Ch(P) = #0 then
        { UTF-16 without a suffix }
        Exit(encUtf16Le);  { native order: little-endian targets }
      if (Ch(P) = '-') or (Ch(P) = '_') then
        Inc(P);
      if (LowerCase(Ch(P + 1)) = 'e') and (Ch(P + 2) = #0) then
      begin
        if LowerCase(Ch(P)) = 'b' then
          Exit(encUtf16Be);
        if LowerCase(Ch(P)) = 'l' then
          Exit(encUtf16Le);
      end;
    end
    else if (Ch(P) = '3') and (Ch(P + 1) = '2') then
    begin
      Inc(P, 2);
      ByteLength := 4;
      if Ch(P) = #0 then
        Exit(encUtf32Le);
      if (Ch(P) = '-') or (Ch(P) = '_') then
        Inc(P);
      if (LowerCase(Ch(P + 1)) = 'e') and (Ch(P + 2) = #0) then
      begin
        if LowerCase(Ch(P)) = 'b' then
          Exit(encUtf32Be);
        if LowerCase(Ch(P)) = 'l' then
          Exit(encUtf32Le);
      end;
    end;
  end
  else if E = 'CP_UTF8' then
  begin
    { a surrogate takes three bytes in UTF-8 }
    ByteLength := 3;
    Exit(encUtf8);
  end;
end;

{ raise_encode_exception for the run Cps[StartPos, EndPos) }
procedure RaiseEncodeRun(const Enc: string; const Cps: TIntArray;
  StartPos, EndPos: Integer; const Reason: string);
begin
  if EndPos - StartPos = 1 then
    RaiseEncodeError(Enc, Cps[StartPos], StartPos, Reason)
  else
    RaiseEncodeErrorRange(Enc, StartPos, EndPos - 1, Reason);
end;

{ unicode_encode_call_errorhandler with the standard handlers of
  codecs.c for the run [CollStart, CollEnd). The replacement is bytes
  (IsBytes) or text (UTF-8); the result is the position to resume at. }
function CallEncodeHandler(const EncName, Errors, Reason: string;
  const S: string; const Cps: TIntArray; CollStart, CollEnd: Integer;
  out RepText: string; out RepBytes: TByteArray;
  out IsBytes: Boolean): Integer;
var
  I, Code, ByteLength: Integer;
  Ch: Integer;
  Info: TUnicodeErrorInfo;
  Res: TErrorHandlerResult;
begin
  RepText := '';
  RepBytes := nil;
  IsBytes := False;
  { go on behind the run, unless a handler says otherwise }
  Result := CollEnd;
  if Errors = 'strict' then
    RaiseEncodeRun(EncName, Cps, CollStart, CollEnd, Reason)
  else if Errors = 'ignore' then
    Exit
  else if Errors = 'replace' then
  begin
    for I := CollStart to CollEnd - 1 do
      RepText := RepText + '?';
  end
  else if Errors = 'backslashreplace' then
  begin
    for I := CollStart to CollEnd - 1 do
      RepText := RepText + BackslashEscapeCp(Cps[I]);
  end
  else if Errors = 'xmlcharrefreplace' then
  begin
    for I := CollStart to CollEnd - 1 do
      RepText := RepText + '&#' + IntToStr(Cps[I]) + ';';
  end
  else if Errors = 'namereplace' then
  begin
    if PyTypes.CharNameHook = nil then
      RaiseEncodeError(EncName, Cps[CollStart], CollStart,
        'namereplace requires Unicode name data');
    for I := CollStart to CollEnd - 1 do
      RepText := RepText + NameEscapeCp(Cps[I]);
  end
  else if Errors = 'surrogateescape' then
  begin
    IsBytes := True;
    for I := CollStart to CollEnd - 1 do
    begin
      { only the 128 stand-ins for bytes can be turned back }
      if (Cps[I] < $DC80) or (Cps[I] > $DCFF) then
        RaiseEncodeRun(EncName, Cps, CollStart, CollEnd, Reason);
      SetLength(RepBytes, Length(RepBytes) + 1);
      { U+DC80 stands for the byte 80 and so on }
      RepBytes[High(RepBytes)] := Byte(Cps[I] - $DC00);
    end;
  end
  else if Errors = 'surrogatepass' then
  begin
    Code := StandardEncoding(EncName, ByteLength);
    { only the UTF encodings can hold a surrogate }
    if Code = encUnknown then
      RaiseEncodeRun(EncName, Cps, CollStart, CollEnd, Reason);
    IsBytes := True;
    for I := CollStart to CollEnd - 1 do
    begin
      Ch := Cps[I];
      { everything else is still an error }
      if (Ch < $D800) or (Ch > $DFFF) then
        RaiseEncodeRun(EncName, Cps, CollStart, CollEnd, Reason);
      case Code of
        encUtf8: AppendUtf8(RepBytes, Ch);
        encUtf16Le: AppendBytesAll(RepBytes,
          TByteArray.Create(Byte(Ch), Byte(Ch shr 8)));
        encUtf16Be: AppendBytesAll(RepBytes,
          TByteArray.Create(Byte(Ch shr 8), Byte(Ch)));
        encUtf32Le: AppendBytesAll(RepBytes,
          TByteArray.Create(Byte(Ch), Byte(Ch shr 8), 0, 0));
        encUtf32Be: AppendBytesAll(RepBytes,
          TByteArray.Create(0, 0, Byte(Ch shr 8), Byte(Ch)));
      end;
    end;
  end
  { a handler of the user }
  else
  begin
    Info.Encoding := EncName;
    Info.InputText := S;
    Info.InputBytes := nil;
    Info.StartPos := CollStart;
    Info.EndPos := CollEnd;
    Info.Reason := Reason;
    Info.IsDecode := False;
    if CallErrorHandler(Errors, Info, Res) then
    begin
      { bytes go into the result as they are, a text is encoded first }
      if Length(Res.ReplacementBytes) > 0 then
      begin
        IsBytes := True;
        RepBytes := Res.ReplacementBytes;
      end
      else
        RepText := Res.ReplacementText;
      Result := Res.NewPosition;
    end
    else
      raise ECodecsLookupError.Create(Format(
        'unknown error handler name %s', [PythonReprStr(Errors)]));
  end;
end;

{ The shared error path of unicode_encode_ucs1 (Mode 0 ascii, 1
  latin-1), the UTF-8 encoder (Mode 3) and charmap_encoding_error
  (Mode 2, Map): handle the unencodable run [CollStart, CollEnd) and
  return the position to resume at. ucs1 and UTF-8 escape a leading
  run of U+DC80..U+DCFF in place before calling the handler for the
  rest, as their surrogateescape fast paths do. }
function EncodeErrorRun(const EncName, Reason, Errors: string;
  const S: string; const Cps: TIntArray; CollStart, CollEnd: Integer;
  Mode: Integer; Map: TCharmapCodec; var OutB: TByteArray): Integer;
var
  RepText: string;
  RepBytes: TByteArray;
  IsBytes: Boolean;
  RepCps: TIntArray;
  I, B: Integer;
begin
  { a shortcut for the usual case }
  if (Errors = 'surrogateescape') and (Mode <> 2) then
  begin
    while (CollStart < CollEnd) and (Cps[CollStart] >= $DC80) and
        (Cps[CollStart] <= $DCFF) do
    begin
      SetLength(OutB, Length(OutB) + 1);
      OutB[High(OutB)] := Byte(Cps[CollStart] - $DC00);
      Inc(CollStart);
    end;
    if CollStart >= CollEnd then
      Exit(CollEnd);
  end;
  Result := CallEncodeHandler(EncName, Errors, Reason, S, Cps, CollStart,
    CollEnd, RepText, RepBytes, IsBytes);
  if IsBytes then
  begin
    AppendBytesAll(OutB, RepBytes);
    Exit;
  end;
  { the text has to fit the encoding as well }
  RepCps := CodepointsOf(RepText);
  for I := 0 to High(RepCps) do
  begin
    case Mode of
      { ASCII, and what the UTF-8 encoder accepts from a handler }
      0, 3: if RepCps[I] >= 128 then B := -1 else B := RepCps[I];
      1: if RepCps[I] >= 256 then B := -1 else B := RepCps[I];
    else
      B := Map.EncodeOne(RepCps[I]);
    end;
    { the replacement cannot be encoded either }
    if B < 0 then
      RaiseEncodeRun(EncName, Cps, CollStart, CollEnd, Reason);
    SetLength(OutB, Length(OutB) + 1);
    OutB[High(OutB)] := Byte(B);
  end;
end;


function ApplyDecodeError(const EncName: string;
  const B: TByteArray; const Errors: string;
  ErrPos, ErrEnd: Integer; const Reason: string;
  var OutText: string): Integer;
{ returns new byte position }
var
  Info: TUnicodeErrorInfo;
  Res: TErrorHandlerResult;
  I, Code, ByteLength, Consumed: Integer;
  Ch: Int64;
begin
  { go on behind the bad bytes, unless told otherwise }
  Result := ErrEnd;
  Info.Encoding := EncName;
  Info.InputBytes := B;
  Info.InputText := '';
  Info.StartPos := ErrPos;
  Info.EndPos := ErrEnd;
  Info.Reason := Reason;
  Info.IsDecode := True;
  if Errors = 'strict' then
  begin
    RaiseDecodeError(EncName, B, ErrPos, ErrEnd, Reason);
    Exit;
  end;
  if Errors = 'ignore' then
    Exit;
  if Errors = 'replace' then
  begin
    OutText := OutText + Utf8OfCp($FFFD);
    Exit;
  end;
  if Errors = 'surrogatepass' then
  begin
    { codecs.c PyCodec_SurrogatePassErrors: only the standard UTF
      encodings; decode one surrogate at the error position, or fail
      with the original error }
    Code := StandardEncoding(EncName, ByteLength);
    Ch := 0;
    { there must be enough bytes left for one character }
    if (Code <> encUnknown) and (Length(B) - ErrPos >= ByteLength) then
      case Code of
        { the three byte form of a surrogate }
        encUtf8:
          if ((B[ErrPos] and $F0) = $E0) and
              ((B[ErrPos + 1] and $C0) = $80) and
              ((B[ErrPos + 2] and $C0) = $80) then
            Ch := ((B[ErrPos] and $0F) shl 12) or
              ((B[ErrPos + 1] and $3F) shl 6) or (B[ErrPos + 2] and $3F);
        encUtf16Le: Ch := (B[ErrPos + 1] shl 8) or B[ErrPos];
        encUtf16Be: Ch := (B[ErrPos] shl 8) or B[ErrPos + 1];
        encUtf32Le: Ch := Int64(B[ErrPos + 3]) shl 24 or
          (B[ErrPos + 2] shl 16) or (B[ErrPos + 1] shl 8) or B[ErrPos];
        encUtf32Be: Ch := Int64(B[ErrPos]) shl 24 or
          (B[ErrPos + 1] shl 16) or (B[ErrPos + 2] shl 8) or B[ErrPos + 3];
      end;
    { no surrogate after all, so it is the original error }
    if (Code = encUnknown) or (Ch < $D800) or (Ch > $DFFF) then
      RaiseDecodeError(EncName, B, ErrPos, ErrEnd, Reason);
    OutText := OutText + Utf8OfCp(Integer(Ch));
    Exit(ErrPos + ByteLength);
  end;
  if Errors = 'surrogateescape' then
  begin
    { PyCodec_SurrogateEscapeErrors: escape up to 4 bytes >= 128 from
      the error start; an ASCII byte there fails with the original }
    Consumed := 0;
    while (Consumed < 4) and (Consumed < ErrEnd - ErrPos) do
    begin
      if B[ErrPos + Consumed] < 128 then
        Break;
      OutText := OutText + Utf8OfCp($DC00 + B[ErrPos + Consumed]);
      Inc(Consumed);
    end;
    if Consumed = 0 then
      RaiseDecodeError(EncName, B, ErrPos, ErrEnd, Reason);
    Exit(ErrPos + Consumed);
  end;
  if Errors = 'backslashreplace' then
  begin
    for I := ErrPos to ErrEnd - 1 do
      OutText := OutText + '\x' + HexN(B[I], 2);
    Exit;
  end;
  if Errors = 'xmlcharrefreplace' then
  begin
    raise ECodecsTypeError.Create(
      'don''t know how to handle UnicodeDecodeError in error callback');
  end;
  if CallErrorHandler(Errors, Info, Res) then
  begin
    OutText := OutText + Res.ReplacementText;
    { a handler that does not move would make an endless loop }
    if Res.NewPosition <= ErrPos then
      raise ECodecsError.Create(
        'error handler returned invalid position');
    Exit(Res.NewPosition);
  end;
  raise ECodecsLookupError.Create(Format(
    'unknown error handler name %s', [PythonReprStr(Errors)]));
end;

procedure AppendRepText(var OutBytes: TByteArray;
  const Txt: string; RepMode: Integer);
var
  I: Integer;
begin
  for I := 1 to Length(Txt) do
  begin
    case RepMode of
      { UTF-16 with the low byte first }
      1:
      begin
        SetLength(OutBytes, Length(OutBytes) + 2);
        OutBytes[High(OutBytes) - 1] := Byte(Txt[I]);
        OutBytes[High(OutBytes)] := 0;
      end;
      { UTF-16 with the high byte first }
      2:
      begin
        SetLength(OutBytes, Length(OutBytes) + 2);
        OutBytes[High(OutBytes) - 1] := 0;
        OutBytes[High(OutBytes)] := Byte(Txt[I]);
      end;
      { UTF-32 with the low byte first }
      3:
      begin
        SetLength(OutBytes, Length(OutBytes) + 4);
        OutBytes[Length(OutBytes) - 4] := Byte(Txt[I]);
        OutBytes[Length(OutBytes) - 3] := 0;
        OutBytes[Length(OutBytes) - 2] := 0;
        OutBytes[Length(OutBytes) - 1] := 0;
      end;
      { UTF-32 with the high byte first }
      4:
      begin
        SetLength(OutBytes, Length(OutBytes) + 4);
        OutBytes[Length(OutBytes) - 4] := 0;
        OutBytes[Length(OutBytes) - 3] := 0;
        OutBytes[Length(OutBytes) - 2] := 0;
        OutBytes[Length(OutBytes) - 1] := Byte(Txt[I]);
      end;
    else
      { one byte for each character }
      SetLength(OutBytes, Length(OutBytes) + 1);
      OutBytes[High(OutBytes)] := Byte(Txt[I]);
    end;
  end;
end;

function ApplyEncodeErrorEx(const EncName: string;
  const S: string; const Errors: string;
  Cp: Integer; CpIndex: Integer;
  var OutBytes: TByteArray; RepMode: Integer): Boolean;
{ returns True to auto-advance by default (caller loop
  always advances one codepoint) }
var
  Info: TUnicodeErrorInfo;
  Res: TErrorHandlerResult;
  Esc: string;
  I: Integer;
begin
  Result := True;
  Info.Encoding := EncName;
  Info.InputText := S;
  Info.InputBytes := nil;
  Info.StartPos := CpIndex;
  Info.EndPos := CpIndex + 1;
  Info.Reason := DefaultEncodeReason(EncName);
  Info.IsDecode := False;
  if Errors = 'strict' then
  begin
    RaiseEncodeError(EncName, Cp, CpIndex,
      DefaultEncodeReason(EncName));
    Exit;
  end;
  if Errors = 'ignore' then
    Exit;
  if Errors = 'replace' then
  { bytes cannot show U+FFFD, so a question mark stands for it }
  begin
    AppendRepText(OutBytes, '?', RepMode);
    Exit;
  end;
  if Errors = 'backslashreplace' then
  begin
    Esc := BackslashEscapeCp(Cp);
    AppendRepText(OutBytes, Esc, RepMode);
    Exit;
  end;
  if Errors = 'xmlcharrefreplace' then
  begin
    Esc := '&#' + IntToStr(Cp) + ';';
    AppendRepText(OutBytes, Esc, RepMode);
    Exit;
  end;
  if Errors = 'namereplace' then
  begin
    if PyTypes.CharNameHook = nil then
      RaiseEncodeError(EncName, Cp, CpIndex,
        'namereplace requires Unicode name data');
    AppendRepText(OutBytes, NameEscapeCp(Cp), RepMode);
    Exit;
  end;
  if Errors = 'surrogateescape' then
  begin
    if (Cp >= $DC80) and (Cp <= $DCFF) then
    begin
      SetLength(OutBytes, Length(OutBytes) + 1);
      OutBytes[High(OutBytes)] := Byte(Cp - $DC00);
      Exit;
    end;
  end;
  if Errors = 'surrogatepass' then
  begin
    { the surrogate in its three byte form }
    AppendUtf8(OutBytes, Cp);
    Exit;
  end;
  if CallErrorHandler(Errors, Info, Res) then
  begin
    AppendBytesAll(OutBytes, Res.ReplacementBytes);
    AppendTextBytes(OutBytes, Res.ReplacementText);
    Exit;
  end;
  raise ECodecsLookupError.Create(Format(
    'unknown error handler name %s', [PythonReprStr(Errors)]));
end;

function ApplyEncodeError(const EncName: string;
  const S: string; const Errors: string;
  Cp: Integer; CpIndex: Integer;
  var OutBytes: TByteArray): Boolean;
begin
  Result := ApplyEncodeErrorEx(EncName, S, Errors, Cp,
    CpIndex, OutBytes, 0);
end;


{ decode one UTF-8 codepoint at byte offset I:
  returns consumed length, or -2 (incomplete),
  or -3 (invalid: ErrPos/ErrEnd span, ErrReason) }
function DecodeUtf8At(const B: TByteArray; I: Integer;
  out Cp: Integer; out ErrPos: Integer;
  out ErrEnd: Integer;
  out ErrReason: string): Integer;
var
  B0, B1, B2, B3: Integer;
begin
  Result := 1;
  Cp := 0;
  ErrPos := I;
  ErrEnd := I + 1;
  ErrReason := '';
  B0 := B[I];
  { ASCII }
  if B0 < $80 then
  begin
    Cp := B0;
    Exit;
  end;
  { C0 and C1 would be longer forms of ASCII, so they are not valid }
  if (B0 >= $C2) and (B0 <= $DF) then
  begin
    if I + 1 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      { -2: the bytes so far are good, but some are missing }
      Exit(-2);
    end;
    B1 := B[I + 1];
    { a byte inside a sequence begins with the bits 10 }
    if (B1 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    Cp := ((B0 and $1F) shl 6) or (B1 and $3F);
    Exit(2);
  end;
  if (B0 >= $E0) and (B0 <= $EF) then
  begin
    if I + 1 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      Exit(-2);
    end;
    B1 := B[I + 1];
    if (B1 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    { a longer form of something that fits into two bytes }
    if (B0 = $E0) and (B1 < $A0) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    { a surrogate }
    if (B0 = $ED) and (B1 >= $A0) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    if I + 2 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      Exit(-2);
    end;
    B2 := B[I + 2];
    if (B2 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      { the first two bytes belong together, so both are reported }
      ErrEnd := I + 2;
      Exit(-3);
    end;
    Cp := ((B0 and $0F) shl 12) or ((B1 and $3F) shl 6) or
      (B2 and $3F);
    Exit(3);
  end;
  if (B0 >= $F0) and (B0 <= $F4) then
  begin
    if I + 1 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      Exit(-2);
    end;
    B1 := B[I + 1];
    if (B1 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    { a longer form of something that fits into three bytes }
    if (B0 = $F0) and (B1 < $90) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    { above U+10FFFF }
    if (B0 = $F4) and (B1 > $8F) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
    if I + 2 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      Exit(-2);
    end;
    B2 := B[I + 2];
    if (B2 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      ErrEnd := I + 2;
      Exit(-3);
    end;
    if I + 3 > High(B) then
    begin
      ErrReason := 'unexpected end of data';
      Exit(-2);
    end;
    B3 := B[I + 3];
    if (B3 and $C0) <> $80 then
    begin
      ErrReason := 'invalid continuation byte';
      ErrEnd := I + 3;
      Exit(-3);
    end;
    Cp := ((B0 and $07) shl 18) or ((B1 and $3F) shl 12) or
      ((B2 and $3F) shl 6) or (B3 and $3F);
    Exit(4);
  end;
  { 80 to C1 and F5 to FF }
  ErrReason := 'invalid start byte';
  Exit(-3);
end;

{ the length of the well-formed UTF-8 (no surrogates) starting at P }
function Utf8ValidRun(P: PByte; Len: Integer): Integer;
var
  I, Need, K: Integer;
  C, Lo, Hi: Byte;
begin
  I := 0;
  while I < Len do
  begin
    C := P[I];
    { most texts are ASCII, so this comes first }
    if C < $80 then
    begin
      Inc(I);
      Continue;
    end;
    { the usual limits of the second byte; some first bytes narrow them }
    Lo := $80;
    Hi := $BF;
    case C of
      $C2..$DF: Need := 1;
      $E0: begin Need := 2; Lo := $A0; end;
      $E1..$EC, $EE, $EF: Need := 2;
      $ED: begin Need := 2; Hi := $9F; end;
      $F0: begin Need := 3; Lo := $90; end;
      $F1..$F3: Need := 3;
      $F4: begin Need := 3; Hi := $8F; end;
    else
      { not a first byte }
      Exit(I);
    end;
    { cut off or wrong }
    if (I + Need >= Len) or (P[I + 1] < Lo) or (P[I + 1] > Hi) then
      Exit(I);
    { the other bytes have no special limits }
    for K := 2 to Need do
      if (P[I + K] and $C0) <> $80 then
        Exit(I);
    Inc(I, Need + 1);
  end;
  Result := I;
end;

function DecodeUtf8All(const B: TByteArray;
  const EncName, Errors: string;
  Final: Boolean;
  out Consumed: Integer): string;
var
  I, Cp, ErrPos, ErrEnd, R: Integer;
  Run, Old: Integer;
  Reason: string;
  NewPos: Integer;
begin
  Result := '';
  Consumed := 0;
  I := 0;
  while I <= High(B) do
  begin
    { copy as much as possible in one go }
    Run := Utf8ValidRun(@B[I], Length(B) - I);
    if Run > 0 then
    begin
      Old := Length(Result);
      SetLength(Result, Old + Run);
      Move(B[I], Result[Old + 1], Run);
      Inc(I, Run);
      Continue;
    end;
    R := DecodeUtf8At(B, I, Cp, ErrPos, ErrEnd, Reason);
    if R = -2 then
    begin
      { wait for the rest of the character }
      if not Final then
      begin
        Consumed := I;
        Exit;
      end;
      { at the end of the data it is an error }
      NewPos := ApplyDecodeError(EncName, B, Errors, I,
        Length(B), 'unexpected end of data', Result);
      I := NewPos;
      Continue;
    end;
    if R = -3 then
    begin
      { a truncated surrogate (ED A0..BF) waits for more data }
      if (not Final) and (B[I] = $ED) and (Length(B) - I = 2) and
          (B[I + 1] >= $A0) and (B[I + 1] <= $BF) then
      begin
        Consumed := I;
        Exit;
      end;
      NewPos := ApplyDecodeError(EncName, B, Errors,
        ErrPos, ErrEnd, Reason, Result);
      { always move on }
      if NewPos <= I then
        NewPos := I + 1;
      I := NewPos;
      Continue;
    end;
    Result := Result + Utf8OfCp(Cp);
    Inc(I, R);
  end;
  Consumed := I;
end;

function EncodeUtf8All(const S: string;
  const EncName, Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, J: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  { well formed already, so the bytes are the same }
  if Utf8ValidRun(PByte(@S[1]), Length(S)) = Length(S) then
  begin
    SetLength(Result, Length(S));
    Move(S[1], Result[0], Length(S));
    Exit;
  end;
  Cps := CodepointsOf(S);
  I := 0;
  while I <= High(Cps) do
  begin
    if (Cps[I] < $D800) or (Cps[I] > $DFFF) then
    begin
      AppendUtf8(Result, Cps[I]);
      Inc(I);
    end
    else
    begin
      { all surrogates in a row are one error }
      J := I + 1;
      while (J <= High(Cps)) and (Cps[J] >= $D800) and (Cps[J] <= $DFFF) do
        Inc(J);
      I := EncodeErrorRun(EncName, 'surrogates not allowed', Errors, S,
        Cps, I, J, 3, nil, Result);
    end;
  end;
end;

{ ---- concrete text codecs ---- }

type
  TAsciiCodec = class(TTextCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TLatin1Codec = class(TTextCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;


  TUndefinedCodec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

function TUtf8Codec.Name: string;
begin
  Result := 'utf-8';
end;

function TUtf8Codec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 'utf8';
  Result[1] := 'utf_8';
  Result[2] := 'U8';
  Result[3] := 'cp65001';
end;

function TUtf8Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  Result := EncodeUtf8All(S, 'utf-8', CheckErrors(Errors));
end;

function TUtf8Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Consumed: Integer;
begin
  Result := DecodeUtf8All(B, 'utf-8',
    CheckErrors(Errors), True, Consumed);
end;

function TAsciiCodec.Name: string;
begin
  Result := 'ascii';
end;

function TAsciiCodec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 'us-ascii';
  Result[1] := '646';
  Result[2] := 'iso646-us';
  Result[3] := 'ANSI_X3.4-1968';
end;

function TAsciiCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, J: Integer;
  Err: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  I := 0;
  while I <= High(Cps) do
  begin
    if Cps[I] < 128 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Cps[I]);
      Inc(I);
    end
    else
    begin
      { all bad characters in a row are one error }
      J := I + 1;
      while (J <= High(Cps)) and not (Cps[J] < 128) do
        Inc(J);
      I := EncodeErrorRun('ascii', 'ordinal not in range(128)', Err, S, Cps, I, J,
        0, nil, Result);
    end;
  end;
end;

function TAsciiCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Err, OutText: string;
  I, NewPos: Integer;
begin
  Err := CheckErrors(Errors);
  OutText := '';
  I := 0;
  while I <= High(B) do
  begin
    { anything else is an error }
    if B[I] < 128 then
    begin
      OutText := OutText + Chr(B[I]);
      Inc(I);
    end
    else
    begin
      NewPos := ApplyDecodeError('ascii', B, Err, I, I + 1,
        'ordinal not in range(128)', OutText);
      if NewPos <= I then
        NewPos := I + 1;
      I := NewPos;
    end;
  end;
  Result := OutText;
end;

function TLatin1Codec.Name: string;
begin
  Result := 'latin-1';
end;

{ each byte is the code point of the same number }
function TLatin1Codec.Aliases: TStringArray;
begin
  Result := nil;
  { the latin_1 entries of encodings/aliases.py }
  SetLength(Result, 12);
  Result[0] := 'latin1';
  Result[1] := 'iso8859-1';
  Result[2] := 'iso8859';
  Result[3] := 'l1';
  Result[4] := 'latin';
  Result[5] := '8859';
  Result[6] := 'cp819';
  Result[7] := 'csisolatin1';
  Result[8] := 'ibm819';
  Result[9] := 'iso_8859_1';
  Result[10] := 'iso_8859_1_1987';
  Result[11] := 'iso_ir_100';
end;

function TLatin1Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, J: Integer;
  Err: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  I := 0;
  while I <= High(Cps) do
  begin
    if Cps[I] < 256 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Cps[I]);
      Inc(I);
    end
    else
    begin
      J := I + 1;
      while (J <= High(Cps)) and not (Cps[J] < 256) do
        Inc(J);
      I := EncodeErrorRun('latin-1', 'ordinal not in range(256)', Err, S, Cps, I, J,
        1, nil, Result);
    end;
  end;
end;

function TLatin1Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  I: Integer;
begin
  CheckErrors(Errors);
  Result := '';
  { each byte is a character, so nothing can go wrong }
  for I := 0 to High(B) do
    Result := Result + Utf8OfCp(B[I]);
end;

constructor TCharmapCodec.Create(const AName: string;
  const ADecodeTable: array of Integer;
  const AAliases: TStringArray);
var
  I, J, Cp: Integer;
begin
  inherited Create;
  FName := AName;
  FAliases := System.Copy(AAliases);
  { a byte without an entry has no meaning }
  for I := 0 to 255 do
    FDecodeMap[I] := -1;
  for I := 0 to High(ADecodeTable) do
    FDecodeMap[I] := ADecodeTable[I];
  { the other direction: the characters and their bytes }
  FEncodeFor := nil;
  FEncodeRev := nil;
  for I := 0 to 255 do
  begin
    Cp := FDecodeMap[I];
    if (Cp >= 0) and (Cp < 65536) then
    begin
      { a character may stand in the table twice }
      J := 0;
      while (J <= High(FEncodeFor)) and
        (FEncodeFor[J] <> Cp) do
        Inc(J);
      if J <= High(FEncodeFor) then
        { the later byte wins, as in Python }
        FEncodeRev[J] := I
      else
      begin
        SetLength(FEncodeFor, Length(FEncodeFor) + 1);
        SetLength(FEncodeRev, Length(FEncodeRev) + 1);
        FEncodeFor[High(FEncodeFor)] := Cp;
        FEncodeRev[High(FEncodeRev)] := I;
      end;
    end;
  end;
end;

function TCharmapCodec.Name: string;
begin
  Result := FName;
end;

function TCharmapCodec.Aliases: TStringArray;
begin
  Result := System.Copy(FAliases);
end;

function TCharmapCodec.EncodeOne(Cp: Integer): Integer;
var
  J: Integer;
begin
  { at most 256 entries, so a simple search does }
  for J := 0 to High(FEncodeFor) do
    if FEncodeFor[J] = Cp then
      Exit(FEncodeRev[J]);
  Result := -1;
end;

function TCharmapCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, J: Integer;
  Err: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  I := 0;
  while I <= High(Cps) do
  begin
    if EncodeOne(Cps[I]) >= 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(EncodeOne(Cps[I]));
      Inc(I);
    end
    else
    begin
      J := I + 1;
      while (J <= High(Cps)) and not (EncodeOne(Cps[J]) >= 0) do
        Inc(J);
      I := EncodeErrorRun('charmap', 'character maps to <undefined>', Err, S, Cps, I, J,
        2, Self, Result);
    end;
  end;
end;

function TCharmapCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Err, OutText: string;
  I, NewPos: Integer;
begin
  Err := CheckErrors(Errors);
  OutText := '';
  I := 0;
  while I <= High(B) do
  begin
    if FDecodeMap[B[I]] >= 0 then
    begin
      OutText := OutText + Utf8OfCp(FDecodeMap[B[I]]);
      Inc(I);
    end
    else
    begin
      NewPos := ApplyDecodeError('charmap', B, Err, I, I + 1,
        'character maps to <undefined>',
        OutText);
      if NewPos <= I then
        NewPos := I + 1;
      I := NewPos;
    end;
  end;
  Result := OutText;
end;

function TUndefinedCodec.Name: string;
begin
  Result := 'undefined';
end;

function TUndefinedCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  Result := nil;
  CheckErrors(Errors);
  { this codec exists to find places where a codec is missing }
  raise ECodecsUnicodeError.Create('undefined encoding');
end;

function TUndefinedCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
begin
  Result := '';
  CheckErrors(Errors);
  raise ECodecsUnicodeError.Create('undefined encoding');
end;


{ ---- UTF-16 / UTF-32 ---- }

type
  TUtf16Codec = class(TTextCodec)
  private
    FLe: Boolean;
    FBom: Boolean;
  public
    constructor Create(Le: Boolean; WithBom: Boolean);
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TUtf32Codec = class(TTextCodec)
  private
    FLe: Boolean;
    FBom: Boolean;
  public
    constructor Create(Le: Boolean; WithBom: Boolean);
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TUtf8SigCodec = class(TTextCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

constructor TUtf16Codec.Create(Le, WithBom: Boolean);
begin
  inherited Create;
  FLe := Le;
  FBom := WithBom;
end;

function TUtf16Codec.Name: string;
begin
  { with a mark at the start the name tells no byte order }
  if FBom then
    Result := 'utf-16'
  else if FLe then
    Result := 'utf-16-le'
  else
    Result := 'utf-16-be';
end;

function TUtf16Codec.Aliases: TStringArray;
begin
  Result := nil;
  if FBom then
  begin
    SetLength(Result, 3);
    Result[0] := 'utf16';
    Result[1] := 'U16';
    Result[2] := 'u16';
  end
  else if FLe then
  begin
    SetLength(Result, 3);
    Result[0] := 'utf16_le';
    Result[1] := 'U16LE';
    Result[2] := 'u16_le';
  end
  else
  begin
    SetLength(Result, 3);
    Result[0] := 'utf16_be';
    Result[1] := 'U16BE';
    Result[2] := 'u16_be';
  end;
end;

procedure AppendU16(var B: TByteArray; U: Integer;
  Le: Boolean);
begin
  SetLength(B, Length(B) + 2);
  { the low byte first }
  if Le then
  begin
    B[High(B) - 1] := Byte(U);
    B[High(B)] := Byte(U shr 8);
  end
  else
  begin
    B[High(B) - 1] := Byte(U shr 8);
    B[High(B)] := Byte(U);
  end;
end;

function ReadU16(const B: TByteArray; I: Integer;
  Le: Boolean): Integer;
begin
  if Le then
    Result := B[I] or (B[I + 1] shl 8)
  else
    Result := (B[I] shl 8) or B[I + 1];
end;

constructor TUtf32Codec.Create(Le, WithBom: Boolean);
begin
  inherited Create;
  FLe := Le;
  FBom := WithBom;
end;

function TUtf32Codec.Name: string;
begin
  if FBom then
    Result := 'utf-32'
  else if FLe then
    Result := 'utf-32-le'
  else
    Result := 'utf-32-be';
end;

function TUtf32Codec.Aliases: TStringArray;
begin
  Result := nil;
  if FBom then
  begin
    SetLength(Result, 3);
    Result[0] := 'utf32';
    Result[1] := 'U32';
    Result[2] := 'u32';
  end
  else if FLe then
  begin
    SetLength(Result, 3);
    Result[0] := 'utf32_le';
    Result[1] := 'U32LE';
    Result[2] := 'u32_le';
  end
  else
  begin
    SetLength(Result, 3);
    Result[0] := 'utf32_be';
    Result[1] := 'U32BE';
    Result[2] := 'u32_be';
  end;
end;

procedure AppendU32(var B: TByteArray; U: UInt32;
  Le: Boolean);
var
  I: Integer;
begin
  SetLength(B, Length(B) + 4);
  for I := 0 to 3 do
    if Le then
      B[Length(B) - 4 + I] := Byte(U shr (8 * I))
    else
      B[Length(B) - 4 + I] := Byte(U shr (8 * (3 - I)));
end;

function ReadU32(const B: TByteArray; I: Integer;
  Le: Boolean): UInt32;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to 3 do
    if Le then
      Result := Result or (UInt32(B[I + K]) shl (8 * K))
    else
      Result := (Result shl 8) or B[I + K];
end;

{ PyUnicode_DecodeUTF16Stateful. ByteOrder 0 sniffs a BOM (else
  little-endian, the native order), -1 little, 1 big; it is updated
  when a BOM is seen. Not Final keeps an incomplete tail unconsumed. }
function DecodeUtf16Stateful(const B: TByteArray; const Errors: string;
  var ByteOrder: Integer; Final: Boolean; out Consumed: Integer): string;
var
  Q, E, U, U2, Code, StartPos, EndPos: Integer;
  Le: Boolean;
  EncName, Msg: string;
begin
  Result := '';
  Q := 0;
  E := Length(B);
  { look for the mark only when the byte order is not known yet }
  if (ByteOrder = 0) and (E >= 2) then
  begin
    { read as if the low byte came first }
    U := (B[1] shl 8) or B[0];
    if U = $FEFF then
    begin
      Q := 2;
      ByteOrder := -1;
    end
    { the same mark with its bytes swapped }
    else if U = $FFFE then
    begin
      Q := 2;
      ByteOrder := 1;
    end;
  end;
  { nothing but the mark, or nothing at all }
  if Q = E then
  begin
    Consumed := E;
    Exit;
  end;
  { without a mark take the order of the machine }
  Le := ByteOrder <= 0;
  if Le then
    EncName := 'utf-16-le'
  else
    EncName := 'utf-16-be';
  while True do
  begin
    { 0: no more data, 1: half a pair at the end, 2 and 3: wrong pairs }
    Code := 0;
    while Q < E - 1 do
    begin
      U := ReadU16(B, Q, Le);
      Inc(Q, 2);
      { a character of its own }
      if (U < $D800) or (U > $DFFF) then
      begin
        Result := Result + Utf8OfCp(U);
        Continue;
      end;
      { the second half of a pair without the first }
      if U >= $DC00 then
      begin
        Code := 2;
        Break;
      end;
      { the first half is the last thing there is }
      if Q >= E - 1 then
      begin
        Code := 1;
        Break;
      end;
      U2 := ReadU16(B, Q, Le);
      Inc(Q, 2);
      { the first half is followed by something else }
      if (U2 < $DC00) or (U2 > $DFFF) then
      begin
        Code := 3;
        Break;
      end;
      { each half carries ten bits }
      Result := Result + Utf8OfCp($10000 + ((U - $D800) shl 10) +
        (U2 - $DC00));
    end;
    case Code of
      0:
      begin
        { one byte is left over }
        if (Q = E) or not Final then
          Break;
        Msg := 'truncated data';
        StartPos := Q;
        EndPos := E;
      end;
      1:
      begin
        { go back in front of the first half }
        Dec(Q, 2);
        if not Final then
          Break;
        Msg := 'unexpected end of data';
        StartPos := Q;
        EndPos := E;
      end;
      2:
      begin
        Msg := 'illegal encoding';
        StartPos := Q - 2;
        EndPos := StartPos + 2;
      end;
    else
      Msg := 'illegal UTF-16 surrogate';
      { only the first half is wrong; the other unit is read again }
      StartPos := Q - 4;
      EndPos := StartPos + 2;
    end;
    Q := ApplyDecodeError(EncName, B, Errors, StartPos, EndPos, Msg,
      Result);
  end;
  Consumed := Q;
end;

{ PyUnicode_DecodeUTF32Stateful, with ByteOrder as for UTF-16 }
function DecodeUtf32Stateful(const B: TByteArray; const Errors: string;
  var ByteOrder: Integer; Final: Boolean; out Consumed: Integer): string;
var
  Q, E: Integer;
  U: UInt32;
  Le: Boolean;
  EncName, Msg: string;
begin
  Result := '';
  Q := 0;
  E := Length(B);
  if (ByteOrder = 0) and (E >= 4) then
  begin
    { read with the low byte first }
    U := ReadU32(B, 0, True);
    if U = $0000FEFF then
    begin
      Q := 4;
      ByteOrder := -1;
    end
    else if U = $FFFE0000 then
    begin
      Q := 4;
      ByteOrder := 1;
    end;
  end;
  if Q = E then
  begin
    Consumed := E;
    Exit;
  end;
  Le := ByteOrder <= 0;
  if Le then
    EncName := 'utf-32-le'
  else
    EncName := 'utf-32-be';
  while True do
  begin
    U := 0;
    while E - Q >= 4 do
    begin
      U := ReadU32(B, Q, Le);
      { stop at a surrogate or at something too large }
      if ((U >= $D800) and (U <= $DFFF)) or (U >= $110000) then
        Break;
      Result := Result + Utf8OfCp(Integer(U));
      Inc(Q, 4);
      { so that the end of the data does not look like an error }
      U := 0;
    end;
    if (U >= $D800) and (U <= $DFFF) then
      Msg := 'code point in surrogate code point range(0xd800, 0xe000)'
    else if U >= $110000 then
      Msg := 'code point not in range(0x110000)'
    else
    begin
      { one to three bytes are left over }
      if (Q = E) or not Final then
        Break;
      Q := ApplyDecodeError(EncName, B, Errors, Q, E, 'truncated data',
        Result);
      Continue;
    end;
    Q := ApplyDecodeError(EncName, B, Errors, Q, Q + 4, Msg, Result);
  end;
  Consumed := Q;
end;

{ _PyUnicode_EncodeUTF16 / _PyUnicode_EncodeUTF32 (Width 2 or 4).
  ByteOrder 0 writes a BOM and the native (little-endian) order. Each
  lone surrogate goes to the error handler on its own. }
function EncodeUtf16or32(const S, Errors: string; ByteOrder,
  Width: Integer): TByteArray;
var
  Cps, RepCps: TIntArray;
  Pos, NewPos, I, U: Integer;
  Le, IsBytes: Boolean;
  EncName, RepText: string;
  RepBytes: TByteArray;

  procedure Put(Cp: Integer);
  begin
    { one unit is enough }
    if Width = 4 then
      AppendU32(Result, UInt32(Cp), Le)
    else if Cp > $FFFF then
    begin
      { a pair, each half with ten bits }
      U := Cp - $10000;
      AppendU16(Result, $D800 or (U shr 10), Le);
      AppendU16(Result, $DC00 or (U and $3FF), Le);
    end
    else
      AppendU16(Result, Cp, Le);
  end;

begin
  Result := nil;
  { 0 means the order of the machine }
  Le := ByteOrder <= 0;
  if Width = 4 then
    EncName := 'utf-32'
  else
    EncName := 'utf-16';
  if ByteOrder = -1 then
    EncName := EncName + '-le'
  else if ByteOrder = 1 then
    EncName := EncName + '-be';
  { the mark at the start }
  if ByteOrder = 0 then
    Put($FEFF);
  Cps := CodepointsOf(S);
  Pos := 0;
  while Pos <= High(Cps) do
  begin
    if (Cps[Pos] < $D800) or (Cps[Pos] > $DFFF) then
    begin
      Put(Cps[Pos]);
      Inc(Pos);
      Continue;
    end;
    NewPos := CallEncodeHandler(EncName, Errors, 'surrogates not allowed',
      S, Cps, Pos, Pos + 1, RepText, RepBytes, IsBytes);
    if IsBytes then
    begin
      { the bytes of the handler must be whole units }
      if Length(RepBytes) mod Width <> 0 then
        RaiseEncodeRun(EncName, Cps, Pos, Pos + 1,
          'surrogates not allowed');
      AppendBytesAll(Result, RepBytes);
    end
    else
    begin
      RepCps := CodepointsOf(RepText);
      for I := 0 to High(RepCps) do
        { a replacement text may hold ASCII only }
        if RepCps[I] >= 128 then
          RaiseEncodeRun(EncName, Cps, Pos, Pos + 1,
            'surrogates not allowed');
      for I := 0 to High(RepCps) do
        Put(RepCps[I]);
    end;
    Pos := NewPos;
  end;
end;

function TUtf16Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  ByteOrder, Consumed: Integer;
begin
  if FBom then
    ByteOrder := 0
  else if FLe then
    ByteOrder := -1
  else
    ByteOrder := 1;
  Result := DecodeUtf16Stateful(B, CheckErrors(Errors), ByteOrder, True,
    Consumed);
end;

function TUtf16Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  if FBom then
    Result := EncodeUtf16or32(S, CheckErrors(Errors), 0, 2)
  else if FLe then
    Result := EncodeUtf16or32(S, CheckErrors(Errors), -1, 2)
  else
    Result := EncodeUtf16or32(S, CheckErrors(Errors), 1, 2);
end;

function TUtf32Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  ByteOrder, Consumed: Integer;
begin
  if FBom then
    ByteOrder := 0
  else if FLe then
    ByteOrder := -1
  else
    ByteOrder := 1;
  Result := DecodeUtf32Stateful(B, CheckErrors(Errors), ByteOrder, True,
    Consumed);
end;

function TUtf32Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  if FBom then
    Result := EncodeUtf16or32(S, CheckErrors(Errors), 0, 4)
  else if FLe then
    Result := EncodeUtf16or32(S, CheckErrors(Errors), -1, 4)
  else
    Result := EncodeUtf16or32(S, CheckErrors(Errors), 1, 4);
end;

function TUtf8SigCodec.Name: string;
begin
  Result := 'utf-8-sig';
end;

function TUtf8SigCodec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := 'utf8_sig';
  Result[1] := 'utf_8_sig';
end;

function TUtf8SigCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Consumed: Integer;
  Rest: TByteArray;
  I: Integer;
begin
  CheckErrors(Errors);
  { the mark is skipped, but it need not be there }
  if (Length(B) >= 3) and (B[0] = $EF) and (B[1] = $BB) and
    (B[2] = $BF) then
  begin
    Rest := nil;
    SetLength(Rest, Length(B) - 3);
    for I := 3 to High(B) do
      Rest[I - 3] := B[I];
    Result := DecodeUtf8All(Rest, 'utf-8',
      CheckErrors(Errors), True, Consumed);
  end
  else
    Result := DecodeUtf8All(B, 'utf-8',
      CheckErrors(Errors), True, Consumed);
end;

function TUtf8SigCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Body: TByteArray;
  I: Integer;
begin
  Body := EncodeUtf8All(S, 'utf-8',
    CheckErrors(Errors));
  Result := nil;
  { the mark always comes first }
  SetLength(Result, 3);
  Result[0] := $EF;
  Result[1] := $BB;
  Result[2] := $BF;
  for I := 0 to High(Body) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Body[I];
  end;
end;

{ ---- incremental decoders for UTF family ---- }

type
  TUtf8IncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
  public
    constructor Create(const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

  { the BufferedIncrementalDecoder of encodings.utf_16 / utf_32 (and
    their -le/-be forms): Width 2 or 4; Detect is the 'decoder is None'
    state that settles the byte order from a BOM }
  TUtfWideIncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
    FWidth: Integer;
    FByteOrder: Integer;
    FDetect, FDetectInit: Boolean;
  public
    constructor Create(AWidth, AByteOrder: Integer;
      const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
  end;

  { encodings.utf_8_sig.IncrementalDecoder }
  TUtf8SigIncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
    FFirst: Boolean;
  public
    constructor Create(const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
  end;

  { the IncrementalEncoders of utf_16, utf_32 and utf_8_sig: the first
    call writes the BOM, later ones encode without it }
  TBomIncEncoder = class(TIncrementalEncoder)
  private
    FErrors: string;
    FWidth: Integer;
    FFirst: Boolean;
  public
    constructor Create(AWidth: Integer; const AErrors: string);
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; override;
    procedure Reset; override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
  end;

constructor TUtf8IncDecoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FPending := nil;
end;

function JoinPending(const A, B: TByteArray): TByteArray;
begin
  { nothing was kept, so no copy is needed }
  if Length(A) = 0 then
    Exit(B);
  Result := System.Copy(A);
  SetLength(Result, Length(A) + Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[Length(A)], Length(B));
end;

function TailFrom(const B: TByteArray; Consumed: Integer): TByteArray;
begin
  { what the decoder did not use is kept for the next call }
  if Consumed < Length(B) then
    Result := System.Copy(B, Consumed, Length(B) - Consumed)
  else
    Result := nil;
end;

{ BufferedIncrementalDecoder.decode: the buffer changes only after the
  data decoded without an error }
function TUtf8IncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Consumed: Integer;
  Data: TByteArray;
begin
  { what was left the last time goes in front }
  Data := JoinPending(FPending, B);
  Result := DecodeUtf8All(Data, 'utf-8', FErrors, Final, Consumed);
  FPending := TailFrom(Data, Consumed);
end;

procedure TUtf8IncDecoder.Reset;
begin
  FPending := nil;
end;

function TUtf8IncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtf8IncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

constructor TUtfWideIncDecoder.Create(AWidth, AByteOrder: Integer;
  const AErrors: string);
begin
  inherited Create;
  FWidth := AWidth;
  FByteOrder := AByteOrder;
  { 0 asks for a mark at the start }
  FDetectInit := AByteOrder = 0;
  FDetect := FDetectInit;
  FErrors := AErrors;
  FPending := nil;
end;

function TUtfWideIncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  ByteOrder, Consumed: Integer;
begin
  Data := JoinPending(FPending, B);
  { 0 lets the decoder look for the mark }
  if FDetect then
    ByteOrder := 0
  else
    ByteOrder := FByteOrder;
  if FWidth = 2 then
    Result := DecodeUtf16Stateful(Data, CheckErrors(FErrors), ByteOrder,
      Final, Consumed)
  else
    Result := DecodeUtf32Stateful(Data, CheckErrors(FErrors), ByteOrder,
      Final, Consumed);
  if FDetect then
  begin
    { the mark was found, so the order is fixed from now on }
    if ByteOrder <> 0 then
    begin
      FByteOrder := ByteOrder;
      FDetect := False;
    end
    { there was enough data, but no mark }
    else if Consumed >= FWidth then
    begin
      if FWidth = 2 then
        raise ECodecsUnicodeError.Create(
          'UTF-16 stream does not start with BOM')
      else
        raise ECodecsUnicodeError.Create(
          'UTF-32 stream does not start with BOM');
    end;
  end;
  FPending := TailFrom(Data, Consumed);
end;

procedure TUtfWideIncDecoder.Reset;
begin
  FPending := nil;
  FDetect := FDetectInit;
end;

function TUtfWideIncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtfWideIncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

{ 0: native byte order, 1: swapped, 2: not determined yet }
function TUtfWideIncDecoder.GetStateFlags: Int64;
begin
  { with a fixed order there is nothing to remember }
  if not FDetectInit then
    Result := 0
  else if FDetect then
    Result := 2
  else if (FByteOrder > 0) <> {$IFDEF ENDIAN_BIG}True{$ELSE}False{$ENDIF} then
    Result := 1
  else
    Result := 0;
end;

procedure TUtfWideIncDecoder.SetStateFlags(Flags: Int64);
begin
  if not FDetectInit then
    Exit;
  FDetect := (Flags <> 0) and (Flags <> 1);
  if FDetect then
    { not determined yet }
    Exit;
  FByteOrder := {$IFDEF ENDIAN_BIG}1{$ELSE}-1{$ENDIF};
  if Flags = 1 then
    FByteOrder := -FByteOrder;
end;

constructor TUtf8SigIncDecoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FFirst := True;
  FPending := nil;
end;

function TUtf8SigIncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  Consumed, I: Integer;
  IsPrefix: Boolean;
begin
  Data := JoinPending(FPending, B);
  Result := '';
  Consumed := 0;
  if FFirst then
  begin
    { the mark may still be incomplete }
    if Length(Data) < 3 then
    begin
      IsPrefix := True;
      for I := 0 to High(Data) do
        if Data[I] <> BomUtf8[I] then
          IsPrefix := False;
      if IsPrefix then
      begin
        { not enough data to decide if this really is a BOM }
        FPending := Data;
        Exit;
      end;
      FFirst := False;
    end
    else
    begin
      FFirst := False;
      if (Data[0] = $EF) and (Data[1] = $BB) and (Data[2] = $BF) then
      begin
        Result := DecodeUtf8All(TailFrom(Data, 3), 'utf-8',
          CheckErrors(FErrors), Final, Consumed);
        { count the mark as well }
        FPending := TailFrom(Data, Consumed + 3);
        Exit;
      end;
    end;
  end;
  Result := DecodeUtf8All(Data, 'utf-8', CheckErrors(FErrors), Final,
    Consumed);
  FPending := TailFrom(Data, Consumed);
end;

procedure TUtf8SigIncDecoder.Reset;
begin
  FPending := nil;
  FFirst := True;
end;

function TUtf8SigIncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtf8SigIncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

function TUtf8SigIncDecoder.GetStateFlags: Int64;
begin
  Result := Ord(FFirst);
end;

procedure TUtf8SigIncDecoder.SetStateFlags(Flags: Int64);
begin
  FFirst := Flags <> 0;
end;

constructor TBomIncEncoder.Create(AWidth: Integer;
  const AErrors: string);
begin
  inherited Create;
  FWidth := AWidth;
  FErrors := AErrors;
  FFirst := True;
end;

function TBomIncEncoder.Encode(const S: string;
  Final: Boolean): TByteArray;
begin
  { 1 stands for UTF-8 with a mark }
  if FWidth = 1 then
  begin
    Result := EncodeUtf8All(S, 'utf-8', CheckErrors(FErrors));
    if FFirst then
      Result := JoinPending(BomUtf8, Result);
  end
  else if FFirst then
    { 0 writes the mark, -1 does not }
    Result := EncodeUtf16or32(S, CheckErrors(FErrors), 0, FWidth)
  else
    Result := EncodeUtf16or32(S, CheckErrors(FErrors), -1, FWidth);
  FFirst := False;
end;

procedure TBomIncEncoder.Reset;
begin
  FFirst := True;
end;

function TBomIncEncoder.GetStateFlags: Int64;
begin
  if not FFirst then
    { the numbers that the encoders in Python give }
    Result := 0
  else if FWidth = 1 then
    Result := 1
  else
    Result := 2;
end;

procedure TBomIncEncoder.SetStateFlags(Flags: Int64);
begin
  FFirst := Flags <> 0;
end;

function IsHexDigit2(B: Byte): Boolean; forward;
function HexValByte(B: Byte): Integer; forward;

{ ---- escape codecs ---- }

{ the unicodedata name lookup behind the \N escape (ucnhash getcode without
  named sequences); names come from the shared ReTables subset }
function LookupCharName(const Name: string): Integer;
var
  I, EqPos: Integer;
  U: string;
begin
  { all names, when the program has the unit UnicodeDataX }
  if PyTypes.CharLookupHook <> nil then
    Exit(PyTypes.CharLookupHook(Name));
  Result := -1;
  U := UpperCase(Name);
  for I := 0 to High(RE_UNICODE_NAMES) do
  begin
    { each entry is NAME=number }
    EqPos := Pos('=', RE_UNICODE_NAMES[I]);
    if (EqPos - 1 = Length(U)) and
        (Copy(RE_UNICODE_NAMES[I], 1, EqPos - 1) = U) then
      Exit(StrToIntDef(Copy(RE_UNICODE_NAMES[I], EqPos + 1,
        Length(RE_UNICODE_NAMES[I])), -1));
  end;
end;

function HexDigitValue(B: Byte): Integer;
begin
  if (B >= 48) and (B <= 57) then
    Result := B - 48
  else if (B >= 97) and (B <= 102) then
    Result := B - 87
  else if (B >= 65) and (B <= 70) then
    Result := B - 55
  else
    Result := -1;
end;

{ _PyUnicode_DecodeUnicodeEscapeInternal2. Not Final stops before an
  incomplete escape and reports it in Consumed. }
function UnicodeEscapeDecodeStateful(const Data: TByteArray;
  const Errors: string; Final: Boolean; out Consumed: Integer): string;
var
  S, E, StartPos, Count, D, NameStart: Integer;
  C: Byte;
  Ch: Int64;
  Msg, Name: string;
  Incomplete: Boolean;
begin
  Result := '';
  Consumed := Length(Data);
  S := 0;
  E := Length(Data);
  while S < E do
  begin
    C := Data[S];
    Inc(S);
    { anything but a backslash stands for itself, read as Latin-1 }
    if C <> 92 then
    begin
      Result := Result + Utf8OfCp(C);
      Continue;
    end;
    { errors are reported from the backslash on }
    StartPos := S - 1;
    Incomplete := False;
    if S >= E then
    begin
      Msg := '\ at end of string';
      Incomplete := True;
    end
    else
    begin
      C := Data[S];
      Inc(S);
      case C of
        { a backslash at the end of a line joins the lines }
        10: Continue;
        92, 39, 34: begin Result := Result + Chr(C); Continue; end;
        98: begin Result := Result + #8; Continue; end;
        102: begin Result := Result + #12; Continue; end;
        116: begin Result := Result + #9; Continue; end;
        110: begin Result := Result + #10; Continue; end;
        114: begin Result := Result + #13; Continue; end;
        118: begin Result := Result + #11; Continue; end;
        97: begin Result := Result + #7; Continue; end;
        { up to three octal digits }
        48..55:
        begin
          Ch := C - 48;
          if (S < E) and (Data[S] >= 48) and (Data[S] <= 55) then
          begin
            Ch := (Ch shl 3) + Data[S] - 48;
            Inc(S);
            if (S < E) and (Data[S] >= 48) and (Data[S] <= 55) then
            begin
              Ch := (Ch shl 3) + Data[S] - 48;
              Inc(S);
            end;
          end;
          Result := Result + Utf8OfCp(Integer(Ch));
          Continue;
        end;
        120, 117, 85:
        begin
          case C of
            120:
            begin
              Count := 2;
              Msg := 'truncated \xXX escape';
            end;
            117:
            begin
              Count := 4;
              Msg := 'truncated \uXXXX escape';
            end;
          else
            Count := 8;
            Msg := 'truncated \UXXXXXXXX escape';
          end;
          Ch := 0;
          { the number of hexadecimal digits is fixed }
          while Count > 0 do
          begin
            if S >= E then
            begin
              Incomplete := True;
              Break;
            end;
            D := HexDigitValue(Data[S]);
            { not a digit: the escape is cut short }
            if D < 0 then
              Break;
            Ch := (Ch shl 4) + D;
            Inc(S);
            Dec(Count);
          end;
          { all digits are there, but the number is too large }
          if (Count = 0) and (Ch > $10FFFF) then
            Msg := 'illegal Unicode character'
          else if Count = 0 then
          begin
            Result := Result + Utf8OfCp(Integer(Ch));
            Continue;
          end;
        end;
        78:
        begin
          Msg := 'malformed \N character escape';
          if S >= E then
            Incomplete := True
          else if Data[S] = Ord('{') then
          begin
            Inc(S);
            NameStart := S;
            { up to the closing brace }
            while (S < E) and (Data[S] <> Ord('}')) do
              Inc(S);
            if S >= E then
              Incomplete := True
            { an empty name is malformed }
            else if S > NameStart then
            begin
              SetLength(Name, S - NameStart);
              Move(Data[NameStart], Name[1], S - NameStart);
              Inc(S);
              Ch := LookupCharName(Name);
              if Ch >= 0 then
              begin
                Result := Result + Utf8OfCp(Integer(Ch));
                Continue;
              end;
              Msg := 'unknown Unicode character name';
            end;
          end;
        end;
      else
        { an unknown escape stays as it is, with the backslash }
        Result := Result + '\' + Utf8OfCp(C);
        Continue;
      end;
    end;
    { the rest may come with the next call }
    if Incomplete and not Final then
    begin
      Consumed := StartPos;
      Exit;
    end;
    S := ApplyDecodeError('unicodeescape', Data, Errors, StartPos, S, Msg,
      Result);
  end;
end;

function EscapeDecodeToText(const Data: TByteArray;
  const Errors: string): string;
var
  Consumed: Integer;
begin
  Result := UnicodeEscapeDecodeStateful(Data, Errors, True, Consumed);
end;

{ _PyUnicode_DecodeRawUnicodeEscapeStateful }
function RawUnicodeEscapeDecodeStateful(const Data: TByteArray;
  const Errors: string; Final: Boolean; out Consumed: Integer): string;
var
  S, E, StartPos, Count, D: Integer;
  C: Byte;
  Ch: Int64;
  Msg: string;
begin
  Result := '';
  Consumed := Length(Data);
  S := 0;
  E := Length(Data);
  while S < E do
  begin
    C := Data[S];
    Inc(S);
    { a backslash at the very end stands for itself }
    if (C <> 92) or ((S >= E) and Final) then
    begin
      Result := Result + Utf8OfCp(C);
      Continue;
    end;
    StartPos := S - 1;
    { more data may follow }
    if S >= E then
    begin
      Consumed := StartPos;
      Exit;
    end;
    C := Data[S];
    Inc(S);
    if C = Ord('u') then
    begin
      Count := 4;
      Msg := 'truncated \uXXXX escape';
    end
    else if C = Ord('U') then
    begin
      Count := 8;
      Msg := 'truncated \UXXXXXXXX escape';
    end
    else
    begin
      { only u and U are escapes here }
      Result := Result + '\' + Utf8OfCp(C);
      Continue;
    end;
    Ch := 0;
    while Count > 0 do
    begin
      if S >= E then
      begin
        { the digits may come with the next call }
        if not Final then
        begin
          Consumed := StartPos;
          Exit;
        end;
        Break;
      end;
      D := HexDigitValue(Data[S]);
      if D < 0 then
        Break;
      Ch := (Ch shl 4) + D;
      Inc(S);
      Dec(Count);
    end;
    if Count = 0 then
    begin
      if Ch <= $10FFFF then
      begin
        Result := Result + Utf8OfCp(Integer(Ch));
        Continue;
      end;
      Msg := '\Uxxxxxxxx out of range';
    end;
    S := ApplyDecodeError('rawunicodeescape', Data, Errors, StartPos, S,
      Msg, Result);
  end;
end;

type
  { BufferedIncrementalDecoder over the stateful escape decoders }
  TEscapeIncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
    FRaw: Boolean;
  public
    constructor Create(ARaw: Boolean; const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TEscapeIncDecoder.Create(ARaw: Boolean; const AErrors: string);
begin
  inherited Create;
  FRaw := ARaw;
  FErrors := AErrors;
  FPending := nil;
end;

function TEscapeIncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  Consumed: Integer;
begin
  Data := JoinPending(FPending, B);
  if FRaw then
    Result := RawUnicodeEscapeDecodeStateful(Data, CheckErrors(FErrors),
      Final, Consumed)
  else
    Result := UnicodeEscapeDecodeStateful(Data, CheckErrors(FErrors),
      Final, Consumed);
  FPending := TailFrom(Data, Consumed);
end;

procedure TEscapeIncDecoder.Reset;
begin
  FPending := nil;
end;

function TEscapeIncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TEscapeIncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

function IsHexDigit2(B: Byte): Boolean;
begin
  Result := ((B >= 48) and (B <= 57)) or
    ((B >= 65) and (B <= 70)) or
    ((B >= 97) and (B <= 102));
end;

function HexValByte(B: Byte): Integer;
begin
  { the caller has checked that it is a digit }
  if B <= 57 then
    Result := B - 48
  else if B <= 70 then
    Result := B - 55
  else
    Result := B - 87;
end;

type
  TUnicodeEscapeCodec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

  TRawUnicodeEscapeCodec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

function TUnicodeEscapeCodec.Name: string;
begin
  Result := 'unicode_escape';
end;

function TUnicodeEscapeCodec.DecodeBytes(
  const B: TByteArray; const Errors: string): string;
begin
  Result := EscapeDecodeToText(B, CheckErrors(Errors));
end;

function TUnicodeEscapeCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, Cp: Integer;
  Esc: string;
begin
  { PyUnicode_AsUnicodeEscapeString: no character can fail, so the
    error handler is never consulted }
  Result := nil;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    { printable ASCII }
    if (Cp >= 32) and (Cp < 127) then
    begin
      if Cp = 92 then
        Esc := '\\'
      else
        Esc := Chr(Cp);
    end
    else if Cp = 9 then
      Esc := '\t'
    else if Cp = 10 then
      Esc := '\n'
    else if Cp = 13 then
      Esc := '\r'
    else
      Esc := BackslashEscapeCp(Cp);
    AppendTextBytes(Result, Esc);
  end;
end;

function TRawUnicodeEscapeCodec.Name: string;
begin
  Result := 'raw-unicode-escape';
end;

function TRawUnicodeEscapeCodec.DecodeBytes(
  const B: TByteArray; const Errors: string): string;
var
  Consumed: Integer;
begin
  Result := RawUnicodeEscapeDecodeStateful(B, CheckErrors(Errors), True,
    Consumed);
end;

function TRawUnicodeEscapeCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, Cp: Integer;
  Esc: string;
begin
  CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    { these go out as single bytes, even control characters }
    if Cp < 256 then
      Esc := Chr(Cp)
    else
      Esc := BackslashEscapeCp(Cp);
    AppendTextBytes(Result, Esc);
  end;
end;

{ ---- rot13 ---- }

type
  TRot13Codec = class(TTextTransformCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function Transform(const S: string): string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

function Rot13Char(C: Char): Char;
begin
  { thirteen letters further, going round at the end }
  if (C >= 'a') and (C <= 'z') then
    Result := Chr(Ord('a') + (Ord(C) - Ord('a') + 13) mod 26)
  else if (C >= 'A') and (C <= 'Z') then
    Result := Chr(Ord('A') + (Ord(C) - Ord('A') + 13) mod 26)
  else
    Result := C;
end;

function Rot13Text(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    Result[I] := Rot13Char(Result[I]);
end;

function TRot13Codec.Name: string;
begin
  Result := 'rot-13';
end;

function TRot13Codec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := 'rot13';
end;

function TRot13Codec.Transform(const S: string): string;
begin
  { str.translate with the rot13 map, as encodings/rot_13.py does }
  Result := Rot13Text(S);
end;

function TRot13Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  { the text codec interface of the same codec: the bytes of the
    transformed text; translate never fails, so Errors is unused }
  Result := TextToBytes(Rot13Text(S));
end;

function TRot13Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
begin
  { str.translate wants a str, as CPython's rot_13 decode raises it }
  Result := '';
  raise ECodecsTypeError.Create('descriptor ''translate'' for ''str'' ' +
    'objects doesn''t apply to a ''bytes'' object');
end;

{ ---- UTF-7 ---- }

type
  TUtf7Codec = class(TTextCodec)
  public
    function Name: string; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

const
  B64Chars: string =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

  { utf7_category: 0 set D, 1 set O, 2 whitespace, 3 special }
  Utf7Category: array[0..127] of Byte = (
    3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 3, 3, 2, 3, 3,
    3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
    2, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 3, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0,
    1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 3, 1, 1, 1,
    1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 3, 3);

function B64Val(C: Char): Integer;
var
  P: Integer;
begin
  { 0 to 63, or -1 when it is none of them }
  P := Pos(C, B64Chars);
  Result := P - 1;
end;

function Utf7IsBase64(C: Integer): Boolean;
begin
  Result := ((C >= Ord('A')) and (C <= Ord('Z'))) or
    ((C >= Ord('a')) and (C <= Ord('z'))) or
    ((C >= Ord('0')) and (C <= Ord('9'))) or
    (C = Ord('+')) or (C = Ord('/'));
end;

{ ENCODE_DIRECT with set O and whitespace direct, as the codec uses it }
function Utf7EncodeDirect(C: Integer): Boolean;
begin
  { the zero character is encoded, although it is harmless }
  Result := (C < 128) and (C > 0) and (Utf7Category[C] <> 3);
end;

{ _PyUnicode_EncodeUTF7(str, 0, 0, errors): every code point,
  lone surrogates included, is encodable, so errors is never used }
function Utf7Encode(const S: string): TByteArray;
var
  Cps: TIntArray;
  I, Ch, Bits: Integer;
  Buf: QWord;
  InShift: Boolean;

  procedure Put(X: Integer);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Byte(X);
  end;

  procedure PutBits(Unit16: Integer);
  begin
    { collect 16 bits and hand them out six at a time }
    Inc(Bits, 16);
    Buf := (Buf shl 16) or QWord(Unit16);
    while Bits >= 6 do
    begin
      Put(Ord(B64Chars[((Buf shr (Bits - 6)) and $3F) + 1]));
      Dec(Bits, 6);
    end;
    { keep only the bits that are not written yet }
    Buf := Buf and ((QWord(1) shl Bits) - 1);
  end;

begin
  Result := nil;
  Cps := CodepointsOf(S);
  InShift := False;
  Bits := 0;
  Buf := 0;
  for I := 0 to High(Cps) do
  begin
    Ch := Cps[I];
    if InShift then
    begin
      { this one can be written as it is, so leave the section }
      if Utf7EncodeDirect(Ch) then
      begin
        if Bits > 0 then
        begin
          { fill the last digit with zeros }
          Put(Ord(B64Chars[((Buf shl (6 - Bits)) and $3F) + 1]));
          Buf := 0;
          Bits := 0;
        end;
        InShift := False;
        { the minus is needed only when the next one could be a digit }
        if Utf7IsBase64(Ch) or (Ch = Ord('-')) then
          Put(Ord('-'));
        Put(Ch);
        Continue;
      end;
    end
    else if Ch = Ord('+') then
    { a plus sign has an escape of its own }
    begin
      Put(Ord('+'));
      Put(Ord('-'));
      Continue;
    end
    else if Utf7EncodeDirect(Ch) then
    begin
      Put(Ch);
      Continue;
    end
    else
    begin
      { begin a section of base 64 }
      Put(Ord('+'));
      InShift := True;
    end;
    { a pair of surrogates }
    if Ch >= $10000 then
    begin
      PutBits($D800 or ((Ch - $10000) shr 10));
      Ch := $DC00 or ((Ch - $10000) and $3FF);
    end;
    PutBits(Ch);
  end;
  { the rest of the last section }
  if Bits > 0 then
    Put(Ord(B64Chars[((Buf shl (6 - Bits)) and $3F) + 1]));
  if InShift then
    Put(Ord('-'));
end;

{ PyUnicode_DecodeUTF7Stateful. Not Final backs off an open shift
  sequence (output and input) to its '+'. }
function Utf7DecodeStateful(const Data: TByteArray; const Errors: string;
  Final: Boolean; out Consumed: Integer): string;
var
  S, E, StartPos, Bits, ShiftOutStart, Ch, OutCh, Surrogate: Integer;
  Buf: QWord;
  InShift, IsErr: Boolean;
  Msg: string;
begin
  Result := '';
  Consumed := 0;
  E := Length(Data);
  if E = 0 then
    Exit;
  S := 0;
  StartPos := 0;
  InShift := False;
  Bits := 0;
  Buf := 0;
  Surrogate := 0;
  ShiftOutStart := 0;
  repeat
    while S < E do
    begin
      Ch := Data[S];
      IsErr := False;
      if InShift then
      begin
        if Utf7IsBase64(Ch) then
        begin
          Buf := (Buf shl 6) or QWord(B64Val(Chr(Ch)));
          Inc(Bits, 6);
          Inc(S);
          { enough bits for one unit }
          if Bits >= 16 then
          begin
            OutCh := Integer(Buf shr (Bits - 16));
            Dec(Bits, 16);
            Buf := Buf and ((QWord(1) shl Bits) - 1);
            if Surrogate <> 0 then
            begin
              { the second half of a pair }
              if (OutCh >= $DC00) and (OutCh <= $DFFF) then
              begin
                Result := Result + Utf8OfCp($10000 +
                  ((Surrogate - $D800) shl 10) + (OutCh - $DC00));
                Surrogate := 0;
                Continue;
              end;
              { the first half stands alone }
              Result := Result + Utf8OfCp(Surrogate);
              Surrogate := 0;
            end;
            { keep the first half until the next unit is there }
            if (OutCh >= $D800) and (OutCh <= $DBFF) then
              Surrogate := OutCh
            else
              Result := Result + Utf8OfCp(OutCh);
          end;
        end
        else
        begin
          { leaving a base-64 section }
          InShift := False;
          { more than half a digit is left over }
          if (Bits >= 6) then
          begin
            Inc(S);
            Msg := 'partial character in shift sequence';
            IsErr := True;
          end
          { the filling must be zero }
          else if (Bits > 0) and (Buf <> 0) then
          begin
            Inc(S);
            Msg := 'non-zero padding bits in shift sequence';
            IsErr := True;
          end
          else
          begin
            { a first half at the end of the section }
            if (Surrogate <> 0) and (Ch <= 127) and (Ch <> Ord('+')) then
              Result := Result + Utf8OfCp(Surrogate);
            Surrogate := 0;
            { the minus only closes the section }
            if Ch = Ord('-') then
              Inc(S);
          end;
        end;
      end
      else if Ch = Ord('+') then
      begin
        StartPos := S;
        Inc(S);
        if (S < E) and (Data[S] = Ord('-')) then
        begin
          Inc(S);
          Result := Result + '+';
        end
        { a plus must be followed by a digit or a minus }
        else if (S < E) and not Utf7IsBase64(Data[S]) then
        begin
          Inc(S);
          Msg := 'ill-formed sequence';
          IsErr := True;
        end
        else
        begin
          InShift := True;
          Surrogate := 0;
          { so that the output can go back to this place }
          ShiftOutStart := Length(Result);
          Bits := 0;
          Buf := 0;
        end;
      end
      else if Ch <= 127 then
      begin
        Inc(S);
        Result := Result + Chr(Ch);
      end
      else
      begin
        StartPos := S;
        Inc(S);
        Msg := 'unexpected special character';
        IsErr := True;
      end;
      if IsErr then
        S := ApplyDecodeError('utf7', Data, Errors, StartPos, S, Msg,
          Result);
    end;
    { the data ends inside a section }
    if InShift and Final then
    begin
      InShift := False;
      if (Surrogate <> 0) or (Bits >= 6) or ((Bits > 0) and (Buf <> 0)) then
      begin
        S := ApplyDecodeError('utf7', Data, Errors, StartPos, E,
          'unterminated shift sequence', Result);
        { the handler may have gone back }
        if S < E then
          Continue;
      end;
    end;
    Break;
  until False;
  if not Final then
  begin
    if InShift then
    begin
      { the whole section is read again with the next data }
      Consumed := StartPos;
      SetLength(Result, ShiftOutStart);
    end
    else
      Consumed := S;
  end
  else
    Consumed := S;
end;

function TUtf7Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  CheckErrors(Errors);
  Result := Utf7Encode(S);
end;

function TUtf7Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Consumed: Integer;
begin
  Result := Utf7DecodeStateful(B, CheckErrors(Errors), True, Consumed);
end;

type
  { encodings.utf_7.IncrementalDecoder (BufferedIncrementalDecoder) }
  TUtf7IncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
  public
    constructor Create(const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TUtf7IncDecoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FPending := nil;
end;

function TUtf7IncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  Consumed: Integer;
begin
  Data := JoinPending(FPending, B);
  Result := Utf7DecodeStateful(Data, CheckErrors(FErrors), Final,
    Consumed);
  FPending := TailFrom(Data, Consumed);
end;

procedure TUtf7IncDecoder.Reset;
begin
  FPending := nil;
end;

function TUtf7IncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtf7IncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

function TUtf7Codec.Name: string;
begin
  Result := 'utf-7';
end;

{ ---- bytes-to-bytes codecs ---- }

type
  TBase64Codec = class(TBytesCodec)
  public
    function Name: string; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

  THexCodec = class(TBytesCodec)
  public
    function Name: string; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

  TZlibCodec = class(TBytesCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

function TBase64Codec.Name: string;
begin
  Result := 'base64';
end;

function B64EncodeBytes(const B: TByteArray): TByteArray;
var
  I, N, Col: Integer;
  V: Integer;
begin
  Result := nil;
  Col := 0;
  I := 0;
  while I < Length(B) do
  begin
    { bytes that are left }
    N := Length(B) - I;
    if N >= 3 then
      V := (B[I] shl 16) or (B[I + 1] shl 8) or B[I + 2]
    else if N = 2 then
      V := (B[I] shl 16) or (B[I + 1] shl 8)
    else
      V := B[I] shl 16;
    SetLength(Result, Length(Result) + 4);
    Result[Length(Result) - 4] :=
      Byte(B64Chars[((V shr 18) and 63) + 1]);
    Result[Length(Result) - 3] :=
      Byte(B64Chars[((V shr 12) and 63) + 1]);
    { a missing byte gives an equals sign instead }
    if N >= 2 then
      Result[Length(Result) - 2] :=
        Byte(B64Chars[((V shr 6) and 63) + 1])
    else
      Result[Length(Result) - 2] := Ord('=');
    if N >= 3 then
      Result[Length(Result) - 1] :=
        Byte(B64Chars[(V and 63) + 1])
    else
      Result[Length(Result) - 1] := Ord('=');
    Inc(I, 3);
    Inc(Col, 4);
    { a line end after each 76 characters }
    if (Col >= 76) and (I < Length(B)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 10;
      Col := 0;
    end;
  end;
  { and one at the end }
  if Length(B) > 0 then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := 10;
  end;
end;

function TBase64Codec.EncodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := B64EncodeBytes(B);
end;

function TBase64Codec.DecodeBytes(
  const B: TByteArray): TByteArray;
{ binascii.a2b_base64 in its default (non-strict) mode }
var
  I, V, QuadPos, Pads, LeftChar: Integer;

  procedure Put(X: Integer);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Byte(X);
  end;

begin
  Result := nil;
  QuadPos := 0;
  LeftChar := 0;
  Pads := 0;
  for I := 0 to High(B) do
  begin
    if B[I] = Ord('=') then
    begin
      { an equals sign counts only after two digits }
      if QuadPos >= 2 then
      begin
        Inc(Pads);
        { the group is full, so the data ends here }
        if QuadPos + Pads >= 4 then
          Exit;
      end;
      Continue;
    end;
    V := B64Val(Chr(B[I]));
    { everything that is no digit is skipped }
    if V < 0 then
      Continue;
    Pads := 0;
    { four digits make three bytes }
    case QuadPos of
      0:
      begin
        QuadPos := 1;
        LeftChar := V;
      end;
      1:
      begin
        QuadPos := 2;
        Put((LeftChar shl 2) or (V shr 4));
        { the bits that belong to the next byte }
        LeftChar := V and $0F;
      end;
      2:
      begin
        QuadPos := 3;
        Put((LeftChar shl 4) or (V shr 2));
        LeftChar := V and $03;
      end;
    else
      QuadPos := 0;
      Put((LeftChar shl 6) or V);
      LeftChar := 0;
    end;
  end;
  { one single digit cannot make a byte }
  if QuadPos = 1 then
    raise ECodecsBinAsciiError.Create(Format(
      'Invalid base64-encoded string: number of data characters (%d) ' +
      'cannot be 1 more than a multiple of 4',
      [Length(Result) div 3 * 4 + 1]));
  if QuadPos <> 0 then
    raise ECodecsBinAsciiError.Create('Incorrect padding');
end;


function THexCodec.Name: string;
begin
  Result := 'hex';
end;

function THexCodec.EncodeBytes(
  const B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(B) * 2);
  for I := 0 to High(B) do
  begin
    Result[I * 2] := Byte(LowerHex2(B[I])[1]);
    Result[I * 2 + 1] := Byte(LowerHex2(B[I])[2]);
  end;
end;

function THexCodec.DecodeBytes(
  const B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  if (Length(B) mod 2) <> 0 then
    raise ECodecsBinAsciiError.Create('Odd-length string');
  SetLength(Result, Length(B) div 2);
  for I := 0 to High(Result) do
  begin
    if (not IsHexDigit2(B[I * 2])) or
      (not IsHexDigit2(B[I * 2 + 1])) then
      raise ECodecsBinAsciiError.Create(
        'Non-hexadecimal digit found');
    Result[I] := Byte(HexValByte(B[I * 2]) * 16 +
      HexValByte(B[I * 2 + 1]));
  end;
end;


function TZlibCodec.Name: string;
begin
  Result := 'zlib';
end;

function TZlibCodec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := 'deflate';
end;

function ZlibDeflateAll(const Data: TByteArray): TByteArray;
var
  { the fields of the C library }
  Strm: ZlibCore.TZStream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  { 15 is the usual window, with the header of zlib }
  Ret := ZlibCore.DeflateInit2(Strm, Z_DEFAULT_COMPRESSION, Z_DEFLATED,
    15, 8, Z_DEFAULT_STRATEGY);
  if Ret <> 0 then
    raise ECodecsError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    { all input is there from the start, so ask for the end at once }
    repeat
      Strm.next_out := @OutChunk[0];
      Strm.avail_out := SizeOf(OutChunk);
      Ret := ZlibCore.Deflate(Strm, Z_FINISH);
      { what the library has put into the buffer }
      Produced := SizeOf(OutChunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(OutChunk[0], Result[Length(Result) - Produced],
          Produced);
      end;
    until Ret = Z_STREAM_END;
    if Ret <> Z_STREAM_END then
      raise ECodecsError.Create(Format(
        'deflate failed (%d)', [Ret]));
  finally
    ZlibCore.DeflateEnd(Strm);
  end;
end;

function ZlibInflateAll(const Data: TByteArray): TByteArray;
var
  Strm: ZlibCore.TZStream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
  Msg: string;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := ZlibCore.InflateInit2(Strm, 15);
  if Ret <> 0 then
    raise ECodecsError.Create(Format(
      'inflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    repeat
      Strm.next_out := @OutChunk[0];
      Strm.avail_out := SizeOf(OutChunk);
      Ret := ZlibCore.Inflate(Strm, Z_NO_FLUSH);
      Produced := SizeOf(OutChunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(OutChunk[0], Result[Length(Result) - Produced],
          Produced);
      end;
      { what comes after the end is ignored }
      if Ret = Z_STREAM_END then
        Break;
      if Ret <> Z_OK then
      begin
        Msg := '';
        if Strm.msg <> nil then
          Msg := StrPas(PChar(Strm.msg))
        { Z_BUF_ERROR: no more input, but the end was not reached }
        else if Ret = -5 then
          Msg := 'incomplete or truncated stream'
        else
          Msg := StrPas(ZlibCore.ZError(Ret));
        raise ECodecsError.Create(Format(
          'Error %d while decompressing data: %s',
          [Ret, Msg]));
      end;
    until False;
  finally
    ZlibCore.InflateEnd(Strm);
  end;
end;

function TZlibCodec.EncodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := ZlibDeflateAll(B);
end;

function TZlibCodec.DecodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := ZlibInflateAll(B);
end;

function StrBytesOf(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;


{ ---- quopri / bz2 / uu bytes codecs ---- }

{ binascii.b2a_qp(data, quotetabs=True), as quopri.encode calls it:
  istext on, header off, MAXLINESIZE 76; the line-end style of the
  first newline is used for every line end written }
function QpEncode(const B: TByteArray): TByteArray;
const
  MaxLineSize = 76;
  Hex: string = '0123456789ABCDEF';
var
  InP, LineLen, Len: Integer;
  Crlf: Boolean;
  Ch: Byte;

  procedure Put(X: Byte);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := X;
  end;

  procedure PutHex(X: Byte);
  begin
    Put(Ord(Hex[(X shr 4) + 1]));
    Put(Ord(Hex[(X and 15) + 1]));
  end;

  procedure SoftBreak;
  begin
    Put(Ord('='));
    if Crlf then
      Put(13);
    Put(10);
    LineLen := 0;
  end;

begin
  Result := nil;
  Len := Length(B);
  { the first line end decides which kind is written }
  Crlf := False;
  for InP := 0 to Len - 1 do
    if B[InP] = 10 then
    begin
      Crlf := (InP > 0) and (B[InP - 1] = 13);
      Break;
    end;
  InP := 0;
  LineLen := 0;
  while InP < Len do
  begin
    Ch := B[InP];
    { these have to be escaped }
    if (Ch > 126) or (Ch = Ord('=')) or
        { a single full stop on a line would end a mail }
        ((Ch = Ord('.')) and (LineLen = 0) and
         ((InP + 1 = Len) or (B[InP + 1] = 10) or (B[InP + 1] = 13) or
          (B[InP + 1] = 0))) or
        { a blank at the very end would get lost }
        (((Ch = 9) or (Ch = 32)) and (InP + 1 = Len)) or
        ((Ch < 33) and (Ch <> 13) and (Ch <> 10)) then
    begin
      { the escape must not be split by a line end }
      if LineLen + 3 >= MaxLineSize then
        SoftBreak;
      Put(Ord('='));
      PutHex(Ch);
      Inc(InP);
      Inc(LineLen, 3);
    end
    else if (Ch = 10) or ((InP + 1 < Len) and (Ch = 13) and
        (B[InP + 1] = 10)) then
    begin
      LineLen := 0;
      { protect against whitespace on end of line }
      if (Length(Result) > 0) and ((Result[High(Result)] = 32) or
          (Result[High(Result)] = 9)) then
      begin
        Ch := Result[High(Result)];
        Result[High(Result)] := Ord('=');
        PutHex(Ch);
      end;
      if Crlf then
        Put(13);
      Put(10);
      { both characters were read }
      if B[InP] = 13 then
        Inc(InP, 2)
      else
        Inc(InP);
    end
    else
    begin
      { leave room for the equals sign of a soft line end }
      if (InP + 1 <> Len) and (B[InP + 1] <> 10) and
          (LineLen + 1 >= MaxLineSize) then
        SoftBreak;
      Inc(LineLen);
      Put(Ch);
      Inc(InP);
    end;
  end;
end;

function QpDecode(const B: TByteArray): TByteArray;
var
  I, N, Start, PhysEnd, K: Integer;
  Line: TByteArray;
  Partial, SoftBreak: Boolean;
begin
  Result := nil;
  Start := 0;
  I := 0;
  while I <= High(B) do
  begin
    PhysEnd := I;
    { one line after the other }
    while (PhysEnd <= High(B)) and (B[PhysEnd] <> 10) do
      Inc(PhysEnd);
    { the last line has no line end }
    Partial := PhysEnd > High(B);
    N := PhysEnd;
    if not Partial then
    begin
      { strip one trailing CR (for soft-break detection
        and CRLF passthrough the CR is kept unless it
        follows a soft-break '=') }
      if (N > Start) and (B[N - 1] = 13) then
        Dec(N);
    end;
    SetLength(Line, N - Start);
    if N > Start then
      Move(B[Start], Line[0], N - Start);
    K := 0;
    SoftBreak := False;
    while K < Length(Line) do
    begin
      if Line[K] <> 61 then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Line[K];
        Inc(K);
      end
      { at the end of the line it joins this line with the next one }
      else if (K + 1 = Length(Line)) then
      begin
        if Partial and (PhysEnd > High(B)) then
        begin
          { trailing '=' at EOF: CPython drops it }
          SoftBreak := True;
          Break;
        end;
        if not Partial then
        begin
          SoftBreak := True;
          Break;
        end;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := 61;
        Inc(K);
      end
      { two equals signs give one }
      else if (K + 1 < Length(Line)) and
        (Line[K + 1] = 61) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := 61;
        Inc(K, 2);
      end
      else if (K + 2 < Length(Line)) and
        (IsHexDigit2(Line[K + 1])) and
        (IsHexDigit2(Line[K + 2])) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Byte(
          HexValByte(Line[K + 1]) * 16 +
          HexValByte(Line[K + 2]));
        Inc(K, 3);
      end
      { no escape, so the sign stands for itself }
      else
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := 61;
        Inc(K);
      end;
    end;
    if (not Partial) and (not SoftBreak) then
    begin
      { re-emit CR stripped above when the line did not end
        in a soft break }
      if (PhysEnd > Start) and (B[PhysEnd - 1] = 13) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := 13;
      end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 10;
    end;
    I := PhysEnd + 1;
    Start := I;
  end;
end;

function UuEncodeLine(const B: TByteArray;
  Start, Count: Integer): string;
var
  G, NGroups, Chars, B0, B1, B2, J: Integer;
  Full: string;
begin
  { three bytes give four characters }
  NGroups := (Count + 2) div 3;
  Chars := NGroups * 4;
  { the line starts with its number of bytes }
  Full := Chr(Count + 32);
  for G := 0 to NGroups - 1 do
  begin
    B0 := 0;
    B1 := 0;
    B2 := 0;
    J := Start + G * 3;
    if J <= High(B) then
      B0 := B[J];
    if J + 1 <= High(B) then
      B1 := B[J + 1];
    if J + 2 <= High(B) then
      B2 := B[J + 2];
    { six bits for each character, from the blank on }
    Full := Full + Chr((B0 shr 2) + 32);
    Full := Full + Chr((((B0 and 3) shl 4) or
      (B1 shr 4)) + 32);
    Full := Full + Chr((((B1 and 15) shl 2) or
      (B2 shr 6)) + 32);
    Full := Full + Chr((B2 and 63) + 32);
  end;
  Result := Copy(Full, 1, Chars + 1);
end;

function UuEncodeBytes(const B: TByteArray): TByteArray;
var
  I, N: Integer;
  Header: string;
begin
  Result := nil;
  Header := 'begin 666 <data>' + #10;
  AppendTextBytes(Result, Header);
  I := 0;
  while I < Length(B) do
  begin
    N := Length(B) - I;
    { 45 bytes in each line at most }
    if N > 45 then
      N := 45;
    AppendTextBytes(Result, UuEncodeLine(B, I, N) + #10);
    Inc(I, N);
  end;
  { a line with zero bytes, then the last one }
  AppendTextBytes(Result, ' ' + #10 + 'end' + #10);
end;

function A2bUu(const Line: TByteArray): TByteArray;
var
  S: TByteArray;
  I, N, Need, Avail, V0, V1, V2, V3, Got: Integer;
  Ch: Integer;

  function CharVal(Idx: Integer): Integer;
  begin
    if Idx < Length(S) then
      { the character ` stands for zero, as does the blank }
      Result := (Integer(S[Idx]) - 32) and 63
    else
      { blanks at the end of a line are often lost }
      Result := 0;
  end;

begin
  Result := nil;
  S := System.Copy(Line);
  if (Length(S) > 0) and (S[High(S)] = 10) then
    SetLength(S, Length(S) - 1);
  { an empty line counts as a blank, which stands for 45 zeros here }
  if Length(S) = 0 then
  begin
    SetLength(Result, 45);
    for I := 0 to 44 do
      Result[I] := 0;
    Exit;
  end;
  if (S[0] < 32) or (S[0] > 95) then
    raise ECodecsBinAsciiError.Create('Illegal char');
  N := S[0] - 32;
  Need := ((N + 2) div 3) * 4;
  Avail := Length(S) - 1;
  { more characters than the number of bytes needs }
  if Avail > Need then
    raise ECodecsBinAsciiError.Create('Trailing garbage');
  for I := 0 to Avail - 1 do
    if (S[I + 1] < 32) or (S[I + 1] > 95) then
      raise ECodecsBinAsciiError.Create('Illegal char');
  Got := 0;
  I := 1;
  { four characters give three bytes, the last ones perhaps fewer }
  while Got < N do
  begin
    V0 := CharVal(I);
    V1 := CharVal(I + 1);
    V2 := CharVal(I + 2);
    V3 := CharVal(I + 3);
    Ch := (V0 shl 2) or (V1 shr 4);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Byte(Ch);
    Inc(Got);
    if Got < N then
    begin
      Ch := ((V1 and 15) shl 4) or (V2 shr 2);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Ch);
      Inc(Got);
    end;
    if Got < N then
    begin
      Ch := ((V2 and 3) shl 6) or V3;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Ch);
      Inc(Got);
    end;
    Inc(I, 4);
  end;
end;

function UuDecodeBytes(const B: TByteArray): TByteArray;
var
  Lines: array of TByteArray;
  I, J, Start: Integer;
  Line: TByteArray;
  FoundBegin: Boolean;
  Data: TByteArray;
  Nbytes: Integer;
begin
  Result := nil;
  Lines := nil;
  Start := 0;
  { cut into lines and keep the line ends }
  for I := 0 to High(B) do
    if B[I] = 10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      SetLength(Lines[High(Lines)], I - Start + 1);
      Move(B[Start], Lines[High(Lines)][0], I - Start + 1);
      Start := I + 1;
    end;
  { the last line without a line end }
  if Start <= High(B) then
  begin
    SetLength(Lines, Length(Lines) + 1);
    SetLength(Lines[High(Lines)], Length(B) - Start);
    Move(B[Start], Lines[High(Lines)][0], Length(B) - Start);
  end;
  FoundBegin := False;
  I := 0;
  { skip everything before the line that begins with "begin" }
  while I <= High(Lines) do
  begin
    Line := Lines[I];
    if (Length(Line) >= 5) and
      (Line[0] = Ord('b')) and (Line[1] = Ord('e')) and
      (Line[2] = Ord('g')) and (Line[3] = Ord('i')) and
      (Line[4] = Ord('n')) then
    begin
      FoundBegin := True;
      Inc(I);
      Break;
    end;
    Inc(I);
  end;
  if not FoundBegin then
    raise ECodecsValueError.Create(
      'Missing "begin" line in input data');
  while I <= High(Lines) do
  begin
    Line := Lines[I];
    { the end was found }
    if (Length(Line) = 4) and (Line[0] = Ord('e')) and
      (Line[1] = Ord('n')) and (Line[2] = Ord('d')) and
      (Line[3] = 10) then
    begin
      Exit;
    end;
    try
      Data := A2bUu(Line);
    except
      on E: ECodecsBinAsciiError do
      begin
        { some encoders write one character too many; use only what is needed
          }
        if Length(Line) = 0 then
          raise;
        Nbytes := (((Integer(Line[0]) - 32) and 63) * 4 +
          5) div 3;
        if Nbytes > Length(Line) then
          Nbytes := Length(Line);
        Data := A2bUu(System.Copy(Line, 0, Nbytes));
      end;
    end;
    for J := 0 to High(Data) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Data[J];
    end;
    Inc(I);
  end;
  { the line "end" is missing }
  raise ECodecsValueError.Create('Truncated input data');
end;

type
  TQuopriCodec = class(TBytesCodec)
  public
    function Name: string; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

  TUuCodec = class(TBytesCodec)
  public
    function Name: string; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

function TQuopriCodec.Name: string;
begin
  Result := 'quopri';
end;

function TQuopriCodec.EncodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := QpEncode(B);
end;

function TQuopriCodec.DecodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := QpDecode(B);
end;

function TUuCodec.Name: string;
begin
  Result := 'uu';
end;

function TUuCodec.EncodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := UuEncodeBytes(B);
end;

function TUuCodec.DecodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := UuDecodeBytes(B);
end;

{ ---- bz2 (dynamic libbz2) ---- }

type
  TBzCompressInitFunc = function(Strm: Pointer;
    Level, Verbosity, WorkFactor: Integer): Integer; cdecl;
  TBzCompressFunc = function(Strm: Pointer;
    Action: Integer): Integer; cdecl;
  TBzEndFunc = function(Strm: Pointer): Integer; cdecl;
  TBzDecompressInitFunc = function(Strm: Pointer;
    Verbosity, Small: Integer): Integer; cdecl;
  TBzDecompressFunc = function(Strm: Pointer): Integer; cdecl;

var
  BzLibHandle: TLibHandle = 0;
  BzLibTried: Boolean = False;
  BzCompressInitFn: TBzCompressInitFunc;
  BzCompressFn: TBzCompressFunc;
  BzCompressEndFn: TBzEndFunc;
  BzDecompressInitFn: TBzDecompressInitFunc;
  BzDecompressFn: TBzDecompressFunc;
  BzDecompressEndFn: TBzEndFunc;

procedure LoadBz2Lib;
var
  Names: array[0..4] of string;
  I: Integer;
  Found: Boolean;
begin
  { look for the library only once }
  if BzLibTried then
    Exit;
  BzLibTried := True;
  Names[0] := 'libbz2.so.1';
  Names[1] := 'libbz2.so';
  Names[2] := 'libbz2.1.dylib';
  Names[3] := 'libbz2.dylib';
  Names[4] := 'libbz2-1.dll';
  Found := False;
  for I := 0 to 4 do
  begin
    BzLibHandle := LoadLibrary(PChar(Names[I]));
    if BzLibHandle <> 0 then
    begin
      Found := True;
      Break;
    end;
  end;
  if not Found then
    raise ECodecsError.Create(
      'libbz2 shared library not found');
  BzCompressInitFn := TBzCompressInitFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzCompressInit'));
  BzCompressFn := TBzCompressFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzCompress'));
  BzCompressEndFn := TBzEndFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzCompressEnd'));
  BzDecompressInitFn := TBzDecompressInitFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzDecompressInit'));
  BzDecompressFn := TBzDecompressFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzDecompress'));
  BzDecompressEndFn := TBzEndFunc(
    GetProcAddress(BzLibHandle, 'BZ2_bzDecompressEnd'));
  { the two for the end are not checked, as they come with the others }
  if (@BzCompressInitFn = nil) or
    (@BzCompressFn = nil) or
    (@BzDecompressInitFn = nil) or
    (@BzDecompressFn = nil) then
    raise ECodecsError.Create(
      'libbz2 shared library is missing required symbols');
end;

{ the record of the library is filled in by hand, for 64 bit systems }
procedure BzPutPtr(Buf: Pointer; Off: Integer;
  P: Pointer);
begin
  Move(P, PByte(Buf)[Off], SizeOf(Pointer));
end;

procedure BzPutUInt(Buf: Pointer; Off: Integer;
  V: Cardinal);
begin
  Move(V, PByte(Buf)[Off], 4);
end;

function BzGetUInt(Buf: Pointer; Off: Integer): Cardinal;
begin
  Move(PByte(Buf)[Off], Result, 4);
end;

procedure BzRaiseForRet(Ret: Integer);
begin
  { BZ_MEM_ERROR }
  if Ret = -3 then
    raise ECodecsOSError.Create('Not enough memory');
  raise ECodecsOSError.Create('Invalid data stream');
end;

function Bz2CompressAll(const B: TByteArray): TByteArray;
var
  Buf: array[0..255] of Byte;
  Strm: Pointer;
  Ret: Integer;
  Chunk: array[0..16383] of Byte;
  Produced: Integer;
begin
  LoadBz2Lib;
  Result := nil;
  { larger than the record needs }
  FillChar(Buf, SizeOf(Buf), 0);
  Strm := @Buf[0];
  { 9 is the best level, as in Python }
  Ret := BzCompressInitFn(Strm, 9, 0, 0);
  if Ret <> 0 then
    BzRaiseForRet(Ret);
  try
    if Length(B) > 0 then
    begin
      { next_in and avail_in }
      BzPutPtr(Strm, 0, @B[0]);
      BzPutUInt(Strm, 8, Cardinal(Length(B)));
    end;
    repeat
      { next_out and avail_out }
      BzPutPtr(Strm, 24, @Chunk[0]);
      BzPutUInt(Strm, 32, SizeOf(Chunk));
      { BZ_FINISH: all input is there }
      Ret := BzCompressFn(Strm, 2);
      Produced := SizeOf(Chunk) - Integer(BzGetUInt(Strm, 32));
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0],
          Result[Length(Result) - Produced], Produced);
      end;
      { BZ_STREAM_END }
      if Ret = 4 then
        Break;
      { 3 (BZ_FINISH_OK): more output is waiting for the next call }
      if Ret <> 3 then
        BzRaiseForRet(Ret);
    until False;
  finally
    BzCompressEndFn(Strm);
  end;
end;

function Bz2DecompressAll(const B: TByteArray): TByteArray;
var
  Buf: array[0..255] of Byte;
  Strm: Pointer;
  Ret: Integer;
  Chunk: array[0..16383] of Byte;
  Produced: Integer;
  Finished: Boolean;
begin
  Result := nil;
  { no data gives no data }
  if Length(B) = 0 then
    Exit;
  LoadBz2Lib;
  FillChar(Buf, SizeOf(Buf), 0);
  Strm := @Buf[0];
  Ret := BzDecompressInitFn(Strm, 0, 0);
  if Ret <> 0 then
    BzRaiseForRet(Ret);
  Finished := False;
  try
    BzPutPtr(Strm, 0, @B[0]);
    BzPutUInt(Strm, 8, Cardinal(Length(B)));
    repeat
      BzPutPtr(Strm, 24, @Chunk[0]);
      BzPutUInt(Strm, 32, SizeOf(Chunk));
      Ret := BzDecompressFn(Strm);
      Produced := SizeOf(Chunk) - Integer(BzGetUInt(Strm, 32));
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0],
          Result[Length(Result) - Produced], Produced);
      end;
      { BZ_STREAM_END; what follows is ignored }
      if Ret = 4 then
      begin
        Finished := True;
        Break;
      end;
      if Ret <> 0 then
        BzRaiseForRet(Ret);
      { the input is used up before the end }
      if BzGetUInt(Strm, 8) = 0 then
        Break;
    until False;
  finally
    BzDecompressEndFn(Strm);
  end;
  if not Finished then
    raise ECodecsValueError.Create(
      'Compressed data ended before the end-of-stream marker was reached');
end;

type
  TBz2Codec = class(TBytesCodec)
  public
    function Name: string; override;
    function EncodeBytes(const B: TByteArray): TByteArray;
      override;
    function DecodeBytes(const B: TByteArray): TByteArray;
      override;
  end;

function TBz2Codec.Name: string;
begin
  Result := 'bz2';
end;

function TBz2Codec.EncodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := Bz2CompressAll(B);
end;

function TBz2Codec.DecodeBytes(
  const B: TByteArray): TByteArray;
begin
  Result := Bz2DecompressAll(B);
end;

type
  TBytesIncEncoder = class(TIncrementalEncoder)
  private
    FCodec: TBytesCodec;
    FErrors: string;
    FBuffer: TByteArray;
    FIsBz2: Boolean;
  public
    constructor Create(ACodec: TBytesCodec;
      const AErrors: string);
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TBytesIncEncoder.Create(ACodec: TBytesCodec;
  const AErrors: string);
begin
  inherited Create;
  FCodec := ACodec;
  FErrors := AErrors;
  FIsBz2 := ACodec is TBz2Codec;
  FBuffer := nil;
end;

function TBytesIncEncoder.Encode(const S: string;
  Final: Boolean): TByteArray;
var
  B: TByteArray;
  I: Integer;
begin
  { these codecs know no other way to handle errors }
  if FErrors <> 'strict' then
    raise ECodecsAssertionError.Create('');
  B := StrBytesOf(S);
  { bz2 needs all data at once }
  if FIsBz2 then
  begin
    for I := 0 to High(B) do
    begin
      SetLength(FBuffer, Length(FBuffer) + 1);
      FBuffer[High(FBuffer)] := B[I];
    end;
    if not Final then
      Exit(nil);
    Result := FCodec.EncodeBytes(FBuffer);
    FBuffer := nil;
    Exit;
  end;
  Result := FCodec.EncodeBytes(B);
end;

procedure TBytesIncEncoder.Reset;
begin
  FBuffer := nil;
end;

function TBytesIncEncoder.GetState: TByteArray;
begin
  Result := System.Copy(FBuffer);
end;

procedure TBytesIncEncoder.SetState(const State: TByteArray);
begin
  FBuffer := System.Copy(State);
end;


{ ---- incremental adapters ---- }

type
  TStatelessDecoder = class(TIncrementalDecoder)
  private
    FCodec: TTextCodec;
    FErrors: string;
  public
    constructor Create(ACodec: TTextCodec;
      const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
  end;

  TStatelessEncoder = class(TIncrementalEncoder)
  private
    FCodec: TTextCodec;
    FErrors: string;
  public
    constructor Create(ACodec: TTextCodec;
      const AErrors: string);
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; override;
    procedure Reset; override;
  end;

  TBufferedDecoder = class(TIncrementalDecoder)
  private
    FBuffer: TByteArray;
    FDecodeAll: TBytesCodec;
    FErrors: string;
  public
    constructor Create(ADecodeAll: TBytesCodec;
      const AErrors: string);
    destructor Destroy; override;
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TStatelessDecoder.Create(ACodec: TTextCodec;
  const AErrors: string);
begin
  inherited Create;
  FCodec := ACodec;
  FErrors := AErrors;
end;

function TStatelessDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
begin
  { only to use the parameter }
  Final := Final;
  Result := FCodec.DecodeBytes(B, FErrors);
end;

procedure TStatelessDecoder.Reset;
begin
end;

constructor TStatelessEncoder.Create(ACodec: TTextCodec;
  const AErrors: string);
begin
  inherited Create;
  FCodec := ACodec;
  FErrors := AErrors;
end;

function TStatelessEncoder.Encode(const S: string;
  Final: Boolean): TByteArray;
begin
  Final := Final;
  Result := FCodec.EncodeText(S, FErrors);
end;

procedure TStatelessEncoder.Reset;
begin
end;

constructor TBufferedDecoder.Create(ADecodeAll: TBytesCodec;
  const AErrors: string);
begin
  inherited Create;
  FDecodeAll := ADecodeAll;
  FErrors := AErrors;
  FBuffer := nil;
end;

destructor TBufferedDecoder.Destroy;
begin
  inherited Destroy;
end;

function TBufferedDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  I: Integer;
  Decoded: TByteArray;
begin
  for I := 0 to High(B) do
  begin
    SetLength(FBuffer, Length(FBuffer) + 1);
    FBuffer[High(FBuffer)] := B[I];
  end;
  { collect everything until the last call }
  if not Final then
    Exit('');
  if FErrors <> 'strict' then
    raise ECodecsAssertionError.Create('');
  Decoded := FDecodeAll.DecodeBytes(FBuffer);
  FBuffer := nil;
  Result := BytesToText(Decoded);
end;

procedure TBufferedDecoder.Reset;
begin
  FBuffer := nil;
end;

function TBufferedDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FBuffer);
end;

procedure TBufferedDecoder.SetState(const State: TByteArray);
begin
  FBuffer := System.Copy(State);
end;

{ ---- module functions ---- }

function CodecEncodeText(const S: string;
  const Encoding: string;
  const Errors: string): TByteArray;
var
  C: TCodec;
begin
  C := LookupCodec(Encoding);
  { a text can only go through a codec for texts }
  if C is TTextCodec then
    Exit(TTextCodec(C).EncodeText(S, Errors));
  raise ECodecsTypeError.Create(
    'a bytes-like object is required, not ''str''');
end;

function CodecDecodeBytes(const B: TByteArray;
  const Encoding: string;
  const Errors: string): string;
var
  C: TCodec;
begin
  C := LookupCodec(Encoding);
  if C is TTextCodec then
    Exit(TTextCodec(C).DecodeBytes(B, Errors));
  if C is TBytesCodec then
  { an assert in Python }
  begin
    if Errors <> 'strict' then
      raise ECodecsAssertionError.Create('');
    { the bytes come back in a string }
    Exit(BytesToText(TBytesCodec(C).DecodeBytes(B)));
  end;
  Result := '';
end;

function CodecEncodeBytes(const B: TByteArray;
  const Encoding: string;
  const Errors: string): TByteArray;
var
  C: TCodec;
begin
  C := LookupCodec(Encoding);
  if C is TBytesCodec then
  begin
    if Errors <> 'strict' then
      raise ECodecsAssertionError.Create('');
    Exit(TBytesCodec(C).EncodeBytes(B));
  end;
  raise ECodecsTypeError.Create(Format(
    '%s_encode() argument 1 must be str, not bytes',
    { the name of the C function in Python's message }
    [StringReplace(C.Name, '-', '_', [rfReplaceAll])]));
end;

function CodecDecodeToBytes(const B: TByteArray;
  const Encoding: string;
  const Errors: string): TByteArray;
var
  C: TCodec;
  S: string;
begin
  C := LookupCodec(Encoding);
  if C is TBytesCodec then
  begin
    if Errors <> 'strict' then
      raise ECodecsAssertionError.Create('');
    Exit(TBytesCodec(C).DecodeBytes(B));
  end;
  { the text comes back as UTF-8 }
  if C is TTextCodec then
  begin
    S := TTextCodec(C).DecodeBytes(B, Errors);
    Exit(TextToBytes(S));
  end;
  Result := nil;
end;

function GetIncrementalDecoder(const Encoding: string;
  const Errors: string): TIncrementalDecoder;
var
  C: TCodec;
  HookObj: TObject;
begin
  C := LookupCodec(Encoding);
  if C is TTextCodec then
  begin
    { the codecs that may stop in the middle of a character }
    if C is TUtf8Codec then
      Exit(TUtf8IncDecoder.Create(Errors));
    if C.Name = 'utf-16' then
      Exit(TUtfWideIncDecoder.Create(2, 0, Errors));
    if C.Name = 'utf-16-le' then
      Exit(TUtfWideIncDecoder.Create(2, -1, Errors));
    if C.Name = 'utf-16-be' then
      Exit(TUtfWideIncDecoder.Create(2, 1, Errors));
    if C.Name = 'utf-32' then
      Exit(TUtfWideIncDecoder.Create(4, 0, Errors));
    if C.Name = 'utf-32-le' then
      Exit(TUtfWideIncDecoder.Create(4, -1, Errors));
    if C.Name = 'utf-32-be' then
      Exit(TUtfWideIncDecoder.Create(4, 1, Errors));
    if C.Name = 'utf-8-sig' then
      Exit(TUtf8SigIncDecoder.Create(Errors));
    if C is TUtf7Codec then
      Exit(TUtf7IncDecoder.Create(Errors));
    if C is TUnicodeEscapeCodec then
      Exit(TEscapeIncDecoder.Create(False, Errors));
    if C is TRawUnicodeEscapeCodec then
      Exit(TEscapeIncDecoder.Create(True, Errors));
    { a registered codec may bring its own }
    HookObj := TTextCodec(C).MakeIncrementalDecoder(Errors);
    if HookObj <> nil then
      Exit(TIncrementalDecoder(HookObj));
    { all others can decode each piece alone }
    Exit(TStatelessDecoder.Create(TTextCodec(C), Errors));
  end;
  if C is TBytesCodec then
    Exit(TBufferedDecoder.Create(TBytesCodec(C), Errors));
  Result := nil;
end;

function GetIncrementalEncoder(const Encoding: string;
  const Errors: string): TIncrementalEncoder;
var
  C: TCodec;
  HookObj: TObject;
begin
  C := LookupCodec(Encoding);
  if C is TTextCodec then
  begin
    { those that write a mark at the start }
    if C.Name = 'utf-16' then
      Exit(TBomIncEncoder.Create(2, Errors));
    if C.Name = 'utf-32' then
      Exit(TBomIncEncoder.Create(4, Errors));
    if C.Name = 'utf-8-sig' then
      Exit(TBomIncEncoder.Create(1, Errors));
    HookObj := TTextCodec(C).MakeIncrementalEncoder(Errors);
    if HookObj <> nil then
      Exit(TIncrementalEncoder(HookObj));
    Exit(TStatelessEncoder.Create(TTextCodec(C), Errors));
  end;
  if C is TBytesCodec then
    Exit(TBytesIncEncoder.Create(TBytesCodec(C), Errors));
  raise ECodecsTypeError.Create(
    'to encode str, encoding must not be bytes-to-bytes');
end;

function BomUtf8: TByteArray;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := $EF;
  Result[1] := $BB;
  Result[2] := $BF;
end;

function BomUtf16Le: TByteArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := $FF;
  Result[1] := $FE;
end;

function BomUtf16Be: TByteArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := $FE;
  Result[1] := $FF;
end;

function BomUtf32Le: TByteArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := $FF;
  Result[1] := $FE;
  Result[2] := 0;
  Result[3] := 0;
end;

function BomUtf32Be: TByteArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 0;
  Result[1] := 0;
  Result[2] := $FE;
  Result[3] := $FF;
end;

function Cp1252Table: TInt256Array;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 256);
  for I := 0 to 255 do
    { most bytes are the same as in Latin-1 }
    Result[I] := I;
  { these five have no meaning }
  Result[$81] := -1;
  Result[$8D] := -1;
  Result[$8F] := -1;
  Result[$90] := -1;
  Result[$9D] := -1;
  { the others were given to signs such as the euro }
  Result[$80] := $20AC;
  Result[$82] := $201A;
  Result[$83] := $0192;
  Result[$84] := $201E;
  Result[$85] := $2026;
  Result[$86] := $2020;
  Result[$87] := $2021;
  Result[$88] := $02C6;
  Result[$89] := $2030;
  Result[$8A] := $0160;
  Result[$8B] := $2039;
  Result[$8C] := $0152;
  Result[$8E] := $017D;
  Result[$91] := $2018;
  Result[$92] := $2019;
  Result[$93] := $201C;
  Result[$94] := $201D;
  Result[$95] := $2022;
  Result[$96] := $2013;
  Result[$97] := $2014;
  Result[$98] := $02DC;
  Result[$99] := $2122;
  Result[$9A] := $0161;
  Result[$9B] := $203A;
  Result[$9C] := $0153;
  Result[$9E] := $017E;
  Result[$9F] := $0178;
end;

procedure RegisterBuiltins;
var
  Aliases: TStringArray;
begin
  RegisterBuiltin(TUtf8Codec.Create);
  RegisterBuiltin(TUtf8SigCodec.Create);
  { the first flag means low byte first, the second one a mark }
  RegisterBuiltin(TUtf16Codec.Create(True, True));
  RegisterBuiltin(TUtf16Codec.Create(True, False));
  RegisterBuiltin(TUtf16Codec.Create(False, False));
  RegisterBuiltin(TUtf32Codec.Create(True, True));
  RegisterBuiltin(TUtf32Codec.Create(True, False));
  RegisterBuiltin(TUtf32Codec.Create(False, False));
  RegisterBuiltin(TAsciiCodec.Create);
  RegisterBuiltin(TLatin1Codec.Create);
  Aliases := nil;
  SetLength(Aliases, 3);
  Aliases[0] := 'windows-1252';
  { not reached, as Latin-1 comes first and has the same name }
  Aliases[1] := 'cp819';
  Aliases[2] := 'ms1252';
  RegisterBuiltin(TCharmapCodec.Create('cp1252',
    Cp1252Table, Aliases));
  RegisterBuiltin(TUndefinedCodec.Create);
  RegisterBuiltin(TUnicodeEscapeCodec.Create);
  RegisterBuiltin(TRawUnicodeEscapeCodec.Create);
  RegisterBuiltin(TUtf7Codec.Create);
  RegisterBuiltin(TRot13Codec.Create);
  RegisterBuiltin(TBase64Codec.Create);
  RegisterBuiltin(THexCodec.Create);
  RegisterBuiltin(TZlibCodec.Create);
  RegisterBuiltin(TQuopriCodec.Create);
  RegisterBuiltin(TBz2Codec.Create);
  RegisterBuiltin(TUuCodec.Create);
end;

initialization
  RegisterBuiltins;

finalization
  { the unit owns the codecs, also those that were registered }
  while Length(GCodecs) > 0 do
  begin
    GCodecs[High(GCodecs)].Free;
    SetLength(GCodecs, Length(GCodecs) - 1);
  end;

end.

end.
