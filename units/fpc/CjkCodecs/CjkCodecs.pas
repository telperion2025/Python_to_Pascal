unit CjkCodecs;

{ CjkCodecs - Python's codecs for Chinese, Japanese and Korean.

  Ported from CPython 3.12.13, Modules/cjkcodecs: multibytecodec.c (the
  frame: errors, incremental encoders and decoders), _codecs_cn.c,
  _codecs_hk.c, _codecs_iso2022.c, _codecs_jp.c, _codecs_kr.c and
  _codecs_tw.c, each function by its C function. The tables come from the
  headers mappings_*.h (src/cjkcodecs_tables.py).

  All 24 codecs are here:
    gb2312, gbk, gb18030, hz; big5, cp950, big5hkscs;
    shift_jis, cp932, euc_jp, shift_jis_2004, euc_jis_2004,
    shift_jisx0213, euc_jisx0213; euc_kr, cp949, johab;
    iso2022_jp, iso2022_jp_1, iso2022_jp_2, iso2022_jp_3,
    iso2022_jp_2004, iso2022_jp_ext, iso2022_kr.

  A program does not need this unit itself: Encodings registers these codecs
  with Codecs.

  Differences from Python:
  - The state of an incremental encoder or decoder is in two parts: GetState
    gives what waits for more input (for an encoder as UTF-8), and
    GetStateFlags the eight bytes of the codec as a number, the first byte
    lowest. For a decoder that is getstate() of Python; for an encoder Python
    puts both into one large number.
  - An error handler that does not move on is an error (see Codecs), while
    Python calls it for ever.
  - A decoder that was given the state 0 for an ISO 2022 codec, which it never
    has by itself, raises "internal codec error" where CPython reads outside
    of its tables.
  - Text is UTF-8, in which a surrogate has three bytes. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Codecs;

const
  { how many bytes and characters may wait for the rest }
  MAXDECPENDING = 8;
  MAXENCPENDING = 2;

type
  { MultibyteCodec_State: what a codec keeps from one call to the next }
  TMultibyteState = array[0..7] of Byte;

  { the text that a decoder writes }
  TCjkWriter = record
    S: string;
    Len: Integer;
  end;

  { the bytes that an encoder writes }
  TCjkOutput = record
    B: TByteArray;
    Len: Integer;
  end;

  PMultibyteCodec = ^TMultibyteCodecDef;

  { They work from position P on and move it. The result is 0 when all was
    done, the length of a wrong part, or one of the MBERR numbers }
  TCjkEncodeFunc = function(Codec: PMultibyteCodec; var State: TMultibyteState;
    const Data: TIntArray; var P: Integer; Flush: Boolean;
    var W: TCjkOutput): Integer;
  TCjkDecodeFunc = function(Codec: PMultibyteCodec; var State: TMultibyteState;
    const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
  TCjkStateProc = procedure(var State: TMultibyteState);
  TCjkEncResetProc = procedure(var State: TMultibyteState;
    var W: TCjkOutput);

  { MultibyteCodec }
  TMultibyteCodecDef = record
    Encoding: string;
    { 2000 for the older JIS X 0213, or the number of an ISO 2022 codec }
    Config: Integer;
    Encode: TCjkEncodeFunc;
    EncInit: TCjkStateProc;
    EncReset: TCjkEncResetProc;
    Decode: TCjkDecodeFunc;
    DecInit: TCjkStateProc;
    DecReset: TCjkStateProc;
  end;

  { MultibyteCodecObject }
  TMultibyteCodec = class(TTextCodec)
  private
    FDef: PMultibyteCodec;
    FAliases: TStringArray;
    procedure EncError(var State: TMultibyteState; const S: string;
      const Data: TIntArray; var P: Integer; const Errors: string;
      E: Integer; var W: TCjkOutput);
    procedure DecError(const Data: TByteArray; var P: Integer;
      const Errors: string; E: Integer; var W: TCjkWriter);
    { multibytecodec_encode }
    function EncodeFrom(var State: TMultibyteState; const S: string;
      const Data: TIntArray; out P: Integer; const Errors: string;
      Flush, Reset: Boolean): TByteArray;
  public
    constructor Create(ADef: PMultibyteCodec; const AAliases: TStringArray);
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
    function MakeIncrementalDecoder(const Errors: string): TObject; override;
    function MakeIncrementalEncoder(const Errors: string): TObject; override;
  end;

  TMultibyteIncrementalEncoder = class(TIncrementalEncoder)
  private
    FCodec: TMultibyteCodec;
    FErrors: string;
    FState: TMultibyteState;
    { characters that may join with the next one }
    FPending: string;
  public
    constructor Create(ACodec: TMultibyteCodec; const AErrors: string);
    function Encode(const S: string;
      Final: Boolean = False): TByteArray; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
  end;

  TMultibyteIncrementalDecoder = class(TIncrementalDecoder)
  private
    FCodec: TMultibyteCodec;
    FErrors: string;
    FState: TMultibyteState;
    { the begin of a character }
    FPending: TByteArray;
  public
    constructor Create(ACodec: TMultibyteCodec; const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
  end;

{ the names of all codecs of this unit }
function CjkCodecNames: TStringArray;
{ getcodec(): a new object, which the caller frees or gives to
  Codecs.RegisterCodec. AAliases are its other names }
function GetCodec(const Encoding: string;
  const AAliases: TStringArray = nil): TMultibyteCodec;

implementation

{ ---- tables ---- }

const
  { nothing at this place of a table that decodes }
  UNIINV = $FFFE;
  { a character that a table for encoding does not have }
  NOCHAR = $FFFF;
  { a character that may join with the next one }
  MULTIC = $FFFE;
  DBCINV = $FFFD;
  { results of the encoders and decoders }
  MBERR_TOOFEW = -2;
  MBERR_INTERNAL = -3;
  { characters of the plane for rare ideographs }
  EMPBASE = $20000;

type
  { the second bytes of one first byte, and where their characters begin }
  TCjkIndex = record
    Ofs, Bottom, Top: Word;
  end;
  PCjkIndex = ^TCjkIndex;

  { two characters, the first one in the high half, and their bytes }
  TCjkPair = record
    Uniseq: LongWord;
    Code: Word;
  end;

  TGb18030Range = record
    First, Last: Word;
    Base: Word;
  end;

{$I cjkcodecs_tables.inc}

type
  { a table that decodes: from two bytes to a character }
  TDecMap = record
    Index: PCjkIndex;
    { the first and the last first byte }
    Lo, Hi: Integer;
    Data: PWord;
  end;

const
  MAP_GB2312: TDecMap = (Index: @DEC_GB2312_INDEX[Low(DEC_GB2312_INDEX)];
    Lo: Low(DEC_GB2312_INDEX); Hi: High(DEC_GB2312_INDEX);
    Data: @DEC_GB2312[0]);
  MAP_GBKEXT: TDecMap = (
    Index: @DEC_GBKEXT_INDEX[Low(DEC_GBKEXT_INDEX)];
    Lo: Low(DEC_GBKEXT_INDEX); Hi: High(DEC_GBKEXT_INDEX);
    Data: @DEC_GBKEXT[0]);
  MAP_GB18030EXT: TDecMap = (
    Index: @DEC_GB18030EXT_INDEX[Low(DEC_GB18030EXT_INDEX)];
    Lo: Low(DEC_GB18030EXT_INDEX); Hi: High(DEC_GB18030EXT_INDEX);
    Data: @DEC_GB18030EXT[0]);
  MAP_BIG5HKSCS: TDecMap = (
    Index: @DEC_BIG5HKSCS_INDEX[Low(DEC_BIG5HKSCS_INDEX)];
    Lo: Low(DEC_BIG5HKSCS_INDEX); Hi: High(DEC_BIG5HKSCS_INDEX);
    Data: @DEC_BIG5HKSCS[0]);
  MAP_JISX0208: TDecMap = (
    Index: @DEC_JISX0208_INDEX[Low(DEC_JISX0208_INDEX)];
    Lo: Low(DEC_JISX0208_INDEX); Hi: High(DEC_JISX0208_INDEX);
    Data: @DEC_JISX0208[0]);
  MAP_JISX0212: TDecMap = (
    Index: @DEC_JISX0212_INDEX[Low(DEC_JISX0212_INDEX)];
    Lo: Low(DEC_JISX0212_INDEX); Hi: High(DEC_JISX0212_INDEX);
    Data: @DEC_JISX0212[0]);
  MAP_JISX0213_1_BMP: TDecMap = (
    Index: @DEC_JISX0213_1_BMP_INDEX[Low(DEC_JISX0213_1_BMP_INDEX)];
    Lo: Low(DEC_JISX0213_1_BMP_INDEX); Hi: High(DEC_JISX0213_1_BMP_INDEX);
    Data: @DEC_JISX0213_1_BMP[0]);
  MAP_JISX0213_2_BMP: TDecMap = (
    Index: @DEC_JISX0213_2_BMP_INDEX[Low(DEC_JISX0213_2_BMP_INDEX)];
    Lo: Low(DEC_JISX0213_2_BMP_INDEX); Hi: High(DEC_JISX0213_2_BMP_INDEX);
    Data: @DEC_JISX0213_2_BMP[0]);
  MAP_JISX0213_1_EMP: TDecMap = (
    Index: @DEC_JISX0213_1_EMP_INDEX[Low(DEC_JISX0213_1_EMP_INDEX)];
    Lo: Low(DEC_JISX0213_1_EMP_INDEX); Hi: High(DEC_JISX0213_1_EMP_INDEX);
    Data: @DEC_JISX0213_1_EMP[0]);
  MAP_JISX0213_2_EMP: TDecMap = (
    Index: @DEC_JISX0213_2_EMP_INDEX[Low(DEC_JISX0213_2_EMP_INDEX)];
    Lo: Low(DEC_JISX0213_2_EMP_INDEX); Hi: High(DEC_JISX0213_2_EMP_INDEX);
    Data: @DEC_JISX0213_2_EMP[0]);
  MAP_CP932EXT: TDecMap = (
    Index: @DEC_CP932EXT_INDEX[Low(DEC_CP932EXT_INDEX)];
    Lo: Low(DEC_CP932EXT_INDEX); Hi: High(DEC_CP932EXT_INDEX);
    Data: @DEC_CP932EXT[0]);
  MAP_KSX1001: TDecMap = (
    Index: @DEC_KSX1001_INDEX[Low(DEC_KSX1001_INDEX)];
    Lo: Low(DEC_KSX1001_INDEX); Hi: High(DEC_KSX1001_INDEX);
    Data: @DEC_KSX1001[0]);
  MAP_CP949EXT: TDecMap = (
    Index: @DEC_CP949EXT_INDEX[Low(DEC_CP949EXT_INDEX)];
    Lo: Low(DEC_CP949EXT_INDEX); Hi: High(DEC_CP949EXT_INDEX);
    Data: @DEC_CP949EXT[0]);
  MAP_BIG5: TDecMap = (
    Index: @DEC_BIG5_INDEX[Low(DEC_BIG5_INDEX)];
    Lo: Low(DEC_BIG5_INDEX); Hi: High(DEC_BIG5_INDEX);
    Data: @DEC_BIG5[0]);
  MAP_CP950EXT: TDecMap = (
    Index: @DEC_CP950EXT_INDEX[Low(DEC_CP950EXT_INDEX)];
    Lo: Low(DEC_CP950EXT_INDEX); Hi: High(DEC_CP950EXT_INDEX);
    Data: @DEC_CP950EXT[0]);

type
  { the tables that encode: from a character to two bytes. They are made of
    the others when they are used for the first time }
  TEncMapKind = (emGbCommon, emGb18030Ext, emBig5HkscsBmp, emBig5HkscsNonBmp,
    emJisxCommon, emJisx0213Bmp, emJisx0213Emp, emCp932Ext, emCp949, emBig5,
    emCp950Ext);

  TEncMap = array[0..$FFFF] of Word;
  PEncMap = ^TEncMap;

var
  EncMaps: array[TEncMapKind] of PEncMap;
  EncMapLock: TRTLCriticalSection;

{ TRYMAP_DEC: the character of two bytes }
function TryDec(const Map: TDecMap; out Uni: Integer; C1, C2: Integer): Boolean;
var
  Idx: PCjkIndex;
begin
  Uni := UNIINV;
  if (C1 < Map.Lo) or (C1 > Map.Hi) then
    Exit(False);
  Idx := Map.Index + (C1 - Map.Lo);
  if (C2 < Idx^.Bottom) or (C2 > Idx^.Top) then
    Exit(False);
  Uni := Map.Data[Idx^.Ofs + C2 - Idx^.Bottom];
  Result := Uni <> UNIINV;
end;

{ the place of two bytes of Big5-HKSCS in the hints }
function Bh2s(C1, C2: Integer): Integer;
begin
  Result := (C1 - $87) * ($FE - $40 + 1) + (C2 - $40);
end;

{ whether a character of the HKSCS table is above U+20000 }
function HkscsHint(C1, C2: Integer): Boolean;
var
  S, Hint: Integer;
begin
  S := Bh2s(C1, C2);
  if S >= Bh2s($F9, $D6) then
  begin
    Dec(S, Bh2s($F9, $D6));
    Hint := HKSCS_PHINT_21924[S shr 3];
  end
  else if S >= Bh2s($C6, $A1) then
  begin
    Dec(S, Bh2s($C6, $A1));
    Hint := HKSCS_PHINT_12130[S shr 3];
  end
  else
    Hint := HKSCS_PHINT_0[S shr 3];
  Result := (Hint and (1 shl (S and 7))) <> 0;
end;

{ the reverse of one or two tables, and what is different in CPython }
function BuildEncMap(Kind: TEncMapKind): PEncMap;
var
  Map: PEncMap;

  { Hkscs: -1 for any table, 0 and 1 for the two halves of HKSCS }
  procedure AddReverse(const Dec: TDecMap; Bits: Integer; Hkscs: Integer = -1);
  var
    C1, C2, Uni: Integer;
  begin
    for C1 := Dec.Lo to Dec.Hi do
      for C2 := Dec.Index[C1 - Dec.Lo].Bottom to Dec.Index[C1 - Dec.Lo].Top do
        if TryDec(Dec, Uni, C1, C2) and
          { the first place of a character counts }
          (Map^[Uni] = NOCHAR) and
          ((Hkscs < 0) or (HkscsHint(C1, C2) = (Hkscs = 1))) then
          Map^[Uni] := (C1 shl 8) or C2 or Bits;
  end;

  procedure Change(const Diff: array of Word);
  var
    I: Integer;
  begin
    for I := 0 to High(Diff) div 2 do
      Map^[Diff[2 * I]] := Diff[2 * I + 1];
  end;

begin
  New(Map);
  FillWord(Map^, Length(Map^), NOCHAR);
  case Kind of
    emGbCommon:
    begin
      AddReverse(MAP_GB2312, 0);
      AddReverse(MAP_GBKEXT, $8000);
    end;
    emGb18030Ext:
      AddReverse(MAP_GB18030EXT, 0);
    emBig5HkscsBmp:
    begin
      AddReverse(MAP_BIG5HKSCS, 0, 0);
      Change(ENC_BIG5HKSCS_BMP_DIFF);
    end;
    emBig5HkscsNonBmp:
      AddReverse(MAP_BIG5HKSCS, 0, 1);
    emJisxCommon:
    begin
      AddReverse(MAP_JISX0208, 0);
      AddReverse(MAP_JISX0212, $8000);
    end;
    emJisx0213Bmp:
    begin
      AddReverse(MAP_JISX0213_1_BMP, 0);
      AddReverse(MAP_JISX0213_2_BMP, $8000);
      Change(ENC_JISX0213_BMP_DIFF);
    end;
    emJisx0213Emp:
    begin
      AddReverse(MAP_JISX0213_1_EMP, 0);
      AddReverse(MAP_JISX0213_2_EMP, $8000);
    end;
    emCp932Ext:
    begin
      AddReverse(MAP_CP932EXT, 0);
      Change(ENC_CP932EXT_DIFF);
    end;
    emCp949:
    begin
      AddReverse(MAP_KSX1001, 0);
      AddReverse(MAP_CP949EXT, $8000);
    end;
    emBig5:
    begin
      AddReverse(MAP_BIG5, 0);
      Change(ENC_BIG5_DIFF);
    end;
    emCp950Ext:
    begin
      AddReverse(MAP_CP950EXT, 0);
      Change(ENC_CP950EXT_DIFF);
    end;
  end;
  Result := Map;
end;

{ TRYMAP_ENC: the bytes of a character }
function TryEnc(Kind: TEncMapKind; out Code: Integer; Uni: Integer): Boolean;
var
  Map: PEncMap;
begin
  Map := EncMaps[Kind];
  if Map = nil then
  begin
    { other threads may want it at the same time }
    EnterCriticalSection(EncMapLock);
    try
      Map := EncMaps[Kind];
      if Map = nil then
      begin
        Map := BuildEncMap(Kind);
        { complete before anybody can see it }
        WriteBarrier;
        EncMaps[Kind] := Map;
      end;
    finally
      LeaveCriticalSection(EncMapLock);
    end;
  end;
  Code := Map^[Uni];
  Result := Code <> NOCHAR;
end;

{ the bytes of two characters that belong together, or of the first one alone
  with 0 as Modifier; DBCINV when there are none }
function FindPairEncMap(Body, Modifier: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
  Value: LongWord;
begin
  Result := DBCINV;
  { ucs2_t in C, so only 16 bits of the second one count }
  Value := (LongWord(Body) shl 16) or LongWord(Modifier and $FFFF);
  Lo := 0;
  Hi := High(PAIR_JISX0213);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Value < PAIR_JISX0213[Mid].Uniseq then
      Hi := Mid - 1
    else if Value > PAIR_JISX0213[Mid].Uniseq then
      Lo := Mid + 1
    else
      Exit(PAIR_JISX0213[Mid].Code);
  end;
end;

{ the reverse: two characters from one pair of bytes }
function TryDecPair(out Uni: LongWord; C1, C2: Integer): Boolean;
var
  I: Integer;
begin
  Uni := 0;
  for I := 0 to High(PAIR_JISX0213) do
    if (PAIR_JISX0213[I].Code = (C1 shl 8) or C2) and
      ((PAIR_JISX0213[I].Uniseq and $FFFF) <> 0) then
    begin
      Uni := PAIR_JISX0213[I].Uniseq;
      Exit(True);
    end;
  Result := False;
end;

{ ---- output ---- }

{ OUTCHAR }
procedure OutChar(var W: TCjkWriter; Cp: Integer);
var
  T: string[4];
begin
  if Cp < $80 then
    T := Chr(Cp)
  else if Cp < $800 then
    T := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    T := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    T := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
  { make room for much more than is needed now }
  if W.Len + Length(T) > Length(W.S) then
    SetLength(W.S, 2 * Length(W.S) + 32);
  Move(T[1], W.S[W.Len + 1], Length(T));
  Inc(W.Len, Length(T));
end;

{ OUTCHAR2 }
procedure OutChar2(var W: TCjkWriter; Cp1, Cp2: Integer);
begin
  OutChar(W, Cp1);
  OutChar(W, Cp2);
end;

procedure OutText(var W: TCjkWriter; const S: string);
begin
  if S = '' then
    Exit;
  if W.Len + Length(S) > Length(W.S) then
    SetLength(W.S, 2 * Length(W.S) + Length(S));
  Move(S[1], W.S[W.Len + 1], Length(S));
  Inc(W.Len, Length(S));
end;

{ WRITEBYTE1 to WRITEBYTE4 }
procedure WriteBytes(var W: TCjkOutput; const Bytes: array of Integer);
var
  I: Integer;
begin
  if W.Len + Length(Bytes) > Length(W.B) then
    SetLength(W.B, 2 * Length(W.B) + Length(Bytes) + 32);
  for I := 0 to High(Bytes) do
  begin
    W.B[W.Len] := Bytes[I] and $FF;
    Inc(W.Len);
  end;
end;

{ two bytes in one number }
procedure WriteCode(var W: TCjkOutput; Code: Integer);
begin
  WriteBytes(W, [Code shr 8, Code and $FF]);
end;

{ ---- Chinese, _codecs_cn.c ---- }

{ GBK_DECODE. Three places differ between gb2312 and gbk:
    A1A4: U+30FB in gb2312, U+00B7 in gbk
    A1AA: U+2015 in gb2312, U+2014 in gbk
    A844: nothing in gb2312, U+2015 in gbk }
function GbkDecode(C1, C2: Integer; out Uni: Integer): Boolean;
begin
  Result := True;
  if (C1 = $A1) and (C2 = $AA) then
    Uni := $2014
  else if (C1 = $A8) and (C2 = $44) then
    Uni := $2015
  else if (C1 = $A1) and (C2 = $A4) then
    Uni := $00B7
  else if not TryDec(MAP_GB2312, Uni, C1 xor $80, C2 xor $80) then
    Result := TryDec(MAP_GBKEXT, Uni, C1, C2);
end;

{ GBK_ENCODE }
function GbkEncode(C: Integer; out Code: Integer): Boolean;
begin
  Result := True;
  if C = $2014 then
    Code := $A1AA
  else if C = $2015 then
    Code := $A844
  else if C = $00B7 then
    Code := $A1A4
  else
  begin
    Code := NOCHAR;
    Result := (C <> $30FB) and TryEnc(emGbCommon, Code, C);
  end;
end;

function Gb2312Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not TryEnc(emGbCommon, Code, C) then
        Exit(1);
      { the highest bit marks what only gbk has }
      if (Code and $8000) <> 0 then
        Exit(1);
      WriteCode(W, Code or $8080);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function Gb2312Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if not TryDec(MAP_GB2312, Decoded, C xor $80, Data[P + 1] xor $80) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

function GbkEncodeText(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not GbkEncode(C, Code) then
        Exit(1);
      { the highest bit is set for gbk, and not for gb2312 }
      if (Code and $8000) <> 0 then
        WriteCode(W, Code)
      else
        WriteCode(W, Code or $8080);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function GbkDecodeText(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if not GbkDecode(C, Data[P + 1], Decoded) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

{ four bytes from the number of a character: a digit, a byte from $81, a
  digit, and what is left }
procedure WriteGb18030(var W: TCjkOutput; Tc, First: Integer);
var
  B2, B3, B4: Integer;
begin
  B4 := Tc mod 10 + $30;
  Tc := Tc div 10;
  B3 := Tc mod 126 + $81;
  Tc := Tc div 126;
  B2 := Tc mod 10 + $30;
  Tc := Tc div 10;
  WriteBytes(W, [Tc + First, B2, B3, B4]);
end;

function Gb18030Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code, I: Integer;
  Found: Boolean;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else if C >= $10000 then
      WriteGb18030(W, C - $10000, $90)
    else if GbkEncode(C, Code) or TryEnc(emGb18030Ext, Code, C) then
    begin
      if (Code and $8000) <> 0 then
        WriteCode(W, Code)      { gbk or the extension of gb18030 }
      else
        WriteCode(W, Code or $8080);
    end
    else
    begin
      { all others have four bytes, counted through the gaps }
      Found := False;
      for I := 0 to High(GB18030_RANGES) do
        if (GB18030_RANGES[I].First <> 0) and
          (GB18030_RANGES[I].First <= C) and (C <= GB18030_RANGES[I].Last) then
        begin
          WriteGb18030(W, C - GB18030_RANGES[I].First + GB18030_RANGES[I].Base,
            $81);
          Found := True;
          Break;
        end;
      if not Found then
        Exit(1);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function Gb18030Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, C3, C4, Decoded, LSeq, I: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    C2 := Data[P + 1];
    { a digit in the second place means four bytes }
    if (C2 >= $30) and (C2 <= $39) then
    begin
      if P + 4 > Length(Data) then
        Exit(MBERR_TOOFEW);
      C3 := Data[P + 2];
      C4 := Data[P + 3];
      if (C < $81) or (C > $FE) or (C3 < $81) or (C3 > $FE) or (C4 < $30) or
        (C4 > $39) then
        Exit(1);
      Dec(C, $81);
      Dec(C2, $30);
      Dec(C3, $81);
      Dec(C4, $30);
      if C < 4 then
      begin
        { U+0080 to U+FFFF }
        LSeq := (C * 10 + C2) * 1260 + C3 * 10 + C4;
        if LSeq < 39420 then
        begin
          I := 0;
          while LSeq >= GB18030_RANGES[I + 1].Base do
            Inc(I);
          OutChar(W, GB18030_RANGES[I].First - GB18030_RANGES[I].Base + LSeq);
          Inc(P, 4);
          Continue;
        end;
      end
      else if C >= 15 then
      begin
        { U+10000 to U+10FFFF }
        LSeq := $10000 + ((C - 15) * 10 + C2) * 1260 + C3 * 10 + C4;
        if LSeq <= $10FFFF then
        begin
          OutChar(W, LSeq);
          Inc(P, 4);
          Continue;
        end;
      end;
      Exit(1);
    end;
    if not GbkDecode(C, C2, Decoded) and
      not TryDec(MAP_GB18030EXT, Decoded, C, C2) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

{ hz: a tilde and a brace change between ASCII and gb2312. The first byte of the state
  tells which one is on }
procedure HzStateInit(var State: TMultibyteState);
begin
  State[0] := 0;
end;

procedure HzEncodeReset(var State: TMultibyteState; var W: TCjkOutput);
begin
  if State[0] <> 0 then
  begin
    WriteBytes(W, [Ord('~'), Ord('}')]);
    State[0] := 0;
  end;
end;

function HzEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      HzEncodeReset(State, W);
      WriteBytes(W, [C]);
      { a tilde is written twice }
      if C = Ord('~') then
        WriteBytes(W, [C]);
      Inc(P);
      Continue;
    end;
    if C > $FFFF then
      Exit(1);
    if not TryEnc(emGbCommon, Code, C) then
      Exit(1);
    { only gbk has it }
    if (Code and $8000) <> 0 then
      Exit(1);
    if State[0] = 0 then
    begin
      WriteBytes(W, [Ord('~'), Ord('{')]);
      State[0] := 1;
    end;
    WriteCode(W, Code);
    Inc(P);
  end;
  Result := 0;
end;

function HzDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C = Ord('~') then
    begin
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      C2 := Data[P + 1];
      if (C2 = Ord('~')) and (State[0] = 0) then
        OutChar(W, Ord('~'))
      else if (C2 = Ord('{')) and (State[0] = 0) then
        State[0] := 1                    { gb2312 from here on }
      else if (C2 = 10) and (State[0] = 0) then
        { the line goes on }
      else if (C2 = Ord('}')) and (State[0] = 1) then
        State[0] := 0                    { ASCII again }
      else
        Exit(1);
      Inc(P, 2);
      Continue;
    end;
    if (C and $80) <> 0 then
      Exit(1);
    if State[0] = 0 then
    begin
      OutChar(W, C);
      Inc(P);
    end
    else
    begin
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      if not TryDec(MAP_GB2312, Decoded, C, Data[P + 1]) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 2);
    end;
  end;
  Result := 0;
end;

{ ---- Taiwan, _codecs_tw.c ---- }

function Big5Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not TryEnc(emBig5, Code, C) then
        Exit(1);
      WriteCode(W, Code);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function Big5Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if not TryDec(MAP_BIG5, Decoded, C, Data[P + 1]) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

function Cp950Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      { what Windows has in other places comes first }
      if not TryEnc(emCp950Ext, Code, C) and not TryEnc(emBig5, Code, C) then
        Exit(1);
      WriteCode(W, Code);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function Cp950Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if not TryDec(MAP_CP950EXT, Decoded, C, Data[P + 1]) and
      not TryDec(MAP_BIG5, Decoded, C, Data[P + 1]) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

{ ---- Hong Kong, _codecs_hk.c ---- }

const
  { U+00CA and U+00EA with U+0304 or U+030C behind them. U+00CA alone is
    8866, and U+00EA alone is 88A7 }
  BIG5HKSCS_PAIRENC_TABLE: array[0..3] of Word = ($8862, $8864, $88A3, $88A5);

function Big5HkscsEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, C2, Code, InSize: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      WriteBytes(W, [C]);
      Inc(P);
      Continue;
    end;
    InSize := 1;
    if C < $10000 then
    begin
      if TryEnc(emBig5HkscsBmp, Code, C) then
      begin
        if Code = MULTIC then
        begin
          C2 := 0;
          if P < High(Data) then
            C2 := Data[P + 1];
          if (P < High(Data)) and ((C and $FFDF) = $00CA) and
            ((C2 and $FFF7) = $0304) then
          begin
            Code := BIG5HKSCS_PAIRENC_TABLE[((C shr 4) or (C2 shr 3)) and 3];
            InSize := 2;
          end
          else if (P = High(Data)) and not Flush then
            { the next character may belong to it }
            Exit(MBERR_TOOFEW)
          else if C = $CA then
            Code := $8866
          else
            Code := $88A7;
        end;
      end
      else if not TryEnc(emBig5, Code, C) then
        Exit(1);
    end
    else if (C < $20000) or (C >= $30000) then
      Exit(InSize)
    else if not TryEnc(emBig5HkscsNonBmp, Code, C and $FFFF) then
      Exit(InSize);
    WriteCode(W, Code);
    Inc(P, InSize);
  end;
  Result := 0;
end;

function Big5HkscsDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    C2 := Data[P + 1];
    { big5 itself, but for the rows that HKSCS has filled in another way }
    if ((C < $C6) or (C > $C8) or ((C < $C7) and (C2 < $A1))) and
      TryDec(MAP_BIG5, Decoded, C, C2) then
    begin
      OutChar(W, Decoded);
      Inc(P, 2);
      Continue;
    end;
    if TryDec(MAP_BIG5HKSCS, Decoded, C, C2) then
    begin
      { a hint tells which characters are in the plane for rare ones }
      if HkscsHint(C, C2) then
        Decoded := Decoded or $20000;
      OutChar(W, Decoded);
      Inc(P, 2);
      Continue;
    end;
    { these four are two characters each }
    case (C shl 8) or C2 of
      $8862: OutChar2(W, $00CA, $0304);
      $8864: OutChar2(W, $00CA, $030C);
      $88A3: OutChar2(W, $00EA, $0304);
      $88A5: OutChar2(W, $00EA, $030C);
    else
      Exit(1);
    end;
    Inc(P, 2);
  end;
  Result := 0;
end;

{ ---- Japanese, _codecs_jp.c and alg_jisx0201.h ---- }

{ JISX0201_R_ENCODE: ASCII, but with a yen sign and an overline }
function Jisx0201REncode(C: Integer; out Code: Integer): Boolean;
begin
  Result := True;
  Code := NOCHAR;
  if (C < $80) and (C <> $5C) and (C <> $7E) then
    Code := C
  else if C = $00A5 then
    Code := $5C
  else if C = $203E then
    Code := $7E
  else
    Result := False;
end;

{ JISX0201_K_ENCODE: the half width katakana }
function Jisx0201KEncode(C: Integer; out Code: Integer): Boolean;
begin
  Result := (C >= $FF61) and (C <= $FF9F);
  if Result then
    Code := C - $FEC0
  else
    Code := NOCHAR;
end;

{ JISX0201_R_DECODE }
function Jisx0201RDecode(C: Integer; out Uni: Integer): Boolean;
begin
  Result := C < $80;
  Uni := C;
  if C = $5C then
    Uni := $00A5
  else if C = $7E then
    Uni := $203E;
end;

{ JISX0201_K_DECODE }
function Jisx0201KDecode(C: Integer; out Uni: Integer): Boolean;
begin
  Result := (C >= $A1) and (C <= $DF);
  Uni := $FEC0 + C;
end;

{ emu_jisx0213_2000.h: characters that JIS X 0213 got only in 2004 }
function EmulateEncodeInvalid(Config, C: Integer): Boolean;
begin
  Result := False;
  if Config = 2000 then
    case C of
      $9B1C, $4FF1, $525D, $541E, $5653, $59F8, $5C5B, $5E77, $7626, $7E6B,
      $20B9F:
        Result := True;
    end;
end;

function EmulateDecodeInvalid(Config, C1, C2: Integer): Boolean;
begin
  Result := False;
  if Config = 2000 then
    case (C1 shl 8) or C2 of
      $2E21, $2F7E, $4F54, $4F7E, $7427, $7E7A, $7E7B, $7E7C, $7E7D, $7E7E:
        Result := True;
    end;
end;

{ the two bytes of a row and a column in Shift JIS }
procedure WriteSjis(var W: TCjkOutput; C1, C2: Integer);
begin
  { two rows share one first byte }
  if (C1 and 1) <> 0 then
    Inc(C2, $5E);
  C1 := C1 shr 1;
  if C1 < $1F then
    Inc(C1, $81)
  else
    Inc(C1, $C1);
  if C2 < $3F then
    Inc(C2, $40)
  else
    Inc(C2, $41);
  WriteBytes(W, [C1, C2]);
end;

{ the way back: the row from 0, and the column from $21; False for a second
  byte that is not possible }
function SjisRow(var C1, C2: Integer): Boolean;
begin
  Result := (C2 >= $40) and (C2 <> $7F) and (C2 <= $FC);
  if not Result then
    Exit;
  if C1 < $E0 then
    Dec(C1, $81)
  else
    Dec(C1, $C1);
  if C2 < $80 then
    Dec(C2, $40)
  else
    Dec(C2, $41);
  C1 := 2 * C1;
  if C2 >= $5E then
  begin
    Inc(C1);
    Dec(C2, $5E);
  end;
  Inc(C2, $21);
end;

function Cp932Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code, C2: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C <= $80 then
      WriteBytes(W, [C])
    else if (C >= $FF61) and (C <= $FF9F) then
      WriteBytes(W, [C - $FEC0])
    { four places that Windows uses }
    else if C = $F8F0 then
      WriteBytes(W, [$A0])
    else if (C >= $F8F1) and (C <= $F8F3) then
      WriteBytes(W, [C - $F8F1 + $FD])
    else if C > $FFFF then
      Exit(1)
    else if TryEnc(emCp932Ext, Code, C) then
      WriteCode(W, Code)
    else if TryEnc(emJisxCommon, Code, C) then
    begin
      { JIS X 0212 has no place here }
      if (Code and $8000) <> 0 then
        Exit(1);
      WriteSjis(W, (Code shr 8) - $21, (Code and $FF) - $21);
    end
    else if (C >= $E000) and (C < $E758) then
    begin
      { the area for characters of the user }
      C2 := (C - $E000) mod 188;
      if C2 < $3F then
        Inc(C2, $40)
      else
        Inc(C2, $41);
      WriteBytes(W, [(C - $E000) div 188 + $F0, C2]);
    end
    else
      Exit(1);
    Inc(P);
  end;
  Result := 0;
end;

function Cp932Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if (C <= $80) or ((C >= $A0) and (C <= $DF)) or (C >= $FD) then
    begin
      if C <= $80 then
        OutChar(W, C)
      else if C = $A0 then
        OutChar(W, $F8F0)
      else if C <= $DF then
        OutChar(W, $FEC0 + C)              { half width katakana }
      else
        OutChar(W, $F8F1 - $FD + C);       { Windows }
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    C2 := Data[P + 1];
    if TryDec(MAP_CP932EXT, Decoded, C, C2) then
      OutChar(W, Decoded)
    else if ((C >= $81) and (C <= $9F)) or ((C >= $E0) and (C <= $EA)) then
    begin
      if not SjisRow(C, C2) then
        Exit(1);
      if not TryDec(MAP_JISX0208, Decoded, C + $21, C2) then
        Exit(1);
      OutChar(W, Decoded);
    end
    else if (C >= $F0) and (C <= $F9) and (C2 >= $40) and (C2 <> $7F) and
      (C2 <= $FC) then
    begin
      if C2 < $80 then
        Dec(C2, $40)
      else
        Dec(C2, $41);
      OutChar(W, $E000 + 188 * (C - $F0) + C2);
    end
    else
      Exit(1);
    Inc(P, 2);
  end;
  Result := 0;
end;

{ the bytes of a character that may join with the next one, for the
  encoders with JIS X 0213; False when the encoder has to wait (Err is
  MBERR_TOOFEW) or cannot write it (Err is 1) }
function Jisx0213Multi(const Data: TIntArray; P: Integer; Flush: Boolean;
  out Code, InSize, Err: Integer): Boolean;
begin
  InSize := 1;
  Err := 0;
  Code := DBCINV;
  if P = High(Data) then
  begin
    if not Flush then
    begin
      Err := MBERR_TOOFEW;
      Exit(False);
    end;
  end
  else
  begin
    Code := FindPairEncMap(Data[P], Data[P + 1]);
    if Code <> DBCINV then
    begin
      InSize := 2;
      Exit(True);
    end;
  end;
  { alone }
  Code := FindPairEncMap(Data[P], 0);
  Result := Code <> DBCINV;
  if not Result then
    Err := 1;
end;

function EucJis2004Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code, InSize, Err: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      WriteBytes(W, [C]);
      Inc(P);
      Continue;
    end;
    InSize := 1;
    if EmulateEncodeInvalid(Codec^.Config, C) then
      Exit(1);
    if C <= $FFFF then
    begin
      if (Codec^.Config = 2000) and (C = $9B1D) then
        Code := $8000 or $7D3B
      else if TryEnc(emJisx0213Bmp, Code, C) then
      begin
        if (Code = MULTIC) and
          not Jisx0213Multi(Data, P, Flush, Code, InSize, Err) then
          Exit(Err);
      end
      else if TryEnc(emJisxCommon, Code, C) then
        { found }
      else if (C >= $FF61) and (C <= $FF9F) then
      begin
        { half width katakana }
        WriteBytes(W, [$8E, C - $FEC0]);
        Inc(P);
        Continue;
      end
      { the full width backslash and tilde }
      else if C = $FF3C then
        Code := $2140
      else if C = $FF5E then
        Code := $2232
      else
        Exit(1);
    end
    else if (C shr 16) = (EMPBASE shr 16) then
    begin
      if not TryEnc(emJisx0213Emp, Code, C and $FFFF) then
        Exit(InSize);
    end
    else
      Exit(InSize);
    if (Code and $8000) <> 0 then
      { the second plane, or JIS X 0212 }
      WriteBytes(W, [$8F, Code shr 8, (Code and $FF) or $80])
    else
      WriteCode(W, Code or $8080);
    Inc(P, InSize);
  end;
  Result := 0;
end;

function EucJis2004Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, C3, Decoded: Integer;
  Pair: LongWord;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if C = $8E then
    begin
      { half width katakana }
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      if not Jisx0201KDecode(Data[P + 1], Decoded) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 2);
    end
    else if C = $8F then
    begin
      { the second plane of JIS X 0213, or JIS X 0212 }
      if P + 3 > Length(Data) then
        Exit(MBERR_TOOFEW);
      C2 := Data[P + 1] xor $80;
      C3 := Data[P + 2] xor $80;
      if (Codec^.Config = 2000) and (C2 = $7D) and (C3 = $3B) then
        OutChar(W, $9B1D)
      else if TryDec(MAP_JISX0213_2_BMP, Decoded, C2, C3) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_2_EMP, Decoded, C2, C3) then
        OutChar(W, EMPBASE or Decoded)
      else if TryDec(MAP_JISX0212, Decoded, C2, C3) then
        OutChar(W, Decoded)
      else
        Exit(1);
      Inc(P, 3);
    end
    else
    begin
      { the first plane }
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      C := C xor $80;
      C2 := Data[P + 1] xor $80;
      if EmulateDecodeInvalid(Codec^.Config, C, C2) then
        Exit(2);
      if (C = $21) and (C2 = $40) then
        OutChar(W, $FF3C)
      else if (C = $22) and (C2 = $32) then
        OutChar(W, $FF5E)
      else if TryDec(MAP_JISX0208, Decoded, C, C2) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_1_BMP, Decoded, C, C2) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_1_EMP, Decoded, C, C2) then
        OutChar(W, EMPBASE or Decoded)
      else if TryDecPair(Pair, C, C2) then
        OutChar2(W, Pair shr 16, Pair and $FFFF)
      else
        Exit(1);
      Inc(P, 2);
    end;
  end;
  Result := 0;
end;

function EucJpEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else if C > $FFFF then
      Exit(1)
    else if TryEnc(emJisxCommon, Code, C) or (C = $FF3C) then
    begin
      { the full width backslash }
      if C = $FF3C then
        Code := $2140;
      if (Code and $8000) <> 0 then
        { JIS X 0212 }
        WriteBytes(W, [$8F, Code shr 8, (Code and $FF) or $80])
      else
        WriteCode(W, Code or $8080);
    end
    else if (C >= $FF61) and (C <= $FF9F) then
      WriteBytes(W, [$8E, C - $FEC0])
    { the yen sign and the overline }
    else if C = $A5 then
      WriteBytes(W, [$5C])
    else if C = $203E then
      WriteBytes(W, [$7E])
    else
      Exit(1);
    Inc(P);
  end;
  Result := 0;
end;

function EucJpDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if C = $8E then
    begin
      { half width katakana }
      if not Jisx0201KDecode(Data[P + 1], Decoded) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 2);
    end
    else if C = $8F then
    begin
      if P + 3 > Length(Data) then
        Exit(MBERR_TOOFEW);
      if not TryDec(MAP_JISX0212, Decoded, Data[P + 1] xor $80,
        Data[P + 2] xor $80) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 3);
    end
    else
    begin
      if (C = $A1) and (Data[P + 1] = $C0) then
        OutChar(W, $FF3C)
      else if TryDec(MAP_JISX0208, Decoded, C xor $80, Data[P + 1] xor $80) then
        OutChar(W, Decoded)
      else
        Exit(1);
      Inc(P, 2);
    end;
  end;
  Result := 0;
