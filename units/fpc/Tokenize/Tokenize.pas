unit Tokenize;

{ Tokenize - Pascal port of tokenize.generate_tokens of CPython 3.12.

  Translation of CPython 3.12.13 Parser/tokenizer.c (PSF) in the mode
  that Python/Python-tokenize.c gives it for the tokenize module: input
  through a readline function (_PyTokenizer_FromReadline with exec
  input), extra tokens on (COMMENT, NL, exact operator strings, no
  literal checks), and TokenizerIter's conversion of each token to the
  5-tuple of TokenInfo with character columns and the physical line.
  Lib/tokenize.py's generate_tokens wraps it: a plain SyntaxError of the
  tokenizer becomes TokenError(msg, (lineno, offset)), with
  _transform_msg's 'EOF in multi-line string'; an IndentationError or
  TabError passes through.

  The functions follow tokenizer.c: tok_nextc, tok_backup,
  tok_underflow_readline, tok_readline_string, tok_continuation_line,
  tok_decimal_tail, tok_get_normal_mode (indentation, comments,
  identifiers and string prefixes, newlines, numbers, strings, line
  continuation, operators and brackets), tok_get_fstring_mode (the
  PEP 701 f-string states) and tokenizeriter_next.

  Adaptations:
  - Lines come from a TStringArray, or from a TReadLineFunc method that
    returns False at the end (readline's StopIteration). Text is UTF-8,
    and is not checked for invalid sequences (ensure_utf8).
  - Only the parts of the tokenizer that the extra-token mode reaches
    are translated: no type comments, interactive prompts, async_hacks
    lookahead (ASYNC and AWAIT come out as NAME either way), or the
    f-string debug-expression text (token metadata, which tokenize
    does not show).
  - The SyntaxWarning for an invalid escape before a brace in an
    f-string is not issued.
  - Errors are the ESyntaxError, EIndentationError and ETabError of the
    Ast unit, and ETokenError for TokenError. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, Ast;

const
  { Lib/token.py }
  TOKEN_ENDMARKER = 0;
  TOKEN_NAME = 1;
  TOKEN_NUMBER = 2;
  TOKEN_STRING = 3;
  TOKEN_NEWLINE = 4;
  TOKEN_INDENT = 5;
  TOKEN_DEDENT = 6;
  TOKEN_OP = 55;
  TOKEN_FSTRING_START = 61;
  TOKEN_FSTRING_MIDDLE = 62;
  TOKEN_FSTRING_END = 63;
  TOKEN_COMMENT = 64;
  TOKEN_NL = 65;
  TOKEN_ERRORTOKEN = 66;

type
  ETokenError = class(Exception)
  public
    Msg: string;
    Lineno: Integer;
    Offset: Integer;
  end;

  TTokenInfo = record
    TokType: Integer;
    Str: string;
    StartRow, StartCol: Integer;
    EndRow, EndCol: Integer;
    Line: string;
  end;

  TTokenInfoArray = array of TTokenInfo;

  { readline: False when there are no more lines }
  TReadLineFunc = function(out Line: string): Boolean of object;

  TTokenizerMode = record
    Kind: Integer; { TOK_REGULAR_MODE or TOK_FSTRING_MODE }
    Quote: Integer;
    QuoteSize: Integer;
    Raw: Boolean;
    CurlyBracketDepth: Integer;
    CurlyBracketExprStartDepth: Integer;
    FStringStart: Integer;
    FStringMultiLineStart: Integer;
    FStringLineStart: Integer;
    InFormatSpec: Boolean;
    FStringDebug: Boolean;
  end;

  { the tokenizer and the TokenizerIter over it }
  TTokenizer = class
  private
    FLines: TStringArray;
    FLineIndex: Integer;
    FReadLine: TReadLineFunc;
    { struct tok_state; positions are byte offsets into Buf, -1 for NULL }
    Buf: string;
    Cur, Inp, Start: Integer;
    LineStart, MultiLineStart: Integer;
    Done: Integer;
    Lineno, FirstLineno: Integer;
    Level: Integer;
    Indent: Integer;
    IndStack, AltIndStack: array[0..99] of Integer;
    Pendin: Integer;
    AtBol: Boolean;
    CommentNewline: Boolean;
    ImplicitNewline: Boolean;
    ParenStack: array[0..199] of Integer;
    ParenLinenoStack: array[0..199] of Integer;
    Modes: array[0..149] of TTokenizerMode;
    ModeIndex: Integer;
    { the error the tokenizer raised (PyErr_Occurred) }
    FError: Exception;
    { tokenizeriterobject }
    FDone: Boolean;
    LastLine: string;
    LastLineno: Integer;
    ByteColOffsetDiff: Integer;
    { the token of tok_get }
    TokStart, TokEnd: Integer;
    function ReadLine(out S: string): Boolean;
    function UnderflowReadline: Boolean;
    function NextC: Integer;
    procedure Backup(C: Integer);
    function ByteAt(P: Integer): Integer;
    function SyntaxErrorRange(const Msg: string;
      ColOffset, EndColOffset: Integer): Integer;
    function SyntaxError(const Msg: string): Integer;
    function IndentError: Integer;
    function ContinuationLine: Integer;
    function DecimalTail: Integer;
    function MakeToken(TokType, PStart, PEnd: Integer): Integer;
    function GetNormalMode(var CurMode: TTokenizerMode): Integer;
    function GetFStringMode(var CurMode: TTokenizerMode): Integer;
    function Get: Integer;
    function TokenizerError: Exception;
  public
    constructor Create(const Lines: TStringArray); overload;
    constructor Create(ReadLineFunc: TReadLineFunc); overload;
    destructor Destroy; override;
    { the next token; False after the TOKEN_ENDMARKER. Raises ETokenError,
      EIndentationError or ETabError as generate_tokens does. }
    function Next(out Info: TTokenInfo): Boolean;
  end;

{ tokenize.generate_tokens over a list of lines (each with its line
  ending), all at once }
function GenerateTokens(const Lines: TStringArray): TTokenInfoArray;
{ the lines of a text, each keeping its '\n' (str.splitlines(True) for
  '\n' and '\r\n' endings) }
function SourceLinesOf(const Source: string): TStringArray;
{ token.tok_name }
function TokName(TokType: Integer): string;

implementation

const
  EOF_CH = -1;
  E_OK = 10;
  E_EOF = 11;
  E_TOKEN = 13;
  E_ERROR = 17;
  E_TABSPACE = 18;
  E_TOODEEP = 20;
  E_DEDENT = 21;
  E_EOFS = 23;
  E_EOLS = 24;
  E_LINECONT = 25;

  TOK_REGULAR_MODE = 0;
  TOK_FSTRING_MODE = 1;

  TABSIZE = 8;
  ALTTABSIZE = 1;
  MAXINDENT = 100;
  MAXLEVEL = 200;
  MAXFSTRINGLEVEL = 150;
  MAX_EXPR_NESTING = 3;

function TokName(TokType: Integer): string;
begin
  case TokType of
    TOKEN_ENDMARKER: Result := 'ENDMARKER';
    TOKEN_NAME: Result := 'NAME';
    TOKEN_NUMBER: Result := 'NUMBER';
    TOKEN_STRING: Result := 'STRING';
    TOKEN_NEWLINE: Result := 'NEWLINE';
    TOKEN_INDENT: Result := 'INDENT';
    TOKEN_DEDENT: Result := 'DEDENT';
    TOKEN_OP: Result := 'OP';
    TOKEN_FSTRING_START: Result := 'FSTRING_START';
    TOKEN_FSTRING_MIDDLE: Result := 'FSTRING_MIDDLE';
    TOKEN_FSTRING_END: Result := 'FSTRING_END';
    TOKEN_COMMENT: Result := 'COMMENT';
    TOKEN_NL: Result := 'NL';
    TOKEN_ERRORTOKEN: Result := 'ERRORTOKEN';
  else
    Result := IntToStr(TokType);
  end;
end;

function SourceLinesOf(const Source: string): TStringArray;
var
  I, S: Integer;
begin
  Result := nil;
  S := 1;
  for I := 1 to Length(Source) do
    if Source[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(Source, S, I - S + 1);
      S := I + 1;
    end;
  if S <= Length(Source) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(Source, S, MaxInt);
  end;
end;

function IsDigit(C: Integer): Boolean; inline;
begin
  Result := (C >= Ord('0')) and (C <= Ord('9'));
end;

function IsXDigit(C: Integer): Boolean; inline;
begin
  Result := IsDigit(C) or ((C >= Ord('a')) and (C <= Ord('f'))) or
    ((C >= Ord('A')) and (C <= Ord('F')));
end;

function IsPotentialIdentifierStart(C: Integer): Boolean; inline;
begin
  Result := ((C >= Ord('a')) and (C <= Ord('z'))) or
    ((C >= Ord('A')) and (C <= Ord('Z'))) or (C = Ord('_')) or (C >= 128);
end;

function IsPotentialIdentifierChar(C: Integer): Boolean; inline;
begin
  Result := IsPotentialIdentifierStart(C) or IsDigit(C);
end;

function LowerCh(C: Integer): Integer; inline;
begin
  if (C >= Ord('A')) and (C <= Ord('Z')) then
    Result := C + 32
  else
    Result := C;
end;

{ _PyToken_TwoChars and _PyToken_ThreeChars of Parser/token.c: True
  when the characters make an operator }
function IsTwoChars(C1, C2: Integer): Boolean;
var
  S: string;
begin
  if (C1 < 0) or (C2 < 0) or (C1 > 255) or (C2 > 255) then
    Exit(False);
  S := Chr(C1) + Chr(C2);
  Result := (S = '!=') or (S = '%=') or (S = '&=') or (S = '**') or
    (S = '*=') or (S = '+=') or (S = '-=') or (S = '->') or (S = '//') or
    (S = '/=') or (S = ':=') or (S = '<<') or (S = '<=') or (S = '<>') or
    (S = '==') or (S = '>=') or (S = '>>') or (S = '@=') or (S = '^=') or
    (S = '|=');
end;

function IsThreeChars(C1, C2, C3: Integer): Boolean;
var
  S: string;
begin
  if (C1 < 0) or (C2 < 0) or (C3 < 0) or (C1 > 255) or (C2 > 255) or
    (C3 > 255) then
    Exit(False);
  S := Chr(C1) + Chr(C2) + Chr(C3);
  Result := (S = '**=') or (S = '...') or (S = '//=') or (S = '<<=') or
    (S = '>>=');
end;

{ Py_UNICODE_ISPRINTABLE of an ASCII character }
function IsPrintableAscii(C: Integer): Boolean;
begin
  Result := (C >= 32) and (C < 127);
end;

{ the characters of a UTF-8 text in its bytes [ColOffset, EndColOffset):
  _PyPegen_byte_offset_to_character_offset_line; a byte past the text is
  its terminating NUL }
function CharsLine(const Data: string; ColOffset, EndColOffset: Integer):
  Integer;
var
  Ch: Integer;
begin
  Result := 0;
  while ColOffset < EndColOffset do
  begin
    if ColOffset < Length(Data) then
      Ch := Ord(Data[ColOffset + 1])
    else
      Ch := 0;
    if Ch < $80 then
      Inc(ColOffset)
    else if (Ch and $E0) = $C0 then
      Inc(ColOffset, 2)
    else if (Ch and $F0) = $E0 then
      Inc(ColOffset, 3)
    else if (Ch and $F8) = $F0 then
      Inc(ColOffset, 4)
    else
      Inc(ColOffset);
    Inc(Result);
  end;
end;

{ _PyPegen_byte_offset_to_character_offset_raw: the characters of the
  first ColOffset bytes of a NUL-terminated text }
function CharsRaw(const Str: string; ColOffset: Integer): Integer;
var
  L, I: Integer;
begin
  L := Pos(#0, Str) - 1;
  if L < 0 then
    L := Length(Str);
  if ColOffset > L + 1 then
    ColOffset := L + 1;
  Result := 0;
  for I := 1 to ColOffset do
    if (I > L) or ((Ord(Str[I]) and $C0) <> $80) then
      Inc(Result);
end;

function UTF8Length(const S: string): Integer;
begin
  Result := CharsRaw(S, Length(S));
end;

{ ---- TTokenizer ---- }

constructor TTokenizer.Create(const Lines: TStringArray);
begin
  inherited Create;
  FLines := Lines;
  FLineIndex := 0;
  FReadLine := nil;
  Buf := '';
  Cur := 0;
  Inp := 0;
  Start := -1;
  LineStart := 0;
  MultiLineStart := 0;
  Done := E_OK;
  Lineno := 0;
  FirstLineno := 0;
  Level := 0;
  Indent := 0;
  IndStack[0] := 0;
  AltIndStack[0] := 0;
  Pendin := 0;
  AtBol := True;
  CommentNewline := False;
  ImplicitNewline := False;
  ModeIndex := 0;
  FillChar(Modes[0], SizeOf(Modes[0]), 0);
  Modes[0].Kind := TOK_REGULAR_MODE;
  FError := nil;
  FDone := False;
  LastLine := '';
  LastLineno := 0;
  ByteColOffsetDiff := 0;
end;

constructor TTokenizer.Create(ReadLineFunc: TReadLineFunc);
begin
  Create(TStringArray(nil));
  FReadLine := ReadLineFunc;
end;

destructor TTokenizer.Destroy;
begin
  FError.Free;
  inherited Destroy;
end;

function TTokenizer.ReadLine(out S: string): Boolean;
begin
  if Assigned(FReadLine) then
    Exit(FReadLine(S));
  if FLineIndex >= Length(FLines) then
  begin
    S := '';
    Exit(False);
  end;
  S := FLines[FLineIndex];
  Inc(FLineIndex);
  Result := True;
end;

function TTokenizer.ByteAt(P: Integer): Integer;
begin
  if (P < 0) or (P >= Length(Buf)) then
    Result := 0
  else
    Result := Ord(Buf[P + 1]);
end;

{ tok_underflow_readline with tok_readline_string }
function TTokenizer.UnderflowReadline: Boolean;
var
  S: string;
begin
  if (Start = -1) and (ModeIndex = 0) then
  begin
    Cur := 0;
    Inp := 0;
  end;
  { tok_readline_string: a StopIteration reads nothing }
  SetLength(Buf, Inp);
  if ReadLine(S) then
    Buf := Buf + S;
  Inp := Length(Buf);
  LineStart := Cur;
  if Inp = Cur then
  begin
    Done := E_EOF;
    Exit(False);
  end;
  ImplicitNewline := False;
  if Buf[Inp] <> #10 then
  begin
    { last line does not end in \n, fake one }
    Buf := Buf + #10;
    Inc(Inp);
    ImplicitNewline := True;
  end;
  Inc(Lineno);
  Result := Done = E_OK;
end;

function TTokenizer.NextC: Integer;
var
  I: Integer;
begin
  while True do
  begin
    if Cur <> Inp then
    begin
      Result := Ord(Buf[Cur + 1]);
      Inc(Cur);
      Exit;
    end;
    if Done <> E_OK then
      Exit(EOF_CH);
    if not UnderflowReadline then
    begin
      Cur := Inp;
      Exit(EOF_CH);
    end;
    LineStart := Cur;
    for I := LineStart to Inp - 1 do
      if Buf[I + 1] = #0 then
      begin
        SyntaxError('source code cannot contain null bytes');
        Cur := Inp;
        Exit(EOF_CH);
      end;
  end;
end;

procedure TTokenizer.Backup(C: Integer);
begin
  if C <> EOF_CH then
    Dec(Cur);
end;

{ _syntaxerror_range: a SyntaxError at the tokenizer's line, its offset
  the characters before the tokenizer unless given }
function TTokenizer.SyntaxErrorRange(const Msg: string;
  ColOffset, EndColOffset: Integer): Integer;
var
  ErrText: string;
  LineLen: Integer;
  E: ESyntaxError;
begin
  if Done = E_ERROR then
    Exit(TOKEN_ERRORTOKEN);
  ErrText := Copy(Buf, LineStart + 1, Cur - LineStart);
  if ColOffset = -1 then
    ColOffset := UTF8Length(ErrText);
  if EndColOffset = -1 then
    EndColOffset := ColOffset;
  LineLen := 0;
  while (LineStart + LineLen < Length(Buf)) and
    (Buf[LineStart + LineLen + 1] <> #10) and
    (Buf[LineStart + LineLen + 1] <> #0) do
    Inc(LineLen);
  if LineLen <> Cur - LineStart then
    ErrText := Copy(Buf, LineStart + 1, LineLen);
  E := ESyntaxError.Create(Msg);
  E.Msg := Msg;
  E.Filename := '<string>';
  E.Lineno := Lineno;
  E.Offset := ColOffset;
  E.SourceText := ErrText;
  E.EndLineno := Lineno;
  E.EndOffset := EndColOffset;
  FreeAndNil(FError);
  FError := E;
  Done := E_ERROR;
  Result := TOKEN_ERRORTOKEN;
end;

function TTokenizer.SyntaxError(const Msg: string): Integer;
begin
  Result := SyntaxErrorRange(Msg, -1, -1);
end;

function TTokenizer.IndentError: Integer;
begin
  Done := E_TABSPACE;
  Cur := Inp;
  Result := TOKEN_ERRORTOKEN;
end;

function TTokenizer.ContinuationLine: Integer;
var
  C: Integer;
begin
  C := NextC;
  if C = 13 then
    C := NextC;
  if C <> 10 then
  begin
    Done := E_LINECONT;
    Exit(-1);
  end;
  C := NextC;
  if C = EOF_CH then
  begin
    Done := E_EOF;
    Cur := Inp;
    Exit(-1);
  end;
  Backup(C);
  Result := C;
end;

function TTokenizer.DecimalTail: Integer;
var
  C: Integer;
begin
  while True do
  begin
    repeat
      C := NextC;
    until not IsDigit(C);
    if C <> Ord('_') then
      Break;
    C := NextC;
    if not IsDigit(C) then
    begin
      Backup(C);
      SyntaxError('invalid decimal literal');
      Exit(0);
    end;
  end;
  Result := C;
end;

{ token_setup: the token's text runs from PStart to PEnd }
function TTokenizer.MakeToken(TokType, PStart, PEnd: Integer): Integer;
begin
  TokStart := PStart;
  TokEnd := PEnd;
  Result := TokType;
end;

function TTokenizer.GetNormalMode(var CurMode: TTokenizerMode): Integer;
var
  C, Col, AltCol, ContLineCol, C2, C3, Quote, QuoteSize, EndQuoteSize,
    AfterQuote, AfterAfterQuote, StartLine, Opening, ZerosEnd, E: Integer;
  BlankLine, SawB, SawR, SawU, SawF, Nonzero, IsPunctuation,
    FStringQuote: Boolean;
  PStart, PEnd: Integer;
  Cursor: Integer;
  InFormatSpec, CursorInFormatWithDebug, CursorValid: Boolean;
  P: ^TTokenizerMode;

  { the '.' and number states share labels in tokenizer.c; they are
    nested procedures here, returning the token type }
  function Imaginary: Integer;
  begin
    C := NextC;
    Backup(C);
    Result := MakeToken(TOKEN_NUMBER, Start, Cur);
  end;

  function Exponent: Integer;
  begin
    E := C;
    C := NextC;
    if (C = Ord('+')) or (C = Ord('-')) then
    begin
      C := NextC;
      if not IsDigit(C) then
      begin
        Backup(C);
        Exit(MakeToken(SyntaxError('invalid decimal literal'), -1, -1));
      end;
    end
    else if not IsDigit(C) then
    begin
      Backup(C);
      Backup(E);
      Exit(MakeToken(TOKEN_NUMBER, Start, Cur));
    end;
    C := DecimalTail;
    if C = 0 then
      Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
    if (C = Ord('j')) or (C = Ord('J')) then
      Exit(Imaginary);
    Backup(C);
    Result := MakeToken(TOKEN_NUMBER, Start, Cur);
  end;

  function Fraction: Integer;
  begin
    if IsDigit(C) then
    begin
      C := DecimalTail;
      if C = 0 then
        Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
    end;
    if (C = Ord('e')) or (C = Ord('E')) then
      Exit(Exponent);
    if (C = Ord('j')) or (C = Ord('J')) then
      Exit(Imaginary);
    Backup(C);
    Result := MakeToken(TOKEN_NUMBER, Start, Cur);
  end;

begin
  PStart := -1;
  PEnd := -1;
  while True do
  begin
    { nextline: }
    Start := -1;
    BlankLine := False;
    if AtBol then
    begin
      Col := 0;
      AltCol := 0;
      AtBol := False;
      ContLineCol := 0;
      while True do
      begin
        C := NextC;
        if C = Ord(' ') then
        begin
          Inc(Col);
          Inc(AltCol);
        end
        else if C = 9 then
        begin
          Col := (Col div TABSIZE + 1) * TABSIZE;
          AltCol := (AltCol div ALTTABSIZE + 1) * ALTTABSIZE;
        end
        else if C = 12 then
        begin
          Col := 0;
          AltCol := 0;
        end
        else if C = Ord('\') then
        begin
          if ContLineCol = 0 then
            ContLineCol := Col;
          C := ContinuationLine;
          if C = -1 then
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
        end
        else
          Break;
      end;
      Backup(C);
      if (C = Ord('#')) or (C = 10) or (C = 13) then
        BlankLine := True;
      if (not BlankLine) and (Level = 0) then
      begin
        if ContLineCol <> 0 then
        begin
          Col := ContLineCol;
          AltCol := ContLineCol;
        end;
        if Col = IndStack[Indent] then
        begin
          if AltCol <> AltIndStack[Indent] then
            Exit(MakeToken(IndentError, -1, -1));
        end
        else if Col > IndStack[Indent] then
        begin
          if Indent + 1 >= MAXINDENT then
          begin
            Done := E_TOODEEP;
            Cur := Inp;
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          end;
          if AltCol <= AltIndStack[Indent] then
            Exit(MakeToken(IndentError, -1, -1));
          Inc(Pendin);
          Inc(Indent);
          IndStack[Indent] := Col;
          AltIndStack[Indent] := AltCol;
        end
        else
        begin
          while (Indent > 0) and (Col < IndStack[Indent]) do
          begin
            Dec(Pendin);
            Dec(Indent);
          end;
          if Col <> IndStack[Indent] then
          begin
            Done := E_DEDENT;
            Cur := Inp;
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          end;
          if AltCol <> AltIndStack[Indent] then
            Exit(MakeToken(IndentError, -1, -1));
        end;
      end;
    end;

    Start := Cur;
    { return pending indents/dedents }
    if Pendin <> 0 then
    begin
      if Pendin < 0 then
      begin
        Inc(Pendin);
        Exit(MakeToken(TOKEN_DEDENT, Cur, Cur));
      end;
      Dec(Pendin);
      Exit(MakeToken(TOKEN_INDENT, 0, Cur));
    end;

    { again: }
    while True do
    begin
      Start := -1;
      repeat
        C := NextC;
      until (C <> Ord(' ')) and (C <> 9) and (C <> 12);
      Start := Cur - 1;

      { a comment, as a TOKEN_COMMENT token }
      if C = Ord('#') then
      begin
        PStart := Start;
        while (C <> EOF_CH) and (C <> 10) and (C <> 13) do
          C := NextC;
        Backup(C);
        CommentNewline := BlankLine;
        Exit(MakeToken(TOKEN_COMMENT, PStart, Cur));
      end;

      if C = EOF_CH then
      begin
        if Level <> 0 then
          Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
        if Done = E_EOF then
          Exit(MakeToken(TOKEN_ENDMARKER, -1, -1));
        Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
      end;

      { identifier }
      FStringQuote := False;
      if IsPotentialIdentifierStart(C) then
      begin
        SawB := False;
        SawR := False;
        SawU := False;
        SawF := False;
        while True do
        begin
          if not (SawB or SawU or SawF) and ((C = Ord('b')) or
            (C = Ord('B'))) then
            SawB := True
          else if not (SawB or SawU or SawR or SawF) and
            ((C = Ord('u')) or (C = Ord('U'))) then
            SawU := True
          else if not (SawR or SawU) and ((C = Ord('r')) or
            (C = Ord('R'))) then
            SawR := True
          else if not (SawF or SawB or SawU) and ((C = Ord('f')) or
            (C = Ord('F'))) then
            SawF := True
          else
            Break;
          C := NextC;
          if (C = Ord('"')) or (C = Ord('''')) then
          begin
            if SawF then
              FStringQuote := True;
            Break;
          end;
        end;
        if not ((C = Ord('"')) or (C = Ord(''''))) or
          not (SawB or SawR or SawU or SawF) then
        begin
          while IsPotentialIdentifierChar(C) do
            C := NextC;
          Backup(C);
          Exit(MakeToken(TOKEN_NAME, Start, Cur));
        end;
      end;

      if C = 13 then
        C := NextC;

      { newline }
      if C = 10 then
      begin
        AtBol := True;
        if BlankLine or (Level > 0) then
        begin
          if CommentNewline then
            CommentNewline := False;
          Exit(MakeToken(TOKEN_NL, Start, Cur));
        end;
        if CommentNewline then
        begin
          CommentNewline := False;
          Exit(MakeToken(TOKEN_NL, Start, Cur));
        end;
        Exit(MakeToken(TOKEN_NEWLINE, Start, Cur - 1));
      end;

      { period or number starting with period? }
      if C = Ord('.') then
      begin
        C := NextC;
        if IsDigit(C) then
          Exit(Fraction);
        if C = Ord('.') then
        begin
          C := NextC;
          if C = Ord('.') then
            Exit(MakeToken(TOKEN_OP, Start, Cur));
          Backup(C);
          Backup(Ord('.'));
        end
        else
          Backup(C);
        Exit(MakeToken(TOKEN_OP, Start, Cur));
      end;

      { number }
      if IsDigit(C) then
      begin
        if C = Ord('0') then
        begin
          C := NextC;
          if (C = Ord('x')) or (C = Ord('X')) then
          begin
            C := NextC;
            repeat
              if C = Ord('_') then
                C := NextC;
              if not IsXDigit(C) then
              begin
                Backup(C);
                Exit(MakeToken(SyntaxError('invalid hexadecimal literal'),
                  -1, -1));
              end;
              repeat
                C := NextC;
              until not IsXDigit(C);
            until C <> Ord('_');
          end
          else if (C = Ord('o')) or (C = Ord('O')) then
          begin
            C := NextC;
            repeat
              if C = Ord('_') then
                C := NextC;
              if (C < Ord('0')) or (C >= Ord('8')) then
              begin
                if IsDigit(C) then
                  Exit(MakeToken(SyntaxError(Format(
                    'invalid digit ''%s'' in octal literal', [Chr(C)])),
                    -1, -1));
                Backup(C);
                Exit(MakeToken(SyntaxError('invalid octal literal'),
                  -1, -1));
              end;
              repeat
                C := NextC;
              until not ((C >= Ord('0')) and (C < Ord('8')));
            until C <> Ord('_');
            if IsDigit(C) then
              Exit(MakeToken(SyntaxError(Format(
                'invalid digit ''%s'' in octal literal', [Chr(C)])), -1, -1));
          end
          else if (C = Ord('b')) or (C = Ord('B')) then
          begin
            C := NextC;
            repeat
              if C = Ord('_') then
                C := NextC;
              if (C <> Ord('0')) and (C <> Ord('1')) then
              begin
                if IsDigit(C) then
                  Exit(MakeToken(SyntaxError(Format(
                    'invalid digit ''%s'' in binary literal', [Chr(C)])),
                    -1, -1));
                Backup(C);
                Exit(MakeToken(SyntaxError('invalid binary literal'),
                  -1, -1));
              end;
              repeat
                C := NextC;
              until (C <> Ord('0')) and (C <> Ord('1'));
            until C <> Ord('_');
            if IsDigit(C) then
              Exit(MakeToken(SyntaxError(Format(
                'invalid digit ''%s'' in binary literal', [Chr(C)])),
                -1, -1));
          end
          else
          begin
            Nonzero := False;
            { maybe old-style octal; in any case, allow '0' as a literal }
            while True do
            begin
              if C = Ord('_') then
              begin
                C := NextC;
                if not IsDigit(C) then
                begin
                  Backup(C);
                  Exit(MakeToken(SyntaxError('invalid decimal literal'),
                    -1, -1));
                end;
              end;
              if C <> Ord('0') then
                Break;
              C := NextC;
            end;
            ZerosEnd := Cur;
            if IsDigit(C) then
            begin
              Nonzero := True;
              C := DecimalTail;
              if C = 0 then
                Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
            end;
            if C = Ord('.') then
            begin
              C := NextC;
              Exit(Fraction);
            end
            else if (C = Ord('e')) or (C = Ord('E')) then
              Exit(Exponent)
            else if (C = Ord('j')) or (C = Ord('J')) then
              Exit(Imaginary);
            { the old-style octal check is off with extra tokens }
            if Nonzero and (ZerosEnd >= 0) then ;
          end;
        end
        else
        begin
          { decimal }
          C := DecimalTail;
          if C = 0 then
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          if C = Ord('.') then
          begin
            C := NextC;
            Exit(Fraction);
          end;
          if (C = Ord('e')) or (C = Ord('E')) then
            Exit(Exponent);
          if (C = Ord('j')) or (C = Ord('J')) then
            Exit(Imaginary);
        end;
        Backup(C);
        Exit(MakeToken(TOKEN_NUMBER, Start, Cur));
      end;

      { f_string_quote: }
      if FStringQuote then
      begin
        Quote := C;
        QuoteSize := 1;
        FirstLineno := Lineno;
        MultiLineStart := LineStart;
        AfterQuote := NextC;
        if AfterQuote = Quote then
        begin
          AfterAfterQuote := NextC;
          if AfterAfterQuote = Quote then
            QuoteSize := 3
          else
          begin
            Backup(AfterAfterQuote);
            Backup(AfterQuote);
          end;
        end;
        if AfterQuote <> Quote then
          Backup(AfterQuote);
        PStart := Start;
        PEnd := Cur;
        if ModeIndex + 1 >= MAXFSTRINGLEVEL then
          Exit(MakeToken(SyntaxError('too many nested f-strings'), -1, -1));
        Inc(ModeIndex);
        P := @Modes[ModeIndex];
        P^.Kind := TOK_FSTRING_MODE;
        P^.Quote := Quote;
        P^.QuoteSize := QuoteSize;
        P^.FStringStart := Start;
        P^.FStringMultiLineStart := LineStart;
        P^.FStringLineStart := Lineno;
        P^.FStringDebug := False;
        case Chr(ByteAt(Start)) of
          'F', 'f':
            P^.Raw := LowerCh(ByteAt(Start + 1)) = Ord('r');
        else
          P^.Raw := True;
        end;
        P^.CurlyBracketDepth := 0;
        P^.CurlyBracketExprStartDepth := -1;
        Exit(MakeToken(TOKEN_FSTRING_START, PStart, PEnd));
      end;

      { letter_quote: string }
      if (C = Ord('''')) or (C = Ord('"')) then
      begin
        Quote := C;
        QuoteSize := 1;
        EndQuoteSize := 0;
        FirstLineno := Lineno;
        MultiLineStart := LineStart;
        C := NextC;
        if C = Quote then
        begin
          C := NextC;
          if C = Quote then
            QuoteSize := 3
          else
            EndQuoteSize := 1; { empty string found }
        end;
        if C <> Quote then
          Backup(C);
        while EndQuoteSize <> QuoteSize do
        begin
          C := NextC;
          if Done = E_ERROR then
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          if (C = EOF_CH) or ((QuoteSize = 1) and (C = 10)) then
          begin
            { report the error from the initial quote character }
            Cur := Start + 1;
            LineStart := MultiLineStart;
            StartLine := Lineno;
            Lineno := FirstLineno;
            if ModeIndex > 0 then
            begin
              if (Modes[ModeIndex].Quote = Quote) and
                (Modes[ModeIndex].QuoteSize = QuoteSize) then
                Exit(MakeToken(SyntaxError('f-string: expecting ''}'''),
                  -1, -1));
            end;
            if QuoteSize = 3 then
            begin
              SyntaxError(Format('unterminated triple-quoted string ' +
                'literal (detected at line %d)', [StartLine]));
              if C <> 10 then
                Done := E_EOFS;
              Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
            end;
            SyntaxError(Format('unterminated string literal (detected at' +
              ' line %d)', [StartLine]));
            if C <> 10 then
              Done := E_EOLS;
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          end;
          if C = Quote then
            Inc(EndQuoteSize)
          else
          begin
            EndQuoteSize := 0;
            if C = Ord('\') then
            begin
              C := NextC; { skip escaped char }
              if C = 13 then
                C := NextC;
            end;
          end;
        end;
        Exit(MakeToken(TOKEN_STRING, Start, Cur));
      end;

      { line continuation }
      if C = Ord('\') then
      begin
        C := ContinuationLine;
        if C = -1 then
          Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
        Continue; { goto again }
      end;
      Break;
    end;

    { punctuation character }
    IsPunctuation := (C = Ord(':')) or (C = Ord('}')) or (C = Ord('!')) or
      (C = Ord('{'));
    if IsPunctuation and (ModeIndex > 0) and
      (CurMode.CurlyBracketExprStartDepth >= 0) then
    begin
      Cursor := CurMode.CurlyBracketDepth - Ord(C <> Ord('{'));
      InFormatSpec := CurMode.InFormatSpec;
      CursorInFormatWithDebug := (Cursor = 1) and
        (CurMode.FStringDebug or InFormatSpec);
      CursorValid := (Cursor = 0) or CursorInFormatWithDebug;
      if (C = Ord(':')) and
        (Cursor = CurMode.CurlyBracketExprStartDepth) then
      begin
        CurMode.Kind := TOK_FSTRING_MODE;
        CurMode.InFormatSpec := True;
        Exit(MakeToken(TOKEN_OP, Start, Cur));
      end;
      if CursorValid then ;
    end;

    { check for two-character token }
    C2 := NextC;
    if IsTwoChars(C, C2) then
    begin
      C3 := NextC;
      if not IsThreeChars(C, C2, C3) then
        Backup(C3);
      Exit(MakeToken(TOKEN_OP, Start, Cur));
    end;
    Backup(C2);

    { keep track of parentheses nesting level }
    if (C = Ord('(')) or (C = Ord('[')) or (C = Ord('{')) then
    begin
      if Level >= MAXLEVEL then
        Exit(MakeToken(SyntaxError('too many nested parentheses'), -1, -1));
      ParenStack[Level] := C;
      ParenLinenoStack[Level] := Lineno;
      Inc(Level);
      if ModeIndex > 0 then
        Inc(CurMode.CurlyBracketDepth);
    end
    else if (C = Ord(')')) or (C = Ord(']')) or (C = Ord('}')) then
    begin
      if (ModeIndex > 0) and (CurMode.CurlyBracketDepth = 0) and
        (C = Ord('}')) then
        Exit(MakeToken(SyntaxError('f-string: single ''}'' is not allowed'),
          -1, -1));
      { the bracket checks are off with extra tokens }
      if Level > 0 then
      begin
        Dec(Level);
        Opening := ParenStack[Level];
        if Opening = 0 then ;
      end;
      if ModeIndex > 0 then
      begin
        Dec(CurMode.CurlyBracketDepth);
        if CurMode.CurlyBracketDepth < 0 then
          Exit(MakeToken(SyntaxError(Format('f-string: unmatched ''%s''',
            [Chr(C)])), -1, -1));
        if (C = Ord('}')) and (CurMode.CurlyBracketDepth =
          CurMode.CurlyBracketExprStartDepth) then
        begin
          Dec(CurMode.CurlyBracketExprStartDepth);
          CurMode.Kind := TOK_FSTRING_MODE;
          CurMode.InFormatSpec := False;
          CurMode.FStringDebug := False;
        end;
      end;
    end;

    if not IsPrintableAscii(C) then
      Exit(MakeToken(SyntaxError(Format(
        'invalid non-printable character U+%.4X', [C])), -1, -1));

    if (C = Ord('=')) and (CurMode.CurlyBracketExprStartDepth >= 0) then
      CurMode.FStringDebug := True;

    Exit(MakeToken(TOKEN_OP, Start, Cur));
  end;
end;

function TTokenizer.GetFStringMode(var CurMode: TTokenizerMode): Integer;
var
  EndQuoteSize, StartChar, Peek1, I, Q, C, Peek, Cursor, StartLine: Integer;
  UnicodeEscape, InFormatSpec, AtEnd: Boolean;
begin
  EndQuoteSize := 0;
  UnicodeEscape := False;
  Start := Cur;
  FirstLineno := Lineno;

  { if we start with a bracket, we defer to the normal mode as there is
    nothing for us to tokenize before it }
  StartChar := NextC;
  if StartChar = Ord('{') then
  begin
    Peek1 := NextC;
    Backup(Peek1);
    Backup(StartChar);
    if Peek1 <> Ord('{') then
    begin
      Inc(CurMode.CurlyBracketExprStartDepth);
      if CurMode.CurlyBracketExprStartDepth >= MAX_EXPR_NESTING then
        Exit(MakeToken(SyntaxError(
          'f-string: expressions nested too deeply'), -1, -1));
      Modes[ModeIndex].Kind := TOK_REGULAR_MODE;
      Exit(GetNormalMode(CurMode));
    end;
  end
  else
    Backup(StartChar);

  { check if we are at the end of the string }
  AtEnd := True;
  for I := 0 to CurMode.QuoteSize - 1 do
  begin
    Q := NextC;
    if Q <> CurMode.Quote then
    begin
      Backup(Q);
      AtEnd := False;
      Break;
    end;
  end;
  if AtEnd then
  begin
    Dec(ModeIndex);
    Exit(MakeToken(TOKEN_FSTRING_END, Start, Cur));
  end;

  { f_string_middle: }
  MultiLineStart := LineStart;
  while EndQuoteSize <> CurMode.QuoteSize do
  begin
    C := NextC;
    if Done = E_ERROR then
      Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
    InFormatSpec := CurMode.InFormatSpec and
      (CurMode.CurlyBracketExprStartDepth >= 0);

    if (C = EOF_CH) or ((CurMode.QuoteSize = 1) and (C = 10)) then
    begin
      { a newline in a format spec ends it: back to the regular mode }
      if InFormatSpec and (C = 10) then
      begin
        Backup(C);
        Modes[ModeIndex].Kind := TOK_REGULAR_MODE;
        CurMode.InFormatSpec := False;
        Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur));
      end;
      { report the error from the initial quote character }
      Cur := CurMode.FStringStart + 1;
      LineStart := CurMode.FStringMultiLineStart;
      StartLine := Lineno;
      Lineno := Modes[ModeIndex].FStringLineStart;
      if CurMode.QuoteSize = 3 then
      begin
        SyntaxError(Format('unterminated triple-quoted f-string literal' +
          ' (detected at line %d)', [StartLine]));
        if C <> 10 then
          Done := E_EOFS;
        Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
      end;
      Exit(MakeToken(SyntaxError(Format('unterminated f-string literal ' +
        '(detected at line %d)', [StartLine])), -1, -1));
    end;

    if C = CurMode.Quote then
    begin
      Inc(EndQuoteSize);
      Continue;
    end;
    EndQuoteSize := 0;

    if C = Ord('{') then
    begin
      Peek := NextC;
      if (Peek <> Ord('{')) or InFormatSpec then
      begin
        Backup(Peek);
        Backup(C);
        Inc(CurMode.CurlyBracketExprStartDepth);
        if CurMode.CurlyBracketExprStartDepth >= MAX_EXPR_NESTING then
          Exit(MakeToken(SyntaxError(
            'f-string: expressions nested too deeply'), -1, -1));
        Modes[ModeIndex].Kind := TOK_REGULAR_MODE;
        CurMode.InFormatSpec := False;
        Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur));
      end;
      Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur - 1));
    end
    else if C = Ord('}') then
    begin
      if UnicodeEscape then
        Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur));
      Peek := NextC;
      Cursor := CurMode.CurlyBracketDepth;
      if (Peek = Ord('}')) and (not InFormatSpec) and (Cursor = 0) then
        Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur - 1));
      Backup(Peek);
      Backup(C);
      Modes[ModeIndex].Kind := TOK_REGULAR_MODE;
      Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur));
    end
    else if C = Ord('\') then
    begin
      Peek := NextC;
      if Peek = 13 then
        Peek := NextC;
      { a backslash right before a curly brace: back to the loop }
      if (Peek = Ord('{')) or (Peek = Ord('}')) then
      begin
        Backup(Peek);
        Continue;
      end;
      if not CurMode.Raw then
      begin
        if Peek = Ord('N') then
        begin
          { named unicode escapes, as \N followed by a brace }
          Peek := NextC;
          if Peek = Ord('{') then
            UnicodeEscape := True
          else
            Backup(Peek);
        end;
      end;
    end;
  end;

  { back up the quotes to emit a final TOKEN_FSTRING_MIDDLE; the TOKEN_FSTRING_END
    takes them next }
  for I := 0 to CurMode.QuoteSize - 1 do
    Backup(CurMode.Quote);
  Result := MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur);
