unit Code;

{ Code - Pascal port of Python's code module (subset).

  Ported from CPython 3.12 Lib/code.py and Lib/codeop.py
  documented behaviour: compile_command with CPython's
  incompleteness detection (unclosed brackets,
  unterminated triple-quoted strings, trailing line
  continuation, compound statements awaiting a suite),
  CommandCompiler, and InteractiveInterpreter /
  InteractiveConsole driving an injected evaluator
  (TCodeRunner) with CPython transcript shape: prompts,
  continuation buffering in push(), and traceback /
  syntax-error rendering to the output stream.

  Documented adaptations:
  - There is no Python execution engine in this port:
    compiled code is the Ast TJsonValue tree, and
    evaluation is delegated to the injected runner.
    Runner exceptions are rendered CPython-style;
    ECodeRuntimeError carries the display type name
    and (optional) line number for the frame line.
  - CompileCommand returns JsonNull for incomplete
    input (CPython returns None) and the parsed tree
    otherwise; Filename is accepted for signature
    parity (Ast errors carry no filename).
  - Symbol 'single' compiles like 'exec' (interactive
    echo behaviour belongs to the runner).
  - interact() reads lines from an injected TStream;
    EOF writes a trailing newline like CPython, and
    KeyboardInterrupt handling is not reproduced. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, Ast;

type
  ECodeValueError = class(Exception);

  ECodeRuntimeError = class(Exception)
  public
    DisplayType: string;
    LineNo: Integer;
    constructor Create(const AType,
      AMsg: string; ALine: Integer = 1);
  end;

  TCodeRunner = procedure(const Code: TJsonValue;
    const Mode: string) of object;

function CompileCommand(const Source: string;
  const Filename: string = '<input>';
  const Symbol: string = 'exec'): TJsonValue;

type
  TCommandCompiler = class
  public
    Flags: Integer;
    constructor Create;
    function Compile(const Source: string;
      const Filename: string = '<input>';
      const Symbol: string = 'exec'): TJsonValue;
  end;

  TInteractiveInterpreter = class
  protected
    FBuffer: string;
    FRunner: TCodeRunner;
    FOutput: TStream;
    FFilename: string;
    procedure WriteOut(const S: string);
    procedure ShowSyntaxError(E: ESyntaxError;
      const Source: string);
    procedure ShowRuntimeError(E: Exception;
      const Filename: string);
    function SourceLineAt(const Source: string;
      LineNo: Integer): string;
  public
    constructor Create(ARunner: TCodeRunner;
      AOutput: TStream;
      const AFilename: string = '<console>');
    function RunSource(const Source: string;
      const Filename: string = '<console>';
      const Symbol: string = 'single'): Boolean;
    function Push(const Line: string): Boolean;
    procedure ResetBuffer;
    property Buffer: string read FBuffer;
    property Filename: string
      read FFilename write FFilename;
  end;

  TInteractiveConsole = class(TInteractiveInterpreter)
  private
    FInput: TStream;
    FBanner: string;
    FPrompt1: string;
    FPrompt2: string;
    function ReadLineRaw(out Line: string): Boolean;
  public
    constructor Create(ARunner: TCodeRunner;
      AOutput: TStream; AInput: TStream;
      const AFilename: string = '<console>');
    procedure Interact;
    property Banner: string
      read FBanner write FBanner;
    property Prompt1: string
      read FPrompt1 write FPrompt1;
    property Prompt2: string
      read FPrompt2 write FPrompt2;
  end;

implementation

constructor ECodeRuntimeError.Create(const AType,
  AMsg: string; ALine: Integer);
begin
  inherited Create(AMsg);
  DisplayType := AType;
  LineNo := ALine;
end;

function EndsWithContinuation(const Source: string): Boolean;
var
  I, Count: Integer;
begin
  I := Length(Source);
  while (I >= 1) and
    ((Source[I] = #10) or (Source[I] = #13) or
    (Source[I] = ' ') or (Source[I] = #9)) do
    Dec(I);
  Count := 0;
  while (I >= 1) and (Source[I] = '\') do
  begin
    Inc(Count);
    Dec(I);
  end;
  Result := (Count mod 2) = 1;
end;

function RemainderIsWhitespace(const Source: string;
  E: ESyntaxError;
  out Lines: TStringArray): Boolean;
var
  I, LineStart, Pos: Integer;
  Cur: string;
begin
  Lines := nil;
  Cur := '';
  I := 1;
  while I <= Length(Source) do
  begin
    if Source[I] = #10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Cur;
      Cur := '';
      Inc(I);
    end
    else if Source[I] = #13 then
      Inc(I)
    else
    begin
      Cur := Cur + Source[I];
      Inc(I);
    end;
  end;
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := Cur;
  Result := False;
  if (E.Lineno < 1) or (E.Lineno > Length(Lines)) then
    Exit;
  { remainder from error offset (1-based) to end must be
    whitespace only }
  LineStart := E.Offset - 1;
  if LineStart < 0 then
    LineStart := 0;
  if LineStart > Length(Lines[E.Lineno - 1]) then
    LineStart := Length(Lines[E.Lineno - 1]);
  for I := LineStart + 1 to
    Length(Lines[E.Lineno - 1]) do
    if not (Lines[E.Lineno - 1][I] in [' ', #9]) then
      Exit;
  for I := E.Lineno to High(Lines) do
  begin
    Pos := 1;
    while Pos <= Length(Lines[I]) do
    begin
      if not (Lines[I][Pos] in [' ', #9]) then
        Exit;
      Inc(Pos);
    end;
  end;
  Result := True;
end;

function IsIncompleteError(E: ESyntaxError;
  const Source: string): Boolean;
var
  Lines: TStringArray;
begin
  Result := False;
  if Pos('was never closed', E.Msg) > 0 then
    Exit(True);
  if Pos('unterminated triple-quoted string literal',
    E.Msg) > 0 then
    Exit(True);
  if Pos('expected an indented block', E.Msg) > 0 then
    Exit(RemainderIsWhitespace(Source, E, Lines));
end;

function SourceEndsInSuite(const Source: string): Boolean;
{ True when the last code line of Source is indented more
  than zero outside any triple-quoted string (CPython's
  PyCF_DONT_IMPLY_DEDENT behaviour for 'single' mode:
  a suite stays open until a blank line) }
var
  I, LineIndent: Integer;
  InTriple: Char;
  Trimmed: string;
  LineStartedInTriple: Boolean;
  LineHasCode: Boolean;
  LastCodeIndent: Integer;
  AtLineStart: Boolean;
begin
  Result := False;
  { a trailing blank line closes any open suite }
  Trimmed := Source;
  if (Length(Trimmed) > 0) and
    (Trimmed[Length(Trimmed)] = #10) then
    Delete(Trimmed, Length(Trimmed), 1);
  if (Length(Trimmed) > 0) and
    (Trimmed[Length(Trimmed)] = #10) then
    Exit(False);
  if (Length(Trimmed) > 0) and
    (Trimmed[Length(Trimmed)] = #13) then
    Exit(False);
  LastCodeIndent := 0;
  InTriple := #0;
  AtLineStart := True;
  LineIndent := 0;
  LineHasCode := False;
  LineStartedInTriple := False;
  I := 1;
  while I <= Length(Source) do
  begin
    if AtLineStart then
    begin
      LineStartedInTriple := InTriple <> #0;
      LineIndent := 0;
      LineHasCode := False;
      while (I <= Length(Source)) and
        (Source[I] = ' ') do
      begin
        Inc(LineIndent);
        Inc(I);
      end;
      while (I <= Length(Source)) and (Source[I] = #9) do
      begin
        LineIndent := LineIndent + 8;
        Inc(I);
      end;
      AtLineStart := False;
      Continue;
    end;
    if Source[I] = #10 then
    begin
      if LineHasCode and (not LineStartedInTriple) then
        LastCodeIndent := LineIndent;
      AtLineStart := True;
      Inc(I);
      Continue;
    end;
    if InTriple <> #0 then
    begin
      if Source[I] = '\' then
      begin
        Inc(I, 2);
        Continue;
      end;
      if (Source[I] = InTriple) and
        (I + 2 <= Length(Source)) and
        (Source[I + 1] = InTriple) and
        (Source[I + 2] = InTriple) then
      begin
        InTriple := #0;
        Inc(I, 3);
        Continue;
      end;
      Inc(I);
      Continue;
    end;
    if (Source[I] = '''') or (Source[I] = '"') then
    begin
      LineHasCode := True;
      if (I + 2 <= Length(Source)) and
        (Source[I + 1] = Source[I]) and
        (Source[I + 2] = Source[I]) then
      begin
        InTriple := Source[I];
        Inc(I, 3);
      end
      else
      begin
        Inc(I);
        while (I <= Length(Source)) and
          (Source[I] <> Source[I - 1]) and
          (Source[I] <> #10) do
        begin
          if Source[I] = '\' then
            Inc(I);
          Inc(I);
        end;
        Inc(I);
      end;
      Continue;
    end;
    if Source[I] = '#' then
    begin
      while (I <= Length(Source)) and
        (Source[I] <> #10) do
        Inc(I);
      Continue;
    end;
    if (Source[I] <> ' ') and (Source[I] <> #9) then
      LineHasCode := True;
    Inc(I);
  end;
  if LineHasCode and (not LineStartedInTriple) then
    LastCodeIndent := LineIndent;
  Result := LastCodeIndent > 0;
end;

function CompileCommand(const Source: string;
  const Filename: string;
  const Symbol: string): TJsonValue;
begin
  if (Symbol <> 'exec') and (Symbol <> 'eval') and
    (Symbol <> 'single') then
    raise ECodeValueError.Create(
      'compile() mode must be ''exec'', ''eval'' or ''single''');
  if EndsWithContinuation(Source) then
    Exit(JsonNull);
  try
    if Symbol = 'eval' then
      Result := AstParse(Source, 'eval')
    else
      Result := AstParse(Source, 'exec');
    if (Symbol = 'single') and
      SourceEndsInSuite(Source) then
      Exit(JsonNull);
  except
    on E: ESyntaxError do
    begin
      if IsIncompleteError(E, Source) then
        Exit(JsonNull);
      raise;
    end;
  end;
end;

constructor TCommandCompiler.Create;
begin
  inherited Create;
  Flags := 0;
end;

function TCommandCompiler.Compile(const Source: string;
  const Filename: string;
  const Symbol: string): TJsonValue;
begin
  Result := CompileCommand(Source, Filename, Symbol);
end;

constructor TInteractiveInterpreter.Create(
  ARunner: TCodeRunner; AOutput: TStream;
  const AFilename: string);
begin
  inherited Create;
  FRunner := ARunner;
  FOutput := AOutput;
  FFilename := AFilename;
  FBuffer := '';
end;

procedure TInteractiveInterpreter.WriteOut(const S: string);
begin
  if FOutput <> nil then
    FOutput.Write(S[1], Length(S));
end;

function TInteractiveInterpreter.SourceLineAt(
  const Source: string; LineNo: Integer): string;
var
  I, CurLine: Integer;
  Cur: string;
begin
  Result := '';
  Cur := '';
  CurLine := 1;
  I := 1;
  while I <= Length(Source) do
  begin
    if Source[I] = #10 then
    begin
      if CurLine = LineNo then
        Exit(Cur);
      Inc(CurLine);
      Cur := '';
      Inc(I);
    end
    else if Source[I] = #13 then
      Inc(I)
    else
    begin
      Cur := Cur + Source[I];
      Inc(I);
    end;
  end;
  if CurLine = LineNo then
    Result := Cur;
end;

procedure TInteractiveInterpreter.ShowSyntaxError(
  E: ESyntaxError; const Source: string);
var
  LineText, CaretPad, Carets: string;
  I, Count: Integer;
begin
  LineText := SourceLineAt(Source, E.Lineno);
  WriteOut(Format('  File "%s", line %d' + #10,
    [FFilename, E.Lineno]));
  WriteOut('    ' + LineText + #10);
  CaretPad := '';
  for I := 1 to E.Offset - 1 do
    CaretPad := CaretPad + ' ';
  Count := E.EndOffset - E.Offset;
  if Count < 1 then
    Count := 1;
  Carets := '';
  for I := 1 to Count do
    Carets := Carets + '^';
  WriteOut('    ' + CaretPad + Carets + #10);
  WriteOut('SyntaxError: ' + E.Msg + #10);
end;

procedure TInteractiveInterpreter.ShowRuntimeError(
  E: Exception; const Filename: string);
var
  TypeName: string;
  LineNo: Integer;
begin
  TypeName := '';
  LineNo := 1;
  if E is ECodeRuntimeError then
  begin
    TypeName := ECodeRuntimeError(E).DisplayType;
    LineNo := ECodeRuntimeError(E).LineNo;
    if LineNo < 1 then
      LineNo := 1;
  end;
  if TypeName = '' then
  begin
    TypeName := E.ClassName;
    if (Length(TypeName) > 1) and
      (TypeName[1] = 'E') and
      (TypeName[2] >= 'A') and (TypeName[2] <= 'Z') then
      Delete(TypeName, 1, 1);
  end;
  WriteOut('Traceback (most recent call last):' + #10);
  WriteOut(Format('  File "%s", line %d, in <module>' + #10,
    [Filename, LineNo]));
  if E.Message <> '' then
    WriteOut(TypeName + ': ' + E.Message + #10)
  else
    WriteOut(TypeName + #10);
end;

function TInteractiveInterpreter.RunSource(
  const Source: string;
  const Filename: string;
  const Symbol: string): Boolean;
var
  Code: TJsonValue;
begin
  Result := False;
  try
    Code := CompileCommand(Source, Filename, Symbol);
  except
    on E: ESyntaxError do
    begin
      ShowSyntaxError(E, Source);
      Exit(False);
    end;
  end;
  if Code.Kind = jkNull then
    Exit(True);
  try
    if Assigned(TMethod(FRunner).Code) then
      FRunner(Code, Symbol);
  except
    on E: Exception do
      ShowRuntimeError(E, Filename);
  end;
end;

function TInteractiveInterpreter.Push(
  const Line: string): Boolean;
begin
  FBuffer := FBuffer + Line + #10;
  Result := RunSource(FBuffer, FFilename, 'single');
  if not Result then
    FBuffer := '';
end;

procedure TInteractiveInterpreter.ResetBuffer;
begin
  FBuffer := '';
end;

constructor TInteractiveConsole.Create(
  ARunner: TCodeRunner; AOutput: TStream;
  AInput: TStream;
  const AFilename: string);
begin
  inherited Create(ARunner, AOutput, AFilename);
  FInput := AInput;
  FBanner := '';
  FPrompt1 := '>>> ';
  FPrompt2 := '... ';
end;

function TInteractiveConsole.ReadLineRaw(
  out Line: string): Boolean;
var
  Ch: Char;
  Got: Integer;
begin
  Line := '';
  Result := False;
  if FInput = nil then
    Exit;
  while True do
  begin
    Got := FInput.Read(Ch, 1);
    if Got = 0 then
    begin
      Result := Line <> '';
      Exit;
    end;
    if Ch = #10 then
    begin
      Result := True;
      Exit;
    end;
    if Ch <> #13 then
      Line := Line + Ch;
  end;
end;

procedure TInteractiveConsole.Interact;
var
  Line: string;
  More: Boolean;
begin
  if FBanner <> '' then
    WriteOut(FBanner);
  while True do
  begin
    WriteOut(FPrompt1);
    if not ReadLineRaw(Line) then
    begin
      WriteOut(#10 + 'now exiting InteractiveConsole...' + #10);
      Break;
    end;
    More := Push(Line);
    while More do
    begin
      WriteOut(FPrompt2);
      if not ReadLineRaw(Line) then
      begin
        WriteOut(#10 + 'now exiting InteractiveConsole...' + #10);
        More := False;
        Break;
      end;
      More := Push(Line);
    end;
  end;
end;

end.
