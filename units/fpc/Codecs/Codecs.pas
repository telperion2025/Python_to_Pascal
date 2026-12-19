unit Codecs;

{ Codecs - Pascal port of Python's codecs module
  (subset).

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

  Documented gaps and adaptations:
  - Text is byte strings (UTF-8 assumed for str values);
    utf-16/32 codecs decode to UTF-8 strings.
  - UTF-8/16/32/7 decode error positions/reasons mirror
    CPython's readers incl. multi-byte spans and strict
    encode run grouping ('characters in position S-E').
  - namereplace is not supported (no Unicode name data).
    quopri/bz2/uu bytes codecs are registered (bz2 via
    dynamically loaded libbz2). Bytes-to-
    bytes codecs with errors <> 'strict' raise the same
    bare AssertionError as CPython's codec asserts.
  - Incremental encoders/decoders buffer incomplete
    sequences (utf-8/16/32 families byte-exact across
    chunk boundaries); utf-16/utf-32/utf-8-sig BOM
    handling is one-shot (stateless adapters).
  - Custom error handlers receive a TUnicodeErrorInfo
    record and return (replacement, new position).
  - rot13 decode of bytes raises the CPython translate
    TypeError; rot13 text transform is via encode. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ECodecsError = class(Exception);
  ECodecsLookupError = class(ECodecsError);
  ECodecsUnicodeError = class(ECodecsError);
  ECodecsUnicodeDecodeError = class(ECodecsUnicodeError);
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

  TIncrementalDecoder = class
  public
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; virtual; abstract;
    procedure Reset; virtual; abstract;
    function GetState: TByteArray; virtual;
    procedure SetState(const State: TByteArray); virtual;
  end;

  TIncrementalEncoder = class
  public
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; virtual; abstract;
    procedure Reset; virtual; abstract;
    function GetState: TByteArray; virtual;
    procedure SetState(const State: TByteArray); virtual;
  end;

  TCodecSearchFunc = function(const Name: string;
    out Codec: TCodec): Boolean of object;

function NormalizeEncodingName(const Name: string): string;
function LookupCodec(const Name: string): TCodec;
procedure RegisterSearchFunction(Func: TCodecSearchFunc);
procedure RegisterCodec(C: TCodec);
procedure RegisterErrorHandler(const Name: string;
  Func: TErrorHandlerFunc);
function LookupErrorHandler(const Name: string;
  out Func: TErrorHandlerFunc): Boolean;
function CheckErrors(const Errors: string): string;
function ApplyDecodeError(const EncName: string;
  const B: TByteArray; const Errors: string;
  ErrPos, ErrEnd: Integer; const Reason: string;
  var OutText: string): Integer;
function ApplyEncodeError(const EncName: string;
  const S: string; const Errors: string;
  Cp: Integer; CpIndex: Integer;
  var OutBytes: TByteArray): Boolean;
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
  StringX, zlib, DynLibs;

function LowerHex2(V: Integer): string;
const
  H: string = '0123456789abcdef';
begin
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
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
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
  begin
    B0 := Byte(S[I]);
    Cp := B0;
    L := 1;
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
  Result := ((Bits shr 52) and $7FF) = $7FF;
end;

{ ---- error raising ---- }

procedure RaiseDecodeError(const Enc: string;
  const B: TByteArray; StartPos, EndPos: Integer;
  const Reason: string);
var
  ByteVal: Integer;
begin
  ByteVal := 0;
  if (StartPos >= 0) and (StartPos <= High(B)) then
    ByteVal := B[StartPos];
  if EndPos - StartPos <= 1 then
    raise ECodecsUnicodeDecodeError.Create(Format(
      '''%s'' codec can''t decode byte 0x%s in position %d: %s',
      [Enc, HexN(ByteVal, 2), StartPos, Reason]))
  else
    raise ECodecsUnicodeDecodeError.Create(Format(
      '''%s'' codec can''t decode bytes in position %d-%d: %s',
      [Enc, StartPos, EndPos - 1, Reason]));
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
  if Cp < 256 then
    Result := '\x' + HexN(Cp, 2)
  else if Cp < $10000 then
    Result := '\u' + HexN(Cp, 4)
  else
    Result := '\U' + HexN(Cp, 8);
end;

{ ---- handler registry ---- }

type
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
  Result := Errors;

end;

procedure RegisterSearchFunction(Func: TCodecSearchFunc);
begin
  SetLength(GSearchFuncs, Length(GSearchFuncs) + 1);
  GSearchFuncs[High(GSearchFuncs)] := Func;
end;

function NormalizeEncodingName(const Name: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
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
      if Length(Result) = 0 then
        Continue;
      if Result[Length(Result)] = '_' then
        Continue;
    end;
    Result := Result + C;
  end;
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
    if (C = '-') or (C = '_') or (C = ' ') then
      Continue;
    if (C >= 'A') and (C <= 'Z') then
      C := Chr(Ord(C) + 32);
    Result := Result + C;
  end;
end;

function LookupCodec(const Name: string): TCodec;
var
  Norm, Flat: string;
  I, J: Integer;
  Aliases: TStringArray;
  Found: TCodec;
begin
  Norm := NormalizeEncodingName(Name);
  for I := 0 to High(GCodecs) do
  begin
    if NormalizeEncodingName(GCodecs[I].Name) = Norm then
      Exit(GCodecs[I]);
    Aliases := GCodecs[I].Aliases;
    for J := 0 to High(Aliases) do
      if NormalizeEncodingName(Aliases[J]) = Norm then
        Exit(GCodecs[I]);
  end;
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
  Result := nil;
end;

function TTextCodec.MakeIncrementalDecoder(
  const Errors: string): TObject;
begin
  Result := nil;
end;

function TIncrementalDecoder.GetState: TByteArray;
begin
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

{ ---- decode/encode error application ---- }

function ApplyDecodeError(const EncName: string;
  const B: TByteArray; const Errors: string;
  ErrPos, ErrEnd: Integer; const Reason: string;
  var OutText: string): Integer;
{ returns new byte position }
var
  Info: TUnicodeErrorInfo;
  Res: TErrorHandlerResult;
  Func: TErrorHandlerFunc;
  I: Integer;
begin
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
  if (Errors = 'surrogatepass') and (EncName = 'utf-8') then
  begin
    { codecs.c PyCodec_SurrogatePassErrors (UTF-8): a three-byte
      encoded surrogate at the error position is decoded; anything
      else re-raises the original error }
    if (ErrPos + 2 <= High(B)) and ((B[ErrPos] and $F0) = $E0) and
      ((B[ErrPos + 1] and $C0) = $80) and ((B[ErrPos + 2] and $C0) = $80) then
    begin
      I := ((B[ErrPos] and $0F) shl 12) or ((B[ErrPos + 1] and $3F) shl 6) or
        (B[ErrPos + 2] and $3F);
      if (I >= $D800) and (I <= $DFFF) then
      begin
        OutText := OutText + Utf8OfCp(I);
        Exit(ErrPos + 3);
      end;
    end;
    RaiseDecodeError(EncName, B, ErrPos, ErrEnd, Reason);
  end;
  if (Errors = 'surrogateescape') or
    (Errors = 'surrogatepass') then
  begin
    for I := ErrPos to ErrEnd - 1 do
      OutText := OutText + Utf8OfCp($DC00 + B[I]);
    Exit;
  end;
  if Errors = 'backslashreplace' then
  begin
    for I := ErrPos to ErrEnd - 1 do
      OutText := OutText + '\x' + HexN(B[I], 2);
    Exit;
  end;
  if Errors = 'xmlcharrefreplace' then
  begin
    raise ECodecsRuntimeError.Create(
      'don''t know how to handle UnicodeDecodeError in error callback');
  end;
  if LookupErrorHandler(Errors, Func) then
  begin
    Res := Func(Info);
    OutText := OutText + Res.ReplacementText;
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
      1:
      begin
        SetLength(OutBytes, Length(OutBytes) + 2);
        OutBytes[High(OutBytes) - 1] := Byte(Txt[I]);
        OutBytes[High(OutBytes)] := 0;
      end;
      2:
      begin
        SetLength(OutBytes, Length(OutBytes) + 2);
        OutBytes[High(OutBytes) - 1] := 0;
        OutBytes[High(OutBytes)] := Byte(Txt[I]);
      end;
      3:
      begin
        SetLength(OutBytes, Length(OutBytes) + 4);
        OutBytes[Length(OutBytes) - 4] := Byte(Txt[I]);
        OutBytes[Length(OutBytes) - 3] := 0;
        OutBytes[Length(OutBytes) - 2] := 0;
        OutBytes[Length(OutBytes) - 1] := 0;
      end;
      4:
      begin
        SetLength(OutBytes, Length(OutBytes) + 4);
        OutBytes[Length(OutBytes) - 4] := 0;
        OutBytes[Length(OutBytes) - 3] := 0;
        OutBytes[Length(OutBytes) - 2] := 0;
        OutBytes[Length(OutBytes) - 1] := Byte(Txt[I]);
      end;
    else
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
  Func: TErrorHandlerFunc;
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
    RaiseEncodeError(EncName, Cp, CpIndex,
      'namereplace requires Unicode name data');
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
    AppendUtf8(OutBytes, Cp);
    Exit;
  end;
  if LookupErrorHandler(Errors, Func) then
  begin
    Res := Func(Info);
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
  if B0 < $80 then
  begin
    Cp := B0;
    Exit;
  end;
  if (B0 >= $C2) and (B0 <= $DF) then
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
    if (B0 = $E0) and (B1 < $A0) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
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
    if (B0 = $F0) and (B1 < $90) then
    begin
      ErrReason := 'invalid continuation byte';
      Exit(-3);
    end;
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
  ErrReason := 'invalid start byte';
  Exit(-3);
end;

function DecodeUtf8All(const B: TByteArray;
  const EncName, Errors: string;
  Final: Boolean;
  out Consumed: Integer): string;
var
  I, Cp, ErrPos, ErrEnd, R: Integer;
  Reason: string;
  NewPos: Integer;
begin
  Result := '';
  Consumed := 0;
  I := 0;
  while I <= High(B) do
  begin
    R := DecodeUtf8At(B, I, Cp, ErrPos, ErrEnd, Reason);
    if R = -2 then
    begin
      if not Final then
      begin
        Consumed := I;
        Exit;
      end;
      NewPos := ApplyDecodeError(EncName, B, Errors, I,
        Length(B), 'unexpected end of data', Result);
      I := NewPos;
      Continue;
    end;
    if R = -3 then
    begin
      NewPos := ApplyDecodeError(EncName, B, Errors,
        ErrPos, ErrEnd, Reason, Result);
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
  I, Cp, J: Integer;
begin
  Result := nil;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if (Cp >= $D800) and (Cp <= $DFFF) then
    begin
      if Errors = 'surrogatepass' then
        AppendUtf8(Result, Cp)
      else if Errors = 'surrogateescape' then
      begin
        if (Cp >= $DC80) and (Cp <= $DCFF) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Byte(Cp - $DC00);
        end
        else
        begin
          J := I;
          while (J + 1 <= High(Cps)) and
            (Cps[J + 1] >= $D800) and (Cps[J + 1] <= $DFFF) do
            Inc(J);
          if J > I then
            RaiseEncodeErrorRange(EncName, I, J,
              'surrogates not allowed');
          RaiseEncodeError(EncName, Cp, I,
            'surrogates not allowed');
        end;
      end
      else
      begin
        if Errors = 'strict' then
        begin
          J := I;
          while (J + 1 <= High(Cps)) and
            (Cps[J + 1] >= $D800) and (Cps[J + 1] <= $DFFF) do
            Inc(J);
          if J > I then
            RaiseEncodeErrorRange(EncName, I, J,
              'surrogates not allowed');
          RaiseEncodeError(EncName, Cp, I,
            'surrogates not allowed');
        end;
        ApplyEncodeError(EncName, S, Errors, Cp, I, Result);
      end;
      Continue;
    end;
    AppendUtf8(Result, Cp);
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
  for I := 0 to High(Cps) do
  begin
    if Cps[I] < 128 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Cps[I]);
    end
    else if Err = 'strict' then
    begin
      J := I;
      while (J + 1 <= High(Cps)) and (Cps[J + 1] >= 128) do
        Inc(J);
      if J > I then
        RaiseEncodeErrorRange('ascii', I, J,
          'ordinal not in range(128)');
      RaiseEncodeError('ascii', Cps[I], I,
        'ordinal not in range(128)');
    end
    else
      ApplyEncodeError('ascii', S, Err, Cps[I], I, Result);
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

function TLatin1Codec.Aliases: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 'latin1';
  Result[1] := 'iso8859-1';
  Result[2] := 'iso8859';
  Result[3] := 'l1';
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
  for I := 0 to High(Cps) do
  begin
    if Cps[I] < 256 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Cps[I]);
    end
    else if Err = 'strict' then
    begin
      J := I;
      while (J + 1 <= High(Cps)) and (Cps[J + 1] >= 256) do
        Inc(J);
      if J > I then
        RaiseEncodeErrorRange('latin-1', I, J,
          'ordinal not in range(256)');
      RaiseEncodeError('latin-1', Cps[I], I,
        'ordinal not in range(256)');
    end
    else
      ApplyEncodeError('latin-1', S, Err, Cps[I], I, Result);
  end;
