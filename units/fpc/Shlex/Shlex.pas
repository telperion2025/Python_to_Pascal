unit Shlex;

{ Shlex - Free Pascal port of Python's shlex module.

  Transliterated from CPython 3.12 Lib/shlex.py (3.12 branch): the
  shlex class (read_token state machine, get_token with pushback,
  source inclusion and EOF unwinding, push_token, push_source /
  pop_source, punctuation_chars lookahead, whitespace_split,
  lineno counting, error_leader, debug tracing, iteration), and the
  split(), quote() and join() functions.

  Documented FPC adaptations:
    - Text is UTF-8. The lexer reads one code point at a time, as
      Python reads one str character, so the posix Latin-1 word
      characters (ß, à .. ÿ, À .. Þ) and any non-ASCII settings
      behave as in CPython. Membership tests ("c in self.quotes")
      are substring tests, as in Python.
    - Input streams are TShlexInput objects: TShlexStringInput
      (io.StringIO: no newline translation) and TShlexStreamInput
      over a TStream (UTF-8; open(..., 'r')-style universal newline
      translation when TranslateNewlines is set, as the default
      sourcehook uses). A nil instream reads standard input, like
      sys.stdin. The lexer owns the input objects it is given and
      frees them when they are popped or when it is destroyed.
    - Python's str | None token values are modelled as Boolean
      results with an out string (False = None). eof is None in
      posix mode and '' otherwise, as in CPython; the EofIsNone /
      EofValue properties expose it.
    - punctuation_chars=True is ShlexPunctuationTrue ('();<>|&');
      pass '' for False.
    - sourcehook is the virtual method SourceHook. The default
      implementation strips one pair of double quotes, joins a
      relative name to the directory of a string infile with '/'
      (posixpath.join semantics) and opens the file. A None
      argument (EOF after the source keyword) raises
      EShlexTypeError and an empty name EShlexIndexError, with
      CPython's messages; a missing file raises the RTL's
      EFOpenError rather than FileNotFoundError. The open step is
      the virtual OpenSourceFile, so a subclass can serve sources
      from somewhere other than the file system.
    - pop_source on an empty stack closes the current stream and
      raises EShlexIndexError('pop from an empty deque').
    - debug output is written to DebugOutput (default: standard
      output; lines end in #10 when DebugOutput is set). Token reprs
      follow Python's str repr for ASCII and Latin-1 (U+0080..U+00A0
      and U+00AD are escaped) and keep other characters as they are; object reprs of streams
      ("<_io.StringIO object at 0x...>") are replaced by the
      Pascal class name.
    - TShlexLexer is the earlier convenience class of this unit,
      kept as a thin veneer with no logic of its own: a TShlex set
      up as split() sets it up. ShlexSplit/ShlexQuote/ShlexJoin are
      split/quote/join.

  Errors: EShlexError (CPython ValueError: 'No closing quotation',
  'No escaped character'). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

const
  ShlexPunctuationTrue = '();<>|&';

type
  EShlexError = class(EArgumentException);
  EShlexTypeError = class(EShlexError);
  EShlexIndexError = class(EShlexError);

  { An input source: io.StringIO or a text file object. }
  TShlexInput = class
  public
    { read(1): one code point, '' at end of input. }
    function Read1: string; virtual; abstract;
    { readline(): up to and including the next newline. }
    function ReadLine: string; virtual;
    procedure Close; virtual;
    { Stands in for the object repr in debug messages. }
    function Describe: string; virtual;
  end;

  TShlexStringInput = class(TShlexInput)
  private
    FData: string;
    FPos: Integer;
  public
    constructor Create(const S: string);
    function Read1: string; override;
  end;

  TShlexStreamInput = class(TShlexInput)
  private
    FStream: TStream;
    FOwnsStream: Boolean;
    FTranslateNewlines: Boolean;
    FPending: Integer;  { a byte read ahead, or -1 }
    function ReadByte: Integer;
  public
    constructor Create(AStream: TStream; AOwnsStream: Boolean = True;
      ATranslateNewlines: Boolean = False);
    destructor Destroy; override;
    function Read1: string; override;
    procedure Close; override;
    property TranslateNewlines: Boolean read FTranslateNewlines
      write FTranslateNewlines;
  end;

  TShlexSourceEntry = record
    HasInFile: Boolean;
    InFile: string;
    InStream: TShlexInput;
    LineNo: Integer;
  end;

  TShlex = class
  private
    FInStream: TShlexInput;
    FHasInFile: Boolean;
    FInFile: string;
    FPosix: Boolean;
    FEofIsNone: Boolean;
    FEofValue: string;
    FCommenters: string;
    FWordChars: string;
    FWhitespace: string;
    FWhitespaceSplit: Boolean;
    FQuotes: string;
    FEscape: string;
    FEscapedQuotes: string;
    FStateIsNone: Boolean;
    FState: string;
    FPushback: array of string;      { deque: index 0 is the left end }
    FLineNo: Integer;
    FDebug: Integer;
    FToken: string;
    FFileStack: array of TShlexSourceEntry;  { index 0 is the left end }
    FHasSource: Boolean;
    FSource: string;
    FPunctuationChars: string;
    FPushbackChars: array of string; { deque: append/pop at the right }
    FDebugOutput: TStream;
    procedure DebugPrint(const S: string);
    function IsEof(HasValue: Boolean; const Value: string): Boolean;
    procedure SetSource(const Value: string);
  public
    constructor Create(AInStream: TShlexInput = nil; const AInFile: string = '';
      AHasInFile: Boolean = False; APosix: Boolean = False;
      const APunctuationChars: string = ''); overload;
    constructor Create(const AInput: string; APosix: Boolean = False;
      const APunctuationChars: string = ''); overload;
    destructor Destroy; override;

    procedure PushToken(const Tok: string);
    procedure PushSource(NewStream: TShlexInput; const NewFile: string = '';
      HasNewFile: Boolean = False); overload;
    procedure PushSource(const NewText: string; const NewFile: string = '';
      HasNewFile: Boolean = False); overload;
    procedure PopSource;
    { get_token / read_token: False means None. }
    function GetToken(out Tok: string): Boolean;
    function ReadToken(out Tok: string): Boolean;
    { sourcehook: return False for a falsy spec. }
    function SourceHook(HasNewFile: Boolean; const NewFile: string;
      out ResultFile: string; out ResultStream: TShlexInput): Boolean; virtual;
    { The open(newfile, "r") step of the default sourcehook. }
    function OpenSourceFile(const FileName: string): TShlexInput; virtual;
    function ErrorLeader: string; overload;
    function ErrorLeader(const AInFile: string; ALineNo: Integer): string; overload;
    { __next__: False at eof (StopIteration). }
    function NextToken(out Tok: string): Boolean;

    property InStream: TShlexInput read FInStream;
    property InFile: string read FInFile write FInFile;
    property HasInFile: Boolean read FHasInFile write FHasInFile;
    property Posix: Boolean read FPosix write FPosix;
    property EofIsNone: Boolean read FEofIsNone write FEofIsNone;
    property EofValue: string read FEofValue write FEofValue;
    property Commenters: string read FCommenters write FCommenters;
    property WordChars: string read FWordChars write FWordChars;
    property Whitespace: string read FWhitespace write FWhitespace;
    property WhitespaceSplit: Boolean read FWhitespaceSplit write FWhitespaceSplit;
    property Quotes: string read FQuotes write FQuotes;
    property Escape: string read FEscape write FEscape;
    property EscapedQuotes: string read FEscapedQuotes write FEscapedQuotes;
    property State: string read FState write FState;
    property StateIsNone: Boolean read FStateIsNone write FStateIsNone;
    property LineNo: Integer read FLineNo write FLineNo;
    property Debug: Integer read FDebug write FDebug;
    property Token: string read FToken write FToken;
    { source = None when HasSource is False. }
    property Source: string read FSource write SetSource;
    property HasSource: Boolean read FHasSource write FHasSource;
    property PunctuationChars: string read FPunctuationChars;
    property DebugOutput: TStream read FDebugOutput write FDebugOutput;
  end;

  { Veneer kept from the first version of this unit: a TShlex set
    up the way split() sets it up. }
  TShlexLexer = class(TShlex)
  public
    constructor Create(const Input: string; APosix: Boolean = True;
      Comments: Boolean = False); reintroduce;
  end;

function ShlexSplit(const S: string; Comments: Boolean = False;
  Posix: Boolean = True): TStringArray;
function ShlexQuote(const S: string): string;
function ShlexJoin(const Parts: array of string): string;

{ Python repr() of a str (ASCII escapes; other characters kept). }
function ShlexRepr(const S: string): string;

implementation

{ ---- helpers ------------------------------------------------------- }

{ Python "a in b" for strings: substring test, '' is in everything. }
function InStr(const Needle, Hay: string): Boolean;
begin
  if Needle = '' then
    Result := True
  else
    Result := Pos(Needle, Hay) > 0;
end;

function Utf8SeqLen(B: Byte): Integer;
begin
  { the first byte tells the length of the character }
  if B < $80 then
    Result := 1
  else if (B and $E0) = $C0 then
    Result := 2
  else if (B and $F0) = $E0 then
    Result := 3
  else if (B and $F8) = $F0 then
    Result := 4
  else
    { not a valid first byte: take it alone }
    Result := 1;
end;

function Utf8CodePoint(const S: string; I, N: Integer): Integer;
var
  K: Integer;
begin
  { the bits of the first byte that belong to the code }
  case N of
    2: Result := Ord(S[I]) and $1F;
    3: Result := Ord(S[I]) and $0F;
    4: Result := Ord(S[I]) and $07;
  else
    Exit(Ord(S[I]));
  end;
  { six more bits from each following byte }
  for K := I + 1 to I + N - 1 do
    Result := (Result shl 6) or (Ord(S[K]) and $3F);
end;

function ShlexRepr(const S: string): string;
var
  Q: Char;
  I, N, CP: Integer;
  C: Char;
begin
  { repr takes double quotes only when that saves a backslash }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  I := 1;
  while I <= Length(S) do
  begin
    C := S[I];
    if Ord(C) < $80 then
    begin
      if C = Q then
        Result := Result + '\' + C
      else if C = '\' then
        Result := Result + '\\'
      else if C = #10 then
        Result := Result + '\n'
      else if C = #13 then
        Result := Result + '\r'
      else if C = #9 then
        Result := Result + '\t'
      else if (Ord(C) < 32) or (Ord(C) = 127) then
        Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
      else
        Result := Result + C;
      Inc(I);
      Continue;
    end;
    { A UTF-8 sequence: U+0080..U+00A0 and U+00AD are not printable
      and repr() escapes them; other code points are kept. }
    N := Utf8SeqLen(Ord(C));
    { the text ends inside a character }
    if I + N - 1 > Length(S) then
      N := Length(S) - I + 1;
    CP := Utf8CodePoint(S, I, N);
    if ((CP >= $80) and (CP <= $A0)) or (CP = $AD) then
      Result := Result + '\x' + LowerCase(IntToHex(CP, 2))
    else
      Result := Result + Copy(S, I, N);
    Inc(I, N);
  end;
  Result := Result + Q;
end;

{ ---- inputs -------------------------------------------------------- }

function TShlexInput.ReadLine: string;
var
  C: string;
begin
  Result := '';
  repeat
    { up to the line feed, or to the end of the text }
    C := Read1;
    Result := Result + C;
  until (C = '') or (C = #10);
end;

procedure TShlexInput.Close;
{ nothing to close for a string }
begin
end;

function TShlexInput.Describe: string;
begin
  { for the messages of the debug mode }
  Result := '<' + ClassName + '>';
end;

constructor TShlexStringInput.Create(const S: string);
begin
  inherited Create;
  FData := S;
  FPos := 1;
end;

function TShlexStringInput.Read1: string;
var
  N: Integer;
begin
  if FPos > Length(FData) then
    { the empty string stands for the end }
    Exit('');
  N := Utf8SeqLen(Ord(FData[FPos]));
  if FPos + N - 1 > Length(FData) then
    N := Length(FData) - FPos + 1;
  Result := Copy(FData, FPos, N);
  Inc(FPos, N);
end;

constructor TShlexStreamInput.Create(AStream: TStream; AOwnsStream,
  ATranslateNewlines: Boolean);
begin
  inherited Create;
  FStream := AStream;
  FOwnsStream := AOwnsStream;
  FTranslateNewlines := ATranslateNewlines;
  { -1: no byte is waiting }
  FPending := -1;
end;

destructor TShlexStreamInput.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TShlexStreamInput.ReadByte: Integer;
var
  B: Byte;
begin
  { a byte that was read too early }
  if FPending >= 0 then
  begin
    Result := FPending;
    FPending := -1;
    Exit;
  end;
  if (FStream = nil) or (FStream.Read(B, 1) <> 1) then
    Exit(-1);
  Result := B;
end;

function TShlexStreamInput.Read1: string;
var
  B, N, K, Nb: Integer;
begin
  B := ReadByte;
  if B < 0 then
    Exit('');
  { CR and CR LF count as one line feed, as in Python's text files }
  if FTranslateNewlines and (B = 13) then
  begin
    Nb := ReadByte;
    if (Nb >= 0) and (Nb <> 10) then
      { it was not part of the line end: keep it }
      FPending := Nb;
    Exit(#10);
  end;
  Result := Chr(B);
  N := Utf8SeqLen(B);
  for K := 2 to N do
  { the other bytes of the character }
  begin
    Nb := ReadByte;
    if Nb < 0 then
      Break;
    Result := Result + Chr(Nb);
  end;
end;

procedure TShlexStreamInput.Close;
begin
  if FOwnsStream then
    { only a stream of its own is freed }
    FreeAndNil(FStream)
  else
    FStream := nil;
end;

{ ---- shlex --------------------------------------------------------- }

constructor TShlex.Create(AInStream: TShlexInput; const AInFile: string;
  AHasInFile: Boolean; APosix: Boolean; const APunctuationChars: string);
var
  I: Integer;
  C, W: string;
begin
  inherited Create;
  if AInStream <> nil then
  begin
    FInStream := AInStream;
    FInFile := AInFile;
    FHasInFile := AHasInFile;
  end
  else
  begin
    { without an input read the standard input }
    FInStream := TShlexStreamInput.Create(THandleStream.Create(StdInputHandle));
    FInFile := '';
    FHasInFile := False;
  end;
  FPosix := APosix;
  if APosix then
  begin
    { the end is None in posix mode and '' otherwise }
    FEofIsNone := True;
    FEofValue := '';
  end
  else
  begin
    FEofIsNone := False;
    FEofValue := '';
  end;
  { the rules of the simple shell; a program can change them }
  FCommenters := '#';
  FWordChars := 'abcdfeghijklmnopqrstuvwxyz' +
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_';
  if FPosix then
    { letters with accents belong to words in posix mode }
    FWordChars := FWordChars +
      'ßàáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿ' +
      'ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞ';
  FWhitespace := ' '#9#13#10;
  FWhitespaceSplit := False;
  FQuotes := '''"';
  FEscape := '\';
  FEscapedQuotes := '"';
  { blank: between two words }
  FState := ' ';
  FStateIsNone := False;
  FPushback := nil;
  FLineNo := 1;
  FDebug := 0;
  FToken := '';
  FFileStack := nil;
  FHasSource := False;
  FSource := '';
  FPunctuationChars := APunctuationChars;
  FPushbackChars := nil;
  if FPunctuationChars <> '' then
  begin
    { these are common in file names and options }
    FWordChars := FWordChars + '~-./*?=';
    { remove any punctuation chars from wordchars }
    W := '';
    I := 1;
    while I <= Length(FWordChars) do
    begin
      C := Copy(FWordChars, I, Utf8SeqLen(Ord(FWordChars[I])));
      if Pos(C, FPunctuationChars) = 0 then
        W := W + C;
      Inc(I, Length(C));
    end;
    FWordChars := W;
  end;
end;

constructor TShlex.Create(const AInput: string; APosix: Boolean;
  const APunctuationChars: string);
begin
  Create(TShlexStringInput.Create(AInput), '', False, APosix,
    APunctuationChars);
end;

destructor TShlex.Destroy;
var
  I: Integer;
begin
  { the inputs that were pushed belong to the lexer as well }
  FreeAndNil(FInStream);
  for I := 0 to High(FFileStack) do
    FFileStack[I].InStream.Free;
  FFileStack := nil;
  inherited Destroy;
end;

procedure TShlex.DebugPrint(const S: string);
var
  Line: string;
begin
  { print() to a file object writes '\n'; to the console, the
    platform line ending. }
  if FDebugOutput <> nil then
  begin
    Line := S + #10;
    FDebugOutput.WriteBuffer(Line[1], Length(Line));
  end
  else
    WriteLn(S);
end;

function TShlex.IsEof(HasValue: Boolean; const Value: string): Boolean;
begin
  if FEofIsNone then
    Result := not HasValue
  else
    Result := HasValue and (Value = FEofValue);
end;

procedure TShlex.SetSource(const Value: string);
begin
  FSource := Value;
  FHasSource := True;
end;

{ the next GetToken gives this one back }
procedure TShlex.PushToken(const Tok: string);
begin
  if FDebug >= 1 then
    DebugPrint('shlex: pushing token ' + ShlexRepr(Tok));
  Insert(Tok, FPushback, 0);
end;

procedure TShlex.PushSource(NewStream: TShlexInput; const NewFile: string;
  HasNewFile: Boolean);
var
  E: TShlexSourceEntry;
begin
  { keep the current input and start with the new one }
  E.HasInFile := FHasInFile;
  E.InFile := FInFile;
  E.InStream := FInStream;
  E.LineNo := FLineNo;
  Insert(E, FFileStack, 0);
  FInFile := NewFile;
  FHasInFile := HasNewFile;
  FInStream := NewStream;
  FLineNo := 1;
  if FDebug <> 0 then
  begin
    if HasNewFile then
      DebugPrint('shlex: pushing to file ' + FInFile)
    else
      DebugPrint('shlex: pushing to stream ' + FInStream.Describe);
  end;
end;

procedure TShlex.PushSource(const NewText: string; const NewFile: string;
  HasNewFile: Boolean);
begin
  PushSource(TShlexStringInput.Create(NewText), NewFile, HasNewFile);
end;

procedure TShlex.PopSource;
var
  E: TShlexSourceEntry;
begin
  FInStream.Close;
  { before the input is freed, so that the error leaves the lexer usable }
  if Length(FFileStack) = 0 then
    raise EShlexIndexError.Create('pop from an empty deque');
  FreeAndNil(FInStream);
  E := FFileStack[0];
  { go on where the outer input was left }
  Delete(FFileStack, 0, 1);
  FInFile := E.InFile;
  FHasInFile := E.HasInFile;
  FInStream := E.InStream;
  FLineNo := E.LineNo;
  if FDebug <> 0 then
    DebugPrint(Format('shlex: popping to %s, line %d',
      [FInStream.Describe, FLineNo]));
  { a new word begins }
  FState := ' ';
  FStateIsNone := False;
end;

function TShlex.GetToken(out Tok: string): Boolean;
var
  Raw, Spec: string;
  HasRaw, HasSpec: Boolean;
  NewFile: string;
  NewStream: TShlexInput;
begin
  { a token that was given back comes first }
  if Length(FPushback) > 0 then
  begin
    Tok := FPushback[0];
    Delete(FPushback, 0, 1);
    if FDebug >= 1 then
      DebugPrint('shlex: popping token ' + ShlexRepr(Tok));
    Exit(True);
  end;
  { No pushback.  Get a token. }
  HasRaw := ReadToken(Raw);
  { Handle inclusions }
  if FHasSource then
    while HasRaw and (Raw = FSource) do
    begin
      { the next word is the name of the file }
      HasSpec := ReadToken(Spec);
      if SourceHook(HasSpec, Spec, NewFile, NewStream) then
        PushSource(NewStream, NewFile, True);
      { the first token of that file }
      HasRaw := GetToken(Raw);
    end;
  { Maybe we got EOF instead? }
  while IsEof(HasRaw, Raw) do
  begin
    { no outer input left: this is the real end }
    if Length(FFileStack) = 0 then
    begin
      Tok := FEofValue;
      Exit(not FEofIsNone);
    end;
    PopSource;
    HasRaw := GetToken(Raw);
  end;
  { Neither inclusion nor EOF }
  if FDebug >= 1 then
  begin
    if not IsEof(HasRaw, Raw) then
      DebugPrint('shlex: token=' + ShlexRepr(Raw))
    else
      DebugPrint('shlex: token=EOF');
  end;
  Tok := Raw;
  Result := HasRaw;
end;

function TShlex.ReadToken(out Tok: string): Boolean;
var
  Quoted: Boolean;
  EscapedState: string;
  NextChar: string;
  ResultTok: string;
  StateRepr: string;
begin
  { a quoted token may be empty and still count }
  Quoted := False;
  EscapedState := ' ';
  while True do
  begin
    if (FPunctuationChars <> '') and (Length(FPushbackChars) > 0) then
    begin
      { a character that was read too early }
      NextChar := FPushbackChars[High(FPushbackChars)];
      SetLength(FPushbackChars, Length(FPushbackChars) - 1);
    end
    else
      NextChar := FInStream.Read1;
    { only for messages about errors }
    if NextChar = #10 then
      Inc(FLineNo);
    if FDebug >= 3 then
    begin
      if FStateIsNone then
        StateRepr := 'None'
      else
        StateRepr := ShlexRepr(FState);
      DebugPrint(Format('shlex: in state %s I see character: %s',
        [StateRepr, ShlexRepr(NextChar)]));
    end;
    if FStateIsNone then
    begin
      FToken := '';  { past end of file }
      Break;
    end
    { between two words }
    else if FState = ' ' then
    begin
      if NextChar = '' then
      begin
        FStateIsNone := True;  { end of file }
        Break;
      end
      else if InStr(NextChar, FWhitespace) then
      begin
        if FDebug >= 2 then
          DebugPrint('shlex: I see whitespace in whitespace state');
        { the word is complete }
        if (FToken <> '') or (FPosix and Quoted) then
          Break  { emit current token }
        else
          Continue;
      end
      else if InStr(NextChar, FCommenters) then
      begin
        { a comment goes to the end of the line }
        FInStream.ReadLine;
        Inc(FLineNo);
      end
      else if FPosix and InStr(NextChar, FEscape) then
      begin
        { a backslash: come back to the word after it }
        EscapedState := 'a';
        FState := NextChar;
      end
      { a word begins }
      else if InStr(NextChar, FWordChars) then
      begin
        FToken := NextChar;
        FState := 'a';
      end
      { a row of punctuation begins }
      else if InStr(NextChar, FPunctuationChars) then
      begin
        FToken := NextChar;
        FState := 'c';
      end
      { a quoted part begins; the quote is kept in the old mode only }
      else if InStr(NextChar, FQuotes) then
      begin
        if not FPosix then
          FToken := NextChar;
        FState := NextChar;
      end
      { anything that is no blank is part of a word }
      else if FWhitespaceSplit then
      begin
        FToken := NextChar;
        FState := 'a';
      end
      else
      begin
        FToken := NextChar;
        if (FToken <> '') or (FPosix and Quoted) then
          Break  { emit current token }
        else
          Continue;
      end;
    end
    { inside quotes; the state is the quote itself }
    else if InStr(FState, FQuotes) then
    begin
      Quoted := True;
      if NextChar = '' then
      begin
        if FDebug >= 2 then
          DebugPrint('shlex: I see EOF in quotes state');
        raise EShlexError.Create('No closing quotation');
      end;
      if NextChar = FState then
      { the end of the quoted part }
      begin
        if not FPosix then
        { the old mode ends the token here }
        begin
          FToken := FToken + NextChar;
          FState := ' ';
          Break;
        end
        else
          { the word may go on behind the quote }
          FState := 'a';
      end
      { the backslash works only inside certain quotes }
      else if FPosix and InStr(NextChar, FEscape) and
        InStr(FState, FEscapedQuotes) then
      begin
        EscapedState := FState;
        FState := NextChar;
      end
      else
        FToken := FToken + NextChar;
    end
    { behind a backslash }
    else if InStr(FState, FEscape) then
    begin
      if NextChar = '' then
      begin
        if FDebug >= 2 then
          DebugPrint('shlex: I see EOF in escape state');
        raise EShlexError.Create('No escaped character');
      end;
      { In posix shells, only the quote itself or the escape
        character may be escaped within quotes. }
      if InStr(EscapedState, FQuotes) and (NextChar <> FState) and
        (NextChar <> EscapedState) then
        FToken := FToken + FState;
      FToken := FToken + NextChar;
      FState := EscapedState;
    end
    { inside a word or a row of punctuation }
    else if (FState = 'a') or (FState = 'c') then
    begin
      if NextChar = '' then
      begin
        FStateIsNone := True;  { end of file }
        Break;
      end
      else if InStr(NextChar, FWhitespace) then
      begin
        if FDebug >= 2 then
          DebugPrint('shlex: I see whitespace in word state');
        FState := ' ';
        if (FToken <> '') or (FPosix and Quoted) then
          Break  { emit current token }
        else
          Continue;
      end
      { a comment also ends a word }
      else if InStr(NextChar, FCommenters) then
      begin
        FInStream.ReadLine;
        Inc(FLineNo);
        if FPosix then
        begin
          FState := ' ';
          if (FToken <> '') or (FPosix and Quoted) then
            Break  { emit current token }
          else
            Continue;
        end;
      end
      else if FState = 'c' then
      begin
        { the row goes on }
        if InStr(NextChar, FPunctuationChars) then
          FToken := FToken + NextChar
        else
        begin
          if not InStr(NextChar, FWhitespace) then
          begin
            { this character belongs to the next token }
            SetLength(FPushbackChars, Length(FPushbackChars) + 1);
            FPushbackChars[High(FPushbackChars)] := NextChar;
          end;
          FState := ' ';
          Break;
        end;
      end
      { quotes may begin in the middle of a word }
      else if FPosix and InStr(NextChar, FQuotes) then
        FState := NextChar
      else if FPosix and InStr(NextChar, FEscape) then
      begin
        EscapedState := 'a';
        FState := NextChar;
      end
      else if InStr(NextChar, FWordChars) or InStr(NextChar, FQuotes) or
        (FWhitespaceSplit and not InStr(NextChar, FPunctuationChars)) then
        FToken := FToken + NextChar
      else
      begin
        { a character that ends the word: keep it for the next one }
        if FPunctuationChars <> '' then
        begin
          SetLength(FPushbackChars, Length(FPushbackChars) + 1);
          FPushbackChars[High(FPushbackChars)] := NextChar;
        end
        else
          Insert(NextChar, FPushback, 0);
        if FDebug >= 2 then
          DebugPrint('shlex: I see punctuation in word state');
        FState := ' ';
        if (FToken <> '') or (FPosix and Quoted) then
          Break  { emit current token }
        else
          Continue;
      end;
    end;
  end;
  ResultTok := FToken;
  { the next call starts with an empty word }
  FToken := '';
  Result := True;
  { nothing found: this is the end }
  if FPosix and not Quoted and (ResultTok = '') then
    Result := False;
  if FDebug > 1 then
  begin
    if Result and (ResultTok <> '') then
      DebugPrint('shlex: raw token=' + ShlexRepr(ResultTok))
    else
      DebugPrint('shlex: raw token=EOF');
  end;
  Tok := ResultTok;
end;

{ posixpath.dirname / join for the default sourcehook. }
function PosixDirName(const P: string): string;
var
  I: Integer;
begin
  I := Length(P);
  while (I > 0) and (P[I] <> '/') do
    Dec(I);
  Result := Copy(P, 1, I);
  { as Python's dirname does }
  { strip trailing slashes unless it is all slashes }
  if (Result <> '') and (Result <> StringOfChar('/', Length(Result))) then
    while (Result <> '') and (Result[Length(Result)] = '/') do
      SetLength(Result, Length(Result) - 1);
end;

function PosixJoin(const A, B: string): string;
begin
  { an absolute path replaces the first one }
  if (B <> '') and (B[1] = '/') then
    Result := B
  else if (A = '') or (A[Length(A)] = '/') then
    Result := A + B
  else
    Result := A + '/' + B;
end;

function TShlex.SourceHook(HasNewFile: Boolean; const NewFile: string;
  out ResultFile: string; out ResultStream: TShlexInput): Boolean;
var
  F: string;
begin
  { as Python's error when the word is missing }
  if not HasNewFile then
    raise EShlexTypeError.Create('''NoneType'' object is not subscriptable');
  if NewFile = '' then
    raise EShlexIndexError.Create('string index out of range');
  F := NewFile;
  { take off the quotes }
  if F[1] = '"' then
    F := Copy(F, 2, Length(F) - 2);
  { This implements cpp-like semantics for relative-path inclusion. }
  if FHasInFile and not ((F <> '') and (F[1] = '/')) then
    F := PosixJoin(PosixDirName(FInFile), F);
  ResultFile := F;
  ResultStream := OpenSourceFile(F);
  Result := True;
end;

function TShlex.OpenSourceFile(const FileName: string): TShlexInput;
begin
  Result := TShlexStreamInput.Create(
    TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone), True, True);
end;

function TShlex.ErrorLeader: string;
begin
  if FHasInFile then
    { the form that many editors can read }
    Result := ErrorLeader(FInFile, FLineNo)
  else
    Result := Format('"None", line %d: ', [FLineNo]);
end;

function TShlex.ErrorLeader(const AInFile: string; ALineNo: Integer): string;
begin
  Result := Format('"%s", line %d: ', [AInFile, ALineNo]);
end;

function TShlex.NextToken(out Tok: string): Boolean;
var
  Has: Boolean;
begin
  Has := GetToken(Tok);
  { False at the end }
  Result := not IsEof(Has, Tok);
end;

constructor TShlexLexer.Create(const Input: string; APosix: Boolean;
  Comments: Boolean);
begin
  inherited Create(Input, APosix);
  { only blanks separate the words }
  WhitespaceSplit := True;
  if not Comments then
    Commenters := '';
end;

{ ---- module functions ---------------------------------------------- }

function ShlexSplit(const S: string; Comments, Posix: Boolean): TStringArray;
var
  Lex: TShlex;
  Tok: string;
begin
  Result := nil;
  Lex := TShlex.Create(S, Posix);
  try
    { split like a shell }
    Lex.WhitespaceSplit := True;
    if not Comments then
      Lex.Commenters := '';
    while Lex.NextToken(Tok) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Tok;
    end;
  finally
    Lex.Free;
  end;
end;

{ _find_unsafe = re.compile(r'[^\w@%+=:,./-]', re.ASCII).search }
function ShlexQuote(const S: string): string;
var
  I: Integer;
  C: Char;
  Unsafe: Boolean;
begin
  if S = '' then
    { an empty argument needs its quotes }
    Exit('''''');
  Unsafe := False;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    { characters without a meaning for the shell }
    if not ((C in ['A'..'Z', 'a'..'z', '0'..'9', '_']) or
            (C in ['@', '%', '+', '=', ':', ',', '.', '/', '-'])) then
    begin
      Unsafe := True;
      Break;
    end;
  end;
  { nothing to protect }
  if not Unsafe then
    Exit(S);
  { use single quotes, and put single quotes into double quotes }
  Result := '''' + StringReplace(S, '''', '''"''"''', [rfReplaceAll]) + '''';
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
    { so that ShlexSplit gives the parts back }
    Result := Result + ShlexQuote(Parts[I]);
  end;
end;

end.
