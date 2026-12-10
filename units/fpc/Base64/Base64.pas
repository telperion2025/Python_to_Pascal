unit Base64;

{ Base64 - Free Pascal port of Python's base64 module (core subset).

  Translated from CPython Lib/base64.py (3.12 branch), per the
  Python_to_Pascal doctrine: translate the source as closely as the
  language allows; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Public API mirrors the module's byte-oriented functions (Python's
  bytes become TByteArray, ASCII arguments/results become string):
    b64encode/b64decode (+ altchars, validate -> explicit routines),
    standard_b64encode/decode, urlsafe_b64encode/decode,
    b32encode/b32decode (+ casefold, map01 -> explicit routines),
    b32hexencode/b32hexdecode, b16encode/b16decode (+ casefold).
  Python default arguments are split into explicit routines so the
  portable core needs no default parameters for down-porting.

  v0.1 scope / documented adaptations:
    - Not ported (documented gaps): a85/b85 (ASCII85/Base85), the
      legacy uu/xx codecs (encode/decode/encodebytes/decodebytes), and
      the file-oriented encode/decode helpers.
    - b64decode lenient mode reproduces binascii.a2b_base64 (CPython
      3.12) streaming semantics: non-alphabet bytes are discarded;
      '=' padding inside a quantum is skipped or completes it; once a
      padding sequence completes a quantum, scanning stops and any
      remaining input (data or padding) is ignored ('YQ==YQ==' decodes
      to 'a'; 'AA=A' raises 'Incorrect padding'; discontinuous padding
      is rejected only in strict mode).  Strict (validate=True) mode
      follows the strict_mode rules for alphabet/padding validation.
    - Map01 in b32decode is a one-character string; '' means None.
    - Errors map to EBase64Error at the same guard points, carrying
      CPython-style messages where the behaviour matches.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - dynamic byte arrays (TByteArray) -> caller buffers + count
    - default arguments -> explicit routine variants }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes;

type
  EBase64Error = class(EArgumentException);

  TByteArray = PyTypes.TByteArray;

function B64Encode(const Data: TByteArray): string;
function B64EncodeAlt(const Data: TByteArray;
  const AltChars: string): string;
function B64Decode(const S: string): TByteArray;
function B64DecodeAlt(const S, AltChars: string): TByteArray;
function B64DecodeStrict(const S: string): TByteArray;
function B64DecodeAltStrict(const S, AltChars: string): TByteArray;

function StandardB64Encode(const Data: TByteArray): string;
function StandardB64Decode(const S: string): TByteArray;
function UrlsafeB64Encode(const Data: TByteArray): string;
function UrlsafeB64Decode(const S: string): TByteArray;

function B32Encode(const Data: TByteArray): string;
function B32Decode(const S: string; CaseFold: Boolean;
  const Map01: string): TByteArray;
function B32DecodeNoMap(const S: string; CaseFold: Boolean): TByteArray;
function B32HexEncode(const Data: TByteArray): string;
function B32HexDecode(const S: string; CaseFold: Boolean): TByteArray;

function B16Encode(const Data: TByteArray): string;
function B16Decode(const S: string; CaseFold: Boolean): TByteArray;

implementation

const
  B64Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  B32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  B32HexAlphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUV';
  HexAlphabet = '0123456789ABCDEF';

function B64Value(C: Char): Integer;
begin
  if (C >= 'A') and (C <= 'Z') then
    Result := Ord(C) - Ord('A')
  else if (C >= 'a') and (C <= 'z') then
    Result := Ord(C) - Ord('a') + 26
  else if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0') + 52
  else if C = '+' then
    Result := 62
  else if C = '/' then
    Result := 63
  else
    Result := -1;
end;