end;

function TLatin1Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  I: Integer;
begin
  CheckErrors(Errors);
  Result := '';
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
  for I := 0 to 255 do
    FDecodeMap[I] := -1;
  for I := 0 to High(ADecodeTable) do
    FDecodeMap[I] := ADecodeTable[I];
  FEncodeFor := nil;
  FEncodeRev := nil;
  for I := 0 to 255 do
  begin
    Cp := FDecodeMap[I];
    if (Cp >= 0) and (Cp < 65536) then
    begin
      J := 0;
      while (J <= High(FEncodeFor)) and
        (FEncodeFor[J] <> Cp) do
        Inc(J);
      if J <= High(FEncodeFor) then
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

function TCharmapCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, J, K: Integer;
  Err, Esc: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    J := 0;
    while (J <= High(FEncodeFor)) and
      (FEncodeFor[J] <> Cps[I]) do
      Inc(J);
    if J <= High(FEncodeFor) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(FEncodeRev[J]);
    end
    else if Err = 'strict' then
    begin
      J := I;
      while J + 1 <= High(Cps) do
      begin
        K := 0;
        while (K <= High(FEncodeFor)) and
          (FEncodeFor[K] <> Cps[J + 1]) do
          Inc(K);
        if K <= High(FEncodeFor) then
          Break;
        Inc(J);
      end;
      if J > I then
        RaiseEncodeErrorRange('charmap', I, J,
          'character maps to <undefined>');
      RaiseEncodeError('charmap', Cps[I], I,
        'character maps to <undefined>');
    end
    else if (Err = 'replace') or
      (Err = 'backslashreplace') or
      (Err = 'xmlcharrefreplace') then
    begin
      if Err = 'replace' then
        Esc := '?'
      else if Err = 'backslashreplace' then
        Esc := BackslashEscapeCp(Cps[I])
      else
        Esc := '&#' + IntToStr(Cps[I]) + ';';
      for J := 1 to Length(Esc) do
      begin
        K := 0;
        while (K <= High(FEncodeFor)) and
          (FEncodeFor[K] <> Ord(Esc[J])) do
          Inc(K);
        SetLength(Result, Length(Result) + 1);
        if K <= High(FEncodeFor) then
          Result[High(Result)] := Byte(FEncodeRev[K])
        else
          Result[High(Result)] := Byte(Esc[J]);
      end;
    end
    else
      ApplyEncodeError('charmap', S, Err, Cps[I], I, Result);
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