end;

function ShiftJisEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else if C = $00A5 then
      WriteBytes(W, [$5C])
    else if C = $203E then
      WriteBytes(W, [$7E])
    else if Jisx0201KEncode(C, Code) then
      WriteBytes(W, [Code])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not TryEnc(emJisxCommon, Code, C) then
      begin
        { the full width backslash }
        if C <> $FF3C then
          Exit(1);
        Code := $2140;
      end;
      { JIS X 0212 has no place here }
      if (Code and $8000) <> 0 then
        Exit(1);
      WriteSjis(W, (Code shr 8) - $21, (Code and $FF) - $21);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function ShiftJisDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
    end
    else if Jisx0201KDecode(C, Decoded) then
    begin
      OutChar(W, Decoded);
      Inc(P);
    end
    else if ((C >= $81) and (C <= $9F)) or ((C >= $E0) and (C <= $EA)) then
    begin
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      C2 := Data[P + 1];
      if not SjisRow(C, C2) then
        Exit(1);
      if (C = 0) and (C2 = $40) then
        Decoded := $FF3C                  { the full width backslash }
      else if not TryDec(MAP_JISX0208, Decoded, C + $21, C2) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 2);
    end
    else
      Exit(1);
  end;
  Result := 0;
end;

function ShiftJis2004Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code, InSize, Err, C1: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if Jisx0201REncode(C, Code) or Jisx0201KEncode(C, Code) then
    begin
      WriteBytes(W, [Code]);
      Inc(P);
      Continue;
    end;
    InSize := 1;
    if EmulateEncodeInvalid(Codec^.Config, C) then
      Exit(1);
    if C <= $FFFF then
    begin
      if (Codec^.Config = 2000) and (C = $9B1D) then
        Code := $8000 or $7D3B
      else if TryEnc(emJisx0213Bmp, Code, C) then
      begin
        if (Code = MULTIC) and
          not Jisx0213Multi(Data, P, Flush, Code, InSize, Err) then
          Exit(Err);
      end
      else if TryEnc(emJisxCommon, Code, C) then
      begin
        { JIS X 0212 has no place here }
        if (Code and $8000) <> 0 then
          Exit(1);
      end
      else
        Exit(1);
    end
    else if (C shr 16) = (EMPBASE shr 16) then
    begin
      if not TryEnc(emJisx0213Emp, Code, C and $FFFF) then
        Exit(InSize);
    end
    else
      Exit(InSize);
    C1 := Code shr 8;
    if (C1 and $80) <> 0 then
    begin
      { the rows of the second plane fill what the first one leaves }
      if C1 >= $EE then
        Dec(C1, $87)
      else if (C1 >= $AC) or (C1 = $A8) then
        Dec(C1, $49)
      else
        Dec(C1, $43);
    end
    else
      Dec(C1, $21);
    WriteSjis(W, C1, (Code and $FF) - $21);
    Inc(P, InSize);
  end;
  Result := 0;
