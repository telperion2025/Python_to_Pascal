{ ==== helpers for str (code points of UTF-8) and bytes ==== }

function OS(const S: string): TOptStr;
begin
  { a text that is there, even if it is empty }
  Result.Has := True;
  Result.S := S;
end;

function ONone: TOptStr;
begin
  { stands for None }
  Result.Has := False;
  Result.S := '';
end;

function OptEq(const A, B: TOptStr): Boolean;
begin
  { without a text, S does not matter }
  Result := (A.Has = B.Has) and (not A.Has or (A.S = B.S));
end;

function OptStrText(const A: TOptStr): string;
begin
  if A.Has then
    Result := A.S
  else
    Result := 'None';
end;

function OptRepr(const A: TOptStr): string;
begin
  if A.Has then
    Result := PythonReprStr(A.S)
  else
    Result := 'None';
end;

{ the length of the UTF-8 sequence that starts with B (surrogates are
  three bytes, as in the surrogatepass form) }
function SeqLen(B: Byte): Integer; inline;
begin
  { the first byte tells how many belong to the character }
  if B < $80 then
    Result := 1
  else if B >= $F0 then
    Result := 4
  else if B >= $E0 then
    Result := 3
  else if B >= $C0 then
    Result := 2
  { a byte from the middle of a character, taken alone }
  else
    Result := 1;
end;

function CpDecodeAt(const S: string; I: Integer; out N: Integer): Integer;
var
  B: Byte;
begin
  B := Ord(S[I]);
  N := SeqLen(B);
  { the text ends too early, so take the one byte only }
  if I + N - 1 > Length(S) then
    N := 1;
  case N of
    1: Result := B;
    { six bits come from each byte that follows }
    2: Result := ((B and $1F) shl 6) or (Ord(S[I + 1]) and $3F);
    3: Result := ((B and $0F) shl 12) or ((Ord(S[I + 1]) and $3F) shl 6) or
         (Ord(S[I + 2]) and $3F);
  else
    Result := ((B and $07) shl 18) or ((Ord(S[I + 1]) and $3F) shl 12) or
      ((Ord(S[I + 2]) and $3F) shl 6) or (Ord(S[I + 3]) and $3F);
  end;
end;

function CpEncode(Cp: Integer): string;
begin
  { the shortest form that can hold the code point }
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

function CpArray(const S: string): TIntArray;
var
  I, N, K: Integer;
begin
  Result := nil;
  { there cannot be more characters than bytes }
  SetLength(Result, Length(S));
  K := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Result[K] := CpDecodeAt(S, I, N);
    Inc(K);
    Inc(I, N);
  end;
  SetLength(Result, K);
end;

function CpString(const A: TIntArray; From: Integer = 0;
  Upto: Integer = -1): string;
var
  I: Integer;
begin
  { a negative number means "up to the end" }
  if Upto < 0 then
    Upto := Length(A);
  Result := '';
  for I := From to Upto - 1 do
    Result := Result + CpEncode(A[I]);
end;

{ the code points of S, each as a string }
function CpChars(const S: string): TStringArray;
var
  I, N, K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  K := 0;
  I := 1;
  while I <= Length(S) do
  begin
    N := SeqLen(Ord(S[I]));
    { a broken character at the end counts as one byte }
    if I + N - 1 > Length(S) then
      N := 1;
    Result[K] := Copy(S, I, N);
    Inc(K);
    Inc(I, N);
  end;
  SetLength(Result, K);
end;

function CpLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { count only the bytes that begin a character }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ the byte index of code point Index (0-based) of S; Length(S) + 1 past
  the end }
function CpByteIndex(const S: string; Index: Integer): Integer;
var
  K: Integer;
begin
  Result := 1;
  K := 0;
  while (Result <= Length(S)) and (K < Index) do
  begin
    Inc(Result, SeqLen(Ord(S[Result])));
    Inc(K);
  end;
  { a broken character may lead past the end }
  if Result > Length(S) + 1 then
    Result := Length(S) + 1;
end;

{ S[From:Upto] with Python's rules for negative and missing bounds;
  MaxInt is a missing upper bound }
function CpSlice(const S: string; From: Integer; Upto: Integer = MaxInt):
  string;
var
  L, A, B: Integer;