function TUtf16Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Err, OutText, EffName: string;
  I, U, U2, Cp, NewPos: Integer;
  Le: Boolean;
  Start: Integer;
begin
  Err := CheckErrors(Errors);
  Le := FLe;
  OutText := '';
  Start := 0;
  if FBom then
  begin
    if (Length(B) >= 2) and (B[0] = $FF) and (B[1] = $FE) then
    begin
      Le := True;
      Start := 2;
    end
    else if (Length(B) >= 2) and (B[0] = $FE) and
      (B[1] = $FF) then
    begin
      Le := False;
      Start := 2;
    end;
  end;
  if Le then
    EffName := 'utf-16-le'
  else
    EffName := 'utf-16-be';
  I := Start;
  while I < Length(B) do
  begin
    if I + 1 >= Length(B) then
    begin
      NewPos := ApplyDecodeError(EffName, B, Err, I, I + 1,
        'truncated data', OutText);
      if NewPos <= I then
        NewPos := I + 1;
      I := NewPos;
      Continue;
    end;
    U := ReadU16(B, I, Le);
    if (U >= $D800) and (U <= $DBFF) then
    begin
      if I + 3 < Length(B) then
      begin
        U2 := ReadU16(B, I + 2, Le);
        if (U2 >= $DC00) and (U2 <= $DFFF) then
        begin
          Cp := $10000 + ((U - $D800) shl 10) + (U2 - $DC00);
          OutText := OutText + Utf8OfCp(Cp);
          Inc(I, 4);
          Continue;
        end;
        if Err = 'surrogatepass' then
        begin
          OutText := OutText + Utf8OfCp(U);
          Inc(I, 2);
          Continue;
        end;
        NewPos := ApplyDecodeError(EffName, B, Err, I, I + 2,
          'illegal UTF-16 surrogate', OutText);
        if NewPos <= I then
          NewPos := I + 2;
        I := NewPos;
        Continue;
      end;
      if Err = 'surrogatepass' then
      begin
        OutText := OutText + Utf8OfCp(U);
        Inc(I, 2);
        Continue;
      end;
      NewPos := ApplyDecodeError(EffName, B, Err, I, Length(B),
        'unexpected end of data', OutText);
      if NewPos <= I then
        NewPos := Length(B);
      I := NewPos;
      Continue;
    end;
    if (U >= $DC00) and (U <= $DFFF) then
    begin
      if Err = 'surrogatepass' then
      begin
        OutText := OutText + Utf8OfCp(U);
        Inc(I, 2);
        Continue;
      end;
      NewPos := ApplyDecodeError(EffName, B, Err, I, I + 2,
        'illegal encoding', OutText);
      if NewPos <= I then
        NewPos := I + 2;
      I := NewPos;
      Continue;
    end;
    OutText := OutText + Utf8OfCp(U);
    Inc(I, 2);
  end;
  Result := OutText;
end;

function TUtf16Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I, Cp, U: Integer;
  Err: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  if FBom then
  begin
    SetLength(Result, 2);
    if FLe then
    begin
      Result[0] := $FF;
      Result[1] := $FE;
    end
    else
    begin
      Result[0] := $FE;
      Result[1] := $FF;
    end;
  end;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if (Cp >= $D800) and (Cp <= $DFFF) then
    begin
      if Err = 'surrogatepass' then
        AppendU16(Result, Cp, FLe)
      else if (Err = 'strict') or
        (Err = 'surrogateescape') then
        RaiseEncodeError(Name, Cp, I,
          'surrogates not allowed')
      else
      begin
        if FLe then
          ApplyEncodeErrorEx(Name, S, Err, Cp, I, Result, 1)
        else
          ApplyEncodeErrorEx(Name, S, Err, Cp, I, Result, 2);
        Continue;
      end;
    end
    else if Cp > $FFFF then
    begin
      U := Cp - $10000;
      AppendU16(Result, $D800 or (U shr 10), FLe);
      AppendU16(Result, $DC00 or (U and $3FF), FLe);
    end
    else
      AppendU16(Result, Cp, FLe);
  end;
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

function TUtf32Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Err, OutText, EffName: string;
  I, NewPos: Integer;
  Le: Boolean;
  U: UInt32;
  Start: Integer;