function B32Value(C: Char; const Alphabet: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 1 to Length(Alphabet) do
    if Alphabet[I] = C then
    begin
      Result := I - 1;
      Exit;
    end;
end;

function HexValue(C: Char): Integer;
begin
  { binascii.unhexlify accepts only uppercase A-F; lowercase is valid
    only when b16decode's casefold=True has already uppercased the input. }
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

function UpperChar(C: Char): Char;
begin
  if (C >= 'a') and (C <= 'z') then
    Result := Chr(Ord(C) - Ord('a') + Ord('A'))
  else
    Result := C;
end;

function TranslateChars(const S: string; FromC, ToC: Char): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] = FromC then
      Result[I] := ToC;
end;

{ ---- base64 ---- }

function B64Encode(const Data: TByteArray): string;
var
  I, N, B0, B1, B2: Integer;
begin
  Result := '';
  N := Length(Data);
  I := 0;
  while I < N do
  begin
    B0 := Data[I];
    if I + 1 < N then
      B1 := Data[I + 1]
    else
      B1 := 0;
    if I + 2 < N then
      B2 := Data[I + 2]
    else
      B2 := 0;
    Result := Result + B64Alphabet[(B0 shr 2) + 1];
    Result := Result + B64Alphabet[(((B0 and 3) shl 4) or
      (B1 shr 4)) + 1];
    if I + 1 < N then
      Result := Result + B64Alphabet[(((B1 and 15) shl 2) or
        (B2 shr 6)) + 1]
    else
      Result := Result + '=';
    if I + 2 < N then
      Result := Result + B64Alphabet[(B2 and 63) + 1]
    else
      Result := Result + '=';
    I := I + 3;
  end;
end;

function B64EncodeAlt(const Data: TByteArray;
  const AltChars: string): string;
var
  I: Integer;
begin
  if Length(AltChars) <> 2 then
    raise EBase64Error.Create('altchars must be a string of length 2');
  Result := B64Encode(Data);
  for I := 1 to Length(Result) do
  begin
    if Result[I] = '+' then
      Result[I] := AltChars[1]
    else if Result[I] = '/' then
      Result[I] := AltChars[2];
  end;
end;

function B64DecodeCore(const S: string; Strict: Boolean): TByteArray;
var
  I, QuadPos, Pads, Val, DataChars, OutLen, OutCap: Integer;
  LeftChar: Byte;
  C: Char;
  PaddingStarted, Finished: Boolean;
  Out: TByteArray;
begin    { streaming transliteration of binascii_a2b_base64 (3.12);
           raise sites marked }
  if Strict and (Length(S) > 0) and (S[1] = '=') then
    raise EBase64Error.Create('Leading padding not allowed');

  { output never exceeds ((len+3) div 4)*3 bytes }
  OutCap := ((Length(S) + 3) div 4) * 3;
  SetLength(Out, OutCap);
  OutLen := 0;
  DataChars := 0;
  QuadPos := 0;
  LeftChar := 0;
  Pads := 0;
  PaddingStarted := False;
  Finished := False;

  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C = '=' then
    begin
      PaddingStarted := True;
      if Strict and (QuadPos = 0) then
        raise EBase64Error.Create('Excess padding not allowed');
      Inc(Pads);
      if (QuadPos >= 2) and (QuadPos + Pads >= 4) then
      begin
        { A pad sequence means we should not parse more input. }
        if Strict and (I < Length(S)) then
          raise EBase64Error.Create('Excess data after padding');
        Finished := True;
        Break;
      end;
      Continue;
    end;

    Val := B64Value(C);
    if Val < 0 then
    begin
      if Strict then
        raise EBase64Error.Create('Only base64 data is allowed');
      Continue;    { lenient mode: discard other bytes }
    end;

    { Characters that are not '=' in the middle of the padding
      are not allowed in strict mode. }
    if Strict and PaddingStarted then
      raise EBase64Error.Create('Discontinuous padding not allowed');
    Pads := 0;

    Inc(DataChars);
    case QuadPos of
      0:
        begin
          QuadPos := 1;
          LeftChar := Val;
        end;
      1:
        begin
          QuadPos := 2;
          Out[OutLen] := Byte((LeftChar shl 2) or (Val shr 4));
          Inc(OutLen);
          LeftChar := Val and $0F;
        end;
      2:
        begin
          QuadPos := 3;
          Out[OutLen] := Byte((LeftChar shl 4) or (Val shr 2));
          Inc(OutLen);
          LeftChar := Val and $03;
        end;
      3:
        begin
          QuadPos := 0;
          Out[OutLen] := Byte((LeftChar shl 6) or Val);
          Inc(OutLen);
          LeftChar := 0;
        end;
    end;
  end;

  if not Finished then
  begin
    if QuadPos <> 0 then
    begin
      if QuadPos = 1 then
        raise EBase64Error.Create('Invalid base64-encoded string: number ' +
          'of data characters (' + IntToStr(DataChars) +
          ') cannot be 1 more than a multiple of 4')
      else
        raise EBase64Error.Create('Incorrect padding');
    end;
  end;

  SetLength(Out, OutLen);
  Result := Out;
end;

function B64Decode(const S: string): TByteArray;
begin
  Result := B64DecodeCore(S, False);
end;

function B64DecodeAlt(const S, AltChars: string): TByteArray;
var
  T: string;
begin
  if Length(AltChars) <> 2 then
    raise EBase64Error.Create('altchars must be a string of length 2');
  T := TranslateChars(S, AltChars[1], '+');
  T := TranslateChars(T, AltChars[2], '/');
  Result := B64DecodeCore(T, False);
end;

function B64DecodeStrict(const S: string): TByteArray;
begin
  Result := B64DecodeCore(S, True);
end;

function B64DecodeAltStrict(const S, AltChars: string): TByteArray;
var
  T: string;
begin
  if Length(AltChars) <> 2 then
    raise EBase64Error.Create('altchars must be a string of length 2');
  T := TranslateChars(S, AltChars[1], '+');
  T := TranslateChars(T, AltChars[2], '/');
  Result := B64DecodeCore(T, True);
end;

function StandardB64Encode(const Data: TByteArray): string;
begin
  Result := B64Encode(Data);
end;

function StandardB64Decode(const S: string): TByteArray;
begin
  Result := B64Decode(S);
end;

function UrlsafeB64Encode(const Data: TByteArray): string;
begin
  Result := B64EncodeAlt(Data, '-_');
end;

function UrlsafeB64Decode(const S: string): TByteArray;
begin
  Result := B64DecodeAlt(S, '-_');
end;

{ ---- base32 ---- }

function B32EncodeCore(const Data: TByteArray;
  const Alphabet: string): string;
var
  I, N, Leftover, J, K, PadCount: Integer;
  Buf: array[0..4] of Byte;
  C: Int64;
  Chars: string;
begin
  N := Length(Data);
  Leftover := N mod 5;
  Result := '';
  I := 0;
  while I < N do
  begin
    for J := 0 to 4 do
    begin
      if I + J < N then
        Buf[J] := Data[I + J]
      else
        Buf[J] := 0;
    end;
    C := (Int64(Buf[0]) shl 32) or (Int64(Buf[1]) shl 24) or
      (Int64(Buf[2]) shl 16) or (Int64(Buf[3]) shl 8) or Int64(Buf[4]);
    Chars := '';
    for K := 0 to 7 do
      Chars := Chars + Alphabet[((C shr (35 - 5 * K)) and 31) + 1];
    if (Leftover > 0) and (I + 5 >= N) then
    begin
      if Leftover = 1 then
        PadCount := 6
      else if Leftover = 2 then
        PadCount := 4
      else if Leftover = 3 then
        PadCount := 3
      else
        PadCount := 1;
      for K := 8 - PadCount + 1 to 8 do
        Chars[K] := '=';
    end;
    Result := Result + Chars;
    I := I + 5;
  end;
end;

function B32Encode(const Data: TByteArray): string;
begin
  Result := B32EncodeCore(Data, B32Alphabet);
end;

function B32HexEncode(const Data: TByteArray): string;
begin
  Result := B32EncodeCore(Data, B32HexAlphabet);
end;

function B32DecodeCore(const S: string; CaseFold: Boolean;
  const Map01: string; const Alphabet: string): TByteArray;
var
  T, Data: string;
  I, J, L, Pads, Val, Leftover, OutLen: Integer;
  Acc: Int64;
  Out: TByteArray;
begin    { raise sites marked }
  T := S;
  if Map01 <> '' then
  begin
    if Length(Map01) <> 1 then
      raise EBase64Error.Create('map01 must be a string of length 1');
    T := TranslateChars(T, '0', 'O');
    T := TranslateChars(T, '1', Map01[1]);
  end;
  if CaseFold then
    for I := 1 to Length(T) do
      T[I] := UpperChar(T[I]);

  if (Length(T) mod 8) <> 0 then
    raise EBase64Error.Create('Incorrect padding');

  L := Length(T);
  Data := T;
  while (Length(Data) > 0) and (Data[Length(Data)] = '=') do
    SetLength(Data, Length(Data) - 1);
  Pads := L - Length(Data);

  Out := nil;
  Acc := 0;
  I := 1;
  while I <= Length(Data) do
  begin
    Acc := 0;
    for J := 0 to 7 do
    begin
      if I + J <= Length(Data) then
      begin
        Val := B32Value(Data[I + J], Alphabet);
        if Val < 0 then
          raise EBase64Error.Create('Non-base32 digit found');
        Acc := (Acc shl 5) or Val;
      end;
    end;
    OutLen := Length(Out);
    SetLength(Out, OutLen + 5);
    for J := 0 to 4 do
      Out[OutLen + J] := Byte((Acc shr (32 - 8 * J)) and $FF);
    I := I + 8;
  end;

  if Pads = 0 then
    { nothing to trim }
  else if Pads = 1 then
    Leftover := 4
  else if Pads = 3 then
    Leftover := 3
  else if Pads = 4 then
    Leftover := 2
  else if Pads = 6 then
    Leftover := 1
  else
    raise EBase64Error.Create('Incorrect padding');

  if (Pads > 0) and (Length(Out) > 0) then
  begin
    { Python shifts the last quantum left by 5*padchars and replaces
      the final 5 bytes with last[:leftover]. }
    Acc := Acc shl (5 * Pads);
    OutLen := Length(Out) - 5;
    SetLength(Out, OutLen + Leftover);
    for J := 0 to Leftover - 1 do
      Out[OutLen + J] := Byte((Acc shr (32 - 8 * J)) and $FF);
  end;

  Result := Out;
end;

function B32Decode(const S: string; CaseFold: Boolean;
  const Map01: string): TByteArray;
begin
  Result := B32DecodeCore(S, CaseFold, Map01, B32Alphabet);
end;

function B32DecodeNoMap(const S: string; CaseFold: Boolean): TByteArray;
begin
  Result := B32DecodeCore(S, CaseFold, '', B32Alphabet);
end;

function B32HexDecode(const S: string; CaseFold: Boolean): TByteArray;
begin
  Result := B32DecodeCore(S, CaseFold, '', B32HexAlphabet);
end;

{ ---- base16 ---- }

function B16Encode(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Length(Data) - 1 do
  begin
    Result := Result + HexAlphabet[(Data[I] shr 4) + 1];
    Result := Result + HexAlphabet[(Data[I] and 15) + 1];
  end;
end;

function B16Decode(const S: string; CaseFold: Boolean): TByteArray;
var
  T: string;
  I, Hi, Lo: Integer;
  Out: TByteArray;
begin    { raise sites marked }
  T := S;
  if CaseFold then
    for I := 1 to Length(T) do
      T[I] := UpperChar(T[I]);
  for I := 1 to Length(T) do
    if HexValue(T[I]) < 0 then
      raise EBase64Error.Create('Non-base16 digit found');
  if (Length(T) mod 2) <> 0 then
    raise EBase64Error.Create('Odd-length string');
  SetLength(Out, Length(T) div 2);
  for I := 0 to Length(Out) - 1 do
  begin
    Hi := HexValue(T[2 * I + 1]);
    Lo := HexValue(T[2 * I + 2]);
    Out[I] := Byte((Hi shl 4) or Lo);
  end;
  Result := Out;
end;

end.