end;

function TTokenizer.Get: Integer;
var
  Idx: Integer;
begin
  TokStart := -1;
  TokEnd := -1;
  Idx := ModeIndex;
  if Modes[Idx].Kind = TOK_REGULAR_MODE then
    Result := GetNormalMode(Modes[Idx])
  else
    Result := GetFStringMode(Modes[Idx]);
end;

{ _tokenizer_error of Python-tokenize.c, then generate_tokens's
  conversion of a SyntaxError to TokenError }
function TTokenizer.TokenizerError: Exception;
var
  Msg, ErrorLine: string;
  Kind, Offset: Integer;
  SE: ESyntaxError;
  TE: ETokenError;
begin
  if FError = nil then
  begin
    Kind := 0; { 0 SyntaxError, 1 IndentationError, 2 TabError }
    case Done of
      E_TOKEN: Msg := 'invalid token';
      E_EOF:
      begin
        SE := ESyntaxError.Create('unexpected EOF in multi-line statement');
        SE.Msg := SE.Message;
        SE.Lineno := Lineno;
        if Inp < 0 then
          SE.Offset := 0
        else
          SE.Offset := Inp;
        FError := SE;
      end;
      E_DEDENT:
      begin
        Msg := 'unindent does not match any outer indentation level';
        Kind := 1;
      end;
      E_TABSPACE:
      begin
        Msg := 'inconsistent use of tabs and spaces in indentation';
        Kind := 2;
      end;
      E_TOODEEP:
      begin
        Msg := 'too many levels of indentation';
        Kind := 1;
      end;
      E_LINECONT:
        Msg := 'unexpected character after line continuation character';
    else
      Msg := 'unknown tokenization error';
    end;
    if FError = nil then
    begin
      ErrorLine := Copy(Buf, 1, Inp - 1);
      Offset := CharsRaw(ErrorLine, Inp);
      case Kind of
        1: SE := EIndentationError.Create(Msg);
        2: SE := ETabError.Create(Msg);
      else
        SE := ESyntaxError.Create(Msg);
      end;
      SE.Msg := Msg;
      SE.Filename := '<string>';
      SE.Lineno := Lineno;
      SE.Offset := Offset;
      SE.SourceText := ErrorLine;
      SE.EndLineno := -1;
      SE.EndOffset := -1;
      FError := SE;
    end;
  end;
  Result := FError;
  FError := nil;
  if Result.ClassType = ESyntaxError then
  begin
    SE := ESyntaxError(Result);
    Msg := SE.Msg;
    if Pos('unterminated triple-quoted string literal', Msg) > 0 then
      Msg := 'EOF in multi-line string';
    TE := ETokenError.Create(Msg);
    TE.Msg := Msg;
    TE.Lineno := SE.Lineno;
    TE.Offset := SE.Offset;
    SE.Free;
    Result := TE;
  end;