end;

function ShiftJis2004Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, Decoded: Integer;
  Pair: LongWord;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if Jisx0201RDecode(C, Decoded) or Jisx0201KDecode(C, Decoded) then
    begin
      OutChar(W, Decoded);
      Inc(P);
      Continue;
    end;
    if not (((C >= $81) and (C <= $9F)) or ((C >= $E0) and (C <= $FC))) then
      Exit(1);
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    C2 := Data[P + 1];
    if not SjisRow(C, C2) then
      Exit(1);
    if C < $5E then
    begin
      { the first plane }
      Inc(C, $21);
      if EmulateDecodeInvalid(Codec^.Config, C, C2) then
        Exit(2);
      if TryDec(MAP_JISX0208, Decoded, C, C2) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_1_BMP, Decoded, C, C2) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_1_EMP, Decoded, C, C2) then
        OutChar(W, EMPBASE or Decoded)
      else if TryDecPair(Pair, C, C2) then
        OutChar2(W, Pair shr 16, Pair and $FFFF)
      else
        Exit(1);
    end
    else
    begin
      { the second plane }
      if C >= $67 then
        Inc(C, $07)
      else if (C >= $63) or (C = $5F) then
        Dec(C, $37)
      else
        Dec(C, $3D);
      if (Codec^.Config = 2000) and (C = $7D) and (C2 = $3B) then
        OutChar(W, $9B1D)
      else if TryDec(MAP_JISX0213_2_BMP, Decoded, C, C2) then
        OutChar(W, Decoded)
      else if TryDec(MAP_JISX0213_2_EMP, Decoded, C, C2) then
        OutChar(W, EMPBASE or Decoded)
      else
        Exit(1);
    end;
    Inc(P, 2);
  end;
  Result := 0;
