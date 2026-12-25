program test_Tokenize;

{ Console test runner for Tokenize. The steps of tokenize_goldens.inc
  have the answers of real CPython 3.12 (src/tokenize_goldens.py): the
  tokens of tokenize.generate_tokens and the error that ends them,
  untokenize in both modes, detect_encoding, tokenize over bytes,
  exact_type, repr of TokenInfo and the token module. Those of
  tokenize_main_goldens.inc (src/tokenize_main_goldens.py) are of
  tokenize.open and the command line. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, PyErrors, Json, StringX, TestKit, ServerKit, Ast,
  ArgParse, Codecs, PyIO, Tempfile, Tokenize;

{$I tokenize_goldens.inc}
{$I tokenize_main_goldens.inc}

{ a field of the answer: control characters, '\' and '|' as \xNN }
function Esc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if (S[I] < ' ') or (S[I] = '\') or (S[I] = '|') then
      Result := Result + '\x' + IntToHex(Ord(S[I]), 2)
    else
      Result := Result + S[I];
end;

function Run(const Lines: TStringArray): string;
var
  T: TTokenizer;
  Info: TTokenInfo;
  Parts: TStringArray;

  procedure Add(const S: string);
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := S;
  end;

begin
  Parts := nil;
  T := TTokenizer.Create(Lines);
  try
    try
      while T.Next(Info) do
        Add(Format('%s|%s|%d,%d|%d,%d|%s', [TokName(Info.TokType),
          Esc(Info.Str), Info.StartRow, Info.StartCol, Info.EndRow,
          Info.EndCol, Esc(Info.Line)]));
    except
      on E: ETokenError do
        Add(Format('TokenError|%s|%d,%d', [Esc(E.Msg), E.Lineno, E.Offset]));
      on E: ESyntaxError do
        Add(Format('%s|%s|%d,%d|%s', [Copy(E.ClassName, 2, MaxInt),
          Esc(E.Msg), E.Lineno, E.Offset, Esc(E.SourceText)]));
    end;
  finally
    T.Free;
  end;
  Result := string.Join(#10, Parts);
end;

function TokLine(const Info: TTokenInfo): string;
begin
  Result := Format('%s|%s|%d,%d|%d,%d|%s', [TokName(Info.TokType),
    Esc(Info.Str), Info.StartRow, Info.StartCol, Info.EndRow, Info.EndCol,
    Esc(Info.Line)]);
end;

{ tokenize.tokenize over lines of bytes }
function RunBytes(const FileName: string;
  const Lines: array of RawByteString): string;
var
  T: TBytesTokenizer;
  Info: TTokenInfo;
  Parts: TStringArray;

  procedure Add(const S: string);
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := S;
  end;

begin
  Parts := nil;
  T := TBytesTokenizer.Create(Lines, FileName);
  try
    try
      while T.Next(Info) do
        Add(TokLine(Info));
    except
      on E: ETokenError do
        Add(Format('TokenError|%s|%d,%d', [Esc(E.Msg), E.Lineno, E.Offset]));
      on E: EIndentationError do
        Add(Format('%s|%s|%d,%d|%s', [Copy(E.ClassName, 2, MaxInt),
          Esc(E.Msg), E.Lineno, E.Offset, Esc(E.SourceText)]));
      on E: ETabError do
        Add(Format('%s|%s|%d,%d|%s', [Copy(E.ClassName, 2, MaxInt),
          Esc(E.Msg), E.Lineno, E.Offset, Esc(E.SourceText)]));
      on E: ESyntaxError do
        Add(Format('SyntaxError|%s', [Esc(E.Msg)]));
    end;
  finally
    T.Free;
  end;
  Result := string.Join(#10, Parts);
end;

{ the lines of bytes, each keeping its newline }
function BytesLinesOf(const S: RawByteString): TRawByteStringArray;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := SourceLinesOf(S);
  Result := nil;
  SetLength(Result, Length(Lines));
  for I := 0 to High(Lines) do
    Result[I] := Lines[I];
end;

function ArgsFrom(const A: TStringArray; First: Integer):
  TRawByteStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := First to High(A) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

function UntokRepr(const Toks: TTokenInfoArray; Compat: Boolean): string;
var
  Enc: string;
  R: RawByteString;
begin
  R := Untokenize(Toks, Compat, Enc);
  if Enc <> '' then
    Result := PythonReprBytes(R)
  else
    Result := PythonReprStr(R);
end;

function TokensFromJson(const Spec: string; out Compat: Boolean):
  TTokenInfoArray;
var
  V, T: TJsonValue;
  I: Integer;
begin
  V := JsonParse(Spec);
  Result := nil;
  Compat := False;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
  begin
    T := V.Items[I];
    if Length(T.Items) = 2 then
    begin
      if I = 0 then
        Compat := True;
      Result[I] := MakeTokenInfo(T.Items[0].IntValue, T.Items[1].StringValue,
        0, 0, 0, 0, '');
    end
    else
      Result[I] := MakeTokenInfo(T.Items[0].IntValue, T.Items[1].StringValue,
        T.Items[2].Items[0].IntValue, T.Items[2].Items[1].IntValue,
        T.Items[3].Items[0].IntValue, T.Items[3].Items[1].IntValue,
        T.Items[4].StringValue);
  end;
end;

function PyBool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Lines: TStringArray;
  Toks: TTokenInfoArray;
  Consumed: TRawByteStringArray;
  I, N: Integer;
  Compat: Boolean;
  Enc: string;
begin
  if Verb = 'tokens' then
    Exit(Run(SourceLinesOf(KitArg(A, 0))));
  if Verb = 'untok' then
  begin
    Toks := GenerateTokens(SourceLinesOf(KitArg(A, 0)));
    Exit(UntokRepr(Toks, False) + #10 + UntokRepr(Toks, True));
  end;
  if Verb = 'untokb' then
  begin
    Toks := TokenizeBytes(BytesLinesOf(KitArg(A, 0)));
    Exit(UntokRepr(Toks, False) + #10 + UntokRepr(Toks, True));
  end;
  if Verb = 'untokx' then
  begin
    Toks := TokensFromJson(A[0], Compat);
    Exit(UntokRepr(Toks, Compat));
  end;
  if Verb = 'detect' then
  begin
    Enc := DetectEncoding(ArgsFrom(A, 1), Consumed, KitArg(A, 0));
    Lines := nil;
    for I := 0 to High(Consumed) do
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := PythonReprBytes(Consumed[I]);
    end;
    Exit(Enc + ' [' + string.Join(', ', Lines) + ']');
  end;
  if Verb = 'tokb' then
    Exit(RunBytes(KitArg(A, 0), ArgsFrom(A, 1)));
  if (Verb = 'exact') or (Verb = 'repr') then
  begin
    Toks := GenerateTokens(SourceLinesOf(KitArg(A, 0)));
    Lines := nil;
    SetLength(Lines, Length(Toks));
    for I := 0 to High(Toks) do
      if Verb = 'exact' then
        Lines[I] := TokName(TokenExactType(Toks[I]))
      else
        Lines[I] := TokenInfoRepr(Toks[I]);
    if Verb = 'exact' then
      Exit(string.Join(' ', Lines));
    Exit(string.Join(#10, Lines));
  end;
  if Verb = 'tokname' then
  begin
    N := StrToInt(A[0]);
    Exit(Format('%s %s %s %s', [TokName(N), PyBool(IsTerminal(N)),
      PyBool(IsNonTerminal(N)), PyBool(IsEof(N))]));
  end;
  if Verb = 'lines' then
  begin
    Lines := nil;
    SetLength(Lines, Length(A));
    for I := 0 to High(A) do
      Lines[I] := A[I];
    Exit(Run(Lines));
  end;
  Result := '';
end;

{ GenerateTokens, and lines from a readline method }
type
  TFeed = class
    N: Integer;
    function ReadLine(out Line: string): Boolean;
  end;

function TFeed.ReadLine(out Line: string): Boolean;
begin
  Inc(N);
  Result := N <= 2;
  if N = 1 then
    Line := 'def f():' + #10
  else
    Line := '    pass';
end;

procedure TestApi;
var
  Toks: TTokenInfoArray;
  F: TFeed;
  T: TTokenizer;
  Info: TTokenInfo;
  Names: string;
begin
  Toks := GenerateTokens(SourceLinesOf('x = 1' + #10));
  CheckInt(5, Length(Toks), 'GenerateTokens count');
  CheckStr('NUMBER', TokName(Toks[2].TokType), 'GenerateTokens NUMBER');
  CheckStr('1', Toks[2].Str, 'GenerateTokens string');
  CheckInt(2, Length(SourceLinesOf('a' + #10 + 'b')), 'SourceLinesOf');
  F := TFeed.Create;
  T := TTokenizer.Create(@F.ReadLine);
  try
    Names := '';
    while T.Next(Info) do
      Names := Names + TokName(Info.TokType) + ' ';
    CheckStr('NAME NAME OP OP OP NEWLINE INDENT NAME NEWLINE DEDENT ' +
      'ENDMARKER ', Names, 'readline method');
    Check(not T.Next(Info), 'Next after ENDMARKER');
  finally
    T.Free;
    F.Free;
  end;
end;

function OpenCase: TJsonValue;
var
  F: TTextIOWrapper;
begin
  F := nil;
  try
    try
      F := Tokenize.TokenizeOpen('x.py');
      Result := Json.JsonArray([Json.JsonString(F.Encoding),
        Json.JsonString(F.Mode), Json.JsonString(F.Read)]);
    except
      on E: ESyntaxError do
        Result := Json.JsonArray([Json.JsonString('SyntaxError'),
          Json.JsonString(E.Msg)]);
      on E: ECodecsUnicodeDecodeError do
        Result := Json.JsonArray([Json.JsonString('UnicodeDecodeError'),
          Json.JsonString(E.Message)]);
    end;
  finally
    F.Free;
  end;
end;

function MainCase(const Args: TStringArray; const Data: string): TJsonValue;
var
  Text, ErrorText: string;
  Code: Integer;
begin
  ErrorText := '';
  Code := 0;
  try
    Text := Tokenize.TokenizeOutput(Args, Data, ErrorText, Code);
  except
    on E: EArgParseHelp do
      Text := E.Message;
    on E: EArgumentError do
    begin
      Text := '';
      ErrorText := E.StderrText;
      Code := 2;
    end;
  end;
  Result := Json.JsonArray([Json.JsonInt(Code), Json.JsonString(Text),
    Json.JsonString(ErrorText)]);
end;

procedure TestMain;
var
  Tmp, Home, Data: string;
  J, Res: TJsonValue;
  Bytes: TByteArray;
  Args: TStringArray;
  F: TBinaryIOBase;
  I, K: Integer;
begin
  Home := GetCurrentDir;
  Tmp := Tempfile.Mkdtemp;
  Check(SetCurrentDir(Tmp), 'the directory of the files');
  for I := 0 to MainCount - 1 do
  begin
    J := Json.JsonParse(MainCases[I]);
    Bytes := Codecs.CodecEncodeText(J.Items[High(J.Items)].StringValue,
      'latin-1');
    F := TBinaryIOBase(PyIO.IoOpen('x.py', 'wb'));
    F.Write(Bytes);
    F.Free;
    if J.Items[0].StringValue = 'open' then
      Res := OpenCase
    else
    begin
      Args := nil;
      SetLength(Args, Length(J.Items[1].Items));
      for K := 0 to High(Args) do
        Args[K] := J.Items[1].Items[K].StringValue;
      SetString(Data, PChar(Bytes), Length(Bytes));
      Res := MainCase(Args, Data);
    end;
    CheckStr(MainExpected[I], Json.JsonDump(Res), MainCases[I]);
  end;
  DeleteFile('x.py');
  SetCurrentDir(Home);
  RemoveDir(Tmp);
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is ETokenError then
    Result := Format('TokenError: (%s, (%d, %d))',
      [PythonReprStr(ETokenError(E).Msg), ETokenError(E).Lineno,
      ETokenError(E).Offset])
  else if E is ESyntaxError then
    Result := 'SyntaxError: ' + ESyntaxError(E).Msg;
end;

begin
  TestApi;
  TestMain;
  KitRun(STEPS, @Step, @ErrorText);
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