begin
  Err := CheckErrors(Errors);
  Le := FLe;
  OutText := '';
  Start := 0;
  if FBom then
  begin
    if (Length(B) >= 4) and (B[0] = $FF) and (B[1] = $FE) and
      (B[2] = 0) and (B[3] = 0) then
    begin
      Le := True;
      Start := 4;
    end
    else if (Length(B) >= 4) and (B[0] = 0) and (B[1] = 0) and
      (B[2] = $FE) and (B[3] = $FF) then
    begin
      Le := False;
      Start := 4;
    end;
  end;
  if Le then
    EffName := 'utf-32-le'
  else
    EffName := 'utf-32-be';
  I := Start;
  while I < Length(B) do
  begin
    if I + 3 >= Length(B) then
    begin
      NewPos := ApplyDecodeError(EffName, B, Err, I, Length(B),
        'truncated data', OutText);
      if NewPos <= I then
        NewPos := Length(B);
      I := NewPos;
      Continue;
    end;
    U := ReadU32(B, I, Le);
    if U > $10FFFF then
    begin
      NewPos := ApplyDecodeError(EffName, B, Err, I, I + 4,
        'code point not in range(0x110000)', OutText);
      if NewPos <= I then
        NewPos := I + 4;
      I := NewPos;
      Continue;
    end;
    if (U >= $D800) and (U <= $DFFF) then
    begin
      if Err = 'surrogatepass' then
      begin
        OutText := OutText + Utf8OfCp(Integer(U));
        Inc(I, 4);
        Continue;
      end;
      NewPos := ApplyDecodeError(EffName, B, Err, I, I + 4,
        'code point in surrogate code point range(0xd800, 0xe000)',
        OutText);
      if NewPos <= I then
        NewPos := I + 4;
      I := NewPos;
      Continue;
    end;
    OutText := OutText + Utf8OfCp(Integer(U));
    Inc(I, 4);
  end;
  Result := OutText;
end;

function TUtf32Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Cps: TIntArray;
  I: Integer;
  Err: string;