end;

{ ---- Korean, _codecs_kr.c ---- }

const
  { a syllable that KS X 1001 lacks is written as its letters, each with
    this byte before it }
  EUCKR_JAMO_FIRSTBYTE = $A4;
  EUCKR_JAMO_FILLER = $D4;
  { no letter, in CGK2U_CHOSEONG and CGK2U_JONGSEONG }
  CGK_NONE = 127;
  { nothing, and no letter in this place, in the tables of johab }
  JOHAB_NONE = 255;
  JOHAB_FILL = 253;
  U2CGK_CHOSEONG: array[0..18] of Byte = (
    $a1, $a2, $a4, $a7, $a8, $a9, $b1, $b2, $b3, $b5, $b6, $b7, $b8, $b9,
    $ba, $bb, $bc, $bd, $be);
  U2CGK_JUNGSEONG: array[0..20] of Byte = (
    $bf, $c0, $c1, $c2, $c3, $c4, $c5, $c6, $c7, $c8, $c9, $ca, $cb, $cc,
    $cd, $ce, $cf, $d0, $d1, $d2, $d3);
  U2CGK_JONGSEONG: array[0..27] of Byte = (
    $d4, $a1, $a2, $a3, $a4, $a5, $a6, $a7, $a9, $aa, $ab, $ac, $ad, $ae,
    $af, $b0, $b1, $b2, $b4, $b5, $b6, $b7, $b8, $ba, $bb, $bc, $bd, $be);
  CGK2U_CHOSEONG: array[0..29] of Byte = (
    0, 1, 127, 2, 127, 127, 3, 4, 5, 127, 127, 127, 127, 127, 127, 127, 6,
    7, 8, 127, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18);
  CGK2U_JONGSEONG: array[0..29] of Byte = (
    1, 2, 3, 4, 5, 6, 7, 127, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 127,
    18, 19, 20, 21, 22, 127, 23, 24, 25, 26, 27);
  U2JOHABIDX_CHOSEONG: array[0..18] of Byte = (
    $02, $03, $04, $05, $06, $07, $08, $09, $0a, $0b, $0c, $0d, $0e, $0f,
    $10, $11, $12, $13, $14);
  U2JOHABIDX_JUNGSEONG: array[0..20] of Byte = (
    $03, $04, $05, $06, $07, $0a, $0b, $0c, $0d, $0e, $0f, $12, $13, $14,
    $15, $16, $17, $1a, $1b, $1c, $1d);
  U2JOHABIDX_JONGSEONG: array[0..27] of Byte = (
    $01, $02, $03, $04, $05, $06, $07, $08, $09, $0a, $0b, $0c, $0d, $0e,
    $0f, $10, $11, $13, $14, $15, $16, $17, $18, $19, $1a, $1b, $1c, $1d);
  U2JOHABJAMO: array[0..50] of Word = (
    $8841, $8c41, $8444, $9041, $8446, $8447, $9441, $9841, $9c41, $844a,
    $844b, $844c, $844d, $844e, $844f, $8450, $a041, $a441, $a841, $8454,
    $ac41, $b041, $b441, $b841, $bc41, $c041, $c441, $c841, $cc41, $d041,
    $8461, $8481, $84a1, $84c1, $84e1, $8541, $8561, $8581, $85a1, $85c1,
    $85e1, $8641, $8661, $8681, $86a1, $86c1, $86e1, $8741, $8761, $8781,
    $87a1);
  JOHABIDX_CHOSEONG: array[0..31] of Byte = (
    255, 253, $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0a, $0b,
    $0c, $0d, $0e, $0f, $10, $11, $12, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255);
  JOHABIDX_JUNGSEONG: array[0..31] of Byte = (
    255, 255, 253, $00, $01, $02, $03, $04, 255, 255, $05, $06, $07, $08,
    $09, $0a, 255, 255, $0b, $0c, $0d, $0e, $0f, $10, 255, 255, $11, $12,
    $13, $14, 255, 255);
  JOHABIDX_JONGSEONG: array[0..31] of Byte = (
    255, 253, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0a, $0b, $0c,
    $0d, $0e, $0f, $10, 255, $11, $12, $13, $14, $15, $16, $17, $18, $19,
    $1a, $1b, 255, 255);
  JOHABJAMO_CHOSEONG: array[0..31] of Byte = (
    255, 253, $31, $32, $34, $37, $38, $39, $41, $42, $43, $45, $46, $47,
    $48, $49, $4a, $4b, $4c, $4d, $4e, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255);
  JOHABJAMO_JUNGSEONG: array[0..31] of Byte = (
    255, 255, 253, $4f, $50, $51, $52, $53, 255, 255, $54, $55, $56, $57,
    $58, $59, 255, 255, $5a, $5b, $5c, $5d, $5e, $5f, 255, 255, $60, $61,
    $62, $63, 255, 255);
  JOHABJAMO_JONGSEONG: array[0..31] of Byte = (
    255, 253, $31, $32, $33, $34, $35, $36, $37, $39, $3a, $3b, $3c, $3d,
    $3e, $3f, $40, $41, 255, $42, $44, $45, $46, $47, $48, $4a, $4b, $4c,
    $4d, $4e, 255, 255);

function EucKrEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not TryEnc(emCp949, Code, C) then
        Exit(1);
      if (Code and $8000) = 0 then
        WriteCode(W, Code or $8080)
      else
      begin
        { only cp949 has this syllable: KS X 1001:1998 makes it up from a
          filler and three letters }
        Dec(C, $AC00);
        WriteBytes(W, [EUCKR_JAMO_FIRSTBYTE, EUCKR_JAMO_FILLER,
          EUCKR_JAMO_FIRSTBYTE, U2CGK_CHOSEONG[C div 588],
          EUCKR_JAMO_FIRSTBYTE, U2CGK_JUNGSEONG[(C div 28) mod 21],
          EUCKR_JAMO_FIRSTBYTE, U2CGK_JONGSEONG[C mod 28]]);
      end;
    end;
    Inc(P);
  end;
  Result := 0;
end;

function EucKrDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded, Cho, Jung, Jong: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if (C = EUCKR_JAMO_FIRSTBYTE) and (Data[P + 1] = EUCKR_JAMO_FILLER) then
    begin
      { a syllable from its letters }
      if P + 8 > Length(Data) then
        Exit(MBERR_TOOFEW);
      if (Data[P + 2] <> EUCKR_JAMO_FIRSTBYTE) or
        (Data[P + 4] <> EUCKR_JAMO_FIRSTBYTE) or
        (Data[P + 6] <> EUCKR_JAMO_FIRSTBYTE) then
        Exit(1);
      { the first consonant }
      C := Data[P + 3];
      Cho := CGK_NONE;
      if (C >= $A1) and (C <= $BE) then
        Cho := CGK2U_CHOSEONG[C - $A1];
      { the vowel }
      C := Data[P + 5];
      Jung := CGK_NONE;
      if (C >= $BF) and (C <= $D3) then
        Jung := C - $BF;
      { the last consonant, which may be missing }
      C := Data[P + 7];
      Jong := CGK_NONE;
      if C = EUCKR_JAMO_FILLER then
        Jong := 0
      else if (C >= $A1) and (C <= $BE) then
        Jong := CGK2U_JONGSEONG[C - $A1];
      if (Cho = CGK_NONE) or (Jung = CGK_NONE) or (Jong = CGK_NONE) then
        Exit(1);
      OutChar(W, $AC00 + Cho * 588 + Jung * 28 + Jong);
      Inc(P, 8);
    end
    else
    begin
      if not TryDec(MAP_KSX1001, Decoded, C xor $80, Data[P + 1] xor $80) then
        Exit(1);
      OutChar(W, Decoded);
      Inc(P, 2);
    end;
  end;
  Result := 0;
end;

function Cp949Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else
    begin
      if C > $FFFF then
        Exit(1);
      if not TryEnc(emCp949, Code, C) then
        Exit(1);
      { the highest bit is set for cp949, and not for KS X 1001 }
      if (Code and $8000) <> 0 then
        WriteCode(W, Code)
      else
        WriteCode(W, Code or $8080);
    end;
    Inc(P);
  end;
  Result := 0;
end;

function Cp949Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    if not TryDec(MAP_KSX1001, Decoded, C xor $80, Data[P + 1] xor $80) and
      not TryDec(MAP_CP949EXT, Decoded, C, Data[P + 1]) then
      Exit(1);
    OutChar(W, Decoded);
    Inc(P, 2);
  end;
  Result := 0;
end;

function JohabEncode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, Code, C1, C2, T1, T2: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
      WriteBytes(W, [C])
    else if C > $FFFF then
      Exit(1)
    else if (C >= $AC00) and (C <= $D7A3) then
    begin
      { a syllable has five bits for each of its letters }
      Dec(C, $AC00);
      WriteCode(W, $8000 or (U2JOHABIDX_CHOSEONG[C div 588] shl 10) or
        (U2JOHABIDX_JUNGSEONG[(C div 28) mod 21] shl 5) or
        U2JOHABIDX_JONGSEONG[C mod 28]);
    end
    else if (C >= $3131) and (C <= $3163) then
      WriteCode(W, U2JOHABJAMO[C - $3131])
    else if TryEnc(emCp949, Code, C) then
    begin
      C1 := Code shr 8;
      C2 := Code and $FF;
      if not (((C1 >= $21) and (C1 <= $2C)) or ((C1 >= $4A) and (C1 <= $7D))) or
        (C2 < $21) or (C2 > $7E) then
        Exit(1);
      if C1 < $4A then
        T1 := C1 - $21 + $1B2
      else
        T1 := C1 - $21 + $197;
      T2 := C2 - $21;
      if (T1 and 1) <> 0 then
        Inc(T2, $5E);
      if T2 < $4E then
        Inc(T2, $31)
      else
        Inc(T2, $43);
      WriteBytes(W, [T1 shr 1, T2]);
    end
    else
      Exit(1);
    Inc(P);
  end;
  Result := 0;
end;

function JohabDecode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, C2, CCho, CJung, CJong, ICho, IJung, IJong, T1, T2, Decoded: Integer;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    if P + 2 > Length(Data) then
      Exit(MBERR_TOOFEW);
    C2 := Data[P + 1];
    if C < $D8 then
    begin
      { a syllable or a letter: three times five bits }
      CCho := (C shr 2) and $1F;
      CJung := ((C shl 3) or (C2 shr 5)) and $1F;
      CJong := C2 and $1F;
      ICho := JOHABIDX_CHOSEONG[CCho];
      IJung := JOHABIDX_JUNGSEONG[CJung];
      IJong := JOHABIDX_JONGSEONG[CJong];
      if (ICho = JOHAB_NONE) or (IJung = JOHAB_NONE) or
        (IJong = JOHAB_NONE) then
        Exit(1);
      if ICho = JOHAB_FILL then
      begin
        if IJung = JOHAB_FILL then
        begin
          if IJong = JOHAB_FILL then
            OutChar(W, $3000)
          else
            OutChar(W, $3100 or JOHABJAMO_JONGSEONG[CJong]);
        end
        else if IJong = JOHAB_FILL then
          OutChar(W, $3100 or JOHABJAMO_JUNGSEONG[CJung])
        else
          Exit(1);
      end
      else if IJung = JOHAB_FILL then
      begin
        if IJong <> JOHAB_FILL then
          Exit(1);
        OutChar(W, $3100 or JOHABJAMO_CHOSEONG[CCho]);
      end
      else
      begin
        { no last consonant }
        if IJong = JOHAB_FILL then
          IJong := 0;
        OutChar(W, $AC00 + ICho * 588 + IJung * 28 + IJong);
      end;
    end
    else
    begin
      { KS X 1001 without its syllables and letters }
      if (C = $DF) or (C > $F9) or (C2 < $31) or
        ((C2 >= $80) and (C2 < $91)) or ((C2 and $7F) = $7F) or
        ((C = $DA) and (C2 >= $A1) and (C2 <= $D3)) then
        Exit(1);
      if C < $E0 then
        T1 := 2 * (C - $D9)
      else
        T1 := 2 * C - $197;
      if C2 < $91 then
        T2 := C2 - $31
      else
        T2 := C2 - $43;
      if T2 >= $5E then
      begin
        Inc(T1);
        Dec(T2, $5E);
      end;
      { eight bits only, as in C }
      if not TryDec(MAP_KSX1001, Decoded, (T1 + $21) and $FF, T2 + $21) then
        Exit(1);
      OutChar(W, Decoded);
    end;
    Inc(P, 2);
  end;
  Result := 0;
end;

{ ---- ISO 2022, _codecs_iso2022.c ---- }

{ The state: State[0] to State[3] are the character sets G0 to G3, and
  State[4] holds the two flags }
const
  ESC = $1B;
  SO = $0E;
  SI = $0F;
  LF = $0A;
  MAX_ESCSEQLEN = 16;

  { a character set with two bytes }
  CHARSET_DBCS = $80;
  CHARSET_ISO8859_1 = Ord('A');
  CHARSET_ASCII = Ord('B');
  CHARSET_ISO8859_7 = Ord('F');
  CHARSET_JISX0201_K = Ord('I');
  CHARSET_JISX0201_R = Ord('J');
  CHARSET_GB2312 = Ord('A') or CHARSET_DBCS;
  CHARSET_JISX0208 = Ord('B') or CHARSET_DBCS;
  CHARSET_KSX1001 = Ord('C') or CHARSET_DBCS;
  CHARSET_JISX0212 = Ord('D') or CHARSET_DBCS;
  CHARSET_JISX0213_2000_1 = Ord('O') or CHARSET_DBCS;
  CHARSET_JISX0213_2 = Ord('P') or CHARSET_DBCS;
  CHARSET_JISX0213_2004_1 = Ord('Q') or CHARSET_DBCS;
  CHARSET_JISX0208_O = Ord('@') or CHARSET_DBCS;

  MAP_UNMAPPABLE = $FFFF;
  { for JIS X 0213: the next character decides }
  MAP_MULTIPLE_AVAIL = $FFFE;

  { G1 is in use }
  F_SHIFTED = $01;
  { inside of an escape sequence that is none of ISO 2022 }
  F_ESCTHROUGHOUT = $02;

  { iso2022_config.flags }
  NO_SHIFT = $01;
  USE_G2 = $02;
  USE_JISX0208_EXT = $04;

type
  { how a character set decodes and encodes }
  TIso2022Coder = (icNone, icKsx1001, icJisx0208, icJisx0212, icJisx0201R,
    icJisx0201K, icGb2312, icJisx0213x2000x1, icJisx0213x2000x1PairOnly,
    icJisx0213x2000x2, icJisx0213x2004x1, icJisx0213x2004x1PairOnly,
    icJisx0213x2004x2);

  TIso2022Designation = record
    Mark: Byte;
    { 0 to 2 for G0 to G2 }
    Plane: Byte;
    { one or two bytes }
    Width: Byte;
    Coder: TIso2022Coder;
  end;
  PIso2022Designation = ^TIso2022Designation;

  TIso2022Config = record
    Flags: Integer;
    { up to the one with the mark 0 }
    Designations: array[0..8] of TIso2022Designation;
  end;

