program test_Tokenize;

{ Console test runner for Tokenize. The steps of tokenize_goldens.inc
  have the answers of real CPython 3.12 (src/tokenize_goldens.py): the
  tokens of tokenize.generate_tokens and the error that ends them. Exits
  0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, TestKit, ServerKit, Ast, Tokenize;

{$I tokenize_goldens.inc}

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

function Step(const Verb: string; const A: TStringArray): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  if Verb = 'tokens' then
    Exit(Run(SourceLinesOf(KitArg(A, 0))));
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

begin
  TestApi;
  KitRun(STEPS, @Step);
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