begin
  { the usual case needs no length }
  if (From >= 0) and (Upto = MaxInt) then
  begin
    A := CpByteIndex(S, From);
    Exit(Copy(S, A, MaxInt));
  end;
  L := CpLen(S);
  { a negative index counts from the end }
  if From < 0 then
  begin
    From := From + L;
    if From < 0 then
      From := 0;
  end;
  if From > L then
    From := L;
  if Upto = MaxInt then
    Upto := L
  else if Upto < 0 then
  begin
    Upto := Upto + L;
    if Upto < 0 then
      Upto := 0;
  end;
  if Upto > L then
    Upto := L;
  { an empty or a reversed range gives an empty text }
  if Upto <= From then
    Exit('');
  A := CpByteIndex(S, From);
  B := CpByteIndex(S, Upto);
  Result := Copy(S, A, B - A);
end;

{ S[0] as a string, '' for '' }
function CpFirst(const S: string): string;
var
  N: Integer;
begin
  if S = '' then
    Exit('');
  N := SeqLen(Ord(S[1]));
  if N > Length(S) then
    N := 1;
  Result := Copy(S, 1, N);
end;

{ S[-1] as a string, '' for '' }
function CpLast(const S: string): string;
var
  I: Integer;
begin
  if S = '' then
    Exit('');
  I := Length(S);
  { go back over the bytes in the middle of the character }
  while (I > 1) and ((Ord(S[I]) and $C0) = $80) do
    Dec(I);
  Result := Copy(S, I, MaxInt);
end;

function CpRest(const S: string): string;
begin
  Result := Copy(S, Length(CpFirst(S)) + 1, MaxInt);
end;

function CpAllButLast(const S: string): string;
begin
  Result := Copy(S, 1, Length(S) - Length(CpLast(S)));
end;

function IsSpaceCp(Cp: Integer): Boolean;
begin
  case Cp of
    { all white space that Python knows, also outside ASCII }
    9..13, 28..32, $85, $A0, $1680, $2000..$200A, $2028, $2029, $202F,
    $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

{ str.isspace() }
function PyIsSpace(const S: string): Boolean;
var
  I, N: Integer;
begin
  { an empty text is no white space }
  if S = '' then
    Exit(False);
  I := 1;
  while I <= Length(S) do
  begin
    if not IsSpaceCp(CpDecodeAt(S, I, N)) then
      Exit(False);
    Inc(I, N);
  end;
  Result := True;
end;

function PyIsDigitCh(const C: string): Boolean;
begin
  { str.isdigit of ASCII digits; other Unicode digits are not treated }
  Result := (Length(C) = 1) and (C[1] in ['0'..'9']);
end;

function PyLStrip(const S: string): string;
var
  I, N: Integer;
begin
  I := 1;
  while I <= Length(S) do
  begin
    if not IsSpaceCp(CpDecodeAt(S, I, N)) then
      Break;
    Inc(I, N);
  end;
  Result := Copy(S, I, MaxInt);
end;

function PyRStrip(const S: string): string;
var
  E: Integer;
  L: string;
begin
  Result := S;
  { character by character from the end }
  while Result <> '' do
  begin
    L := CpLast(Result);
    E := 0;
    if not IsSpaceCp(CpDecodeAt(L, 1, E)) then
      Break;
    SetLength(Result, Length(Result) - Length(L));
  end;
end;

function PyStrip(const S: string): string;
begin
  Result := PyRStrip(PyLStrip(S));
end;

function StripChars(const S, Chars: string; Left, Right: Boolean): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  if Left then
    { Chars holds ASCII only, so bytes will do }
    while (A <= B) and (Pos(S[A], Chars) > 0) do
      Inc(A);
  if Right then
    while (B >= A) and (Pos(S[B], Chars) > 0) do
      Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

{ str.lower()/upper() of ASCII letters; other letters are kept }
function PyLower(const S: string): string;
begin
  Result := LowerCase(S);
end;

function PyUpper(const S: string): string;
begin
  Result := UpperCase(S);
end;

function StartsWith(const S, P: string): Boolean; inline;
begin
  Result := (Length(P) <= Length(S)) and (Copy(S, 1, Length(P)) = P);
end;

function EndsWith(const S, P: string): Boolean; inline;
begin
  Result := (Length(P) <= Length(S)) and
    (Copy(S, Length(S) - Length(P) + 1, Length(P)) = P);