const
  { the numbers in TMultibyteCodecDef.Config }
  ISO2022_KR = 0;
  ISO2022_JP = 1;
  ISO2022_JP_1 = 2;
  ISO2022_JP_2 = 3;
  ISO2022_JP_2004 = 4;
  ISO2022_JP_3 = 5;
  ISO2022_JP_EXT = 6;

  ISO2022_CONFIGS: array[ISO2022_KR..ISO2022_JP_EXT] of TIso2022Config = (
    { iso2022_kr }
    (Flags: 0;
     Designations: (
       (Mark: CHARSET_KSX1001; Plane: 1; Width: 2; Coder: icKsx1001),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp }
    (Flags: NO_SHIFT or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0201_R; Plane: 0; Width: 1; Coder: icJisx0201R),
       (Mark: CHARSET_JISX0208_O; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp_1 }
    (Flags: NO_SHIFT or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0212; Plane: 0; Width: 2; Coder: icJisx0212),
       (Mark: CHARSET_JISX0201_R; Plane: 0; Width: 1; Coder: icJisx0201R),
       (Mark: CHARSET_JISX0208_O; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp_2 }
    (Flags: NO_SHIFT or USE_G2 or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0212; Plane: 0; Width: 2; Coder: icJisx0212),
       (Mark: CHARSET_KSX1001; Plane: 0; Width: 2; Coder: icKsx1001),
       (Mark: CHARSET_GB2312; Plane: 0; Width: 2; Coder: icGb2312),
       (Mark: CHARSET_JISX0201_R; Plane: 0; Width: 1; Coder: icJisx0201R),
       (Mark: CHARSET_JISX0208_O; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_ISO8859_1; Plane: 2; Width: 1; Coder: icNone),
       (Mark: CHARSET_ISO8859_7; Plane: 2; Width: 1; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp_2004 }
    (Flags: NO_SHIFT or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0213_2004_1; Plane: 0; Width: 2;
        Coder: icJisx0213x2004x1PairOnly),
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0213_2004_1; Plane: 0; Width: 2;
        Coder: icJisx0213x2004x1),
       (Mark: CHARSET_JISX0213_2; Plane: 0; Width: 2;
        Coder: icJisx0213x2004x2),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp_3 }
    (Flags: NO_SHIFT or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0213_2000_1; Plane: 0; Width: 2;
        Coder: icJisx0213x2000x1PairOnly),
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0213_2000_1; Plane: 0; Width: 2;
        Coder: icJisx0213x2000x1),
       (Mark: CHARSET_JISX0213_2; Plane: 0; Width: 2;
        Coder: icJisx0213x2000x2),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))),
    { iso2022_jp_ext }
    (Flags: NO_SHIFT or USE_JISX0208_EXT;
     Designations: (
       (Mark: CHARSET_JISX0208; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: CHARSET_JISX0212; Plane: 0; Width: 2; Coder: icJisx0212),
       (Mark: CHARSET_JISX0201_R; Plane: 0; Width: 1; Coder: icJisx0201R),
       (Mark: CHARSET_JISX0201_K; Plane: 0; Width: 1; Coder: icJisx0201K),
       (Mark: CHARSET_JISX0208_O; Plane: 0; Width: 2; Coder: icJisx0208),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone),
       (Mark: 0; Plane: 0; Width: 0; Coder: icNone))));

procedure Iso2022EncodeInit(var State: TMultibyteState);
begin
  State[4] := 0;
  State[0] := CHARSET_ASCII;
  State[1] := CHARSET_ASCII;
end;

procedure Iso2022DecodeInit(var State: TMultibyteState);
begin
  State[4] := 0;
  State[0] := CHARSET_ASCII;
  State[1] := CHARSET_ASCII;
  State[2] := CHARSET_ASCII;
end;

procedure Iso2022DecodeReset(var State: TMultibyteState);
begin
  State[0] := CHARSET_ASCII;
  State[4] := State[4] and not F_SHIFTED;
end;

{ SI, when SO was written before }
procedure Unshift(var State: TMultibyteState; var W: TCjkOutput);
begin
  if (State[4] and F_SHIFTED) <> 0 then
  begin
    WriteBytes(W, [SI]);
    State[4] := State[4] and not F_SHIFTED;
  end;
end;

{ make G0 ASCII again }
procedure DesignateAscii(var State: TMultibyteState; var W: TCjkOutput);
begin
  if State[0] <> CHARSET_ASCII then
  begin
    WriteBytes(W, [ESC, Ord('('), Ord('B')]);
    State[0] := CHARSET_ASCII;
  end;
end;

procedure Iso2022EncodeReset(var State: TMultibyteState; var W: TCjkOutput);
begin
  Unshift(State, W);
  DesignateAscii(State, W);
end;

{ jisx0213_encoder. Len is 1 for the first character, 2 for a pair, and -1
  when nothing comes behind it; it gets the number of characters used }
function Jisx0213Encoder(C1, C2: Integer; var Len: Integer;
  Config: Integer): Integer;
begin
  if Len = 1 then
  begin
    if EmulateEncodeInvalid(Config, C1) then
      Exit(MAP_UNMAPPABLE);
    if C1 >= $10000 then
    begin
      if ((C1 shr 16) <> (EMPBASE shr 16)) or
        not TryEnc(emJisx0213Emp, Result, C1 and $FFFF) then
        Result := MAP_UNMAPPABLE;
      Exit;
    end;
    if (Config = 2000) and (C1 = $9B1D) then
      Exit($8000 or $7D3B);
    if TryEnc(emJisx0213Bmp, Result, C1) then
    begin
      if Result = MULTIC then
        Result := MAP_MULTIPLE_AVAIL;
    end
    { JIS X 0212 has no place here }
    else if not TryEnc(emJisxCommon, Result, C1) or
      ((Result and $8000) <> 0) then
      Result := MAP_UNMAPPABLE;
    Exit;
  end;
  if Len = 2 then
  begin
    Result := FindPairEncMap(C1, C2);
    if Result <> DBCINV then
      Exit;
  end;
  { alone after all }
  Len := 1;
  Result := FindPairEncMap(C1, 0);
  if Result = DBCINV then
    Result := MAP_UNMAPPABLE;
end;

{ the encoder of a designation: the bytes of a character in this set, with
  the highest bit off, or MAP_UNMAPPABLE or MAP_MULTIPLE_AVAIL }
function EncodeIn(Coder: TIso2022Coder; C1, C2: Integer;
  var Len: Integer): Integer;
var
  InLen, Config: Integer;
begin
  Result := MAP_UNMAPPABLE;
  case Coder of
    icKsx1001:
      if (C1 >= $10000) or not TryEnc(emCp949, Result, C1) or
        ((Result and $8000) <> 0) then
        Result := MAP_UNMAPPABLE;
    icJisx0208:
      { the full width backslash }
      if C1 = $FF3C then
        Result := $2140
      else if (C1 >= $10000) or not TryEnc(emJisxCommon, Result, C1) or
        ((Result and $8000) <> 0) then
        Result := MAP_UNMAPPABLE;
    icJisx0212:
      if (C1 < $10000) and TryEnc(emJisxCommon, Result, C1) and
        ((Result and $8000) <> 0) then
        Result := Result and $7FFF
      else
        Result := MAP_UNMAPPABLE;
    icGb2312:
      if (C1 >= $10000) or not TryEnc(emGbCommon, Result, C1) or
        ((Result and $8000) <> 0) then
        Result := MAP_UNMAPPABLE;
    icJisx0201R:
      if not Jisx0201REncode(C1, Result) then
        Result := MAP_UNMAPPABLE;
    icJisx0201K:
      if Jisx0201KEncode(C1, Result) then
        Dec(Result, $80)
      else
        Result := MAP_UNMAPPABLE;
    icJisx0213x2000x1, icJisx0213x2000x1PairOnly, icJisx0213x2000x2,
    icJisx0213x2004x1, icJisx0213x2004x1PairOnly, icJisx0213x2004x2:
    begin
      Config := 0;
      if Coder in [icJisx0213x2000x1, icJisx0213x2000x1PairOnly,
        icJisx0213x2000x2] then
        Config := 2000;
      InLen := Len;
      Result := Jisx0213Encoder(C1, C2, Len, Config);
      case Coder of
        { only what takes two characters }
        icJisx0213x2000x1PairOnly, icJisx0213x2004x1PairOnly:
          if InLen = 1 then
          begin
            if Result <> MAP_MULTIPLE_AVAIL then
              Result := MAP_UNMAPPABLE;
          end
          else if (InLen <> 2) or (Len <> 2) then
            Result := MAP_UNMAPPABLE;
        { the first plane }
        icJisx0213x2000x1, icJisx0213x2004x1:
          if (Result <> MAP_MULTIPLE_AVAIL) and ((Result and $8000) <> 0) then
            Result := MAP_UNMAPPABLE;
      else
        { the second plane }
        if (Result <> MAP_UNMAPPABLE) and (Result <> MAP_MULTIPLE_AVAIL) then
          if (Result and $8000) <> 0 then
            Result := Result and $7FFF
          else
            Result := MAP_UNMAPPABLE;
      end;
    end;
  end;
end;

{ the decoder of a designation: the character of one or two bytes, two
  characters in the two halves for a pair, or MAP_UNMAPPABLE }
function DecodeIn(Coder: TIso2022Coder; const Data: TByteArray;
  P: Integer): LongWord;
var
  C1, C2, U: Integer;
  Pair: LongWord;
  Found: Boolean;
begin
  C1 := Data[P];
  C2 := 0;
  if P < High(Data) then
    C2 := Data[P + 1];
  U := MAP_UNMAPPABLE;
  Found := False;
  case Coder of
    icKsx1001:
      Found := TryDec(MAP_KSX1001, U, C1, C2);
    icJisx0212:
      Found := TryDec(MAP_JISX0212, U, C1, C2);
    icGb2312:
      Found := TryDec(MAP_GB2312, U, C1, C2);
    icJisx0201R:
      Found := Jisx0201RDecode(C1, U);
    icJisx0201K:
      Found := Jisx0201KDecode(C1 xor $80, U);
    icJisx0208, icJisx0213x2000x1, icJisx0213x2000x1PairOnly,
    icJisx0213x2004x1, icJisx0213x2004x1PairOnly:
    begin
      if (Coder in [icJisx0213x2000x1, icJisx0213x2000x1PairOnly]) and
        EmulateDecodeInvalid(2000, C1, C2) then
        Exit(MAP_UNMAPPABLE);
      { the full width backslash }
      if (C1 = $21) and (C2 = $40) then
        Exit($FF3C);
      Found := TryDec(MAP_JISX0208, U, C1, C2);
      if not Found and (Coder <> icJisx0208) then
      begin
        Found := TryDec(MAP_JISX0213_1_BMP, U, C1, C2);
        if not Found and TryDec(MAP_JISX0213_1_EMP, U, C1, C2) then
        begin
          U := U or EMPBASE;
          Found := True;
        end;
        if not Found and TryDecPair(Pair, C1, C2) then
          Exit(Pair);
      end;
    end;
    icJisx0213x2000x2, icJisx0213x2004x2:
    begin
      { CPython sets U+9B1D for 7D3B in the older set here, and then looks
        into the tables all the same, so it has no effect }
      Found := TryDec(MAP_JISX0213_2_BMP, U, C1, C2);
      if not Found and TryDec(MAP_JISX0213_2_EMP, U, C1, C2) then
      begin
        U := U or EMPBASE;
        Found := True;
      end;
    end;
  end;
  if Found then
    Result := U
  else
    Result := MAP_UNMAPPABLE;
end;

function Iso2022Encode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TIntArray; var P: Integer; Flush: Boolean;
  var W: TCjkOutput): Integer;
var
  C, C2, Encoded, Len, InSize: Integer;
  Dsg: PIso2022Designation;
