unit FnMatch;

{ FnMatch - Free Pascal port of Python's fnmatch module.

  Translated from CPython Lib/fnmatch.py (3.12 branch, SHA 40533a4).
  FPC adaptation (documented): CPython compiles patterns to regexes;
  this port transliterates translate() byte-for-byte (string result)
  but matches with a direct token matcher whose class semantics are
  derived from the same chunk algorithm (no regex engine needed).
  No pattern cache (matching is cheap; caching is CPython-internal).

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
  TMatchKind = (mkStar, mkAny, mkChar, mkClass, mkFail);
  TCharRange = record
    Lo, Hi: Char;
  end;
  TCharRangeArray = array of TCharRange;
  TMatchToken = record
    Kind: TMatchKind;
    Ch: Char;
    Negated: Boolean;
    Ranges: TCharRangeArray;
  end;
  TTokenArray = array of TMatchToken;
  TChunkArray = array of string;
  TPieceKind = (pkStar, pkText);
  TPiece = record
    Kind: TPieceKind;
    Text: string;
  end;
  TPieceArray = array of TPiece;

function At0(const S: string; I0: Integer): Char;
begin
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
  for I := 1 to Length(S) do
    if S[I] in ['&', '~', '|'] then
      Result := Result + '\' + S[I]
    else
      Result := Result + S[I];
end;

{ Port of translate()'s bracket handling. B0 = 0-based index of '['.
  Returns closing ']' 0-based index, or -1 when unterminated.
  StuffOut receives the processed class body (before [ ] wrapping). }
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
  if (J < N) and (At0(Pat, J) = '!') then
    Inc(J);
  if (J < N) and (At0(Pat, J) = ']') then
    Inc(J);
  while (J < N) and (At0(Pat, J) <> ']') do
    Inc(J);
  if J >= N then
  begin
    EndIdx0 := -1;
    StuffOut := '';
    Result := False;
    Exit;
  end;
  EndIdx0 := J;
  Stuff := Slice0(Pat, I0, J);
  HasDash := ContainsChar(Stuff, '-');
  if not HasDash then
  begin
    Stuff := EscapeBackslashes(Stuff);
  end
  else
  begin
    Chunks := nil;
    if At0(Pat, I0) = '!' then
      K := I0 + 2
    else
      K := I0 + 1;
    II := I0;
    while True do
    begin
      K := FindCharFrom(Pat, '-', K, J);
      if K < 0 then
        Break;
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Slice0(Pat, II, K);
      II := K + 1;
      K := K + 3;
    end;
    Chunk := Slice0(Pat, II, J);
    if Chunk <> '' then
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Chunk;
    end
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
    for KK := High(Chunks) downto 1 do
    begin
      if (Chunks[KK - 1] <> '') and (Chunks[KK] <> '') and
         (Chunks[KK - 1][Length(Chunks[KK - 1])] > Chunks[KK][1]) then
      begin
        Chunks[KK - 1] := Copy(Chunks[KK - 1], 1, Length(Chunks[KK - 1]) - 1) +
          Copy(Chunks[KK], 2, Length(Chunks[KK]));
        { delete Chunks[KK] }
        for M := KK to High(Chunks) - 1 do
          Chunks[M] := Chunks[M + 1];
        SetLength(Chunks, Length(Chunks) - 1);
      end;
    end;
    Stuff := '';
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
  if Stuff = '' then
    Result := '(?!)'
  else if Stuff = '!' then
    Result := '.'
  else if Stuff[1] = '!' then
    Result := '[' + '^' + Copy(Stuff, 2, Length(Stuff)) + ']'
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
    if C = '*' then
    begin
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
      if ProcessClass(Pat, I - 1, EndIdx0, Stuff) then
      begin
        SetLength(Res, Length(Res) + 1);
        Res[High(Res)].Kind := pkText;
        Res[High(Res)].Text := ClassBodyFromStuff(Stuff);
        I := EndIdx0 + 1;
      end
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
      OutStr := OutStr + '.*';
      Break;
    end;
    Fixed := '';
    while (I <= High(Res)) and (Res[I].Kind <> pkStar) do
    begin
      Fixed := Fixed + Res[I].Text;
      Inc(I);
    end;
    if I > High(Res) then
    begin
      OutStr := OutStr + '.*' + Fixed;
    end
    else
    begin
      OutStr := OutStr + '(?>.*?' + Fixed + ')';
    end;
  end;
  Result := '(?s:' + OutStr + ')\Z';
end;

{ Parse processed Stuff (regex class body content, escapes) into ranges. }
function BuildRanges(const Body: string): TCharRangeArray;
var
  I: Integer;
  C1, C2: Char;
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
    C1 := Body[I];
    Inc(I);
    if (I <= Length(Body)) and (Body[I] = '-') and (I < Length(Body)) then
    begin
      Inc(I);  { skip '-' }
      if Body[I] = '\' then
        Inc(I);
      if I > Length(Body) then
        Break;
      C2 := Body[I];
      Inc(I);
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
    Tok.Ch := #0;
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
        Tok.Ch := '[';
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Tok;
      end;
    end
    else
    begin
      Tok.Kind := mkChar;
      Tok.Ch := C;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Tok;
    end;
  end;
end;

function TokenMatches(const Tok: TMatchToken; C: Char): Boolean;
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

function MatchTokens(const Toks: TTokenArray; const S: string): Boolean;
var
  Ti, Si, StarIdx, StarMatch: Integer;
begin
  Ti := 0;
  Si := 1;
  StarIdx := -1;
  StarMatch := 0;
  while Si <= Length(S) do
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
