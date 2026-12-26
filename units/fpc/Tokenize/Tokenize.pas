unit Tokenize;

{ Tokenize - Pascal port of the tokenize and token modules of CPython
  3.12.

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
    Ast unit, and ETokenError for TokenError.

  Lib/tokenize.py is translated beside it: TokenInfo's repr and
  exact_type, Untokenizer (add_whitespace, add_backslash_continuation,
  escape_brackets, untokenize and compat) and untokenize,
  _get_normal_name, detect_encoding (find_cookie with cookie_re and
  blank_re) and tokenize, whose lines are decoded as tok_readline_string
  does it (errors="replace"); and Lib/token.py: the token numbers,
  tok_name, EXACT_TOKEN_TYPES, ISTERMINAL, ISNONTERMINAL and ISEOF.
  Adaptations: untokenize takes an array of tokens that are all 5-tuples
  or, with Compat, all (type, string) pairs (Python switches to compat
  mode when the first token is a pair); its bytes and the lines of
  tokenize are RawByteStrings; readline.__self__.name is a FileName
  argument; the encodings are those of the Codecs unit. tokenize.open is
  TokenizeOpen, and the command line "python -m tokenize" is TokenizeMain,
  or TokenizeOutput with the texts and the exit status it gives. An error
  that main() calls unexpected passes through, without that line. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, PyErrors, Ast, PyIO;

const
  { Lib/token.py }
  TOKEN_ENDMARKER = 0;
  TOKEN_NAME = 1;
  TOKEN_NUMBER = 2;
  TOKEN_STRING = 3;
  TOKEN_NEWLINE = 4;
  TOKEN_INDENT = 5;
  TOKEN_DEDENT = 6;
  TOKEN_LPAR = 7;
  TOKEN_RPAR = 8;
  TOKEN_LSQB = 9;
  TOKEN_RSQB = 10;
  TOKEN_COLON = 11;
  TOKEN_COMMA = 12;
  TOKEN_SEMI = 13;
  TOKEN_PLUS = 14;
  TOKEN_MINUS = 15;
  TOKEN_STAR = 16;
  TOKEN_SLASH = 17;
  TOKEN_VBAR = 18;
  TOKEN_AMPER = 19;
  TOKEN_LESS = 20;
  TOKEN_GREATER = 21;
  TOKEN_EQUAL = 22;
  TOKEN_DOT = 23;
  TOKEN_PERCENT = 24;
  TOKEN_LBRACE = 25;
  TOKEN_RBRACE = 26;
  TOKEN_EQEQUAL = 27;
  TOKEN_NOTEQUAL = 28;
  TOKEN_LESSEQUAL = 29;
  TOKEN_GREATEREQUAL = 30;
  TOKEN_TILDE = 31;
  TOKEN_CIRCUMFLEX = 32;
  TOKEN_LEFTSHIFT = 33;
  TOKEN_RIGHTSHIFT = 34;
  TOKEN_DOUBLESTAR = 35;
  TOKEN_PLUSEQUAL = 36;
  TOKEN_MINEQUAL = 37;
  TOKEN_STAREQUAL = 38;
  TOKEN_SLASHEQUAL = 39;
  TOKEN_PERCENTEQUAL = 40;
  TOKEN_AMPEREQUAL = 41;
  TOKEN_VBAREQUAL = 42;
  TOKEN_CIRCUMFLEXEQUAL = 43;
  TOKEN_LEFTSHIFTEQUAL = 44;
  TOKEN_RIGHTSHIFTEQUAL = 45;
  TOKEN_DOUBLESTAREQUAL = 46;
  TOKEN_DOUBLESLASH = 47;
  TOKEN_DOUBLESLASHEQUAL = 48;
  TOKEN_AT = 49;
  TOKEN_ATEQUAL = 50;
  TOKEN_RARROW = 51;
  TOKEN_ELLIPSIS = 52;
  TOKEN_COLONEQUAL = 53;
  TOKEN_EXCLAMATION = 54;
  TOKEN_OP = 55;
  TOKEN_AWAIT = 56;
  TOKEN_ASYNC = 57;
  TOKEN_TYPE_IGNORE = 58;
  TOKEN_TYPE_COMMENT = 59;
  TOKEN_SOFT_KEYWORD = 60;
  TOKEN_FSTRING_START = 61;
  TOKEN_FSTRING_MIDDLE = 62;
  TOKEN_FSTRING_END = 63;
  TOKEN_COMMENT = 64;
  TOKEN_NL = 65;
  TOKEN_ERRORTOKEN = 66;
  TOKEN_ENCODING = 67;
  TOKEN_N_TOKENS = 68;
  TOKEN_NT_OFFSET = 256;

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
{ token.ISTERMINAL, ISNONTERMINAL and ISEOF }
function IsTerminal(X: Integer): Boolean;
function IsNonTerminal(X: Integer): Boolean;
function IsEof(X: Integer): Boolean;
{ token.EXACT_TOKEN_TYPES.get(S), -1 when S is not an operator }
function ExactTokenType(const S: string): Integer;
{ TokenInfo.exact_type }
function TokenExactType(const T: TTokenInfo): Integer;
{ repr(TokenInfo) }
function TokenInfoRepr(const T: TTokenInfo): string;
function MakeTokenInfo(TokType: Integer; const Str: string;
  StartRow, StartCol, EndRow, EndCol: Integer;
  const Line: string): TTokenInfo;

type
  { a readline of bytes: False (or an empty line) at the end }
  TBytesReadLineFunc = function(out Line: RawByteString): Boolean of object;

  { tokenize.tokenize: bytes in, the ENCODING token first, then the
    tokens of the decoded lines. detect_encoding runs at the first Next. }
  TBytesTokenizer = class
  private
    FReadLine: TBytesReadLineFunc;
    FLines: array of RawByteString;
    FLineIndex: Integer;
    FFileName: string;
    FConsumed: array of RawByteString;
    FConsumedIndex: Integer;
    FEncoding: string;
    FStarted: Boolean;
    FAtEnd: Boolean;
    FInner: TTokenizer;
    function RawReadLine(out Line: RawByteString): Boolean;
    function DecodedReadLine(out Line: string): Boolean;
  public
    constructor Create(const Lines: array of RawByteString;
      const FileName: string = ''); overload;
    constructor Create(ReadLineFunc: TBytesReadLineFunc;
      const FileName: string = ''); overload;
    destructor Destroy; override;
    { as TTokenizer.Next; also raises the SyntaxError of detect_encoding }
    function Next(out Info: TTokenInfo): Boolean;
    property Encoding: string read FEncoding;
  end;

  TRawByteStringArray = array of RawByteString;

{ tokenize.detect_encoding over Lines (bytes) as readline gives them:
  the encoding, and in Consumed the lines it read (at most two).
  FileName is readline.__self__.name, '' for none. Raises ESyntaxError. }
function DetectEncoding(ReadLine: TBytesReadLineFunc;
  out Consumed: TRawByteStringArray;
  const FileName: string = ''): string; overload;
function DetectEncoding(const Lines: array of RawByteString;
  out Consumed: TRawByteStringArray;
  const FileName: string = ''): string; overload;
{ tokenize.tokenize over the lines (bytes), all at once }
function TokenizeBytes(const Lines: array of RawByteString):
  TTokenInfoArray;

{ tokenize.untokenize. With Compat, every token is the 2-tuple (type,
  string) of compat mode; otherwise the 5-tuples of the full mode. When
  an ENCODING token sets Encoding, the result is the text encoded in it
  (bytes); otherwise it is the text and Encoding is ''. Raises
  EPyValueError and EPyIndexError as untokenize does. }
function Untokenize(const Tokens: array of TTokenInfo; Compat: Boolean;
  out Encoding: string): RawByteString; overload;
function Untokenize(const Tokens: array of TTokenInfo;
  Compat: Boolean = False): RawByteString; overload;

{ tokenize.open: the file as text, in the encoding that detect_encoding
  finds. Its Mode is 'r'. Free it to close the file. }
function TokenizeOpen(const FileName: string): TTextIOWrapper;

{ main(), the command line "python -m tokenize": what it writes to standard
  output, in ErrorText what it writes to standard error, and the status it
  exits with. InputText is standard input, read when Args names no file.
  EArgParseHelp for -h, EArgumentError for a mistake in Args. }
function TokenizeOutput(const Args: array of string;
  const InputText: string; out ErrorText: string;
  out ExitCode: Integer): string;
{ main() itself; it ends the program after an error }
procedure TokenizeMain;

implementation

uses
  Codecs, Re, ArgParse, StringX;

const
  { what NextC gives at the end of the text }
  EOF_CH = -1;
  { the states of the tokenizer, with the names and values of CPython }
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

  { normal code, or the literal text of an f-string }
  TOK_REGULAR_MODE = 0;
  TOK_FSTRING_MODE = 1;

  { a tab goes to the next multiple of 8 columns }
  TABSIZE = 8;
  { the second count takes a tab as one column, to find mixed indentation }
  ALTTABSIZE = 1;
  { the limits of CPython }
  MAXINDENT = 100;
  MAXLEVEL = 200;
  MAXFSTRINGLEVEL = 150;
  MAX_EXPR_NESTING = 3;

const
  { the names in the order of the token numbers }
  TOK_NAMES: array[0..TOKEN_ENCODING] of string = (
    'ENDMARKER', 'NAME', 'NUMBER', 'STRING', 'NEWLINE', 'INDENT', 'DEDENT',
    'LPAR', 'RPAR', 'LSQB', 'RSQB', 'COLON', 'COMMA', 'SEMI', 'PLUS',
    'MINUS', 'STAR', 'SLASH', 'VBAR', 'AMPER', 'LESS', 'GREATER', 'EQUAL',
    'DOT', 'PERCENT', 'LBRACE', 'RBRACE', 'EQEQUAL', 'NOTEQUAL',
    'LESSEQUAL', 'GREATEREQUAL', 'TILDE', 'CIRCUMFLEX', 'LEFTSHIFT',
    'RIGHTSHIFT', 'DOUBLESTAR', 'PLUSEQUAL', 'MINEQUAL', 'STAREQUAL',
    'SLASHEQUAL', 'PERCENTEQUAL', 'AMPEREQUAL', 'VBAREQUAL',
    'CIRCUMFLEXEQUAL', 'LEFTSHIFTEQUAL', 'RIGHTSHIFTEQUAL',
    'DOUBLESTAREQUAL', 'DOUBLESLASH', 'DOUBLESLASHEQUAL', 'AT', 'ATEQUAL',
    'RARROW', 'ELLIPSIS', 'COLONEQUAL', 'EXCLAMATION', 'OP', 'AWAIT',
    'ASYNC', 'TYPE_IGNORE', 'TYPE_COMMENT', 'SOFT_KEYWORD', 'FSTRING_START',
    'FSTRING_MIDDLE', 'FSTRING_END', 'COMMENT', 'NL', 'ERRORTOKEN',
    'ENCODING');

function TokName(TokType: Integer): string;
begin
  if (TokType >= 0) and (TokType <= TOKEN_ENCODING) then
    Result := TOK_NAMES[TokType]
  else
    Result := IntToStr(TokType);
end;

{ the lines of the text with their line ends }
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
  { a last line without a line end }
  if S <= Length(Source) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(Source, S, MaxInt);
  end;
end;

{ the characters are Integer, as -1 stands for the end }
function IsDigit(C: Integer): Boolean; inline;
begin
  Result := (C >= Ord('0')) and (C <= Ord('9'));
end;

function IsXDigit(C: Integer): Boolean; inline;
begin
  Result := IsDigit(C) or ((C >= Ord('a')) and (C <= Ord('f'))) or
    ((C >= Ord('A')) and (C <= Ord('F')));
end;

{ bytes from 128 on are part of a UTF-8 character }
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
  { the lead byte tells how long the character is }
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
  { the text ends at the first NUL }
  L := Pos(#0, Str) - 1;
  if L < 0 then
    L := Length(Str);
  if ColOffset > L + 1 then
    ColOffset := L + 1;
  Result := 0;
  { count the bytes that start a character }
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
  { -1: no token has begun }
  Start := -1;
  LineStart := 0;
  MultiLineStart := 0;
  Done := E_OK;
  Lineno := 0;
  { the first line of a string that goes over several lines }
  FirstLineno := 0;
  Level := 0;
  Indent := 0;
  { the columns of the open indentations, counted in both ways }
  IndStack[0] := 0;
  AltIndStack[0] := 0;
  { indents (above 0) or dedents (below 0) still to be given }
  Pendin := 0;
  { at the beginning of a line }
  AtBol := True;
  CommentNewline := False;
  ImplicitNewline := False;
  { the modes are a stack, as f-strings can be nested }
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
  { from the function if there is one, else from the array }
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

{ 0 for a place outside the text }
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
  { between two tokens the old lines are no longer needed }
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
  { nothing was added: the end }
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
  { a new line has begun }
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
    { an error or the end was found before }
    if Done <> E_OK then
      Exit(EOF_CH);
    if not UnderflowReadline then
    begin
      Cur := Inp;
      Exit(EOF_CH);
    end;
    LineStart := Cur;
    { checked once for each new line }
    for I := LineStart to Inp - 1 do
      if Buf[I + 1] = #0 then
      begin
        SyntaxError('source code cannot contain null bytes');
        Cur := Inp;
        Exit(EOF_CH);
      end;
  end;
end;

{ the character just read will be read again }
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
  { only the first error is kept }
  if Done = E_ERROR then
    Exit(TOKEN_ERRORTOKEN);
  { the text from the line start to the current place }
  ErrText := Copy(Buf, LineStart + 1, Cur - LineStart);
  if ColOffset = -1 then
    ColOffset := UTF8Length(ErrText);
  if EndColOffset = -1 then
    EndColOffset := ColOffset;
  { the whole line is shown with the error }
  LineLen := 0;
  while (LineStart + LineLen < Length(Buf)) and
    (Buf[LineStart + LineLen + 1] <> #10) and
    (Buf[LineStart + LineLen + 1] <> #0) do
    Inc(LineLen);
  { the text was cut at the current place }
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

{ after a backslash: only a line end may follow }
function TTokenizer.ContinuationLine: Integer;
var
  C: Integer;
begin
  C := NextC;
  { the carriage return of a Windows line end }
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

{ digits with single underscores between them }
function TTokenizer.DecimalTail: Integer;
{ gives the character after the digits, or 0 after an error }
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
{ -1 for both places: a token without text }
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
  { the letter j has been read }
  function Imaginary: Integer;
  begin
    C := NextC;
    Backup(C);
    Result := MakeToken(TOKEN_NUMBER, Start, Cur);
  end;

  { the letter e has been read }
  function Exponent: Integer;
  begin
    E := C;
    C := NextC;
    { a sign needs a digit after it }
    if (C = Ord('+')) or (C = Ord('-')) then
    begin
      C := NextC;
      if not IsDigit(C) then
      begin
        Backup(C);
        Exit(MakeToken(SyntaxError('invalid decimal literal'), -1, -1));
      end;
    end
    { no exponent at all: the e begins the next token }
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

  { the point has been read, and one character after it }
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
    { measure the indentation of the line }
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
        { a form feed starts the columns again }
        else if C = 12 then
        begin
          Col := 0;
          AltCol := 0;
        end
        { the line goes on in the next one, but its indentation counts here }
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
      { lines without code do not change the indentation }
      if (C = Ord('#')) or (C = 10) or (C = 13) then
        BlankLine := True;
      { within brackets the indentation has no meaning }
      if (not BlankLine) and (Level = 0) then
      begin
        if ContLineCol <> 0 then
        begin
          Col := ContLineCol;
          AltCol := ContLineCol;
        end;
        { the same column as before; the other count must agree }
        if Col = IndStack[Indent] then
        begin
          if AltCol <> AltIndStack[Indent] then
            Exit(MakeToken(IndentError, -1, -1));
        end
        { deeper: one indent to give }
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
        { less deep: one dedent for each level that ends }
        else
        begin
          while (Indent > 0) and (Col < IndStack[Indent]) do
          begin
            Dec(Pendin);
            Dec(Indent);
          end;
          { the column fits none of the outer levels }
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
        { one token for each call; the next call goes on here }
        Exit(MakeToken(TOKEN_DEDENT, Cur, Cur));
      end;
      Dec(Pendin);
      { the text of an indent is the white space of the line }
      Exit(MakeToken(TOKEN_INDENT, 0, Cur));
    end;

    { again: }
    { repeated after each line continuation }
    while True do
    begin
      Start := -1;
      { skip white space between tokens }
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
        { the line end is a token of its own }
        Backup(C);
        CommentNewline := BlankLine;
        Exit(MakeToken(TOKEN_COMMENT, PStart, Cur));
      end;

      { the end of the text; an open bracket makes it an error }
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
        { it may be the prefix of a string: look at its letters }
        while True do
        begin
          { each letter once, in the combinations that Python allows }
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
          { a quote after the prefix: a string }
          if (C = Ord('"')) or (C = Ord('''')) then
          begin
            if SawF then
              FStringQuote := True;
            Break;
          end;
        end;
        { no string: read the rest of the name }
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
      { a line end that ends no statement is NL, else NEWLINE }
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
        { a point alone, three points, or a fraction }
        C := NextC;
        if IsDigit(C) then
          Exit(Fraction);
        if C = Ord('.') then
        begin
          C := NextC;
          if C = Ord('.') then
            Exit(MakeToken(TOKEN_OP, Start, Cur));
          Backup(C);
          { two points are two tokens }
          Backup(Ord('.'));
        end
        else
          Backup(C);
        Exit(MakeToken(TOKEN_OP, Start, Cur));
      end;

      { number }
      if IsDigit(C) then
      begin
        { a zero: perhaps a number with another base }
        if C = Ord('0') then
        begin
          C := NextC;
          { hexadecimal }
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
          { octal }
          else if (C = Ord('o')) or (C = Ord('O')) then
          begin
            C := NextC;
            repeat
              if C = Ord('_') then
                C := NextC;
              if (C < Ord('0')) or (C >= Ord('8')) then
              begin
                { a decimal digit gets a message of its own }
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
          { binary }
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
              { skip the zeros }
              if C <> Ord('0') then
                Break;
              C := NextC;
            end;
            ZerosEnd := Cur;
            { a number such as 0123 may still become a float }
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
        { the number starts with another digit }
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
        { an f-string begins: only its start is a token here }
        Quote := C;
        QuoteSize := 1;
        FirstLineno := Lineno;
        MultiLineStart := LineStart;
        AfterQuote := NextC;
        { one more quote: three of them, or an empty string }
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
        { the text is read in the new mode from now on }
        Inc(ModeIndex);
        P := @Modes[ModeIndex];
        P^.Kind := TOK_FSTRING_MODE;
        P^.Quote := Quote;
        P^.QuoteSize := QuoteSize;
        P^.FStringStart := Start;
        P^.FStringMultiLineStart := LineStart;
        P^.FStringLineStart := Lineno;
        P^.FStringDebug := False;
        { the prefix has r in it when it has two letters }
        case Chr(ByteAt(Start)) of
          'F', 'f':
            P^.Raw := LowerCh(ByteAt(Start + 1)) = Ord('r');
        else
          P^.Raw := True;
        end;
        P^.CurlyBracketDepth := 0;
        P^.CurlyBracketExprStartDepth := -1;
        { the token holds the prefix and the quotes }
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
        { the character after the quotes belongs to the text }
        if C <> Quote then
          Backup(C);
        { read until as many quotes in a row as at the start }
        while EndQuoteSize <> QuoteSize do
        begin
          C := NextC;
          if Done = E_ERROR then
            Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
          { the string is not closed in time }
          if (C = EOF_CH) or ((QuoteSize = 1) and (C = 10)) then
          begin
            { report the error from the initial quote character }
            Cur := Start + 1;
            LineStart := MultiLineStart;
            StartLine := Lineno;
            Lineno := FirstLineno;
            { perhaps it is the quote of the f-string around it }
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
            { without a line end the text itself ended here }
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
    { within braces of an f-string these characters can end the expression }
    if IsPunctuation and (ModeIndex > 0) and
      (CurMode.CurlyBracketExprStartDepth >= 0) then
    begin
      { the depth without the brace just read }
      Cursor := CurMode.CurlyBracketDepth - Ord(C <> Ord('{'));
      InFormatSpec := CurMode.InFormatSpec;
      CursorInFormatWithDebug := (Cursor = 1) and
        (CurMode.FStringDebug or InFormatSpec);
      CursorValid := (Cursor = 0) or CursorInFormatWithDebug;
      { the colon at the outer level begins the format }
      if (C = Ord(':')) and
        (Cursor = CurMode.CurlyBracketExprStartDepth) then
      begin
        CurMode.Kind := TOK_FSTRING_MODE;
        CurMode.InFormatSpec := True;
        Exit(MakeToken(TOKEN_OP, Start, Cur));
      end;
      { the two checks of CPython for the depth are not needed here }
      if CursorValid then ;
    end;

    { check for two-character token }
    { the longest operator wins }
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
    { an opening bracket }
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
    { a closing bracket }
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
        { this brace ends the expression: back to the text of the f-string }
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

    { an equals sign in the braces: the text of the expression is shown }
    if (C = Ord('=')) and (CurMode.CurlyBracketExprStartDepth >= 0) then
      CurMode.FStringDebug := True;

    Exit(MakeToken(TOKEN_OP, Start, Cur));
  end;
end;

{ a piece of the text of an f-string, or what ends it }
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
    { look at two characters: a doubled brace is text }
    Backup(Peek1);
    Backup(StartChar);
    if Peek1 <> Ord('{') then
    begin
      { one expression deeper }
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
  { as many quotes as at the start end the f-string }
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
    { back to the mode around it }
    Dec(ModeIndex);
    Exit(MakeToken(TOKEN_FSTRING_END, Start, Cur));
  end;

  { f_string_middle: }
  MultiLineStart := LineStart;
  { read text until the quotes or a brace }
  while EndQuoteSize <> CurMode.QuoteSize do
  begin
    C := NextC;
    if Done = E_ERROR then
      Exit(MakeToken(TOKEN_ERRORTOKEN, -1, -1));
    InFormatSpec := CurMode.InFormatSpec and
      (CurMode.CurlyBracketExprStartDepth >= 0);

    { not closed in time }
    if (C = EOF_CH) or ((CurMode.QuoteSize = 1) and (C = 10)) then
    begin
      { a newline in a format spec ends it: back to the regular mode }
      { only the format ends here, not the string }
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

    { perhaps the end; the count goes on }
    if C = CurMode.Quote then
    begin
      Inc(EndQuoteSize);
      Continue;
    end;
    EndQuoteSize := 0;

    { an expression begins, unless the brace is doubled }
    if C = Ord('{') then
    begin
      Peek := NextC;
      if (Peek <> Ord('{')) or InFormatSpec then
      begin
        { the expression itself is read by the next call }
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
      { a doubled brace is given once }
      Exit(MakeToken(TOKEN_FSTRING_MIDDLE, Start, Cur - 1));
    end
    { a closing brace: of a name escape, doubled, or the end of the format }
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
          { the brace belongs to the escape, not to an expression }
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

{ the next token, in the mode that is on top }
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
  { no error object yet: make one from the state }
  if FError = nil then
  begin
    Kind := 0; { 0 SyntaxError, 1 IndentationError, 2 TabError }
    case Done of
      E_TOKEN: Msg := 'invalid token';
      E_EOF:
      begin
        { the end within brackets or after a backslash }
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
    { the text read so far is shown with the error }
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
  { only a plain SyntaxError is converted; IndentationError stays }
  if Result.ClassType = ESyntaxError then
  begin
    SE := ESyntaxError(Result);
    Msg := SE.Msg;
    { the wording of the older tokenize module }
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
  { also set when there is no token, as Info is an out parameter }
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
  { the text ends after an error }
  if TokType = TOKEN_ERRORTOKEN then
  begin
    FDone := True;
    raise TokenizerError;
  end;
  if (TokStart = -1) or (TokEnd = -1) then
    Str := ''
  else
    Str := Copy(Buf, TokStart + 1, TokEnd - TokStart);

  { these tokens at the end have an empty line }
  IsTrailing := (TokType = TOKEN_ENDMARKER) or
    ((TokType = TOKEN_DEDENT) and (Done = E_EOF));

  { a token over several lines starts in an earlier line }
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
    { without the line end that was added }
    if (Size >= 1) and ImplicitNewline then
      Dec(Size);
    { the line is taken only once for all its tokens }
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

  { from bytes to characters }
  ColOffset := -1;
  EndColOffset := -1;
  ByteOffset := -1;
  if (TokStart <> -1) and (TokStart >= LS) then
  begin
    ByteOffset := TokStart - LS;
    if LineChanged then
    begin
      ColOffset := CharsLine(Line, 0, ByteOffset);
      { the difference is kept, so later tokens need no new count }
      ByteColOffsetDiff := ByteOffset - ColOffset;
    end
    else
      ColOffset := ByteOffset - ByteColOffsetDiff;
  end;
  if (TokEnd <> -1) and (TokEnd >= LineStart) then
  begin
    EndByteOffset := TokEnd - LineStart;
    { a token within one line }
    if LnStart = EndLineno then
    begin
      TokenColOffset := CharsLine(Line, ByteOffset, EndByteOffset);
      EndColOffset := ColOffset + TokenColOffset;
      Inc(ByteColOffsetDiff, TokEnd - TokStart - TokenColOffset);
    end
    { it ends in another line, so count from there }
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
  { the text of the line end as it was in the source }
  if TokType = TOKEN_NEWLINE then
  begin
    if not ImplicitNewline then
    begin
      if ByteAt(Start) = 13 then
        Str := #13#10
      else
        Str := #10;
    end;
    { else the text of the token: '' or a lone '\r' }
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

{ all tokens as an array }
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

{ ---- Lib/token.py ---- }

{ numbers from 256 on are for the rules of the grammar }
function IsTerminal(X: Integer): Boolean;
begin
  Result := X < TOKEN_NT_OFFSET;
end;

function IsNonTerminal(X: Integer): Boolean;
begin
  Result := X >= TOKEN_NT_OFFSET;
end;

function IsEof(X: Integer): Boolean;
begin
  Result := X = TOKEN_ENDMARKER;
end;

const
  { the operators in the order of the token numbers }
  EXACT_OPS: array[TOKEN_LPAR..TOKEN_EXCLAMATION] of string = (
    '(', ')', '[', ']', ':', ',', ';', '+', '-', '*', '/', '|', '&', '<',
    '>', '=', '.', '%', '{', '}', '==', '!=', '<=', '>=', '~', '^', '<<',
    '>>', '**', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<=',
    '>>=', '**=', '//', '//=', '@', '@=', '->', '...', ':=', '!');

{ the number of an operator, or -1 }
function ExactTokenType(const S: string): Integer;
var
  I: Integer;
begin
  for I := Low(EXACT_OPS) to High(EXACT_OPS) do
    if EXACT_OPS[I] = S then
      Exit(I);
  Result := -1;
end;

{ ---- Lib/tokenize.py ---- }

{ an operator gives its own number instead of OP }
function TokenExactType(const T: TTokenInfo): Integer;
var
  E: Integer;
begin
  if T.TokType = TOKEN_OP then
  begin
    E := ExactTokenType(T.Str);
    if E >= 0 then
      Exit(E);
  end;
  Result := T.TokType;
end;

{ repr() of a str }
function StrRepr(const S: string): string;
begin
  Result := StringX.PythonReprStr(S);
end;

function TokenInfoRepr(const T: TTokenInfo): string;
var
  AnnotatedType: string;
begin
  { as in the repr of the named tuple }
  AnnotatedType := Format('%d (%s)', [T.TokType, TokName(T.TokType)]);
  Result := Format('TokenInfo(type=%s, string=%s, start=(%d, %d), ' +
    'end=(%d, %d), line=%s)', [AnnotatedType, StrRepr(T.Str), T.StartRow,
    T.StartCol, T.EndRow, T.EndCol, StrRepr(T.Line)]);
end;

function MakeTokenInfo(TokType: Integer; const Str: string;
  StartRow, StartCol, EndRow, EndCol: Integer;
  const Line: string): TTokenInfo;
begin
  Result.TokType := TokType;
  Result.Str := Str;
  Result.StartRow := StartRow;
  Result.StartCol := StartCol;
  Result.EndRow := EndRow;
  Result.EndCol := EndCol;
  Result.Line := Line;
end;

{ len() in code points }
function CharLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ the byte length of the code point that ends at byte P (1-based) and
  its value }
function LastCodePoint(const S: string; P: Integer; out Cp: Integer):
  Integer;
var
  Q, I: Integer;
begin
  { back to the lead byte }
  Q := P;
  while (Q > 1) and ((Ord(S[Q]) and $C0) = $80) do
    Dec(Q);
  Result := P - Q + 1;
  Cp := Ord(S[Q]);
  { take the marker bits off }
  if Cp >= $F0 then
    Cp := Cp and $07
  else if Cp >= $E0 then
    Cp := Cp and $0F
  else if Cp >= $C0 then
    Cp := Cp and $1F;
  for I := Q + 1 to P do
    { six bits from each further byte }
    Cp := (Cp shl 6) or (Ord(S[I]) and $3F);
end;

{ str.isspace of one code point }
function IsSpaceCp(Cp: Integer): Boolean;
begin
  case Cp of
    9..13, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029, $202F,
    $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

{ str.splitlines() }
{ all line ends that Python knows, without the ends themselves }
function SplitLines(const S: string): TStringArray;
var
  I, St, N: Integer;
  C: Char;

  procedure Add(E: Integer);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, St, E - St);
  end;

begin
  Result := nil;
  St := 1;
  I := 1;
  N := Length(S);
  while I <= N do
  begin
    C := S[I];
    if C in [#10, #11, #12, #13, #28, #29, #30] then
    begin
      Add(I);
      { both characters are one line end }
      if (C = #13) and (I < N) and (S[I + 1] = #10) then
        Inc(I);
      St := I + 1;
    end
    { the next-line character, U+0085 }
    else if (C = #$C2) and (I < N) and (S[I + 1] = #$85) then
    begin
      Add(I);
      Inc(I);
      St := I + 1;
    end
    { the line and paragraph separators, U+2028 and U+2029 }
    else if (C = #$E2) and (I + 1 < N) and (S[I + 1] = #$80) and
      (S[I + 2] in [#$A8, #$A9]) then
    begin
      Add(I);
      Inc(I, 2);
      St := I + 1;
    end;
    Inc(I);
  end;
  if St <= N then
    Add(N + 1);
end;

{ how often Sub occurs, without overlap }
function CountOf(const S, Sub: string): Integer;
var
  P: Integer;
begin
  Result := 0;
  P := Pos(Sub, S);
  while P > 0 do
  begin
    Inc(Result);
    P := Pos(Sub, S, P + Length(Sub));
  end;
end;

type
  TUntokenizer = class
  public
    { the pieces of the result }
    Tokens: TStringArray;
    { where the last token ended }
    PrevRow, PrevCol: Integer;
    PrevType: Integer; { -1 for None }
    PrevLine: string;
    Encoding: string; { '' for None }
    constructor Create;
    procedure Append(const S: string);
    procedure AddWhitespace(Row, Col: Integer);
    procedure AddBackslashContinuation(Row: Integer);
    function EscapeBrackets(const Token: string): string;
    function Untokenize(const Toks: array of TTokenInfo): string;
    procedure Compat(const Toks: array of TTokenInfo);
  end;

constructor TUntokenizer.Create;
begin
  inherited Create;
  Tokens := nil;
  PrevRow := 1;
  PrevCol := 0;
  PrevType := -1;
  PrevLine := '';
  Encoding := '';
end;

procedure TUntokenizer.Append(const S: string);
begin
  SetLength(Tokens, Length(Tokens) + 1);
  Tokens[High(Tokens)] := S;
end;

{ fills the gap between the last token and this one }
procedure TUntokenizer.AddWhitespace(Row, Col: Integer);
var
  ColOffset: Integer;
begin
  if (Row < PrevRow) or ((Row = PrevRow) and (Col < PrevCol)) then
    raise EPyValueError.CreateFmt('start (%d,%d) precedes previous end ' +
      '(%d,%d)', [Row, Col, PrevRow, PrevCol]);
  AddBackslashContinuation(Row);
  ColOffset := Col - PrevCol;
  if ColOffset <> 0 then
    Append(StringOfChar(' ', ColOffset));
end;

{ Add backslash continuation characters if the row has increased
  without encountering a newline token. This also inserts the correct
  amount of whitespace before the backslash. }
procedure TUntokenizer.AddBackslashContinuation(Row: Integer);
var
  RowOffset, P, N, Cp, I: Integer;
  Newline, Line, Ws, Rep: string;
begin
  RowOffset := Row - PrevRow;
  if RowOffset = 0 then
    Exit;
  { the same line end as in the line before }
  if (Length(PrevLine) >= 2) and
    (Copy(PrevLine, Length(PrevLine) - 1, 2) = #13#10) then
    Newline := #13#10
  else
    Newline := #10;
  { the line without its end and its backslash }
  Line := PrevLine;
  while (Line <> '') and (Line[Length(Line)] in ['\', #13, #10]) do
    SetLength(Line, Length(Line) - 1);
  { ''.join(takewhile(str.isspace, reversed(line))): the trailing white
    space, last character first }
  Ws := '';
  P := Length(Line);
  while P >= 1 do
  begin
    N := LastCodePoint(Line, P, Cp);
    if not IsSpaceCp(Cp) then
      Break;
    Ws := Ws + Copy(Line, P - N + 1, N);
    Dec(P, N);
  end;
  Rep := '';
  for I := 1 to RowOffset do
    Rep := Rep + '\' + Newline;
  Append(Ws + Rep);
  { the new row starts at column 0 }
  PrevCol := 0;
end;

{ doubles the braces, except those of a name escape }
function TUntokenizer.EscapeBrackets(const Token: string): string;
var
  Characters: string;
  ConsumeUntilNextBracket: Boolean;
  I, J, NBackslashes: Integer;
  Character: Char;
begin
  Characters := '';
  ConsumeUntilNextBracket := False;
  for I := 1 to Length(Token) do
  begin
    Character := Token[I];
    { the brace that closes a name escape stays single }
    if Character = '}' then
    begin
      if ConsumeUntilNextBracket then
        ConsumeUntilNextBracket := False
      else
        Characters := Characters + Character;
    end;
    if Character = '{' then
    begin
      { the backslashes before the last character }
      NBackslashes := 0;
      J := Length(Characters) - 1;
      while (J >= 1) and (Characters[J] = '\') do
      begin
        Inc(NBackslashes);
        Dec(J);
      end;
      { an even number means that the backslashes are text }
      if NBackslashes mod 2 = 0 then
        Characters := Characters + Character
      else if Characters = '' then
        raise EPyIndexError.Create('list index out of range')
      { only \N with a brace is an escape with braces }
      else if Characters[Length(Characters)] <> 'N' then
        Characters := Characters + Character
      else
        ConsumeUntilNextBracket := True;
    end;
    { the second one of a pair, or any other character }
    Characters := Characters + Character;
  end;
  Result := Characters;
end;

{ the text with the places of the tokens as they are }
function TUntokenizer.Untokenize(const Toks: array of TTokenInfo): string;
var
  Indents: TStringArray;
  StartLine: Boolean;
  K: Integer;
  T: TTokenInfo;
  Token, Indent, LastLine: string;
  EndRow, EndCol, ExtraChars: Integer;
  Lines: TStringArray;
begin
  Indents := nil;
  StartLine := False;
  for K := 0 to High(Toks) do
  begin
    T := Toks[K];
    Token := T.Str;
    EndRow := T.EndRow;
    EndCol := T.EndCol;
    { the encoding is no text, but it is given to the caller }
    if T.TokType = TOKEN_ENCODING then
    begin
      Encoding := Token;
      Continue;
    end;
    if T.TokType = TOKEN_ENDMARKER then
      Break;
    { kept until the first token of the line }
    if T.TokType = TOKEN_INDENT then
    begin
      SetLength(Indents, Length(Indents) + 1);
      Indents[High(Indents)] := Token;
      Continue;
    end
    else if T.TokType = TOKEN_DEDENT then
    begin
      if Length(Indents) = 0 then
        raise EPyIndexError.Create('pop from empty list');
      SetLength(Indents, Length(Indents) - 1);
      PrevRow := EndRow;
      PrevCol := EndCol;
      Continue;
    end
    else if (T.TokType = TOKEN_NEWLINE) or (T.TokType = TOKEN_NL) then
      StartLine := True
    { the first token of an indented line }
    else if StartLine and (Length(Indents) > 0) then
    begin
      Indent := Indents[High(Indents)];
      if T.StartCol >= CharLen(Indent) then
      begin
        Append(Indent);
        PrevCol := CharLen(Indent);
      end;
      StartLine := False;
    end
    else if T.TokType = TOKEN_FSTRING_MIDDLE then
    begin
      { the token has its braces once, the source twice }
      if (Pos('{', Token) > 0) or (Pos('}', Token) > 0) then
      begin
        Token := EscapeBrackets(Token);
        Lines := SplitLines(Token);
        LastLine := Lines[High(Lines)];
        { the text got longer, so the column is moved }
        ExtraChars := CountOf(LastLine, '{{') + CountOf(LastLine, '}}');
        EndCol := EndCol + ExtraChars;
      end;
    end;
    AddWhitespace(T.StartRow, T.StartCol);
    Append(Token);
    PrevRow := EndRow;
    PrevCol := EndCol;
    { the next token is in the next row }
    if (T.TokType = TOKEN_NEWLINE) or (T.TokType = TOKEN_NL) then
    begin
      Inc(PrevRow);
      PrevCol := 0;
    end;
    PrevType := T.TokType;
    PrevLine := T.Line;
  end;
  Result := string.Join('', Tokens);
end;

{ only types and texts are known; the result has other white space }
procedure TUntokenizer.Compat(const Toks: array of TTokenInfo);
var
  Indents: TStringArray;
  StartLine, PrevString: Boolean;
  InFString, K, TokNum: Integer;
  TokVal: string;
begin
  Indents := nil;
  if Length(Toks) = 0 then
    Exit;
  StartLine := (Toks[0].TokType = TOKEN_NEWLINE) or
    (Toks[0].TokType = TOKEN_NL);
  PrevString := False;
  InFString := 0;
  for K := 0 to High(Toks) do
  begin
    TokNum := Toks[K].TokType;
    TokVal := Toks[K].Str;
    if TokNum = TOKEN_ENCODING then
    begin
      Encoding := TokVal;
      Continue;
    end;
    { always a space after names and numbers }
    if (TokNum = TOKEN_NAME) or (TokNum = TOKEN_NUMBER) then
      TokVal := TokVal + ' ';
    { Insert a space between two consecutive strings }
    if TokNum = TOKEN_STRING then
    begin
      if PrevString then
        TokVal := ' ' + TokVal;
      PrevString := True;
    end
    else
      PrevString := False;
    if TokNum = TOKEN_FSTRING_START then
      Inc(InFString)
    else if TokNum = TOKEN_FSTRING_END then
      Dec(InFString);
    if TokNum = TOKEN_INDENT then
    begin
      SetLength(Indents, Length(Indents) + 1);
      Indents[High(Indents)] := TokVal;
      Continue;
    end
    else if TokNum = TOKEN_DEDENT then
    begin
      if Length(Indents) = 0 then
        raise EPyIndexError.Create('pop from empty list');
      SetLength(Indents, Length(Indents) - 1);
      Continue;
    end
    else if (TokNum = TOKEN_NEWLINE) or (TokNum = TOKEN_NL) then
      StartLine := True
    { the first token of a line gets the whole indentation }
    else if StartLine and (Length(Indents) > 0) then
    begin
      Append(Indents[High(Indents)]);
      StartLine := False;
    end
    else if TokNum = TOKEN_FSTRING_MIDDLE then
      TokVal := EscapeBrackets(TokVal);
    { Insert a space between two consecutive brackets if we are in an
      f-string }
    if ((TokVal = '{') or (TokVal = '}')) and (Length(Tokens) > 0) and
      (Tokens[High(Tokens)] = TokVal) and (InFString <> 0) then
      TokVal := ' ' + TokVal;
    { Insert a space between two consecutive f-strings }
    if ((TokNum = TOKEN_STRING) or (TokNum = TOKEN_FSTRING_START)) and
      ((PrevType = TOKEN_STRING) or (PrevType = TOKEN_FSTRING_END)) then
      Append(' ');
    Append(TokVal);
    PrevType := TokNum;
  end;
end;

function BytesOfRaw(const S: RawByteString): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function RawOfBytes(const B: TByteArray): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Char(B[I]);
end;

{ bytes when there is an encoding token, else the text }
function Untokenize(const Tokens: array of TTokenInfo; Compat: Boolean;
  out Encoding: string): RawByteString;
var
  Ut: TUntokenizer;
  Out_: string;
begin
  Ut := TUntokenizer.Create;
  try
    if Compat then
    begin
      Ut.Compat(Tokens);
      Out_ := string.Join('', Ut.Tokens);
    end
    else
      Out_ := Ut.Untokenize(Tokens);
    Encoding := Ut.Encoding;
    if Encoding <> '' then
      Result := RawOfBytes(CodecEncodeText(Out_, Encoding))
    else
      Result := Out_;
  finally
    Ut.Free;
  end;
end;

function Untokenize(const Tokens: array of TTokenInfo;
  Compat: Boolean): RawByteString;
var
  Encoding: string;
begin
  Result := Untokenize(Tokens, Compat, Encoding);
end;

{ _get_normal_name: imitates get_normal_name in tokenizer.c }
function GetNormalName(const OrigEnc: string): string;
var
  Enc: string;

  function StartsWith(const P: string): Boolean;
  begin
    Result := Copy(Enc, 1, Length(P)) = P;
  end;

begin
  { as in the C code }
  { Only care about the first 12 characters. }
  Enc := StringReplace(LowerCase(Copy(OrigEnc, 1, 12)), '_', '-',
    [rfReplaceAll]);
  if (Enc = 'utf-8') or StartsWith('utf-8-') then
    Exit('utf-8');
  if (Enc = 'latin-1') or (Enc = 'iso-8859-1') or (Enc = 'iso-latin-1') or
    StartsWith('latin-1-') or StartsWith('iso-8859-1-') or
    StartsWith('iso-latin-1-') then
    Exit('iso-8859-1');
  Result := OrigEnc;
end;

function NewSyntaxError(const Msg: string): ESyntaxError;
begin
  Result := ESyntaxError.Create(Msg);
  Result.Msg := Msg;
end;

{ gives the lines of an array one by one }
type
  TLineFeeder = class
    Lines: TRawByteStringArray;
    Index: Integer;
    function ReadLine(out Line: RawByteString): Boolean;
  end;

function TLineFeeder.ReadLine(out Line: RawByteString): Boolean;
begin
  Result := Index < Length(Lines);
  if Result then
  begin
    Line := Lines[Index];
    Inc(Index);
  end
  else
    Line := '';
end;

{ blank_re: ^[ \t\f]*(?:[#\r\n]|$) }
function IsBlankLine(const Line: RawByteString): Boolean;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Line)) and (Line[I] in [' ', #9, #12]) do
    Inc(I);
  Result := (I > Length(Line)) or (Line[I] in ['#', #13, #10]);
end;

{ the encoding from the byte order mark or a coding comment }
function DetectEncoding(ReadLine: TBytesReadLineFunc;
  out Consumed: TRawByteStringArray; const FileName: string): string;
var
  BomFound: Boolean;
  Default_, Encoding: string;
  First, Second: RawByteString;

  { an empty line stands for the end }
  function ReadOrStop: RawByteString;
  begin
    if not ReadLine(Result) then
      Result := '';
  end;

  function FindCookie(const Line: RawByteString): string;
  var
    LineString, Msg: string;
    M: TReMatch;
  begin
    try
      { Decode as UTF-8. Either the line is an encoding declaration,
        in which case it should be pure ASCII, or it must be UTF-8 per
        default encoding. }
      LineString := CodecDecodeBytes(BytesOfRaw(Line), 'utf-8');
    except
      on ECodecsUnicodeDecodeError do
      begin
        Msg := 'invalid or missing encoding declaration';
        if FileName <> '' then
          Msg := Format('%s for %s', [Msg, StrRepr(FileName)]);
        raise NewSyntaxError(Msg);
      end;
    end;
    { the pattern of PEP 263 }
    M := ReMatch('^[ \t\f]*#.*?coding[:=][ \t]*([-\w.]+)', LineString,
      RE_ASCII);
    if M = nil then
      Exit('');
    try
      Result := GetNormalName(M.Group(1));
    finally
      M.Free;
    end;
    try
      { only to see that the encoding exists }
      LookupCodec(Result);
    except
      on ECodecsLookupError do
      begin
        { This behaviour mimics the Python interpreter }
        if FileName = '' then
          Msg := 'unknown encoding: ' + Result
        else
          Msg := Format('unknown encoding for %s: %s', [StrRepr(FileName),
            Result]);
        raise NewSyntaxError(Msg);
      end;
    end;
    { with a byte order mark, only utf-8 is allowed }
    if BomFound then
    begin
      if Result <> 'utf-8' then
      begin
        { This behaviour mimics the Python interpreter }
        if FileName = '' then
          Msg := 'encoding problem: utf-8'
        else
          Msg := Format('encoding problem for %s: utf-8',
            [StrRepr(FileName)]);
        raise NewSyntaxError(Msg);
      end;
      Result := Result + '-sig';
    end;
  end;

begin
  BomFound := False;
  Default_ := 'utf-8';
  Consumed := nil;
  First := ReadOrStop;
  { the mark is taken off the line }
  if Copy(First, 1, 3) = #$EF#$BB#$BF then
  begin
    BomFound := True;
    First := Copy(First, 4, MaxInt);
    Default_ := 'utf-8-sig';
  end;
  if First = '' then
    Exit(Default_);
  { the caller gets the lines that were read }
  Consumed := [First];
  Encoding := FindCookie(First);
  if Encoding <> '' then
    Exit(Encoding);
  { the comment may be in line 2 only if line 1 has no code }
  if not IsBlankLine(First) then
    Exit(Default_);
  Second := ReadOrStop;
  if Second = '' then
    Exit(Default_);
  Consumed := [First, Second];
  Encoding := FindCookie(Second);
  if Encoding <> '' then
    Exit(Encoding);
  Result := Default_;
end;

function DetectEncoding(const Lines: array of RawByteString;
  out Consumed: TRawByteStringArray; const FileName: string): string;
var
  F: TLineFeeder;
  I: Integer;
begin
  F := TLineFeeder.Create;
  try
    SetLength(F.Lines, Length(Lines));
    for I := 0 to High(Lines) do
      F.Lines[I] := Lines[I];
    Result := DetectEncoding(@F.ReadLine, Consumed, FileName);
  finally
    F.Free;
  end;
end;

{ finds the encoding first, then decodes the lines for the tokenizer }
{ ---- TBytesTokenizer ---- }

constructor TBytesTokenizer.Create(const Lines: array of RawByteString;
  const FileName: string);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FLines, Length(Lines));
  for I := 0 to High(Lines) do
    FLines[I] := Lines[I];
  FReadLine := nil;
  FFileName := FileName;
end;

constructor TBytesTokenizer.Create(ReadLineFunc: TBytesReadLineFunc;
  const FileName: string);
begin
  Create([], FileName);
  FReadLine := ReadLineFunc;
end;

destructor TBytesTokenizer.Destroy;
begin
  FInner.Free;
  inherited Destroy;
end;

function TBytesTokenizer.RawReadLine(out Line: RawByteString): Boolean;
begin
  if Assigned(FReadLine) then
    Exit(FReadLine(Line));
  Result := FLineIndex < Length(FLines);
  if Result then
  begin
    Line := FLines[FLineIndex];
    Inc(FLineIndex);
  end
  else
    Line := '';
end;

{ itertools.chain(consumed, iter(readline, b"")), each line decoded as
  tok_readline_string does it, with errors="replace" }
function TBytesTokenizer.DecodedReadLine(out Line: string): Boolean;
var
  Raw: RawByteString;
begin
  Line := '';
  { first the lines that were read to find the encoding }
  if FConsumedIndex < Length(FConsumed) then
  begin
    Raw := FConsumed[FConsumedIndex];
    Inc(FConsumedIndex);
  end
  else
  begin
    if FAtEnd then
      Exit(False);
    if (not RawReadLine(Raw)) or (Raw = '') then
    begin
      FAtEnd := True;
      Exit(False);
    end;
  end;
  Line := CodecDecodeBytes(BytesOfRaw(Raw), FEncoding, 'replace');
  Result := True;
end;

function TBytesTokenizer.Next(out Info: TTokenInfo): Boolean;
var
  Consumed: TRawByteStringArray;
  I: Integer;
begin
  { the first call gives the encoding as a token }
  if not FStarted then
  begin
    FStarted := True;
    FEncoding := DetectEncoding(@RawReadLine, Consumed, FFileName);
    SetLength(FConsumed, Length(Consumed));
    for I := 0 to High(Consumed) do
      FConsumed[I] := Consumed[I];
    { BOM will already have been stripped. }
    if FEncoding = 'utf-8-sig' then
      FEncoding := 'utf-8';
    { it reads its lines through DecodedReadLine }
    FInner := TTokenizer.Create(@DecodedReadLine);
    Info := MakeTokenInfo(TOKEN_ENCODING, FEncoding, 0, 0, 0, 0, '');
    Exit(True);
  end;
  Result := FInner.Next(Info);
end;

function TokenizeBytes(const Lines: array of RawByteString):
  TTokenInfoArray;
var
  T: TBytesTokenizer;
  Info: TTokenInfo;
begin
  Result := nil;
  T := TBytesTokenizer.Create(Lines);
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

{ ---- tokenize.open and main ---- }

type
  { the readline of a binary file }
  TFileFeeder = class
    Source: TBinaryIOBase;
    function ReadLine(out Line: RawByteString): Boolean;
  end;

  { the text file of tokenize.open, whose mode is set to 'r' }
  TSourceTextIO = class(TTextIOWrapper)
  protected
    function TryMode(out AMode: string): Boolean; override;
  end;

function TFileFeeder.ReadLine(out Line: RawByteString): Boolean;
var
  Data: TByteArray;
begin
  Data := Source.ReadLine;
  SetString(Line, PAnsiChar(Data), Length(Data));
  Result := Line <> '';
end;

function TSourceTextIO.TryMode(out AMode: string): Boolean;
begin
  AMode := 'r';
  Result := True;
end;

{ a text file with the encoding that its source names }
function TokenizeOpen(const FileName: string): TTextIOWrapper;
var
  Buffer: TBinaryIOBase;
  Feeder: TFileFeeder;
  Consumed: TRawByteStringArray;
  Encoding: string;
begin
  Buffer := TBinaryIOBase(PyIO.IoOpen(FileName, 'rb'));
  Feeder := TFileFeeder.Create;
  try
    try
      Feeder.Source := Buffer;
      Encoding := DetectEncoding(@Feeder.ReadLine, Consumed, FileName);
      { read again from the start }
      Buffer.Seek(0);
    except
      Buffer.Free;
      { DOWNPORT: raise -> error code }
      raise;
    end;
  finally
    Feeder.Free;
  end;
  Result := TSourceTextIO.Create(Buffer, Encoding, '', PyIO.NewlineNone,
    True);
end;

{ list(tokenize(f.readline)) }
function TokensOfFile(const FileName: string): TTokenInfoArray;
var
  Feeder: TFileFeeder;
  T: TBytesTokenizer;
  Info: TTokenInfo;
begin
  Result := nil;
  T := nil;
  Feeder := TFileFeeder.Create;
  try
    Feeder.Source := TBinaryIOBase(PyIO.IoOpen(FileName, 'rb'));
    T := TBytesTokenizer.Create(@Feeder.ReadLine, FileName);
    while T.Next(Info) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
  finally
    T.Free;
    Feeder.Source.Free;
    Feeder.Free;
  end;
end;

{ '%-*s' with a width in characters }
{ a longer text is not cut }
function PadRight(const S: string; Width: Integer): string;
begin
  Result := S + StringOfChar(' ', Width - CharLen(S));
end;

function TokenLine(const T: TTokenInfo; Exact: Boolean): string;
var
  TokType: Integer;
begin
  { one line of the output, as in Python's command }
  TokType := T.TokType;
  if Exact then
    TokType := TokenExactType(T);
  Result := PadRight(Format('%d,%d-%d,%d:', [T.StartRow, T.StartCol,
    T.EndRow, T.EndCol]), 20) + PadRight(TokName(TokType), 15) +
    PadRight(StrRepr(T.Str), 15) + #10;
end;

{ The arguments and options of main() }
{ the names and the help text of the Python command }
procedure ParseCommandLine(const Args: array of string;
  out FileName: string; out Exact: Boolean);
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  A: TArgument;
  List: TStringArray;
  I: Integer;
begin
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Parser := TArgumentParser.Create('python -m tokenize');
  try
    A := Parser.AddArgument(['filename']);
    A.Nargs := anOptional;
    A.MetaVar := 'filename.py';
    A.HelpText := 'the file to tokenize; defaults to stdin';
    A := Parser.AddArgument(['-e', '--exact']);
    A.Action := aaStoreTrue;
    A.HelpText := 'display token names using the exact type';
    Options := Parser.ParseArgs(List);
    FileName := Options.GetString('filename');
    Exact := Options.GetBoolean('exact');
  finally
    Options.Free;
    Parser.Free;
  end;
end;

{ main() after the arguments }
function RunMain(FileName: string; Exact: Boolean; const InputText: string;
  out ErrorText: string; out ExitCode: Integer): string;
var
  Source: string;
  Tokens: TTokenInfoArray;
  T: TTokenizer;
  Info: TTokenInfo;
  I: Integer;
begin
  Result := '';
  ErrorText := '';
  ExitCode := 0;
  T := nil;
  try
    try
      if FileName <> '' then
      begin
        { all of them, before the first is shown }
        Tokens := TokensOfFile(FileName);
        for I := 0 to High(Tokens) do
          Result := Result + TokenLine(Tokens[I], Exact);
      end
      else
      begin
        FileName := '<stdin>';
        { the universal newlines of sys.stdin }
        Source := StringReplace(InputText, #13#10, #10, [rfReplaceAll]);
        Source := StringReplace(Source, #13, #10, [rfReplaceAll]);
        T := TTokenizer.Create(SourceLinesOf(Source));
        while T.Next(Info) do
          Result := Result + TokenLine(Info, Exact);
      end;
    { each kind of error is shown in the way of Python }
    except
      on E: ETokenError do
        ErrorText := Format('%s:%d:%d: error: %s', [FileName, E.Lineno,
          E.Offset, E.Msg]);
      on E: EIndentationError do
        ErrorText := Format('%s:%d:%d: error: %s', [FileName, E.Lineno,
          E.Offset, E.Msg]);
      on E: ETabError do
        ErrorText := Format('%s:%d:%d: error: %s', [FileName, E.Lineno,
          E.Offset, E.Msg]);
      on E: ESyntaxError do
        ErrorText := Format('%s: error: %s', [FileName, E.Msg]);
      on E: EPyOSError do
        ErrorText := 'error: ' + E.Message;
    end;
  finally
    T.Free;
  end;
  if ErrorText <> '' then
  begin
    ErrorText := ErrorText + #10;
    ExitCode := 1;
  end;
end;

{ the command as a function, for programs and tests }
function TokenizeOutput(const Args: array of string;
  const InputText: string; out ErrorText: string;
  out ExitCode: Integer): string;
var
  FileName: string;
  Exact: Boolean;
begin
  ParseCommandLine(Args, FileName, Exact);
  Result := RunMain(FileName, Exact, InputText, ErrorText, ExitCode);
end;

{ the command itself: reads the arguments and ends the program }
procedure TokenizeMain;
var
  Args: TStringArray;
  FileName, InputText, ErrorText: string;
  Exact: Boolean;
  Source: TTextIOWrapper;
  I, Code: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  try
    ParseCommandLine(Args, FileName, Exact);
  { the help goes to the output, a wrong argument to standard error }
  except
    on E: EArgParseHelp do
    begin
      Write(E.Message);
      Halt(0);
    end;
    on E: EArgumentError do
    begin
      Write(ErrOutput, E.StderrText);
      Halt(2);
    end;
  end;
  { standard input is read only if no file is given }
  InputText := '';
  if FileName = '' then
  begin
    Source := TTextIOWrapper(PyIO.IoOpenFd(StdInputHandle, 'r', -1, '', '',
      PyIO.NewlineNone, False));
    try
      InputText := Source.Read;
    finally
      Source.Free;
    end;
  end;
  Write(RunMain(FileName, Exact, InputText, ErrorText, Code));
  if Code <> 0 then
  begin
    { the output first, so that both appear in the right order }
    Flush(Output);
    Write(ErrOutput, ErrorText);
    Halt(Code);
  end;
end;

end.
