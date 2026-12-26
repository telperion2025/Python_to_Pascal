unit FnMatch;

{ FnMatch - Free Pascal port of Python's fnmatch module.

  Translated from CPython Lib/fnmatch.py (3.12 branch, SHA 40533a4).
  FPC adaptation (documented): CPython compiles patterns to regexes;
  this port transliterates translate() byte-for-byte (string result)
  but matches with a direct token matcher whose class semantics are
  derived from the same chunk algorithm (no regex engine needed).
  No pattern cache (matching is cheap; caching is CPython-internal).
  Strings are UTF-8; matching and the class chunk algorithm work per
  code point, as Python str does (invalid bytes -> U+DC80..U+DCFF).

  Implemented: fnmatchcase, fnmatch (per OsPath flavour normcase),
  filter, translate. See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, OsPath;

type
  EFnMatchError = class(EArgumentException);

function FnMatchCase(const Name, Pat: string): Boolean;
function FnMatch(const Name, Pat: string; Flavor: TPathFlavor): Boolean;
function FnMatchFilter(const Names: array of string; const Pat: string;
  Flavor: TPathFlavor): TStringArray;
function FnMatchTranslate(const Pat: string): string;

implementation

type
  { star, question mark, one character, square brackets, never }
  TMatchKind = (mkStar, mkAny, mkChar, mkClass, mkFail);
  { Code points: Python matches str patterns per character, so UTF-8
    input is decoded (invalid bytes map to U+DC80..U+DCFF, as
    surrogateescape does for os.fsdecode). }
  TCharRange = record
    Lo, Hi: Cardinal;
  end;
  TCharRangeArray = array of TCharRange;
  { one step of a pattern that is ready for use }
  TMatchToken = record
    Kind: TMatchKind;
    Ch: Cardinal;
    Negated: Boolean;
    Ranges: TCharRangeArray;
  end;
  TTokenArray = array of TMatchToken;
  TChunkArray = array of string;
  { a pattern is first cut into stars and all else }
  TPieceKind = (pkStar, pkText);
  TPiece = record
    Kind: TPieceKind;
    Text: string;
  end;
  TPieceArray = array of TPiece;

function At0(const S: string; I0: Integer): Char;
begin
  { #0 for places outside the text, so the caller need not check }
  if (I0 >= 0) and (I0 < Length(S)) then
    Result := S[I0 + 1]
  else
    Result := #0;
end;

function FindCharFrom(const S: string; C: Char; Start0, End0Excl: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  { places count from 0, as in Python, and the end is left out }
  for I := Start0 to End0Excl - 1 do
    if S[I + 1] = C then
    begin
      Result := I;
      Exit;
    end;
end;

function ContainsChar(const S: string; C: Char): Boolean;
begin
  Result := Pos(C, S) > 0;
end;

function Slice0(const S: string; A0, B0Excl: Integer): string;
begin
  if B0Excl <= A0 then
    Result := ''
  else
    Result := Copy(S, A0 + 1, B0Excl - A0);
end;

function ReEscape(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    { all signs that mean something in a regular expression }
    if (C in ['(', ')', '[', ']', '{', '}', '?', '*', '+', '-', '|', '^', '$',
              '\', '.', '&', '~', '#', ' ', #9, #10, #13, #11, #12]) then
      Result := Result + '\' + C
    else
      Result := Result + C;
  end;
end;

function EscapeBackslashes(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] = '\' then
      Result := Result + '\\'
    else
      Result := Result + S[I];
end;

function EscapeChunk(const S: string): string;
var
  T: string;
  I: Integer;
begin
  T := EscapeBackslashes(S);
  Result := '';
  for I := 1 to Length(T) do
    if T[I] = '-' then
      Result := Result + '\-'
    else
      Result := Result + T[I];
end;

function EscapeSetOps(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  { two of them in a row will have a meaning one day }
  for I := 1 to Length(S) do
    if S[I] in ['&', '~', '|'] then
      Result := Result + '\' + S[I]
    else
      Result := Result + S[I];
end;

{ Port of translate()'s bracket handling. B0 = 0-based index of '['.
  Returns closing ']' 0-based index, or -1 when unterminated.
  StuffOut receives the processed class body (before [ ] wrapping). }
function NextCp(const S: string; var I: Integer): Cardinal; forward;

{ 0-based byte index after skipping Count code points from byte B0
  (Python indexes str by character, not byte). }
function CpSkip(const S: string; B0, Count: Integer): Integer;
var
  I: Integer;
begin
  I := B0 + 1;
  while (Count > 0) and (I <= Length(S)) do
  begin
    NextCp(S, I);
    Dec(Count);
  end;
  { past the end it goes on counting, like an index in Python }
  Result := I - 1 + Count;
end;

{ Byte length of the last code point of S (S non-empty). }
function LastCpLen(const S: string): Integer;
var
  I, Prev: Integer;
begin
  { UTF-8 is read from the front, so go through all of it }
  I := 1;
  Prev := 1;
  while I <= Length(S) do
  begin
    Prev := I;
    NextCp(S, I);
  end;
  Result := Length(S) + 1 - Prev;
end;

function FirstCpLen(const S: string): Integer;
var
  I: Integer;
begin
  I := 1;
  NextCp(S, I);
  Result := I - 1;
end;

function LastCpOf(const S: string): Cardinal;
var
  I: Integer;
begin
  I := Length(S) + 1 - LastCpLen(S);
  Result := NextCp(S, I);
end;

function FirstCpOf(const S: string): Cardinal;
var
  I: Integer;
begin
  I := 1;
  Result := NextCp(S, I);
end;

function ProcessClass(const Pat: string; B0: Integer;
  out EndIdx0: Integer; out StuffOut: string): Boolean;
var
  I0, J, N, K, II, KK: Integer;
  Stuff: string;
  Chunks: TStringArray;
  Chunk: string;
  HasDash: Boolean;
  M: Integer;
begin
  N := Length(Pat);
  I0 := B0 + 1;
  J := I0;
  { an exclamation mark turns the meaning around }
  if (J < N) and (At0(Pat, J) = '!') then
    Inc(J);
  { a bracket at this place does not end the list }
  if (J < N) and (At0(Pat, J) = ']') then
    Inc(J);
  { look for the end of the list }
  while (J < N) and (At0(Pat, J) <> ']') do
    Inc(J);
  { there is none, so the bracket stands for itself }
  if J >= N then
  begin
    EndIdx0 := -1;
    StuffOut := '';
    Result := False;
    Exit;
  end;
  EndIdx0 := J;
  Stuff := Slice0(Pat, I0, J);
  { a hyphen stands for a range of characters }
  HasDash := ContainsChar(Stuff, '-');
  if not HasDash then
  begin
    Stuff := EscapeBackslashes(Stuff);
  end
  else
  begin
    { cut at each hyphen that can stand for a range }
    Chunks := nil;
    { a hyphen at the first place stands for itself }
    if At0(Pat, I0) = '!' then
      K := CpSkip(Pat, I0 + 1, 1)
    else
      K := CpSkip(Pat, I0, 1);
    II := I0;
    while True do
    { look for the next hyphen before the end }
    begin
      K := FindCharFrom(Pat, '-', K, J);
      if K < 0 then
        Break;
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Slice0(Pat, II, K);
      II := K + 1;
      { the character after a hyphen ends the range, so go past it }
      K := CpSkip(Pat, K + 1, 2);
    end;
    Chunk := Slice0(Pat, II, J);
    if Chunk <> '' then
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Chunk;
    end
    { the hyphen was the last sign, so it stands for itself }
    else
    begin
      { CPython: chunks[-1] += '-' }
      if Length(Chunks) > 0 then
        Chunks[High(Chunks)] := Chunks[High(Chunks)] + '-'
      else
      begin
        SetLength(Chunks, 1);
        Chunks[0] := '-';
      end;
    end;
    { Remove empty ranges (CPython deletion loop). }
    { from the end, as pieces are taken out }
    for KK := High(Chunks) downto 1 do
    begin
      if (Chunks[KK - 1] <> '') and (Chunks[KK] <> '') and
         (LastCpOf(Chunks[KK - 1]) > FirstCpOf(Chunks[KK])) then
      begin
        Chunks[KK - 1] := Copy(Chunks[KK - 1], 1,
          Length(Chunks[KK - 1]) - LastCpLen(Chunks[KK - 1])) +
          Copy(Chunks[KK], FirstCpLen(Chunks[KK]) + 1, Length(Chunks[KK]));
        { delete Chunks[KK] }
        { close the gap }
        for M := KK to High(Chunks) - 1 do
          Chunks[M] := Chunks[M + 1];
        SetLength(Chunks, Length(Chunks) - 1);
      end;
    end;
    Stuff := '';
    { these hyphens are the ranges, all others get a backslash }
    for KK := 0 to High(Chunks) do
    begin
      if KK > 0 then
        Stuff := Stuff + '-';
      Stuff := Stuff + EscapeChunk(Chunks[KK]);
    end;
  end;
  Stuff := EscapeSetOps(Stuff);
  StuffOut := Stuff;
  Result := True;
end;

function ClassBodyFromStuff(const Stuff: string): string;
begin
  { no character can match }
  if Stuff = '' then
    Result := '(?!)'
  { any character matches }
  else if Stuff = '!' then
    Result := '.'
  { this is how a regular expression says it }
  else if Stuff[1] = '!' then
    Result := '[' + '^' + Copy(Stuff, 2, Length(Stuff)) + ']'
  { these mean something at the first place }
  else if Stuff[1] in ['^', '['] then
    Result := '[\' + Stuff + ']'
  else
    Result := '[' + Stuff + ']';
end;

function FnMatchTranslate(const Pat: string): string;
var
  Res: TPieceArray;
  I, N: Integer;
  C: Char;
  Stuff: string;
  EndIdx0: Integer;
  OutStr: string;
  Fixed: string;
begin
  Res := nil;
  I := 0;
  N := Length(Pat);
  while I < N do
  begin
    C := Pat[I + 1];
    Inc(I);
    { take the sign first, so I stands behind it }
    if C = '*' then
    begin
      { several stars in a row count as one }
      if (Length(Res) = 0) or (Res[High(Res)].Kind <> pkStar) then
      begin
        SetLength(Res, Length(Res) + 1);
        Res[High(Res)].Kind := pkStar;
        Res[High(Res)].Text := '';
      end;
    end
    else if C = '?' then
    begin
      SetLength(Res, Length(Res) + 1);
      Res[High(Res)].Kind := pkText;
      Res[High(Res)].Text := '.';
    end
    else if C = '[' then
    begin
      { I is one too far for the bracket }
      if ProcessClass(Pat, I - 1, EndIdx0, Stuff) then
      begin
        SetLength(Res, Length(Res) + 1);
        Res[High(Res)].Kind := pkText;
        Res[High(Res)].Text := ClassBodyFromStuff(Stuff);
        I := EndIdx0 + 1;
      end
      { no end was found, so the bracket is a plain sign }
      else
      begin
        SetLength(Res, Length(Res) + 1);
        Res[High(Res)].Kind := pkText;
        Res[High(Res)].Text := '\[';
      end;
    end
    else
    begin
      SetLength(Res, Length(Res) + 1);
      Res[High(Res)].Kind := pkText;
      Res[High(Res)].Text := ReEscape(C);
    end;
  end;

  { text before the first star }
  OutStr := '';
  I := 0;
  while (I <= High(Res)) and (Res[I].Kind <> pkStar) do
  begin
    OutStr := OutStr + Res[I].Text;
    Inc(I);
  end;
  while I <= High(Res) do
  begin
    { Res[I] is STAR }
    Inc(I);
    if I > High(Res) then
    begin
      { the star at the end takes all the rest }
      OutStr := OutStr + '.*';
      Break;
    end;
    Fixed := '';
    while (I <= High(Res)) and (Res[I].Kind <> pkStar) do
    begin
      Fixed := Fixed + Res[I].Text;
      Inc(I);
    end;
    { the last piece has to reach the end of the text }
    if I > High(Res) then
    begin
      OutStr := OutStr + '.*' + Fixed;
    end
    { the first place that fits will do, so there is no way back }
    else
    begin
      OutStr := OutStr + '(?>.*?' + Fixed + ')';
    end;
  end;
  { the dot also matches the end of a line }
  Result := '(?s:' + OutStr + ')\Z';
end;

{ Decode the code point starting at byte I (1-based) and advance I. }
function NextCp(const S: string; var I: Integer): Cardinal;
var
  B, Need, K: Integer;
  Cp, MinCp: Cardinal;
begin
  B := Ord(S[I]);
  Inc(I);
  { plain ASCII }
  if B < $80 then
    Exit(B);
  if (B and $E0) = $C0 then
  begin
    Need := 1; Cp := B and $1F; MinCp := $80;
  end
  else if (B and $F0) = $E0 then
  begin
    Need := 2; Cp := B and $0F; MinCp := $800;
  end
  else if (B and $F8) = $F0 then
  begin
    Need := 3; Cp := B and $07; MinCp := $10000;
  end
  else
    Exit($DC00 + Cardinal(B));
  if I + Need - 1 > Length(S) then
    Exit($DC00 + Cardinal(B));
  for K := 0 to Need - 1 do
    if (Ord(S[I + K]) and $C0) <> $80 then
      Exit($DC00 + Cardinal(B))
    else
      Cp := (Cp shl 6) or Cardinal(Ord(S[I + K]) and $3F);
  if (Cp < MinCp) or (Cp > $10FFFF) or ((Cp >= $D800) and (Cp <= $DFFF)) then
    Exit($DC00 + Cardinal(B));
  Inc(I, Need);
  Result := Cp;
end;

{ Parse processed Stuff (regex class body content, escapes) into ranges. }
function BuildRanges(const Body: string): TCharRangeArray;
var
  I: Integer;
  C1, C2: Cardinal;
begin
  Result := nil;
  I := 1;
  while I <= Length(Body) do
  begin
    if Body[I] = '\' then
    begin
      Inc(I);
      if I > Length(Body) then
        Break;
    end;
    C1 := NextCp(Body, I);
    if (I <= Length(Body)) and (Body[I] = '-') and (I < Length(Body)) then
    begin
      Inc(I);  { skip '-' }
      if Body[I] = '\' then
        Inc(I);
      if I > Length(Body) then
        Break;
      C2 := NextCp(Body, I);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Lo := C1;
      Result[High(Result)].Hi := C2;
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Lo := C1;
      Result[High(Result)].Hi := C1;
    end;
  end;
end;

function Tokenize(const Pat: string): TTokenArray;
var
  I, N, EndIdx0: Integer;
  C: Char;
  Stuff: string;
  Tok: TMatchToken;
  Negated: Boolean;
  Body: string;
begin
  Result := nil;
  N := Length(Pat);
  I := 0;
  while I < N do
  begin
    C := Pat[I + 1];
    Inc(I);
    Tok.Negated := False;
    Tok.Ranges := nil;
    Tok.Ch := 0;
    if C = '*' then
    begin
      if (Length(Result) = 0) or (Result[High(Result)].Kind <> mkStar) then
      begin
        Tok.Kind := mkStar;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Tok;
      end;
    end
    else if C = '?' then
    begin
      Tok.Kind := mkAny;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Tok;
    end
    else if C = '[' then
    begin
      if ProcessClass(Pat, I - 1, EndIdx0, Stuff) then
      begin
        if Stuff = '' then
        begin
          Tok.Kind := mkFail;
        end
        else if Stuff = '!' then
        begin
          Tok.Kind := mkAny;
        end
        else
        begin
          Tok.Kind := mkClass;
          Negated := False;
          Body := Stuff;
          if Body[1] = '!' then
          begin
            Negated := True;
            Body := Copy(Body, 2, Length(Body));
          end;
          Tok.Negated := Negated;
          Tok.Ranges := BuildRanges(Body);
        end;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Tok;
        I := EndIdx0 + 1;
      end
      else
      begin
        Tok.Kind := mkChar;
        Tok.Ch := Ord('[');
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Tok;
      end;
    end
    else
    begin
      Tok.Kind := mkChar;
      { I is C's 1-based position; consume its whole code point }
      Tok.Ch := NextCp(Pat, I);
      Dec(I);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Tok;
    end;
  end;
end;

function TokenMatches(const Tok: TMatchToken; C: Cardinal): Boolean;
var
  I: Integer;
  InSet: Boolean;
begin
  case Tok.Kind of
    mkAny: Result := True;
    mkChar: Result := C = Tok.Ch;
    mkFail: Result := False;
    mkClass:
      begin
        InSet := False;
        for I := 0 to High(Tok.Ranges) do
          if (C >= Tok.Ranges[I].Lo) and (C <= Tok.Ranges[I].Hi) then
          begin
            InSet := True;
            Break;
          end;
        if Tok.Negated then
          Result := not InSet
        else
          Result := InSet;
      end;
  else
    Result := False;
  end;
end;

function MatchTokens(const Toks: TTokenArray; const Str: string): Boolean;
var
  Ti, Si, StarIdx, StarMatch, Bi, N: Integer;
  S: array of Cardinal;
begin
  S := nil;
  SetLength(S, Length(Str) + 1);
  N := 0;
  Bi := 1;
  while Bi <= Length(Str) do
  begin
    Inc(N);
    S[N] := NextCp(Str, Bi);
  end;
  SetLength(S, N + 1);
  Ti := 0;
  Si := 1;
  StarIdx := -1;
  StarMatch := 0;
  while Si <= N do
  begin
    if Ti <= High(Toks) then
    begin
      if Toks[Ti].Kind = mkStar then
      begin
        StarIdx := Ti;
        StarMatch := Si;
        Inc(Ti);
        Continue;
      end;
      if TokenMatches(Toks[Ti], S[Si]) then
      begin
        Inc(Ti);
        Inc(Si);
        Continue;
      end;
    end;
    if StarIdx >= 0 then
    begin
      Ti := StarIdx + 1;
      Inc(StarMatch);
      Si := StarMatch;
      Continue;
    end;
    Result := False;
    Exit;
  end;
  while (Ti <= High(Toks)) and (Toks[Ti].Kind = mkStar) do
    Inc(Ti);
  Result := Ti > High(Toks);
end;

function FnMatchCase(const Name, Pat: string): Boolean;
begin
  Result := MatchTokens(Tokenize(Pat), Name);
end;

function FnMatch(const Name, Pat: string; Flavor: TPathFlavor): Boolean;
var
  Lib: TPathLib;
begin
  Lib := TPathLib.Create(Flavor);
  try
    Result := FnMatchCase(Lib.NormCase(Name), Lib.NormCase(Pat));
  finally
    Lib.Free;
  end;
end;

function FnMatchFilter(const Names: array of string; const Pat: string;
  Flavor: TPathFlavor): TStringArray;
var
  I: Integer;
  Lib: TPathLib;
  NormPat: string;
begin
  Result := nil;
  Lib := TPathLib.Create(Flavor);
  try
    NormPat := Lib.NormCase(Pat);
    for I := 0 to High(Names) do
      if FnMatchCase(Lib.NormCase(Names[I]), NormPat) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Names[I];
      end;
  finally
    Lib.Free;
  end;
end;

end.
