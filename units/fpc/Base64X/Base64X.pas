unit Base64X;

{ Base64X - Free Pascal port of Python's base64 module (core subset).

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
    - a85/b85 implemented (2026-12-10): A85Encode/A85Decode(+Ignore) and
      B85Encode/B85Decode transliterate _85encode + wrappers incl.
      foldspaces, wrapcol, pad, adobe framing and CPython error messages.
    - The legacy interface: EncodeBytes, DecodeBytes, and encode and
      decode of files as EncodeStream and DecodeStream over TStream.
    - The command line "python -m base64" is Base64Main, or Base64Output
      over streams.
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

  Layers: portable core, but for the command line. Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - dynamic byte arrays (TByteArray) -> caller buffers + count
    - default arguments -> explicit routine variants }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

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

function A85Encode(const Data: TByteArray; FoldSpaces: Boolean;
  WrapCol: Integer; Pad: Boolean; Adobe: Boolean): string;
function A85Decode(const S: string; FoldSpaces: Boolean; Adobe: Boolean): TByteArray;
function A85DecodeIgnore(const S: string; FoldSpaces: Boolean; Adobe: Boolean;
  const IgnoreChars: string): TByteArray;
function B85Encode(const Data: TByteArray; Pad: Boolean): string;
function B85Decode(const S: string): TByteArray;

{ encodebytes() and decodebytes(): lines of 76 characters }
function EncodeBytes(const Data: TByteArray): string;
function DecodeBytes(const S: string): TByteArray;
{ encode() and decode(): from Input, where it stands, to Output. Each line
  is decoded by itself. }
procedure EncodeStream(Input, Output: TStream);
procedure DecodeStream(Input, Output: TStream);

{ main(), the command line: encodes or decodes the file of Args, or Input,
  to Output. Prog is sys.argv[0], ErrorText what goes to standard error and
  the result the exit status. An error in the data or in opening the file
  is raised, as in Python. }
function Base64Output(const Args: array of string; Input, Output: TStream;
  out ErrorText: string; const Prog: string = 'base64.py'): Integer;
{ main() itself, over standard input and output; it ends the program after
  an error }
procedure Base64Main;

implementation

uses
  GetOptX, PyErrors, StringX;

{ the order of the characters gives their values }
const
  B64Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  B32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  B32HexAlphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUV';
  HexAlphabet = '0123456789ABCDEF';

{ the 6 bits that a character stands for, or -1 }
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