begin
  while P <= High(Data) do
  begin
    C := Data[P];
    if C < $80 then
    begin
      DesignateAscii(State, W);
      Unshift(State, W);
      WriteBytes(W, [C]);
      Inc(P);
      Continue;
    end;
    InSize := 1;
    Encoded := MAP_UNMAPPABLE;
    { the first set that has the character }
    Dsg := @ISO2022_CONFIGS[Codec^.Config].Designations[0];
    while Dsg^.Mark <> 0 do
    begin
      Len := 1;
      Encoded := EncodeIn(Dsg^.Coder, C, 0, Len);
      if Encoded = MAP_MULTIPLE_AVAIL then
      begin
        C2 := 0;
        if P = High(Data) then
        begin
          if not Flush then
            Exit(MBERR_TOOFEW);
          Len := -1;
        end
        else
        begin
          C2 := Data[P + 1];
          Len := 2;
        end;
        Encoded := EncodeIn(Dsg^.Coder, C, C2, Len);
        if Encoded <> MAP_UNMAPPABLE then
        begin
          InSize := Len;
          Break;
        end;
      end
      else if Encoded <> MAP_UNMAPPABLE then
        Break;
      Inc(Dsg);
    end;
    if Dsg^.Mark = 0 then
      Exit(1);

    if Dsg^.Plane = 0 then
    begin
      Unshift(State, W);
      if State[0] <> Dsg^.Mark then
      begin
        { say which set comes now }
        if Dsg^.Width = 1 then
          WriteBytes(W, [ESC, Ord('('), Dsg^.Mark and $7F])
        else if Dsg^.Mark = CHARSET_JISX0208 then
          WriteBytes(W, [ESC, Ord('$'), Dsg^.Mark and $7F])
        else
          WriteBytes(W, [ESC, Ord('$'), Ord('('), Dsg^.Mark and $7F]);
        State[0] := Dsg^.Mark;
      end;
    end
    else if Dsg^.Plane = 1 then
    begin
      if State[1] <> Dsg^.Mark then
      begin
        if Dsg^.Width = 1 then
          WriteBytes(W, [ESC, Ord(')'), Dsg^.Mark and $7F])
        else
          WriteBytes(W, [ESC, Ord('$'), Ord(')'), Dsg^.Mark and $7F]);
        State[1] := Dsg^.Mark;
      end;
      if (State[4] and F_SHIFTED) = 0 then
      begin
        WriteBytes(W, [SO]);
        State[4] := State[4] or F_SHIFTED;
      end;
    end
    else
      { no encoder uses G2 }
      Exit(MBERR_INTERNAL);
    if Dsg^.Width = 1 then
      WriteBytes(W, [Encoded])
    else
      WriteCode(W, Encoded);
    Inc(P, InSize);
  end;
  Result := 0;
end;

{ the letters that end an escape sequence }
function IsEscEnd(C: Integer): Boolean;
begin
  Result := ((C >= Ord('A')) and (C <= Ord('Z'))) or (C = Ord('@'));
end;

{ iso2022processesc: an escape sequence that names a character set }
function Iso2022ProcessEsc(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer): Integer;
var
  I, InLeft, EscLen, Charset, Designation, Flags: Integer;
  Dsg: PIso2022Designation;
begin
  InLeft := Length(Data) - P;
  Flags := ISO2022_CONFIGS[Codec^.Config].Flags;
  EscLen := 0;
  I := 1;
  while I < MAX_ESCSEQLEN do
  begin
    if I >= InLeft then
      Exit(MBERR_TOOFEW);
    if IsEscEnd(Data[P + I]) then
    begin
      EscLen := I + 1;
      Break;
    end
    { ESC & @ ESC $ B }
    else if ((Flags and USE_JISX0208_EXT) <> 0) and (I + 1 < InLeft) and
      (Data[P + I] = Ord('&')) and (Data[P + I + 1] = Ord('@')) then
      Inc(I, 2);
    Inc(I);
  end;

  case EscLen of
    { it does not end }
    0: Exit(1);
    3:
      if Data[P + 1] = Ord('$') then
      begin
        Charset := Data[P + 2] or CHARSET_DBCS;
        Designation := 0;
      end
      else
      begin
        Charset := Data[P + 2];
        if Data[P + 1] = Ord('(') then
          Designation := 0
        else if Data[P + 1] = Ord(')') then
          Designation := 1
        else if ((Flags and USE_G2) <> 0) and (Data[P + 1] = Ord('.')) then
          Designation := 2
        else
          Exit(3);
      end;
    4:
    begin
      if Data[P + 1] <> Ord('$') then
        Exit(4);
      Charset := Data[P + 3] or CHARSET_DBCS;
      if Data[P + 2] = Ord('(') then
        Designation := 0
      else if Data[P + 2] = Ord(')') then
        Designation := 1
      else
        Exit(4);
    end;
    { with a prefix }
    6:
    begin
      if ((Flags and USE_JISX0208_EXT) = 0) or (Data[P + 3] <> ESC) or
        (Data[P + 4] <> Ord('$')) or (Data[P + 5] <> Ord('B')) then
        Exit(6);
      Charset := CHARSET_JISX0208;
      Designation := 0;
    end;
  else
    Exit(EscLen);
  end;

  { this encoding must have that set }
  if Charset <> CHARSET_ASCII then
  begin
    Dsg := @ISO2022_CONFIGS[Codec^.Config].Designations[0];
    while (Dsg^.Mark <> 0) and (Dsg^.Mark <> Charset) do
      Inc(Dsg);
    if Dsg^.Mark = 0 then
      Exit(EscLen);
  end;
  State[Designation] := Charset;
  Inc(P, EscLen);
  Result := 0;
end;

{ iso2022processg2: ESC N and one character of G2 }
function Iso2022ProcessG2(var State: TMultibyteState; const Data: TByteArray;
  var P: Integer; var W: TCjkWriter): Integer;
var
  C: Integer;
begin
  C := Data[P + 2];
  if State[2] = CHARSET_ISO8859_1 then
  begin
    if C >= $80 then
      Exit(3);
    OutChar(W, C + $80);
  end
  else if State[2] = CHARSET_ISO8859_7 then
  begin
    { ISO8859_7_DECODE }
    C := C xor $80;
    if (C < $A0) or
      ((C < $C0) and (($288F3BC9 and (LongWord(1) shl (C - $A0))) <> 0)) then
      OutChar(W, C)
    else if (C >= $B4) and (C <= $FE) and ((C >= $D4) or
      (($BFFFFD77 and (LongWord(1) shl (C - $B4))) <> 0)) then
      OutChar(W, $02D0 + C)
    else if C = $A1 then
      OutChar(W, $2018)
    else if C = $A2 then
      OutChar(W, $2019)
    else if C = $AF then
      OutChar(W, $2015)
    else
      Exit(3);
  end
  else if State[2] = CHARSET_ASCII then
  begin
    if (C and $80) <> 0 then
      Exit(3);
    OutChar(W, C);
  end
  else
    Exit(MBERR_INTERNAL);
  Inc(P, 3);
  Result := 0;
end;

function Iso2022Decode(Codec: PMultibyteCodec; var State: TMultibyteState;
  const Data: TByteArray; var P: Integer; var W: TCjkWriter): Integer;
var
  C, Err, Flags: Integer;
  Charset: Byte;
  Dsg: PIso2022Designation;
  Decoded: LongWord;
begin
  Flags := ISO2022_CONFIGS[Codec^.Config].Flags;
  while P <= High(Data) do
  begin
    C := Data[P];
    if (State[4] and F_ESCTHROUGHOUT) <> 0 then
    begin
      { an escape sequence of another kind stays in the text }
      OutChar(W, C);
      Inc(P);
      if IsEscEnd(C) then
        State[4] := State[4] and not F_ESCTHROUGHOUT;
      Continue;
    end;
    if C = ESC then
    begin
      if P + 2 > Length(Data) then
        Exit(MBERR_TOOFEW);
      if Chr(Data[P + 1]) in ['(', ')', '$', '.', '&'] then
      begin
        Err := Iso2022ProcessEsc(Codec, State, Data, P);
        if Err <> 0 then
          Exit(Err);
      end
      else if ((Flags and USE_G2) <> 0) and (Data[P + 1] = Ord('N')) then
      begin
        if P + 3 > Length(Data) then
          Exit(MBERR_TOOFEW);
        Err := Iso2022ProcessG2(State, Data, P, W);
        if Err <> 0 then
          Exit(Err);
      end
      else
      begin
        OutChar(W, ESC);
        State[4] := State[4] or F_ESCTHROUGHOUT;
        Inc(P);
      end;
      Continue;
    end;
    if ((C = SI) or (C = SO)) and ((Flags and NO_SHIFT) = 0) then
    begin
      if C = SI then
        State[4] := State[4] and not F_SHIFTED
      else
        State[4] := State[4] or F_SHIFTED;
      Inc(P);
      Continue;
    end;
    if C = LF then
      { a new line begins in G0 }
      State[4] := State[4] and not F_SHIFTED;
    if C >= $80 then
      Exit(1);
    if (State[4] and F_SHIFTED) <> 0 then
      Charset := State[1]
    else
      Charset := State[0];
    { control characters are the same everywhere }
    if (C < $20) or (Charset = CHARSET_ASCII) then
    begin
      OutChar(W, C);
      Inc(P);
      Continue;
    end;
    Dsg := @ISO2022_CONFIGS[Codec^.Config].Designations[0];
    while (Dsg^.Mark <> 0) and (Dsg^.Mark <> Charset) do
      Inc(Dsg);
    if Dsg^.Mark = 0 then
      Exit(MBERR_INTERNAL);
    if P + Dsg^.Width > Length(Data) then
      Exit(MBERR_TOOFEW);
    Decoded := DecodeIn(Dsg^.Coder, Data, P);
    if Decoded = MAP_UNMAPPABLE then
      Exit(Dsg^.Width);
    if Decoded < $30000 then
      OutChar(W, Decoded)
    else
      { a pair of JIS X 0213 }
      OutChar2(W, Decoded shr 16, Decoded and $FFFF);
    Inc(P, Dsg^.Width);
  end;
  Result := 0;
end;

{ ---- the list of codecs ---- }

const
  CODEC_LIST: array[0..23] of TMultibyteCodecDef = (
    (Encoding: 'gb2312'; Config: 0;
     Encode: @Gb2312Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Gb2312Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'gbk'; Config: 0;
     Encode: @GbkEncodeText;
     EncInit: nil; EncReset: nil;
     Decode: @GbkDecodeText;
     DecInit: nil; DecReset: nil),
    (Encoding: 'gb18030'; Config: 0;
     Encode: @Gb18030Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Gb18030Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'hz'; Config: 0;
     Encode: @HzEncode;
     EncInit: @HzStateInit; EncReset: @HzEncodeReset;
     Decode: @HzDecode;
     DecInit: @HzStateInit; DecReset: @HzStateInit),
    (Encoding: 'big5'; Config: 0;
     Encode: @Big5Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Big5Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'cp950'; Config: 0;
     Encode: @Cp950Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Cp950Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'big5hkscs'; Config: 0;
     Encode: @Big5HkscsEncode;
     EncInit: nil; EncReset: nil;
     Decode: @Big5HkscsDecode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'shift_jis'; Config: 0;
     Encode: @ShiftJisEncode;
     EncInit: nil; EncReset: nil;
     Decode: @ShiftJisDecode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'cp932'; Config: 0;
     Encode: @Cp932Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Cp932Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'euc_jp'; Config: 0;
     Encode: @EucJpEncode;
     EncInit: nil; EncReset: nil;
     Decode: @EucJpDecode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'shift_jis_2004'; Config: 0;
     Encode: @ShiftJis2004Encode;
     EncInit: nil; EncReset: nil;
     Decode: @ShiftJis2004Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'euc_jis_2004'; Config: 0;
     Encode: @EucJis2004Encode;
     EncInit: nil; EncReset: nil;
     Decode: @EucJis2004Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'euc_jisx0213'; Config: 2000;
     Encode: @EucJis2004Encode;
     EncInit: nil; EncReset: nil;
     Decode: @EucJis2004Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'shift_jisx0213'; Config: 2000;
     Encode: @ShiftJis2004Encode;
     EncInit: nil; EncReset: nil;
     Decode: @ShiftJis2004Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'euc_kr'; Config: 0;
     Encode: @EucKrEncode;
     EncInit: nil; EncReset: nil;
     Decode: @EucKrDecode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'cp949'; Config: 0;
     Encode: @Cp949Encode;
     EncInit: nil; EncReset: nil;
     Decode: @Cp949Decode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'johab'; Config: 0;
     Encode: @JohabEncode;
     EncInit: nil; EncReset: nil;
     Decode: @JohabDecode;
     DecInit: nil; DecReset: nil),
    (Encoding: 'iso2022_kr'; Config: ISO2022_KR;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp'; Config: ISO2022_JP;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp_1'; Config: ISO2022_JP_1;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp_2'; Config: ISO2022_JP_2;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp_2004'; Config: ISO2022_JP_2004;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp_3'; Config: ISO2022_JP_3;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset),
    (Encoding: 'iso2022_jp_ext'; Config: ISO2022_JP_EXT;
     Encode: @Iso2022Encode;
     EncInit: @Iso2022EncodeInit; EncReset: @Iso2022EncodeReset;
     Decode: @Iso2022Decode;
     DecInit: @Iso2022DecodeInit; DecReset: @Iso2022DecodeReset));

function CjkCodecNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(CODEC_LIST));
  for I := 0 to High(CODEC_LIST) do
    Result[I] := CODEC_LIST[I].Encoding;
