unit Shlex;

{ Shlex - Free Pascal port of Python's shlex module (string subset).

  Translated from CPython Lib/shlex.py (3.12 branch, SHA 40533a4):
  split() with comments/posix modes, quote(), join(), and a string-backed
  TShlexLexer (read_token state machine transliterated).

  Documented gaps:
    - No stream input, push_source/sourcehook, punctuation_chars mode,
      or pushback tokens; lexer input is a string.
    - Word characters are ASCII alphanumerics + '_' plus bytes >= $80
      (CPython posix adds a Latin-1 letter list; with
      whitespace_split=True in split() this only matters to the lexer
      class in state ' ').
    - debug output not ported.

  Errors: EShlexError ('No closing quotation' / 'No escaped character'). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EShlexError = class(EArgumentException);

  TShlexLexer = class
  private
    FInput: string;
    FPos: Integer;          { 1-based cursor into FInput }
    FPosix: Boolean;
    FComments: Boolean;
    FState: Char;           { ' ', 'a', quote char, '\', #0 = done }
    function NextChar(out C: Char): Boolean;
    procedure SkipLine;
    function ReadToken(out Token: string): Boolean;  { False at EOF }
  public
    constructor Create(const Input: string; Posix: Boolean = True;
      Comments: Boolean = False); reintroduce;
    function NextToken(out Token: string): Boolean;
    property Posix: Boolean read FPosix write FPosix;
    property Comments: Boolean read FComments write FComments;
  end;

function ShlexSplit(const S: string; Comments: Boolean = False;
  Posix: Boolean = True): TStringArray;
function ShlexQuote(const S: string): string;
function ShlexJoin(const Parts: array of string): string;

implementation

constructor TShlexLexer.Create(const Input: string; Posix, Comments: Boolean);
begin
  inherited Create;
  FInput := Input;
  FPos := 1;
  FPosix := Posix;
  FComments := Comments;
  FState := ' ';
end;

function TShlexLexer.NextChar(out C: Char): Boolean;
begin
  if FPos <= Length(FInput) then
  begin
    C := FInput[FPos];
    Inc(FPos);
    Result := True;
  end
  else
  begin
    C := #0;
    Result := False;
  end;
end;

procedure TShlexLexer.SkipLine;
begin
  while FPos <= Length(FInput) do
  begin
    if FInput[FPos] = #10 then
    begin
      Inc(FPos);
      Break;
    end;
    Inc(FPos);
  end;
end;

function IsSpaceCh(C: Char): Boolean;
begin
  Result := C in [' ', #9, #13, #10];
end;

function IsWordCh(C: Char): Boolean;
begin
  Result := (C in ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (Ord(C) >= $80);
end;

function TShlexLexer.ReadToken(out Token: string): Boolean;
var
  Quoted: Boolean;
  EscapedState: Char;
  C: Char;
  Has: Boolean;
  ResultTok: string;
begin
  ResultTok := '';
  Quoted := False;
  EscapedState := ' ';
  Result := True;
  while True do
  begin
    Has := NextChar(C);
    if FState = #0 then
    begin
      ResultTok := '';
      Break;
    end
    else if FState = ' ' then
    begin
      if not Has then
      begin
        FState := #0;
        Break;
      end
      else if IsSpaceCh(C) then
      begin
        if (ResultTok <> '') or (FPosix and Quoted) then
          Break;
        Continue;
      end
      else if FComments and (C = '#') then
      begin
        SkipLine;
        Continue;
      end
      else if FPosix and (C = '\') then
      begin
        EscapedState := 'a';
        FState := C;
      end
      else if IsWordCh(C) then
      begin
        ResultTok := C;
        FState := 'a';
      end
      else if (C = '''') or (C = '"') then
      begin
        if not FPosix then
          ResultTok := C;
        FState := C;
      end
      else
      begin
        { whitespace_split=True in split(): any other char starts a word }
        ResultTok := C;
        FState := 'a';
      end;
    end
    else if (FState = '''') or (FState = '"') then
    begin
      Quoted := True;
      if not Has then
        raise EShlexError.Create('No closing quotation');
      if C = FState then
      begin
        if not FPosix then
        begin
          ResultTok := ResultTok + C;
          FState := ' ';
          Break;
        end
        else
          FState := 'a';
      end
      else if FPosix and (C = '\') and (FState = '"') then
      begin
        EscapedState := FState;
        FState := C;
      end
      else
        ResultTok := ResultTok + C;
    end
    else if FState = '\' then
    begin
      if not Has then
        raise EShlexError.Create('No escaped character');
      if ((EscapedState = '''') or (EscapedState = '"')) and
         (C <> '\') and (C <> EscapedState) then
        ResultTok := ResultTok + '\';
      ResultTok := ResultTok + C;
      FState := EscapedState;
    end
    else if FState = 'a' then
    begin
      if not Has then
      begin
        FState := #0;
        Break;
      end
      else if IsSpaceCh(C) then
      begin
        FState := ' ';
        if (ResultTok <> '') or (FPosix and Quoted) then
          Break;
        Continue;
      end
      else if FComments and (C = '#') then
      begin
        SkipLine;
        if FPosix then
        begin
          FState := ' ';
          if (ResultTok <> '') or Quoted then
            Break;
          Continue;
        end;
        { non-posix: continue in word state }
        Continue;
      end
      else if FPosix and ((C = '''') or (C = '"')) then
        FState := C
      else if FPosix and (C = '\') then
      begin
        EscapedState := 'a';
        FState := C;
      end
      else
        ResultTok := ResultTok + C;
    end
    else
    begin
      { unknown state: treat as EOF }
      FState := #0;
      ResultTok := '';
      Break;
    end;
  end;
  Token := ResultTok;
  if FPosix and not Quoted and (ResultTok = '') then
    Result := False;
  if not FPosix and (ResultTok = '') then
    Result := False;
end;

function TShlexLexer.NextToken(out Token: string): Boolean;
begin
  Result := ReadToken(Token);
end;

function ShlexSplit(const S: string; Comments, Posix: Boolean): TStringArray;
var
  Lex: TShlexLexer;
  Tok: string;
begin
  Result := nil;
  Lex := TShlexLexer.Create(S, Posix, Comments);
  try
    while Lex.NextToken(Tok) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Tok;
    end;
  finally
    Lex.Free;
  end;
end;

function ShlexQuote(const S: string): string;
var
  I: Integer;
  C: Char;
  Unsafe: Boolean;
begin
  if S = '' then
  begin
    Result := '''''';
    Exit;
  end;
  Unsafe := False;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if not ((C in ['A'..'Z', 'a'..'z', '0'..'9', '_']) or
            (C in ['@', '%', '+', '=', ':', ',', '.', '/', '-'])) then
    begin
      Unsafe := True;
      Break;
    end;
  end;
  if not Unsafe then
  begin
    Result := S;
    Exit;
  end;
  Result := Chr(39);
  for I := 1 to Length(S) do
    if S[I] = Chr(39) then
      Result := Result + Chr(39) + '"' + Chr(39) + '"' + Chr(39)
    else
      Result := Result + S[I];
  Result := Result + Chr(39);
end;

function ShlexJoin(const Parts: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + ShlexQuote(Parts[I]);
  end;
end;

end.