begin
  Err := CheckErrors(Errors);
  Result := nil;
  if FBom then
  begin
    SetLength(Result, 4);
    if FLe then
    begin
      Result[0] := $FF;
      Result[1] := $FE;
    end
    else
    begin
      Result[2] := $FE;
      Result[3] := $FF;
    end;
  end;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    if (Cps[I] >= $D800) and (Cps[I] <= $DFFF) then
    begin
      if Err = 'surrogatepass' then
        AppendU32(Result, UInt32(Cps[I]), FLe)
      else if (Err = 'strict') or
        (Err = 'surrogateescape') then
        RaiseEncodeError(Name, Cps[I], I,
          'surrogates not allowed')
      else if FLe then
        ApplyEncodeErrorEx(Name, S, Err, Cps[I], I, Result, 3)
      else
        ApplyEncodeErrorEx(Name, S, Err, Cps[I], I, Result, 4);
      Continue;
    end;
    AppendU32(Result, UInt32(Cps[I]), FLe);
  end;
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

  TUtf16IncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
    FLe: Boolean;
    FEncName: string;
  public
    constructor Create(Le: Boolean;
      const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

  TUtf32IncDecoder = class(TIncrementalDecoder)
  private
    FPending: TByteArray;
    FErrors: string;
    FLe: Boolean;
    FEncName: string;
  public
    constructor Create(Le: Boolean;
      const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TUtf8IncDecoder.Create(const AErrors: string);
begin
  inherited Create;
  FErrors := AErrors;
  FPending := nil;
end;

function TUtf8IncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Consumed, I: Integer;
begin
  for I := 0 to High(B) do
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := B[I];
  end;
  Result := DecodeUtf8All(FPending, 'utf-8', FErrors,
    Final, Consumed);
  if Consumed < Length(FPending) then
    FPending := System.Copy(FPending, Consumed,
      Length(FPending) - Consumed)
  else
    FPending := nil;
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

constructor TUtf16IncDecoder.Create(Le: Boolean;
  const AErrors: string);
begin
  inherited Create;
  FLe := Le;
  if Le then
    FEncName := 'utf-16-le'
  else
    FEncName := 'utf-16-be';
  FErrors := AErrors;
  FPending := nil;
end;

function TUtf16IncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  I, U, U2, Cp, NewPos: Integer;
  Err, OutText: string;
  Complete: Integer;
begin
  Err := CheckErrors(FErrors);
  for I := 0 to High(B) do
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := B[I];
  end;
  OutText := '';
  I := 0;
  while I < Length(FPending) do
  begin
    if I + 1 >= Length(FPending) then
    begin
      if not Final then
        Break;
      NewPos := ApplyDecodeError(FEncName, FPending, Err,
        I, I + 1, 'truncated data', OutText);
      if NewPos <= I then
        NewPos := I + 1;
      I := NewPos;
      Continue;
    end;
    U := ReadU16(FPending, I, FLe);
    if (U >= $D800) and (U <= $DBFF) then
    begin
      if I + 3 >= Length(FPending) then
      begin
        if not Final then
          Break;
        if I + 2 >= Length(FPending) then
        begin
          NewPos := ApplyDecodeError(FEncName, FPending,
            Err, I, Length(FPending),
            'unexpected end of data', OutText);
          if NewPos <= I then
            NewPos := Length(FPending);
          I := NewPos;
          Continue;
        end;
        OutText := OutText + Utf8OfCp(U);
        Inc(I, 2);
        Continue;
      end;
      U2 := ReadU16(FPending, I + 2, FLe);
      if (U2 >= $DC00) and (U2 <= $DFFF) then
      begin
        Cp := $10000 + ((U - $D800) shl 10) + (U2 - $DC00);
        OutText := OutText + Utf8OfCp(Cp);
        Inc(I, 4);
      end
      else
      begin
        OutText := OutText + Utf8OfCp(U);
        Inc(I, 2);
      end;
      Continue;
    end;
    OutText := OutText + Utf8OfCp(U);
    Inc(I, 2);
  end;
  Complete := I;
  if Complete < Length(FPending) then
    FPending := System.Copy(FPending, Complete,
      Length(FPending) - Complete)
  else
    FPending := nil;
  Result := OutText;
end;

procedure TUtf16IncDecoder.Reset;
begin
  FPending := nil;
end;

function TUtf16IncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtf16IncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

constructor TUtf32IncDecoder.Create(Le: Boolean;
  const AErrors: string);
begin
  inherited Create;
  FLe := Le;
  if Le then
    FEncName := 'utf-32-le'
  else
    FEncName := 'utf-32-be';
  FErrors := AErrors;
  FPending := nil;
end;

function TUtf32IncDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  I, NewPos: Integer;
  Err, OutText: string;
  U: UInt32;
begin
  Err := CheckErrors(FErrors);
  for I := 0 to High(B) do
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := B[I];
  end;
  OutText := '';
  I := 0;
  while I < Length(FPending) do
  begin
    if I + 3 >= Length(FPending) then
    begin
      if not Final then
        Break;
      NewPos := ApplyDecodeError(FEncName, FPending, Err,
        I, Length(FPending), 'truncated data', OutText);
      if NewPos <= I then
        NewPos := Length(FPending);
      I := NewPos;
      Continue;
    end;
    U := ReadU32(FPending, I, FLe);
    if U > $10FFFF then
    begin
      NewPos := ApplyDecodeError(FEncName, FPending, Err,
        I, I + 4, 'invalid code point', OutText);
      if NewPos <= I then
        NewPos := I + 4;
      I := NewPos;
      Continue;
    end;
    OutText := OutText + Utf8OfCp(Integer(U));
    Inc(I, 4);
  end;
  if I < Length(FPending) then
    FPending := System.Copy(FPending, I,
      Length(FPending) - I)
  else
    FPending := nil;
  Result := OutText;
end;

procedure TUtf32IncDecoder.Reset;
begin
  FPending := nil;
end;

function TUtf32IncDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TUtf32IncDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

procedure AppendB64Unit(U: Integer;
  var AccVal, AccBits: Integer;
  var ShiftBuf: TByteArray); forward;
function IsHexDigit2(B: Byte): Boolean; forward;
function HexValByte(B: Byte): Integer; forward;

{ ---- escape codecs ---- }

function EscapeDecodeToText(const Data: TByteArray;
  const Errors: string): string;
var
  I, S, Digits, Need: Integer;
  V: Int64;
  OutText: string;
  Failed: Boolean;
  Letter: Integer;
  Reason: string;
begin
  OutText := '';
  I := 0;
  while I <= High(Data) do
  begin
    if Data[I] <> 92 then
    begin
      OutText := OutText + Utf8OfCp(Data[I]);
      Inc(I);
      Continue;
    end;
    S := I;
    Inc(I);
    if I > High(Data) then
    begin
      ApplyDecodeError('unicodeescape', Data, Errors, S, S + 1,
        '\ at end of string', OutText);
      Break;
    end;
    case Data[I] of
      97: begin OutText := OutText + Utf8OfCp(7); Inc(I); end;
      98: begin OutText := OutText + Utf8OfCp(8); Inc(I); end;
      102: begin OutText := OutText + Utf8OfCp(12); Inc(I); end;
      110: begin OutText := OutText + Utf8OfCp(10); Inc(I); end;
      114: begin OutText := OutText + Utf8OfCp(13); Inc(I); end;
      116: begin OutText := OutText + Utf8OfCp(9); Inc(I); end;
      118: begin OutText := OutText + Utf8OfCp(11); Inc(I); end;
      92: begin OutText := OutText + Utf8OfCp(92); Inc(I); end;
      39: begin OutText := OutText + Utf8OfCp(39); Inc(I); end;
      34: begin OutText := OutText + Utf8OfCp(34); Inc(I); end;
      10: Inc(I);
    else
      Failed := False;
      if (Data[I] >= 48) and (Data[I] <= 55) then
      begin
        V := 0;
        Digits := 0;
        while (I <= High(Data)) and (Digits < 3) and
          (Data[I] >= 48) and (Data[I] <= 55) do
        begin
          V := V * 8 + (Data[I] - 48);
          Inc(I);
          Inc(Digits);
        end;
        OutText := OutText + Utf8OfCp(Integer(V));
      end
      else if (Data[I] = Ord('x')) or (Data[I] = Ord('u')) or
        (Data[I] = Ord('U')) then
      begin
        Letter := Data[I];
        if Letter = Ord('x') then
        begin
          Need := 2;
          Reason := 'truncated \xXX escape';
        end
        else if Letter = Ord('u') then
        begin
          Need := 4;
          Reason := 'truncated \uXXXX escape';
        end
        else
        begin
          Need := 8;
          Reason := 'truncated \UXXXXXXXX escape';
        end;
        Inc(I);
        V := 0;
        Digits := 0;
        while Digits < Need do
        begin
          if (I + Digits > High(Data)) or
            (not IsHexDigit2(Data[I + Digits])) then
          begin
            I := ApplyDecodeError('unicodeescape', Data, Errors,
              S, S + 2 + Digits, Reason, OutText);
            Failed := True;
            Break;
          end;
          V := V * 16 + HexValByte(Data[I + Digits]);
          Inc(Digits);
        end;
        if not Failed then
        begin
          if (Letter = Ord('U')) and (V > $10FFFF) then
            I := ApplyDecodeError('unicodeescape', Data, Errors,
              S, S + 10, 'illegal Unicode character', OutText)
          else
          begin
            OutText := OutText + Utf8OfCp(Integer(V));
            Inc(I, Need);
          end;
        end;
      end
      else
      begin
        OutText := OutText + Utf8OfCp(92) +
          Utf8OfCp(Data[I]);
        Inc(I);
      end;
    end;
  end;
  Result := OutText;
end;

function IsHexDigit2(B: Byte): Boolean;
begin
  Result := ((B >= 48) and (B <= 57)) or
    ((B >= 65) and (B <= 70)) or
    ((B >= 97) and (B <= 102));
end;

function HexValByte(B: Byte): Integer;
begin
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
  CheckErrors(Errors);
  Result := nil;
  Cps := CodepointsOf(S);
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    case Cp of
      92: Esc := '\\';
      39: Esc := '\' + Chr(39);
      34: Esc := '\' + Chr(34);
      10: Esc := '\n';
      13: Esc := '\r';
      9: Esc := '\t';
    else
      if (Cp >= 32) and (Cp < 127) then
        Esc := Chr(Cp)
      else
        Esc := BackslashEscapeCp(Cp);
    end;
    AppendTextBytes(Result, Esc);
  end;
end;

function TRawUnicodeEscapeCodec.Name: string;
begin
  Result := 'raw-unicode-escape';
end;

function RawUnicodeDecodeToText(const Data: TByteArray;
  const Errors: string): string;
var
  I, S, Digits, Need: Integer;
  V: Int64;
  OutText: string;
  Failed, IsBigU: Boolean;
  Reason: string;
begin
  OutText := '';
  I := 0;
  while I <= High(Data) do
  begin
    if (Data[I] <> 92) or (I + 1 > High(Data)) or
      ((Data[I + 1] <> Ord('u')) and
      (Data[I + 1] <> Ord('U'))) then
    begin
      OutText := OutText + Utf8OfCp(Data[I]);
      Inc(I);
      Continue;
    end;
    S := I;
    IsBigU := Data[I + 1] = Ord('U');
    if IsBigU then
    begin
      Need := 8;
      Reason := 'truncated \UXXXXXXXX escape';
    end
    else
    begin
      Need := 4;
      Reason := 'truncated \uXXXX escape';
    end;
    V := 0;
    Digits := 0;
    Failed := False;
    while Digits < Need do
    begin
      if (S + 2 + Digits > High(Data)) or
        (not IsHexDigit2(Data[S + 2 + Digits])) then
      begin
        I := ApplyDecodeError('rawunicodeescape', Data, Errors,
          S, S + 2 + Digits, Reason, OutText);
        Failed := True;
        Break;
      end;
      V := V * 16 + HexValByte(Data[S + 2 + Digits]);
      Inc(Digits);
    end;
    if Failed then
      Continue;
    if IsBigU and (V > $10FFFF) then
    begin
      I := ApplyDecodeError('rawunicodeescape', Data, Errors,
        S, S + 10, '\Uxxxxxxxx out of range', OutText);
      Continue;
    end;
    OutText := OutText + Utf8OfCp(Integer(V));
    I := S + 2 + Need;
  end;
  Result := OutText;
end;

function TRawUnicodeEscapeCodec.DecodeBytes(
  const B: TByteArray; const Errors: string): string;
begin
  Result := RawUnicodeDecodeToText(B, CheckErrors(Errors));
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
    if Cp < 256 then
      Esc := Chr(Cp)
    else
      Esc := BackslashEscapeCp(Cp);
    AppendTextBytes(Result, Esc);
  end;
end;

{ ---- rot13 ---- }

type
  TRot13Codec = class(TTextCodec)
  public
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
  end;

function Rot13Char(C: Char): Char;
begin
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

function TRot13Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  CheckErrors(Errors);
  Result := TextToBytes(Rot13Text(S));
end;

function TRot13Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
begin
  Result := '';
  CheckErrors(Errors);
  raise ECodecsTypeError.Create(
    'descriptor ''translate'' for ''str'' objects doesn''t apply to a ''bytes'' object');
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

function IsUtf7Direct(Cp: Integer): Boolean;
begin
  Result := False;
  if Cp >= 128 then
    Exit;
  Result := ((Cp >= 65) and (Cp <= 90)) or
    ((Cp >= 97) and (Cp <= 122)) or
    ((Cp >= 48) and (Cp <= 57)) or
    (Pos(Chr(Cp), '''(),-./:?') > 0) or
    (Cp = 9) or (Cp = 10) or (Cp = 13) or (Cp = 32);
end;

const
  B64Chars: string =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function B64Val(C: Char): Integer;
var
  P: Integer;
begin
  P := Pos(C, B64Chars);
  Result := P - 1;
end;

function TUtf7Codec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  Err: string;
  Cps: TIntArray;
  I, Cp, AccBits, AccVal, Shift: Integer;
  ShiftBuf: TByteArray;
  InShift: Boolean;

  procedure FlushShift(WantDash: Boolean);
  var
    J: Integer;
  begin
    if (AccBits = 0) and (Length(ShiftBuf) = 0) then
      Exit;
    { pad current partial sextet }
    if AccBits > 0 then
    begin
      SetLength(ShiftBuf, Length(ShiftBuf) + 1);
      ShiftBuf[High(ShiftBuf)] :=
        Byte(B64Chars[((AccVal shl (6 - AccBits)) and 63) + 1]);
    end;
    for J := 0 to High(ShiftBuf) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ShiftBuf[J];
    end;
    if WantDash then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Ord('-');
    end;
    AccBits := 0;
    AccVal := 0;
    ShiftBuf := nil;
    InShift := False;
  end;

begin
  Err := CheckErrors(Errors);
  Err := Err;
  Result := nil;
  Cps := CodepointsOf(S);
  AccBits := 0;
  AccVal := 0;
  ShiftBuf := nil;
  InShift := False;
  Shift := 0;
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if IsUtf7Direct(Cp) then
    begin
      if InShift then
        FlushShift((Cp < 128) and
          ((Pos(Chr(Cp), B64Chars) > 0) or (Cp = Ord('-'))));
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(Cp);
      Continue;
    end;
    if Cp = Ord('+') then
    begin
      if InShift then
        AppendB64Unit(Ord('+'), AccVal, AccBits, ShiftBuf)
      else
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Ord('+');
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Ord('-');
      end;
      Continue;
    end;
    if not InShift then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Ord('+');
      InShift := True;
    end;
    { append UTF-16BE units of Cp to shift buffer }
    if Cp > $FFFF then
    begin
      Inc(Cp, $10000 - $10000);
      { handled below via surrogate pair units }
    end;
    Shift := Cp;
    if Shift > $FFFF then
    begin
      Shift := Shift - $10000;
      AppendB64Unit((Shift shr 10) or $D800, AccVal,
        AccBits, ShiftBuf);
      AppendB64Unit($DC00 or (Shift and $3FF), AccVal,
        AccBits, ShiftBuf);
    end
    else
      AppendB64Unit(Shift, AccVal, AccBits, ShiftBuf);
    end;
  if InShift then
    FlushShift(True);
end;

procedure AppendB64Unit(U: Integer;
  var AccVal, AccBits: Integer;
  var ShiftBuf: TByteArray);
begin
  AccVal := (AccVal shl 16) or U;
  Inc(AccBits, 16);
  while AccBits >= 6 do
  begin
    Dec(AccBits, 6);
    SetLength(ShiftBuf, Length(ShiftBuf) + 1);
    ShiftBuf[High(ShiftBuf)] :=
      Byte(B64Chars[((AccVal shr AccBits) and 63) + 1]);
    AccVal := AccVal and ((1 shl AccBits) - 1);
  end;
end;

function TUtf7Codec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  Err: string;
  I, AccVal, AccBits, U, ShiftStart, B64Count: Integer;
  InShift: Boolean;
  OutText: string;
  PendingHigh: Integer;
  C: Char;

  procedure EmitUnit(U16: Integer);
  begin
    if (PendingHigh >= 0) and (U16 >= $DC00) and
      (U16 <= $DFFF) then
    begin
      OutText := OutText + Utf8OfCp($10000 +
        ((PendingHigh - $D800) shl 10) + (U16 - $DC00));
      PendingHigh := -1;
    end
    else
    begin
      if PendingHigh >= 0 then
        OutText := OutText + Utf8OfCp(PendingHigh);
      if (U16 >= $D800) and (U16 <= $DBFF) then
        PendingHigh := U16
      else
      begin
        PendingHigh := -1;
        OutText := OutText + Utf8OfCp(U16);
      end;
    end;
  end;

  procedure FlushPending;
  begin
    if PendingHigh >= 0 then
    begin
      OutText := OutText + Utf8OfCp(PendingHigh);
      PendingHigh := -1;
    end;
  end;

  function CheckShiftEnd(TermPos: Integer;
    AtEOF: Boolean): Boolean;
  var
    Reason: string;
    ErrEnd: Integer;
  begin
    Result := True;
    if AtEOF then
      ErrEnd := Length(B)
    else
      ErrEnd := TermPos + 1;
    if AccBits >= 6 then
    begin
      if AtEOF then
        Reason := 'unterminated shift sequence'
      else
        Reason := 'partial character in shift sequence';
      ApplyDecodeError('utf7', B, Err, ShiftStart, ErrEnd,
        Reason, OutText);
      Result := False;
      Exit;
    end;
    if (AccBits > 0) and (AccVal <> 0) then
    begin
      if AtEOF then
        Reason := 'unterminated shift sequence'
      else
        Reason := 'non-zero padding bits in shift sequence';
      ApplyDecodeError('utf7', B, Err, ShiftStart, ErrEnd,
        Reason, OutText);
      Result := False;
      Exit;
    end;
    if PendingHigh >= 0 then
    begin
      if AtEOF then
      begin
        ApplyDecodeError('utf7', B, Err, ShiftStart, ErrEnd,
          'unterminated shift sequence', OutText);
        Result := False;
        Exit;
      end;
      FlushPending;
    end;
  end;

begin
  Err := CheckErrors(Errors);
  OutText := '';
  AccVal := 0;
  AccBits := 0;
  B64Count := 0;
  InShift := False;
  PendingHigh := -1;
  ShiftStart := 0;
  I := 0;
  while I <= High(B) do
  begin
    if not InShift then
    begin
      if B[I] = Ord('+') then
      begin
        if (I + 1 <= High(B)) and (B[I + 1] = Ord('-')) then
        begin
          OutText := OutText + '+';
          Inc(I, 2);
        end
        else
        begin
          InShift := True;
          ShiftStart := I;
          AccVal := 0;
          AccBits := 0;
          B64Count := 0;
          Inc(I);
        end;
      end
      else if B[I] >= 128 then
      begin
        I := ApplyDecodeError('utf7', B, Err, I, I + 1,
          'unexpected special character', OutText);
      end
      else
      begin
        OutText := OutText + Utf8OfCp(B[I]);
        Inc(I);
      end;
    end
    else
    begin
      C := Chr(B[I]);
      if B64Val(C) >= 0 then
      begin
        AccVal := (AccVal shl 6) or B64Val(C);
        Inc(AccBits, 6);
        Inc(B64Count);
        Inc(I);
        while AccBits >= 16 do
        begin
          Dec(AccBits, 16);
          U := (AccVal shr AccBits) and $FFFF;
          EmitUnit(U);
          AccVal := AccVal and ((1 shl AccBits) - 1);
        end;
      end
      else if (B[I] >= 128) and (B64Count = 0) then
      begin
        I := ApplyDecodeError('utf7', B, Err, ShiftStart, I + 1,
          'ill-formed sequence', OutText);
        InShift := False;
        AccVal := 0;
        AccBits := 0;
        PendingHigh := -1;
      end
      else if B[I] = Ord('-') then
      begin
        CheckShiftEnd(I, False);
        InShift := False;
        AccVal := 0;
        AccBits := 0;
        PendingHigh := -1;
        Inc(I);
      end
      else
      begin
        if CheckShiftEnd(I, False) then
        begin
          InShift := False;
          AccVal := 0;
          AccBits := 0;
        end
        else
        begin
          InShift := False;
          AccVal := 0;
          AccBits := 0;
          PendingHigh := -1;
          Inc(I);
        end;
      end;
    end;
  end;
  if InShift then
    CheckShiftEnd(Length(B), True);
  Result := OutText;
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
    if (Col >= 76) and (I < Length(B)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 10;
      Col := 0;
    end;
  end;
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
var
  I, V, GroupVal, GroupLen, PadLen, DataTotal, Need: Integer;
  Done: Boolean;
begin
  Result := nil;
  GroupVal := 0;
  GroupLen := 0;
  PadLen := 0;
  DataTotal := 0;
  Done := False;
  for I := 0 to High(B) do
  begin
    if Done then
      Break;
    V := B64Val(Chr(B[I]));
    if V >= 0 then
    begin
      if PadLen > 0 then
        raise ECodecsBinAsciiError.Create('Incorrect padding');
      GroupVal := (GroupVal shl 6) or V;
      Inc(GroupLen);
      Inc(DataTotal);
      if GroupLen = 4 then
      begin
        SetLength(Result, Length(Result) + 3);
        Result[Length(Result) - 3] := Byte(GroupVal shr 16);
        Result[Length(Result) - 2] := Byte(GroupVal shr 8);
        Result[Length(Result) - 1] := Byte(GroupVal);
        GroupVal := 0;
        GroupLen := 0;
      end;
    end
    else if B[I] = Ord('=') then
    begin
      if GroupLen = 0 then
        Continue;
      Inc(PadLen);
      Need := 4 - GroupLen;
      if PadLen = Need then
      begin
        if GroupLen = 1 then
          raise ECodecsBinAsciiError.Create(Format(
            'Invalid base64-encoded string: number of data characters (%d) cannot be 1 more than a multiple of 4',
            [DataTotal]));
        if GroupLen = 2 then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Byte(GroupVal shr 4);
        end
        else
        begin
          SetLength(Result, Length(Result) + 2);
          Result[Length(Result) - 2] :=
            Byte(GroupVal shr 10);
          Result[Length(Result) - 1] :=
            Byte(GroupVal shr 2);
        end;
        Done := True;
      end;
    end;
  end;
  if not Done then
  begin
    if PadLen > 0 then
      raise ECodecsBinAsciiError.Create('Incorrect padding');
    if GroupLen = 1 then
      raise ECodecsBinAsciiError.Create(Format(
        'Invalid base64-encoded string: number of data characters (%d) cannot be 1 more than a multiple of 4',
        [DataTotal]));
    if GroupLen > 1 then
      raise ECodecsBinAsciiError.Create('Incorrect padding');
  end;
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
  Strm: z_stream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := deflateInit2_(Strm, Z_DEFAULT_COMPRESSION, Z_DEFLATED,
    15, 8, Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(Strm));
  if Ret <> 0 then
    raise ECodecsError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    repeat
      Strm.next_out := @OutChunk[0];
      Strm.avail_out := SizeOf(OutChunk);
      Ret := deflate(Strm, Z_FINISH);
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
    deflateEnd(Strm);
  end;
end;

function ZlibInflateAll(const Data: TByteArray): TByteArray;
var
  Strm: z_stream;
  Ret: Integer;
  OutChunk: array[0..16383] of Byte;
  Produced: Integer;
  Msg: string;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := inflateInit2_(Strm, 15, zlibVersion, SizeOf(Strm));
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
      Ret := inflate(Strm, Z_NO_FLUSH);
      Produced := SizeOf(OutChunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(OutChunk[0], Result[Length(Result) - Produced],
          Produced);
      end;
      if Ret = Z_STREAM_END then
        Break;
      if Ret <> Z_OK then
      begin
        Msg := '';
        if Strm.msg <> nil then
          Msg := StrPas(PChar(Strm.msg))
        else if Ret = -5 then
          Msg := 'incomplete or truncated stream'
        else
          Msg := StrPas(zError(Ret));
        raise ECodecsError.Create(Format(
          'Error %d while decompressing data: %s',
          [Ret, Msg]));
      end;
    until False;
  finally
    inflateEnd(Strm);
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

function QpNeedsQuoting(V: Integer): Boolean;
begin
  { quotetabs=True, header=False (encodings/quopri_codec) }
  if (V = 32) or (V = 9) then
    Exit(True);
  if V = 13 then
    Exit(False);
  Result := (V = 61) or (V < 32) or (V > 126);
end;

function QpQuote(V: Integer): string;
const
  H: string = '0123456789ABCDEF';
begin
  Result := '=' + H[(V shr 4) + 1] + H[(V and 15) + 1];
end;

procedure QpAppendLine(var OutB: TByteArray;
  const S: string; const LineEnd: string);
var
  T: string;
begin
  T := S;
  if (Length(T) > 0) and (T[Length(T)] in [' ', #9]) then
    T := Copy(T, 1, Length(T) - 1) +
      QpQuote(Byte(T[Length(T)]));
  if T = '.' then
    T := QpQuote(Ord('.'));
  AppendTextBytes(OutB, T + LineEnd);
end;

function QpEncode(const B: TByteArray): TByteArray;
var
  Phys: TStringArray;
  I, J, Start: Integer;
  Content, Stripped, PrevLine: string;
  HavePrev: Boolean;

  function EncodedUnit(C: Char): string;
  begin
    if QpNeedsQuoting(Byte(C)) then
      Result := QpQuote(Byte(C))
    else
      Result := C;
  end;

  procedure EmitSegments(const Content: string;
    out LastSeg: string);
  var
    K: Integer;
    Cur, U: string;
    IsLastUnit: Boolean;
  begin
    Cur := '';
    LastSeg := '';
    for K := 1 to Length(Content) do
    begin
      U := EncodedUnit(Content[K]);
      IsLastUnit := K = Length(Content);
      if (Length(Cur) > 0) and
        (Length(Cur) + Length(U) > 75) and
        not (IsLastUnit and (Length(U) = 1) and
        (Length(Cur) = 75)) then
      begin
        QpAppendLine(Result, Cur, '=' + #10);
        Cur := U;
      end
      else
        Cur := Cur + U;
    end;
    LastSeg := Cur;
  end;

begin
  Result := nil;
  Phys := nil;
  Start := 0;
  for I := 0 to High(B) do
    if B[I] = 10 then
    begin
      SetLength(Phys, Length(Phys) + 1);
      Phys[High(Phys)] := BytesToText(
        System.Copy(B, Start, I - Start + 1));
      Start := I + 1;
    end;
  if Start <= High(B) then
  begin
    SetLength(Phys, Length(Phys) + 1);
    Phys[High(Phys)] := BytesToText(
      System.Copy(B, Start, Length(B) - Start));
  end;
  PrevLine := '';
  HavePrev := False;
  Stripped := '';
  for I := 0 to High(Phys) do
  begin
    Content := Phys[I];
    Stripped := '';
    if (Length(Content) > 0) and
      (Content[Length(Content)] = #10) then
    begin
      Stripped := #10;
      Content := Copy(Content, 1, Length(Content) - 1);
    end;
    if HavePrev then
      QpAppendLine(Result, PrevLine, #10);
    EmitSegments(Content, PrevLine);
    HavePrev := True;
  end;
  if HavePrev then
    QpAppendLine(Result, PrevLine, Stripped);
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
    while (PhysEnd <= High(B)) and (B[PhysEnd] <> 10) do
      Inc(PhysEnd);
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
  NGroups := (Count + 2) div 3;
  Chars := NGroups * 4;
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
    if N > 45 then
      N := 45;
    AppendTextBytes(Result, UuEncodeLine(B, I, N) + #10);
    Inc(I, N);
  end;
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
      Result := (Integer(S[Idx]) - 32) and 63
    else
      Result := 0;
  end;

begin
  Result := nil;
  S := System.Copy(Line);
  if (Length(S) > 0) and (S[High(S)] = 10) then
    SetLength(S, Length(S) - 1);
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
  if Avail > Need then
    raise ECodecsBinAsciiError.Create('Trailing garbage');
  for I := 0 to Avail - 1 do
    if (S[I + 1] < 32) or (S[I + 1] > 95) then
      raise ECodecsBinAsciiError.Create('Illegal char');
  Got := 0;
  I := 1;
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
  for I := 0 to High(B) do
    if B[I] = 10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      SetLength(Lines[High(Lines)], I - Start + 1);
      Move(B[Start], Lines[High(Lines)][0], I - Start + 1);
      Start := I + 1;
    end;
  if Start <= High(B) then
  begin
    SetLength(Lines, Length(Lines) + 1);
    SetLength(Lines[High(Lines)], Length(B) - Start);
    Move(B[Start], Lines[High(Lines)][0], Length(B) - Start);
  end;
  FoundBegin := False;
  I := 0;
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
  if (@BzCompressInitFn = nil) or
    (@BzCompressFn = nil) or
    (@BzDecompressInitFn = nil) or
    (@BzDecompressFn = nil) then
    raise ECodecsError.Create(
      'libbz2 shared library is missing required symbols');
end;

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
  FillChar(Buf, SizeOf(Buf), 0);
  Strm := @Buf[0];
  Ret := BzCompressInitFn(Strm, 9, 0, 0);
  if Ret <> 0 then
    BzRaiseForRet(Ret);
  try
    if Length(B) > 0 then
    begin
      BzPutPtr(Strm, 0, @B[0]);
      BzPutUInt(Strm, 8, Cardinal(Length(B)));
    end;
    repeat
      BzPutPtr(Strm, 24, @Chunk[0]);
      BzPutUInt(Strm, 32, SizeOf(Chunk));
      Ret := BzCompressFn(Strm, 2);
      Produced := SizeOf(Chunk) - Integer(BzGetUInt(Strm, 32));
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0],
          Result[Length(Result) - Produced], Produced);
      end;
      if Ret = 4 then
        Break;
      if Ret <> 1 then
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
      if Ret = 4 then
      begin
        Finished := True;
        Break;
      end;
      if Ret <> 0 then
        BzRaiseForRet(Ret);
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
  if FErrors <> 'strict' then
    raise ECodecsAssertionError.Create('');
  B := StrBytesOf(S);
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
  begin
    if Errors <> 'strict' then
      raise ECodecsAssertionError.Create('');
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
    if C is TUtf8Codec then
      Exit(TUtf8IncDecoder.Create(Errors));
    if C.Name = 'utf-16-le' then
      Exit(TUtf16IncDecoder.Create(True, Errors));
    if C.Name = 'utf-16-be' then
      Exit(TUtf16IncDecoder.Create(False, Errors));
    if C.Name = 'utf-32-le' then
      Exit(TUtf32IncDecoder.Create(True, Errors));
    if C.Name = 'utf-32-be' then
      Exit(TUtf32IncDecoder.Create(False, Errors));
    HookObj := TTextCodec(C).MakeIncrementalDecoder(Errors);
    if HookObj <> nil then
      Exit(TIncrementalDecoder(HookObj));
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
begin
  C := LookupCodec(Encoding);
  if C is TTextCodec then
    Exit(TStatelessEncoder.Create(TTextCodec(C), Errors));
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
    Result[I] := I;
  Result[$81] := -1;
  Result[$8D] := -1;
  Result[$8F] := -1;
  Result[$90] := -1;
  Result[$9D] := -1;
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
  while Length(GCodecs) > 0 do
  begin
    GCodecs[High(GCodecs)].Free;
    SetLength(GCodecs, Length(GCodecs) - 1);
  end;

end.

end.