end;

{ str.splitlines(keepends) }
function PySplitLines(const S: string; KeepEnds: Boolean = False):
  TStringArray;
var
  I, Start, N, Cp, K, EolLen: Integer;
begin
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  I := 1;
  Start := 1;
  while I <= Length(S) do
  begin
    Cp := CpDecodeAt(S, I, N);
    EolLen := 0;
    { all ends of lines that Python knows for text }
    case Cp of
      10, 11, 12, 28, 29, 30, $85, $2028, $2029:
        EolLen := N;
      13:
        { CR and LF together are one end }
        if (I < Length(S)) and (S[I + 1] = #10) then
          EolLen := 2
        else
          EolLen := 1;
    end;
    if EolLen > 0 then
    begin
      SetLength(Result, K + 1);
      { with the end of the line or without }
      if KeepEnds then
        Result[K] := Copy(S, Start, I + EolLen - Start)
      else
        Result[K] := Copy(S, Start, I - Start);
      Inc(K);
      Inc(I, EolLen);
      Start := I;
    end
    else
      Inc(I, N);
  end;
  { the last line may have no end }
  if Start <= Length(S) then
  begin
    SetLength(Result, K + 1);
    Result[K] := Copy(S, Start, MaxInt);
  end;
end;

{ str.split(sep) with a non-empty separator; MaxSplit < 0 for all }
function PySplitSep(const S, Sep: string; MaxSplit: Integer = -1):
  TStringArray;
var
  I, K, P: Integer;
  Rest: string;
begin
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  Rest := S;
  while True do
  begin
    { enough pieces, the rest stays in one }
    if (MaxSplit >= 0) and (K >= MaxSplit) then
      Break;
    P := Pos(Sep, Rest);
    if P = 0 then
      Break;
    SetLength(Result, K + 1);
    Result[K] := Copy(Rest, 1, P - 1);
    Inc(K);
    Rest := Copy(Rest, P + Length(Sep), MaxInt);
  end;
  { there is always a last piece, though it may be empty }
  SetLength(Result, K + 1);
  Result[K] := Rest;
  { keeps the compiler quiet about I }
  I := 0;
  if I = 0 then ;
end;

{ str.split() on whitespace runs }
function PySplitWs(const S: string): TStringArray;
var
  I, N, Start, K: Integer;
  InWord: Boolean;
begin
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  I := 1;
  Start := 1;
  InWord := False;
  while I <= Length(S) do
  begin
    if IsSpaceCp(CpDecodeAt(S, I, N)) then
    begin
      { the end of a word }
      if InWord then
      begin
        SetLength(Result, K + 1);
        Result[K] := Copy(S, Start, I - Start);
        Inc(K);
        InWord := False;
      end;
    end
    else if not InWord then
    begin
      InWord := True;
      Start := I;
    end;
    Inc(I, N);
  end;
  { the last word ends with the text }
  if InWord then
  begin
    SetLength(Result, K + 1);
    Result[K] := Copy(S, Start, MaxInt);
  end;
end;

function JoinStr(const Sep: string; const A: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    { no separator before the first one }
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function JoinList(const Sep: string; L: TStrings): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + L[I];
  end;
end;

{ ---- codecs ---- }

function EncodeStr(const S, Codec: string; const Errors: string = 'strict'):
  RawByteString;
begin
  Result := BytesToRaw(CodecEncodeText(S, Codec, Errors));
end;

function DecodeBytes(const B: RawByteString; const Codec: string;
  const Errors: string = 'strict'): string;
begin
  Result := CodecDecodeBytes(BytesOf(B), Codec, Errors);
end;

{ s.encode(Codec) succeeds }
function CanEncode(const S, Codec: string): Boolean;
begin
  { trying is the only sure way to know }
  try
    EncodeStr(S, Codec);
    Result := True;
  except
    on ECodecsUnicodeEncodeError do
      Result := False;
  end;
end;

{ the latin-1 str of bytes: one code point a byte }
function Latin1Str(const B: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(B) do
    Result := Result + CpEncode(Ord(B[I]));
end;

{ the str of bytes as raw-unicode-escape decodes them }
function RawUnicodeEscape(const S: string): RawByteString;
begin
  Result := EncodeStr(S, 'raw-unicode-escape');
end;