end;

{ tokenizeriter_next }
function TTokenizer.Next(out Info: TTokenInfo): Boolean;
var
  TokType, LS, Size, LnStart, EndLineno, ColOffset, EndColOffset,
    ByteOffset, EndByteOffset, TokenColOffset: Integer;
  IsTrailing, LineChanged: Boolean;
  Line, Str: string;
begin
  Info.TokType := TOKEN_ENDMARKER;
  Info.Str := '';
  Info.StartRow := 0;
  Info.StartCol := 0;
  Info.EndRow := 0;
  Info.EndCol := 0;
  Info.Line := '';
  if FDone then
    Exit(False);
  TokType := Get;
  if TokType = TOKEN_ERRORTOKEN then
  begin
    FDone := True;
    raise TokenizerError;
  end;
  if (TokStart = -1) or (TokEnd = -1) then
    Str := ''
  else
    Str := Copy(Buf, TokStart + 1, TokEnd - TokStart);

  IsTrailing := (TokType = TOKEN_ENDMARKER) or
    ((TokType = TOKEN_DEDENT) and (Done = E_EOF));

  if (TokType = TOKEN_STRING) or (TokType = TOKEN_FSTRING_MIDDLE) then
    LS := MultiLineStart
  else
    LS := LineStart;
  LineChanged := True;
  if IsTrailing then
    Line := ''
  else
  begin
    Size := Inp - LS;
    if (Size >= 1) and ImplicitNewline then
      Dec(Size);
    if Lineno <> LastLineno then
    begin
      Line := Copy(Buf, LS + 1, Size);
      LastLine := Line;
      ByteColOffsetDiff := 0;
    end
    else
    begin
      Line := LastLine;
      LineChanged := False;
    end;
  end;

  if (TokType = TOKEN_STRING) or (TokType = TOKEN_FSTRING_MIDDLE) then
    LnStart := FirstLineno
  else
    LnStart := Lineno;
  EndLineno := Lineno;
  LastLineno := LnStart;

  ColOffset := -1;
  EndColOffset := -1;
  ByteOffset := -1;
  if (TokStart <> -1) and (TokStart >= LS) then
  begin
    ByteOffset := TokStart - LS;
    if LineChanged then
    begin
      ColOffset := CharsLine(Line, 0, ByteOffset);
      ByteColOffsetDiff := ByteOffset - ColOffset;
    end
    else
      ColOffset := ByteOffset - ByteColOffsetDiff;
  end;
  if (TokEnd <> -1) and (TokEnd >= LineStart) then
  begin
    EndByteOffset := TokEnd - LineStart;
    if LnStart = EndLineno then
    begin
      TokenColOffset := CharsLine(Line, ByteOffset, EndByteOffset);
      EndColOffset := ColOffset + TokenColOffset;
      Inc(ByteColOffsetDiff, TokEnd - TokStart - TokenColOffset);
    end
    else
    begin
      EndColOffset := CharsRaw(Copy(Buf, LineStart + 1, MaxInt),
        EndByteOffset);
      Inc(ByteColOffsetDiff, EndByteOffset - EndColOffset);
    end;
  end;

  { the adjustments to match the Python tokenize }
  if IsTrailing then
  begin
    Inc(LnStart);
    EndLineno := LnStart;
    ColOffset := 0;
    EndColOffset := 0;
  end;
  if TokType = TOKEN_NEWLINE then
  begin
    if not ImplicitNewline then
    begin
      if ByteAt(Start) = 13 then
        Str := #13#10
      else
        Str := #10;
    end
    else
      Str := '';
    Inc(EndColOffset);
  end
  else if TokType = TOKEN_NL then
  begin
    if ImplicitNewline then
      Str := '';
  end;

  Info.TokType := TokType;
  Info.Str := Str;
  Info.StartRow := LnStart;
  Info.StartCol := ColOffset;
  Info.EndRow := EndLineno;
  Info.EndCol := EndColOffset;
  Info.Line := Line;
  if TokType = TOKEN_ENDMARKER then
    FDone := True;
  Result := True;
end;

function GenerateTokens(const Lines: TStringArray): TTokenInfoArray;
var
  T: TTokenizer;
  Info: TTokenInfo;
begin
  Result := nil;
  T := TTokenizer.Create(Lines);
  try
    while T.Next(Info) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
  finally
    T.Free;
  end;
end;

end.