end;

function GetCodec(const Encoding: string;
  const AAliases: TStringArray): TMultibyteCodec;
var
  I: Integer;
begin
  for I := 0 to High(CODEC_LIST) do
    if CODEC_LIST[I].Encoding = Encoding then
      Exit(TMultibyteCodec.Create(@CODEC_LIST[I], AAliases));
  raise ECodecsLookupError.Create('no such codec is supported.');
end;

{ ---- multibytecodec.c ---- }

{ the code points of a text; a surrogate counts as one }
function CodepointsOf(const S: string): TIntArray;
var
  I, N, B0, Size, Cp, J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B0 := Byte(S[I]);
    if B0 < $C0 then
      Size := 1
    else if B0 < $E0 then
      Size := 2
    else if B0 < $F0 then
      Size := 3
    else
      Size := 4;
    { a byte that begins no complete character counts as one itself }
    if I + Size - 1 > Length(S) then
      Size := 1;
    if Size = 1 then
      Cp := B0
    else
      Cp := B0 and ($7F shr Size);
    for J := 1 to Size - 1 do
      Cp := (Cp shl 6) or (Byte(S[I + J]) and $3F);
    Result[N] := Cp;
    Inc(N);
    Inc(I, Size);
  end;
  SetLength(Result, N);
end;

constructor TMultibyteCodec.Create(ADef: PMultibyteCodec;
  const AAliases: TStringArray);
begin
  inherited Create;
  FDef := ADef;
  FAliases := AAliases;
end;

function TMultibyteCodec.Name: string;
begin
  Result := FDef^.Encoding;
end;

function TMultibyteCodec.Aliases: TStringArray;
begin
  Result := FAliases;
end;

{ multibytecodec_encerror }
procedure TMultibyteCodec.EncError(var State: TMultibyteState; const S: string;
  const Data: TIntArray; var P: Integer; const Errors: string; E: Integer;
  var W: TCjkOutput);
const
  REASON = 'illegal multibyte sequence';
var
  Question: TIntArray;
  Q, I, NewPos, RepPos: Integer;
  RepText: string;
  RepBytes: TByteArray;
  IsBytes: Boolean;
begin
  { an encoder never leaves an incomplete part at the end }
  if E <= 0 then
    { DOWNPORT: raise -> error code }
    raise ECodecsRuntimeError.Create('internal codec error');
  if Errors = 'replace' then
  begin
    { the codec itself writes the question mark }
    Question := nil;
    SetLength(Question, 1);
    Question[0] := Ord('?');
    Q := 0;
    if FDef^.Encode(FDef, State, Question, Q, False, W) <> 0 then
      WriteBytes(W, [Ord('?')]);
  end;
  if (Errors = 'ignore') or (Errors = 'replace') then
  begin
    Inc(P, E);
    Exit;
  end;
  { this raises for strict }
  NewPos := Codecs.CallEncodeHandler(Name, Errors, REASON, S, Data, P, P + E,
    RepText, RepBytes, IsBytes);
  { a text goes through the codec, in the state it has now }
  if not IsBytes then
    RepBytes := EncodeFrom(State, RepText, CodepointsOf(RepText), RepPos,
      'strict', True, False);
  for I := 0 to High(RepBytes) do
    WriteBytes(W, [RepBytes[I]]);
  P := NewPos;
end;

{ multibytecodec_decerror }
procedure TMultibyteCodec.DecError(const Data: TByteArray; var P: Integer;
  const Errors: string; E: Integer; var W: TCjkWriter);
var
  Reason, Rep: string;
  ESize: Integer;
begin
  if E > 0 then
  begin
    Reason := 'illegal multibyte sequence';
    ESize := E;
  end
  else if E = MBERR_TOOFEW then
  begin
    Reason := 'incomplete multibyte sequence';
    ESize := Length(Data) - P;
  end
  else
    { DOWNPORT: raise -> error code }
    raise ECodecsRuntimeError.Create('internal codec error');
  Rep := '';
  P := Codecs.ApplyDecodeError(Name, Data, Errors, P, P + ESize, Reason, Rep);
  OutText(W, Rep);
end;

function TMultibyteCodec.EncodeFrom(var State: TMultibyteState;
  const S: string; const Data: TIntArray; out P: Integer;
  const Errors: string; Flush, Reset: Boolean): TByteArray;
var
  W: TCjkOutput;
  R: Integer;
begin
  P := 0;
  W.B := nil;
  W.Len := 0;
  { as many bytes as in most cases, so that it seldom grows }
  if Length(Data) > 0 then
    SetLength(W.B, Length(Data) * 2 + 16);
  while P < Length(Data) do
  begin
    R := FDef^.Encode(FDef, State, Data, P, Flush, W);
    if (R = 0) or ((R = MBERR_TOOFEW) and not Flush) then
      Break;
    EncError(State, S, Data, P, Errors, R, W);
  end;
  if Reset and Assigned(FDef^.EncReset) then
    FDef^.EncReset(State, W);
  SetLength(W.B, W.Len);
  Result := W.B;
end;

function TMultibyteCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
var
  State: TMultibyteState;
  P: Integer;
begin
  FillChar(State, SizeOf(State), 0);
  if Assigned(FDef^.EncInit) then
    FDef^.EncInit(State);
  Result := EncodeFrom(State, S, CodepointsOf(S), P,
    Codecs.CheckErrors(Errors), True, True);
end;

function TMultibyteCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
var
  State: TMultibyteState;
  W: TCjkWriter;
  P, R: Integer;
begin
  FillChar(State, SizeOf(State), 0);
  if Assigned(FDef^.DecInit) then
    FDef^.DecInit(State);
  W.S := '';
  W.Len := 0;
  P := 0;
  while P < Length(B) do
  begin
    R := FDef^.Decode(FDef, State, B, P, W);
    if R = 0 then
      Break;
    DecError(B, P, Codecs.CheckErrors(Errors), R, W);
  end;
  Result := Copy(W.S, 1, W.Len);
end;

function TMultibyteCodec.MakeIncrementalDecoder(const Errors: string): TObject;
begin
  Result := TMultibyteIncrementalDecoder.Create(Self, Errors);
end;

function TMultibyteCodec.MakeIncrementalEncoder(const Errors: string): TObject;
begin
  Result := TMultibyteIncrementalEncoder.Create(Self, Errors);
end;

{ the eight bytes of the state as a number, the first one lowest }
function StateToInt(const State: TMultibyteState): Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := High(State) downto 0 do
    Result := (Result shl 8) or State[I];
end;

procedure IntToState(Flags: Int64; out State: TMultibyteState);
var
  I: Integer;
begin
  for I := 0 to High(State) do
    State[I] := (Flags shr (8 * I)) and $FF;
end;

constructor TMultibyteIncrementalEncoder.Create(ACodec: TMultibyteCodec;
  const AErrors: string);
begin
  inherited Create;
  FCodec := ACodec;
  FErrors := Codecs.CheckErrors(AErrors);
  FPending := '';
  FillChar(FState, SizeOf(FState), 0);
  if Assigned(ACodec.FDef^.EncInit) then
    ACodec.FDef^.EncInit(FState);
end;

{ encoder_encode_stateful }
function TMultibyteIncrementalEncoder.Encode(const S: string;
  Final: Boolean): TByteArray;
var
  Text, Rest: string;
  Data: TIntArray;
  P, I: Integer;
  W: TCjkWriter;
begin
  Text := FPending + S;
  Data := CodepointsOf(Text);
  { after an error the old FPending is still there }
  Result := FCodec.EncodeFrom(FState, Text, Data, P, FErrors, Final, Final);
  FPending := '';
  if P < Length(Data) then
  begin
    if Length(Data) - P > MAXENCPENDING then
      { DOWNPORT: raise -> error code }
      raise ECodecsUnicodeError.Create('pending buffer overflow');
    W.S := '';
    W.Len := 0;
    for I := P to High(Data) do
      OutChar(W, Data[I]);
    Rest := Copy(W.S, 1, W.Len);
    FPending := Rest;
  end;
end;

procedure TMultibyteIncrementalEncoder.Reset;
var
  W: TCjkOutput;
begin
  if Assigned(FCodec.FDef^.EncReset) then
  begin
    { the bytes that it writes are lost, as in Python }
    W.B := nil;
    W.Len := 0;
    FCodec.FDef^.EncReset(FState, W);
  end;
  FPending := '';
end;

function TMultibyteIncrementalEncoder.GetState: TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(FPending));
  if FPending <> '' then
    Move(FPending[1], Result[0], Length(FPending));
end;

procedure TMultibyteIncrementalEncoder.SetState(const State: TByteArray);
begin
  if Length(State) > MAXENCPENDING * 4 then
    { DOWNPORT: raise -> error code }
    raise ECodecsUnicodeError.Create('pending buffer too large');
  SetLength(FPending, Length(State));
  if Length(State) > 0 then
    Move(State[0], FPending[1], Length(State));
end;

function TMultibyteIncrementalEncoder.GetStateFlags: Int64;
begin
  Result := StateToInt(FState);
end;

procedure TMultibyteIncrementalEncoder.SetStateFlags(Flags: Int64);
begin
  IntToState(Flags, FState);
end;

constructor TMultibyteIncrementalDecoder.Create(ACodec: TMultibyteCodec;
  const AErrors: string);
begin
  inherited Create;
  FCodec := ACodec;
  FErrors := Codecs.CheckErrors(AErrors);
  FPending := nil;
  FillChar(FState, SizeOf(FState), 0);
  if Assigned(ACodec.FDef^.DecInit) then
    ACodec.FDef^.DecInit(FState);
end;

function TMultibyteIncrementalDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data, OrigPending: TByteArray;
  W: TCjkWriter;
  P, R: Integer;
begin
  { what waited comes before the new bytes }
  OrigPending := FPending;
  Data := System.Copy(FPending);
  SetLength(Data, Length(FPending) + Length(B));
  if Length(B) > 0 then
    Move(B[0], Data[Length(FPending)], Length(B));
  FPending := nil;
  W.S := '';
  W.Len := 0;
  P := 0;
  { decoder_feed_buffer }
  while P < Length(Data) do
  begin
    R := FCodec.FDef^.Decode(FCodec.FDef, FState, Data, P, W);
    if (R = 0) or (R = MBERR_TOOFEW) then
      Break;
    { an error here loses the bytes that waited }
    FCodec.DecError(Data, P, FErrors, R, W);
  end;
  if Final and (P < Length(Data)) then
    try
      FCodec.DecError(Data, P, FErrors, MBERR_TOOFEW, W);
    except
      { and here they come back }
      FPending := OrigPending;
      raise;
    end;
  { decoder_append_pending }
  if P < Length(Data) then
  begin
    if Length(Data) - P > MAXDECPENDING then
      { DOWNPORT: raise -> error code }
      raise ECodecsUnicodeError.Create('pending buffer overflow');
    FPending := System.Copy(Data, P, Length(Data) - P);
  end;
  Result := Copy(W.S, 1, W.Len);
end;

procedure TMultibyteIncrementalDecoder.Reset;
begin
  if Assigned(FCodec.FDef^.DecReset) then
    FCodec.FDef^.DecReset(FState);
  FPending := nil;
end;

function TMultibyteIncrementalDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TMultibyteIncrementalDecoder.SetState(const State: TByteArray);
begin
  if Length(State) > MAXDECPENDING then
    { DOWNPORT: raise -> error code }
    raise ECodecsUnicodeError.Create('pending buffer too large');
  FPending := System.Copy(State);
end;

function TMultibyteIncrementalDecoder.GetStateFlags: Int64;
begin
  Result := StateToInt(FState);
end;

procedure TMultibyteIncrementalDecoder.SetStateFlags(Flags: Int64);
begin
  IntToState(Flags, FState);
end;

procedure FreeEncMaps;
var
  Kind: TEncMapKind;
begin
  for Kind := Low(TEncMapKind) to High(TEncMapKind) do
    if EncMaps[Kind] <> nil then
    begin
      Dispose(EncMaps[Kind]);
      EncMaps[Kind] := nil;
    end;
end;

initialization
  InitCriticalSection(EncMapLock);

finalization
  FreeEncMaps;
  DoneCriticalSection(EncMapLock);

end.