{ the 5 bits of a character, or -1; the alphabet is one of the two above }
function B32Value(C: Char; const Alphabet: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  { the place in the alphabet is the value }
  for I := 1 to Length(Alphabet) do
    if Alphabet[I] = C then
    begin
      Result := I - 1;
      Exit;
    end;
end;

{ the 4 bits of a character, or -1 }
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

{ for one ASCII letter; all others stay }
function UpperChar(C: Char): Char;
begin
  if (C >= 'a') and (C <= 'z') then
    Result := Chr(Ord(C) - Ord('a') + Ord('A'))
  else
    Result := C;
end;

{ replace one character by another everywhere }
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

{ three bytes give four characters of 6 bits }
function B64Encode(const Data: TByteArray): string;
var
  I, N, B0, B1, B2: Integer;
begin
  Result := '';
  N := Length(Data);
  I := 0;
  while I < N do
  begin
    { missing bytes at the end count as 0 }
    B0 := Data[I];
    if I + 1 < N then
      B1 := Data[I + 1]
    else
      B1 := 0;
    if I + 2 < N then
      B2 := Data[I + 2]
    else
      B2 := 0;
    { the upper 6 bits of the first byte }
    Result := Result + B64Alphabet[(B0 shr 2) + 1];
    { its lower 2 bits and the upper 4 of the second }
    Result := Result + B64Alphabet[(((B0 and 3) shl 4) or
      (B1 shr 4)) + 1];
    if I + 1 < N then
      { the lower 4 bits of the second byte and the upper 2 of the third }
      Result := Result + B64Alphabet[(((B1 and 15) shl 2) or
        { without a third byte its 2 bits are 0 }
        (B2 shr 6)) + 1]
    else
      { no second byte: the character is only padding }
      Result := Result + '=';
    if I + 2 < N then
      { the lower 6 bits of the third byte }
      Result := Result + B64Alphabet[(B2 and 63) + 1]
    else
      Result := Result + '=';
    I := I + 3;
  end;
end;

{ with two other characters in place of + and / }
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

{ Strict refuses everything that does not belong into the text }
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
  { how many characters of a group of four were read, and the bits of the last
    one that are not written yet }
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
      { the group is complete with this padding }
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
    { padding in the middle does not count when more data follows }
    Pads := 0;

    Inc(DataChars);
    case QuadPos of
      0:
        begin
          { the first 6 bits only wait }
          QuadPos := 1;
          LeftChar := Val;
        end;
      1:
        begin
          QuadPos := 2;
          { 6 bits and 2 more make a byte }
          Out[OutLen] := Byte((LeftChar shl 2) or (Val shr 4));
          Inc(OutLen);
          LeftChar := Val and $0F;
        end;
      2:
        begin
          QuadPos := 3;
          { the 4 bits that are left and 4 more }
          Out[OutLen] := Byte((LeftChar shl 4) or (Val shr 2));
          Inc(OutLen);
          LeftChar := Val and $03;
        end;
      3:
        begin
          QuadPos := 0;
          { the last 2 bits and all 6 of this one }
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
      { one character alone has only 6 bits, too few for a byte }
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

{ the lenient way: characters outside the alphabet are skipped }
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
  { turn the other characters back into + and / }
  T := TranslateChars(S, AltChars[1], '+');
  T := TranslateChars(T, AltChars[2], '/');
  Result := B64DecodeCore(T, False);
end;

{ the strict way of binascii, with validate=True }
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

{ the two standard names for the usual alphabet }
function StandardB64Encode(const Data: TByteArray): string;
begin
  Result := B64Encode(Data);
end;

function StandardB64Decode(const S: string): TByteArray;
begin
  Result := B64Decode(S);
end;

{ for names of files and web addresses, where + and / have a meaning }
function UrlsafeB64Encode(const Data: TByteArray): string;
begin
  Result := B64EncodeAlt(Data, '-_');
end;

function UrlsafeB64Decode(const S: string): TByteArray;
begin
  Result := B64DecodeAlt(S, '-_');
end;

{ ---- base32 ---- }

{ five bytes give eight characters of 5 bits }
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
    { fill the last group with zeros }
    for J := 0 to 4 do
    begin
      if I + J < N then
        Buf[J] := Data[I + J]
      else
        Buf[J] := 0;
    end;
    { 40 bits in one number }
    C := (Int64(Buf[0]) shl 32) or (Int64(Buf[1]) shl 24) or
      (Int64(Buf[2]) shl 16) or (Int64(Buf[3]) shl 8) or Int64(Buf[4]);
    Chars := '';
    for K := 0 to 7 do
      { take 5 bits at a time from the top }
      Chars := Chars + Alphabet[((C shr (35 - 5 * K)) and 31) + 1];
    { the last group: how many characters the missing bytes make useless }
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
      { they become padding }
      for K := 8 - PadCount + 1 to 8 do
        Chars[K] := '=';
    end;
    Result := Result + Chars;
    I := I + 5;
  end;
end;

{ the usual alphabet: letters first, then 2 to 7 }
function B32Encode(const Data: TByteArray): string;
begin
  Result := B32EncodeCore(Data, B32Alphabet);
end;

{ the extended hex alphabet, which keeps the sort order of the data }
function B32HexEncode(const Data: TByteArray): string;
begin
  Result := B32EncodeCore(Data, B32HexAlphabet);
end;

{ CaseFold allows small letters; Map01 allows 0 for O, and 1 for the letter
  that it names }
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

  { the padding always fills the last group }
  if (Length(T) mod 8) <> 0 then
    raise EBase64Error.Create('Incorrect padding');

  L := Length(T);
  { the text without its padding }
  Data := T;
  { count the padding at the end }
  while (Length(Data) > 0) and (Data[Length(Data)] = '=') do
    SetLength(Data, Length(Data) - 1);
  Pads := L - Length(Data);

  Out := nil;
  Acc := 0;
  I := 1;
  while I <= Length(Data) do
  begin
    Acc := 0;
    { eight characters with 5 bits each }
    for J := 0 to 7 do
    begin
      if I + J <= Length(Data) then
      begin
        Val := B32Value(Data[I + J], Alphabet);
        { also padding in the middle is wrong }
        if Val < 0 then
          raise EBase64Error.Create('Non-base32 digit found');
        Acc := (Acc shl 5) or Val;
      end;
    end;
    { five bytes from the 40 bits }
    OutLen := Length(Out);
    SetLength(Out, OutLen + 5);
    for J := 0 to 4 do
      Out[OutLen + J] := Byte((Acc shr (32 - 8 * J)) and $FF);
    I := I + 8;
  end;

  if Pads = 0 then
    { nothing to trim }
  { only 1, 3, 4 and 6 are possible; each leaves a fixed number of bytes }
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

{ two characters for each byte }
function B16Encode(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Length(Data) - 1 do
  begin
    { the upper half of the byte, then the lower half }
    Result := Result + HexAlphabet[(Data[I] shr 4) + 1];
    Result := Result + HexAlphabet[(Data[I] and 15) + 1];
  end;
end;

{ the way back; CaseFold also takes small letters }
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
  { half a byte is left over }
  if (Length(T) mod 2) <> 0 then
    raise EBase64Error.Create('Odd-length string');
  SetLength(Out, Length(T) div 2);
  for I := 0 to Length(Out) - 1 do
  begin
    { the upper and the lower half of the byte }
    Hi := HexValue(T[2 * I + 1]);
    Lo := HexValue(T[2 * I + 2]);
    Out[I] := Byte((Hi shl 4) or Lo);
  end;
  Result := Out;
end;

{ ---- base85 (a85/b85) ---- }

{ the alphabet of b85; it leaves out quotes, the comma and the backslash }
const
  B85Alphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+-;<=>?@^_`{|}~';

{ the 85 characters from the exclamation mark to the letter u }
function A85AlphabetStr: string;
begin
  Result := '!' + '"' + '#$%&' + Chr(39) +
    '()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstu';
end;

{ four bytes as five digits to the base 85 }
function Encode85Word(W: UInt32; const Alphabet: string): string;
var
  D: array[0..4] of Integer;
  I: Integer;
  W2: UInt32;
begin
  { work on a copy }
  W2 := W;
  { the last digit comes out first }
  for I := 4 downto 0 do
  begin
    D[I] := Integer(W2 mod 85);
    W2 := W2 div 85;
  end;
  Result := '';
  for I := 0 to 4 do
    Result := Result + Alphabet[D[I] + 1];
end;

function Encode85Core(const Data: TByteArray; const Alphabet: string;
  Pad, FoldNuls, FoldSpaces: Boolean): string;
var
  N, Padding, I, WordCount: Integer;
  Buf: TByteArray;
  W: UInt32;
  Chunks: array of string;
  Chunk: string;
begin
  N := Length(Data);
  Padding := (4 - (N mod 4)) mod 4;  { Pascal mod keeps dividend sign }
  { a whole number of words, filled with zeros }
  SetLength(Buf, N + Padding);
  for I := 0 to N - 1 do
    Buf[I] := Data[I];
  for I := N to High(Buf) do
    Buf[I] := 0;
  { four bytes in each word }
  WordCount := Length(Buf) div 4;
  Chunks := nil;
  for I := 0 to WordCount - 1 do
  { the first byte is the highest }
  begin
    W := (UInt32(Buf[4 * I]) shl 24) or (UInt32(Buf[4 * I + 1]) shl 16) or
      (UInt32(Buf[4 * I + 2]) shl 8) or UInt32(Buf[4 * I + 3]);
    { four zero bytes have a short form in Ascii85 }
    if FoldNuls and (W = 0) then
      Chunk := 'z'
    { four spaces as well, but only when asked for }
    else if FoldSpaces and (W = $20202020) then
      Chunk := 'y'
    else
      Chunk := Encode85Word(W, Alphabet);
    SetLength(Chunks, Length(Chunks) + 1);
    Chunks[High(Chunks)] := Chunk;
  end;
  { without Pad the characters that stand for the fill bytes are cut off }
  if (Padding > 0) and not Pad and (Length(Chunks) > 0) then
  begin
    { the short form cannot be cut, so write it out first }
    if Chunks[High(Chunks)] = 'z' then
      Chunks[High(Chunks)] := StringOfChar(Alphabet[1], 5);
    SetLength(Chunks[High(Chunks)],
      Length(Chunks[High(Chunks)]) - Padding);
  end;
  { put the pieces together }
  Result := '';
  for I := 0 to High(Chunks) do
    Result := Result + Chunks[I];
end;

{ Adobe adds the marks around the text, WrapCol the longest line }
function A85Encode(const Data: TByteArray; FoldSpaces: Boolean;
  WrapCol: Integer; Pad: Boolean; Adobe: Boolean): string;
var
  R: string;
  Chunks: TStringArray;
  I, WC: Integer;
  LastLen: Integer;
begin
  R := Encode85Core(Data, A85AlphabetStr, Pad, True, FoldSpaces);
  { the marks that Adobe puts around the text }
  if Adobe then
    R := '<~' + R;
  if WrapCol <> 0 then
  begin
    WC := WrapCol;
    if Adobe then
    begin
      { the two characters of a mark must fit into one line }
      if WC < 2 then
        WC := 2;
    end
    else if WC < 1 then
      WC := 1;
    Chunks := nil;
    { cut the text into lines }
    I := 1;
    while I <= Length(R) do
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Copy(R, I, WC);
      Inc(I, WC);
    end;
    if Adobe and (Length(Chunks) > 0) then
    begin
      LastLen := Length(Chunks[High(Chunks)]);
      { no room for the end mark in the last line: it gets a line of its own }
      if LastLen + 2 > WC then
      begin
        SetLength(Chunks, Length(Chunks) + 1);
        Chunks[High(Chunks)] := '';
      end;
    end;
    R := '';
    for I := 0 to High(Chunks) do
    { a line end between the lines, not after the last one }
    begin
      if I > 0 then
        R := R + #10;
      R := R + Chunks[I];
    end;
  end;
  if Adobe then
    R := R + '~>';
  Result := R;
end;

{ add the bytes at the end; gives the old length }
function AppendBytes(var Out: TByteArray; const B: array of Byte): Integer;
var
  I: Integer;
begin
  { where the new bytes start }
  Result := Length(Out);
  SetLength(Out, Length(Out) + Length(B));
  for I := 0 to High(B) do
    Out[Result + I] := B[I];
end;

{ IgnoreChars may stand anywhere in the text }
function A85DecodeIgnore(const S: string; FoldSpaces: Boolean; Adobe: Boolean;
  const IgnoreChars: string): TByteArray;
var
  B: string;
  I, Padding: Integer;
  Curr: array of Byte;
  J: Integer;
  Out: TByteArray;
  Acc: UInt64;
  WordBytes: array[0..3] of Byte;
  C: Byte;
begin    { raise sites marked }
  B := S;
  if Adobe then
  begin
    { the end mark is needed, the start mark is not }
    if (Length(B) < 2) or (Copy(B, Length(B) - 1, 2) <> '~>') then
      raise EBase64Error.Create(
        'Ascii85 encoded byte sequences must end with b''~>''');
    if Copy(B, 1, 2) = '<~' then
      B := Copy(B, 3, Length(B) - 4)
    else
      B := Copy(B, 1, Length(B) - 2);
  end;
  Out := nil;
  Curr := nil;
  { loop over B + 'uuuu' }
  { four more of the highest digit fill the last group; what they add is cut
    off at the end }
  for I := 1 to Length(B) + 4 do
  begin
    if I <= Length(B) then
      C := Byte(Ord(B[I]))
    else
      C := Byte(Ord('u'));
    if (C >= Byte(Ord('!'))) and (C <= Byte(Ord('u'))) then
    begin
      { one more digit of the group of five }
      SetLength(Curr, Length(Curr) + 1);
      Curr[High(Curr)] := C;
      if Length(Curr) = 5 then
      { five digits make four bytes }
      begin
        Acc := 0;
        for J := 0 to 4 do
          Acc := Acc * 85 + UInt64(Curr[J] - 33);
        { five digits can hold more than 32 bits }
        if Acc > $FFFFFFFF then
          raise EBase64Error.Create('Ascii85 overflow');
        WordBytes[0] := Byte((Acc shr 24) and $FF);
        WordBytes[1] := Byte((Acc shr 16) and $FF);
        WordBytes[2] := Byte((Acc shr 8) and $FF);
        WordBytes[3] := Byte(Acc and $FF);
        AppendBytes(Out, WordBytes);
        Curr := nil;
      end;
    end
    { the short form for four zero bytes, only between groups }
    else if C = Byte(Ord('z')) then
    begin
      if Length(Curr) > 0 then
        raise EBase64Error.Create('z inside Ascii85 5-tuple');
      AppendBytes(Out, [0, 0, 0, 0]);
    end
    else if FoldSpaces and (C = Byte(Ord('y'))) then
    begin
      if Length(Curr) > 0 then
        raise EBase64Error.Create('y inside Ascii85 5-tuple');
      AppendBytes(Out, [$20, $20, $20, $20]);
    end
    else if Pos(Chr(C), IgnoreChars) > 0 then
      { a character to skip }
      Continue
    else
      raise EBase64Error.CreateFmt('Non-Ascii85 digit found: %s', [Chr(C)]);
  end;
  { the last group: as many bytes are too many as digits were missing; without
    a last group these are the four digits that were added }
  Padding := 4 - Length(Curr);
  if Padding > 0 then
    SetLength(Out, Length(Out) - Padding);
  Result := Out;
end;

{ the usual list: white space }
function A85Decode(const S: string; FoldSpaces: Boolean; Adobe: Boolean): TByteArray;
begin
  Result := A85DecodeIgnore(S, FoldSpaces, Adobe, ' ' + #9 + #10 + #13 + #11);
end;

{ the way of git and Mercurial, without any short form }
function B85Encode(const Data: TByteArray; Pad: Boolean): string;
begin
  Result := Encode85Core(Data, B85Alphabet, Pad, False, False);
end;

{ the value of a digit in base 85, or -1 }
function B85Value(C: Char): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 1 to Length(B85Alphabet) do
    if B85Alphabet[I] = C then
    begin
      Result := I - 1;
      Exit;
    end;
end;

function B85Decode(const S: string): TByteArray;
var
  B: string;
  Padding, I, J: Integer;
  Acc: UInt64;
  V: Integer;
  WordBytes: array[0..3] of Byte;
begin    { raise sites marked }
  B := S;
  Padding := (5 - (Length(B) mod 5)) mod 5;  { Pascal mod keeps dividend sign }
  { the same trick with the highest digit of this alphabet }
  B := B + StringOfChar('~', Padding);
  Result := nil;
  I := 1;
  { five digits at a time }
  while I <= Length(B) do
  begin
    Acc := 0;
    for J := 0 to 4 do
    begin
      V := B85Value(B[I + J]);
      if V < 0 then
        raise EBase64Error.CreateFmt('bad base85 character at position %d',
          [I - 1 + J]);
      Acc := Acc * 85 + UInt64(V);
    end;
    if Acc > $FFFFFFFF then
      { the place in the message counts from 0 }
      raise EBase64Error.CreateFmt('base85 overflow in hunk starting at byte %d',
        [I - 1]);
    WordBytes[0] := Byte((Acc shr 24) and $FF);
    WordBytes[1] := Byte((Acc shr 16) and $FF);
    WordBytes[2] := Byte((Acc shr 8) and $FF);
    WordBytes[3] := Byte(Acc and $FF);
    AppendBytes(Result, WordBytes);
    Inc(I, 5);
  end;
  { cut the bytes that came from the padding }
  if Padding > 0 then
    SetLength(Result, Length(Result) - Padding);
end;

{ ---- Legacy interface ---- }

const
  MAXBINSIZE = 57;    { (MAXLINESIZE // 4) * 3 with 76 characters a line }

{ the old way for mail: lines of 76 characters }
function EncodeBytes(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  I := 0;
  while I < Length(Data) do
  begin
    { one line of at most 57 bytes, which are 76 characters }
    Result := Result + B64Encode(Copy(Data, I, MAXBINSIZE)) + #10;
    Inc(I, MAXBINSIZE);
  end;
end;

{ the line ends in the text are skipped }
function DecodeBytes(const S: string): TByteArray;
begin
  Result := B64Decode(S);
end;

{ write the characters as they are }
procedure WriteText(Output: TStream; const S: string);
begin
  if S <> '' then
    Output.WriteBuffer(S[1], Length(S));
end;

{ the same from one stream to another }
procedure EncodeStream(Input, Output: TStream);
var
  Chunk: TByteArray;
  N, Got: Integer;
begin
  { read in pieces of one line }
  repeat
    Chunk := nil;
    SetLength(Chunk, MAXBINSIZE);
    N := 0;
    { a stream may give less than it was asked for }
    repeat
      Got := Input.Read(Chunk[N], MAXBINSIZE - N);
      Inc(N, Got);
    until (Got <= 0) or (N = MAXBINSIZE);
    SetLength(Chunk, N);
    WriteText(Output, EncodeBytes(Chunk));
  { the last piece was not full }
  until N < MAXBINSIZE;
end;

{ decode line by line }
procedure DecodeStream(Input, Output: TStream);
var
  Buffer: array[0..4095] of Char;
  Line: string;
  Got, I, Start: Integer;

  procedure DecodeLine;
  var
    Data: TByteArray;
  begin
    { the line end at its end is no base64 and is skipped }
    Data := B64Decode(Line);
    if Data <> nil then
      Output.WriteBuffer(Data[0], Length(Data));
    Line := '';
  end;

  { move a part of the buffer into the line, which may come in several parts }
  procedure Take(Count: Integer);
  var
    Part: string;
  begin
    { the bytes from Start on }
    SetString(Part, PChar(@Buffer[Start]), Count);
    Line := Line + Part;
  end;

begin
  Line := '';
  repeat
    Got := Input.Read(Buffer, SizeOf(Buffer));
    Start := 0;
    for I := 0 to Got - 1 do
      if Buffer[I] = #10 then
      begin
        Take(I + 1 - Start);
        DecodeLine;
        Start := I + 1;
      end;
    { the start of a line that goes on in the next block }
    if Got > Start then
      Take(Got - Start);
  until Got <= 0;
  { the last line has no line end }
  if Line <> '' then
    DecodeLine;
end;

{ ---- main ---- }

{ open(Path, 'rb'). Not with PyIO: that needs the Codecs unit, and so
  zlib1.dll on Windows, in every program that uses base64 }
function OpenSource(const Path: string): THandle;
const
  { of a directory: IsADirectoryError, PermissionError on Windows }
  DirError = {$IFDEF WINDOWS}13{$ELSE}21{$ENDIF};
begin
  if DirectoryExists(Path) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyOSError(DirError, StringX.PythonReprStr(Path));
  Result := FileOpen(Path, fmOpenRead or fmShareDenyNone);
  if Result = THandle(-1) then
    { DOWNPORT: raise -> error code }
{$IFDEF WINDOWS}
    { open() of Python gives the errno, not the Windows code }
    raise PyErrors.PyOSError(PyTypes.PyWinErrToErrno(GetLastOSError),
      StringX.PythonReprStr(Path));
{$ELSE}
    raise PyErrors.PyLastOSError(StringX.PythonReprStr(Path));
{$ENDIF}
end;

{ what the command line of base64.py does, with the streams as parameters }
function Base64Output(const Args: array of string; Input, Output: TStream;
  out ErrorText: string; const Prog: string): Integer;
var
  Opts: TOptPairArray;
  Opt: TOptPair;
  Rest: TStringArray;
  Usage: string;
  Decoding: Boolean;
  Source: THandleStream;
begin
  Result := 0;
  ErrorText := '';
  Usage := 'usage: ' + Prog + ' [-h|-d|-e|-u] [file|-]'#10 +
    '        -h: print this help message and exit'#10 +
    '        -d, -u: decode'#10 +
    '        -e: encode (default)'#10;
  try
    Opts := GetOptX.GetOpt(Args, 'hdeu', [], Rest);
  except
    on E: EGetoptError do
    begin
      { a wrong option: the message and how to use it }
      ErrorText := E.Message + #10 + Usage;
      Exit(2);
    end;
  end;
  Decoding := False;
  for Opt in Opts do
    { the last one of -e, -d and -u counts }
    case Opt.Name of
      '-e': Decoding := False;
      '-d', '-u': Decoding := True;
      '-h':
        begin
          WriteText(Output, Usage);
          Exit;
        end;
    end;
  Source := nil;
  try
    { a file name; a dash means the input that was given }
    if (Length(Rest) > 0) and (Rest[0] <> '-') then
    begin
      Source := THandleStream.Create(OpenSource(Rest[0]));
      Input := Source;
    end;
    if Decoding then
      DecodeStream(Input, Output)
    else
      EncodeStream(Input, Output);
  finally
    { only a file opened here is closed here }
    if Source <> nil then
      FileClose(Source.Handle);
    Source.Free;
  end;
end;

{ the same with the real command line }
procedure Base64Main;
var
  Args: TStringArray;
  Input, Output: THandleStream;
  ErrorText: string;
  I, Code: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  { the parameters without the name of the program }
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Input := THandleStream.Create(StdInputHandle);
  Output := THandleStream.Create(StdOutputHandle);
  try
    try
      Code := Base64Output(Args, Input, Output, ErrorText, ParamStr(0));
    except
      on E: EBase64Error do
      begin
        { as the last line of a Python traceback }
        ErrorText := 'binascii.Error: ' + E.Message + #10;
        Code := 1;
      end;
      on E: EPyError do
      begin
        ErrorText := E.PyName + ': ' + E.Message + #10;
        Code := 1;
      end;
    end;
  finally
    Output.Free;
    Input.Free;
  end;
  Write(ErrOutput, ErrorText);
  { end the program with this code }
  if Code <> 0 then
    Halt(Code);
end;

end.
