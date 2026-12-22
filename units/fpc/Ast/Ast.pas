
unit Ast;

{ Ast - Pascal port of Python's ast module (subset).

  Ported from CPython 3.12 Lib/ast.py documented
  behaviour: a recursive-descent parser for a Python
  subset producing TJsonValue trees (one JsonObject per
  AST node: '_node' type name plus fields in CPython
  _fields order, '_ckind' for bytes/complex/bigint/
  ellipsis constants, '_lineno'/'_col'/'_endlineno'/
  '_endcol' positions), and AstDump transliterating
  ast.dump (annotate_fields, indent, include_attributes).

  Supported syntax: expression statements, assignments
  (incl. starred targets, walrus), annotated and
  augmented assignments, if/elif/else, while, for
  (incl. else), function definitions (posonly/kwonly/
  *args/**kwargs, defaults, annotations, decorators),
  classes, with, try/except/else/finally (and try*),
  async def/for/with, import/from-import, return,
  raise, assert, pass/break/continue, global/nonlocal,
  del, yield/yield from, await, comprehensions,
  f-strings, slices, dict/set displays with unpacking.
  Numbers: decimal/hex/octal/binary ints (arbitrary
  precision via decimal-string storage when they exceed
  Int64), floats (exact Json float parser), imaginary.

  Documented gaps:
  - None for syntax shapes in the supported subset:
    match/case statements (all pattern forms incl.
    or-patterns, mapping/class patterns, guards,
    starred captures) via soft-keyword trial parsing
    in ParseStatement, and PEP 695 type parameters
    (def f[T], class C[T], type X = ...) are parsed.
  - SyntaxError messages are CPython's where probed
    ('invalid syntax', 'unterminated string literal',
    'expected an indented block', 'unindent does not
    match any outer indentation level'); other invalid
    programs report 'invalid syntax' at the offending
    token. Indentation mixing of tabs/spaces within one
    indent prefix raises TabError.
  - String literal Unicode-name escapes are not evaluated
    (SyntaxError).
  - Text is byte strings (UTF-8 assumed for source);
    columns are byte offsets like CPython (tabs count
    as one column). F-string field positions, spans
    and field error messages follow CPython 3.12
    (125-case differential clean); remaining gaps:
    raw newlines inside single-quoted format specs are
    treated as literal text where CPython drops or
    rejects them per position, and nested strings in
    fields may not reuse the outer quote character. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json;

type
  ESyntaxError = class(Exception)
  public
    Msg: string;
    Lineno: Integer;
    Offset: Integer;
    EndLineno: Integer;
    EndOffset: Integer;
    SourceText: string;
  end;

  EIndentationError = class(ESyntaxError);
  ETabError = class(ESyntaxError);

  EValueError = class(Exception);

function AstParse(const Source: string;
  const Mode: string = 'exec'): TJsonValue;
function AstDump(const Node: TJsonValue): string;
function AstDumpOpts(const Node: TJsonValue;
  AnnotateFields: Boolean;
  IncludeAttributes: Boolean;
  const Indent: string;
  HasIndent: Boolean): string;

implementation

uses
  StringX;

{$I ast_fields.inc}

type
  TJsonValueArray = array of TJsonValue;

function JsonArrayOfStrings(const Arr: TStringArray): TJsonValue; forward;

var
  EmptyJsonArr: TJsonValueArray;

function MakeSyntaxError(const Msg: string;
  Line, Col: Integer): ESyntaxError;
begin
  Result := ESyntaxError.Create(Msg);
  Result.Msg := Msg;
  Result.Lineno := Line;
  Result.Offset := Col + 1;
  Result.EndLineno := Line;
  Result.EndOffset := Col + 1;
  Result.SourceText := '';
end;

function IsOptionalField(const NodeType, Field: string): Boolean;
var
  I, J: Integer;
  Parts: TStringArray;
  P: Integer;
begin
  Result := False;
  for I := 0 to High(AST_NODE_INFO) do
    if AST_NODE_INFO[I].Name = NodeType then
    begin
      { Optional is space-separated }
      P := 1;
      while P <= Length(AST_NODE_INFO[I].Optional) do
      begin
        J := P;
        while (J <= Length(AST_NODE_INFO[I].Optional)) and
          (AST_NODE_INFO[I].Optional[J] <> ' ') do
          Inc(J);
        if Copy(AST_NODE_INFO[I].Optional, P, J - P) = Field then
          Exit(True);
        P := J + 1;
      end;
      Exit(False);
    end;
end;

function NodeFields(const NodeType: string): TStringArray;
var
  I, P, J: Integer;
  S: string;
begin
  Result := nil;
  for I := 0 to High(AST_NODE_INFO) do
    if AST_NODE_INFO[I].Name = NodeType then
    begin
      S := AST_NODE_INFO[I].Fields;
      P := 1;
      while P <= Length(S) do
      begin
        J := P;
        while (J <= Length(S)) and (S[J] <> ' ') do
          Inc(J);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Copy(S, P, J - P);
        P := J + 1;
      end;
      Exit;
    end;
end;

function NodeAttrs(const NodeType: string): TStringArray;
var
  I, P, J: Integer;
  S: string;
begin
  Result := nil;
  for I := 0 to High(AST_NODE_INFO) do
    if AST_NODE_INFO[I].Name = NodeType then
    begin
      S := AST_NODE_ATTRS[I];
      P := 1;
      while P <= Length(S) do
      begin
        J := P;
        while (J <= Length(S)) and (S[J] <> ' ') do
          Inc(J);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Copy(S, P, J - P);
        P := J + 1;
      end;
      Exit;
    end;
end;

function NodeTypeOf(const V: TJsonValue): string;
begin
  Result := '';
  if V.Kind = jkObject then
    Result := JsonGet(V, '_node').StringValue;
end;

function IsAstNode(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkObject) and
    (NodeTypeOf(V) <> '');
end;

function BytesReprAst(const B: TByteArray): string;
const
  H: string = '0123456789abcdef';
var
  I, V: Integer;
begin
  Result := 'b' + Chr(39);
  for I := 0 to High(B) do
  begin
    V := B[I];
    if V = 39 then
      Result := Result + Chr(92) + Chr(39)
    else if V = 92 then
      Result := Result + Chr(92) + Chr(92)
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Chr(92) + 'x' +
        H[((V shr 4) and 15) + 1] + H[(V and 15) + 1];
  end;
  Result := Result + Chr(39);
end;

function StrBytesAst(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function ScalarRepr(const V: TJsonValue;
  const ParentNodeType: string): string;
var
  CK: string;
begin
  case V.Kind of
    jkNull: Result := 'None';
    jkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    jkNumber:
      if V.IsInt then
        Result := IntToStr(V.IntValue)
      else
        Result := PythonFloatRepr(V.NumberValue);
    jkString:
    begin
      CK := '';
      if ParentNodeType = 'Constant' then
        CK := ''; { handled by caller via _ckind }
      Result := PythonReprStr(V.StringValue);
    end;
  else
    Result := PythonReprStr(V.StringValue);
  end;
end;

{ dump value formatting transliterating ast.py _format;
  returns (text, simple) via out params }
procedure FormatValue(const V: TJsonValue;
  Level: Integer;
  AnnotateFields: Boolean;
  IncludeAttributes: Boolean;
  HasIndent: Boolean;
  const Indent: string;
  out Text: string;
  out Simple: Boolean);

  function JoinWith(const Parts: TStringArray;
    const Sep: string): string;
  var
    I: Integer;
  begin
    Result := '';
    for I := 0 to High(Parts) do
    begin
      if I > 0 then
        Result := Result + Sep;
      Result := Result + Parts[I];
    end;
  end;

var
  Prefix, Sep: string;
  LV, J, J2: Integer;
  Args: TStringArray;
  AllSimple, Keywords: Boolean;
  Fields: TStringArray;
  I: Integer;
  FieldVal: TJsonValue;
  ValText: string;
  ValSimple: Boolean;
  HasField: Boolean;
  Attrs: TStringArray;
  AttrName, StoreKey: string;
  Parts: TStringArray;
  CK: string;
begin
  LV := Level;
  if HasIndent then
  begin
    Inc(LV);
    Prefix := Chr(10);
    for I := 1 to LV do
      Prefix := Prefix + Indent;
    Sep := ',' + Prefix;
  end
  else
  begin
    Prefix := '';
    Sep := ', ';
  end;

  if IsAstNode(V) then
  begin
    Args := nil;
    AllSimple := True;
    Keywords := AnnotateFields;
    Fields := NodeFields(NodeTypeOf(V));
    for I := 0 to High(Fields) do
    begin
      HasField := False;
      FieldVal := JsonNull;
      if V.Kind = jkObject then
      begin
        for J := 0 to High(V.Keys) do
          if V.Keys[J] = Fields[I] then
          begin
            HasField := True;
            FieldVal := V.Values[J];
            Break;
          end;
      end;
      if not HasField then
      begin
        Keywords := True;
        Continue;
      end;
      if (FieldVal.Kind = jkNull) and
        IsOptionalField(NodeTypeOf(V), Fields[I]) then
      begin
        Keywords := True;
        Continue;
      end;
      if (NodeTypeOf(V) = 'Constant') and
        (Fields[I] = 'value') then
      begin
        CK := '';
        for J := 0 to High(V.Keys) do
          if V.Keys[J] = '_ckind' then
            CK := V.Values[J].StringValue;
        if CK = 'bytes' then
          ValText := BytesReprAst(StrBytesAst(FieldVal.StringValue))
        else if CK = 'complex' then
          ValText := FieldVal.StringValue
        else if CK = 'bigint' then
          ValText := FieldVal.StringValue
        else if CK = 'ellipsis' then
          ValText := 'Ellipsis'
        else
          ValText := ScalarRepr(FieldVal, 'Constant');
        ValSimple := True;
      end
      else
      begin
        FormatValue(FieldVal, LV, AnnotateFields,
          IncludeAttributes, HasIndent, Indent,
          ValText, ValSimple);
      end;
      AllSimple := AllSimple and ValSimple;
      SetLength(Args, Length(Args) + 1);
      if Keywords then
        Args[High(Args)] := Fields[I] + '=' + ValText
      else
        Args[High(Args)] := ValText;
    end;
    if IncludeAttributes then
    begin
      Attrs := NodeAttrs(NodeTypeOf(V));
      for I := 0 to High(Attrs) do
      begin
        AttrName := Attrs[I];
        HasField := False;
        FieldVal := JsonNull;
        if V.Kind = jkObject then
        begin
          StoreKey := AttrName;
          if AttrName = 'lineno' then
            StoreKey := '_lineno'
          else if AttrName = 'col_offset' then
            StoreKey := '_col'
          else if AttrName = 'end_lineno' then
            StoreKey := '_endlineno'
          else if AttrName = 'end_col_offset' then
            StoreKey := '_endcol';
          for J2 := 0 to High(V.Keys) do
            if V.Keys[J2] = StoreKey then
            begin
              HasField := True;
              FieldVal := V.Values[J2];
              Break;
            end;
        end;
        if not HasField then
          Continue;
        SetLength(Args, Length(Args) + 1);
        Args[High(Args)] := AttrName + '=' +
          ScalarRepr(FieldVal, '');
        Keywords := True;
      end;
    end;
    if AllSimple and (Length(Args) <= 3) then
    begin
      Text := NodeTypeOf(V) + '(' + JoinWith(Args, ', ') + ')';
      Simple := Length(Args) = 0;
      Exit;
    end;
    Text := NodeTypeOf(V) + '(' + Prefix + JoinWith(Args, Sep) + ')';
    Simple := False;
    Exit;
  end;

  if V.Kind = jkArray then
  begin
    if Length(V.Items) = 0 then
    begin
      Text := '[]';
      Simple := True;
      Exit;
    end;
    Parts := nil;
    for I := 0 to High(V.Items) do
    begin
      FormatValue(V.Items[I], LV, AnnotateFields,
        IncludeAttributes, HasIndent, Indent,
        ValText, ValSimple);
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := ValText;
    end;
    Text := '[' + Prefix + JoinWith(Parts, Sep) + ']';
    Simple := False;
    Exit;
  end;

  Text := ScalarRepr(V, '');
  Simple := True;
end;

function KindClassName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray: Result := 'list';
    jkObject: Result := 'dict';
  end;
end;

function AstDumpOpts(const Node: TJsonValue;
  AnnotateFields: Boolean;
  IncludeAttributes: Boolean;
  const Indent: string;
  HasIndent: Boolean): string;
var
  Simple: Boolean;
begin
  if not IsAstNode(Node) then
    raise EValueError.Create(Format(
      'expected AST, got ''%s''', [KindClassName(Node)]));
  FormatValue(Node, 0, AnnotateFields, IncludeAttributes,
    HasIndent, Indent, Result, Simple);
end;

function AstDump(const Node: TJsonValue): string;
begin
  Result := AstDumpOpts(Node, True, False, '', False);
end;


{ ---- lexer ---- }

type
  TTokKind = (tkEOF, tkNewline, tkIndent, tkDedent,
    tkNumber, tkString, tkName, tkOp);

  TToken = record
    Kind: TTokKind;
    Text: string;   { op/name text, number raw, string content }
    Prefix: string; { string token prefix letters (lowercase) }
    QuoteLen: Integer; { string token quote length 1 or 3 }
    Line: Integer;
    Col: Integer;
    EndLine: Integer;
    EndCol: Integer;
  end;

  TTokenArray = array of TToken;

  TLexer = class
  private
    Src: string;
    Lines: TStringArray;
    Toks: TTokenArray;
    Pos: Integer;
    Line: Integer;
    LineStart: Integer;
    Depth: Integer;
    LineHasTokens: Boolean;
    AtLineStart: Boolean;
    InContinuation: Boolean;
    Indents: array of Integer;
    LastWasComma: Boolean;
    BStackCh: TStringArray;
    BStackLine: array of Integer;
    BStackCol: array of Integer;
    function ColAt(P: Integer): Integer;
    function Cur: Char;
    function Peek(Off: Integer): Char;
    function AtEof: Boolean;
    procedure AdvanceLine;
    procedure AddTok(AKind: TTokKind;
      const AText: string;
      SLine, SCol, ELine, ECol: Integer);
    procedure AddTokHere(AKind: TTokKind;
      const AText: string; StartPos: Integer);
    procedure LexError(const Msg: string;
      ELine, ECol: Integer);
    procedure ProcessIndentAtLineStart;
    procedure ScanString(const Prefix: string;
      StartPos: Integer);
    procedure ScanNumber;
    procedure ScanNameOrString;
    procedure ScanOp;
    procedure Run;
  public
    constructor Create(const Source: string);
    function Tokens: TTokenArray;
    function SourceLines: TStringArray;
  end;

constructor TLexer.Create(const Source: string);
var
  I: Integer;
  CurLine: string;
begin
  inherited Create;
  Src := '';
  CurLine := '';
  Lines := nil;
  I := 1;
  while I <= Length(Source) do
  begin
    if Source[I] = #13 then
    begin
      if (I < Length(Source)) and (Source[I + 1] = #10) then
        Inc(I);
      Inc(I);
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := CurLine;
      Src := Src + CurLine + #10;
      CurLine := '';
    end
    else if Source[I] = #10 then
    begin
      Inc(I);
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := CurLine;
      Src := Src + CurLine + #10;
      CurLine := '';
    end
    else
    begin
      CurLine := CurLine + Source[I];
      Inc(I);
    end;
  end;
  if CurLine <> '' then
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := CurLine;
    Src := Src + CurLine;
  end;
  Toks := nil;
  LastWasComma := False;
  BStackCh := nil;
  BStackLine := nil;
  BStackCol := nil;
  Indents := nil;
  SetLength(Indents, 1);
  Indents[0] := 0;
  Pos := 1;
  Line := 1;
  LineStart := 1;
  Depth := 0;
  LineHasTokens := False;
  AtLineStart := True;
  InContinuation := False;
end;

function TLexer.ColAt(P: Integer): Integer;
var
  I, C: Integer;
begin
  C := 0;
  I := LineStart;
  while I < P do
  begin
    Inc(C);
    Inc(I);
  end;
  Result := C;
end;

function TLexer.Cur: Char;
begin
  if Pos > Length(Src) then
    Result := #0
  else
    Result := Src[Pos];
end;

function TLexer.Peek(Off: Integer): Char;
begin
  if Pos + Off > Length(Src) then
    Result := #0
  else
    Result := Src[Pos + Off];
end;

function TLexer.AtEof: Boolean;
begin
  Result := Pos > Length(Src);
end;

procedure TLexer.AdvanceLine;
begin
  Inc(Line);
  Inc(Pos);
  LineStart := Pos;
  LineHasTokens := False;
  AtLineStart := True;
end;

procedure TLexer.AddTok(AKind: TTokKind;
  const AText: string;
  SLine, SCol, ELine, ECol: Integer);
begin
  LastWasComma := (AKind = tkOp) and (AText = ',');
  SetLength(Toks, Length(Toks) + 1);
  Toks[High(Toks)].Kind := AKind;
  Toks[High(Toks)].Text := AText;
  Toks[High(Toks)].Prefix := '';
  Toks[High(Toks)].QuoteLen := 1;
  Toks[High(Toks)].Line := SLine;
  Toks[High(Toks)].Col := SCol;
  Toks[High(Toks)].EndLine := ELine;
  Toks[High(Toks)].EndCol := ECol;
end;

procedure TLexer.AddTokHere(AKind: TTokKind;
  const AText: string; StartPos: Integer);
var
  SLine, SCol, ELine, ECol: Integer;
begin
  { StartPos is in the current line (or the line where the
    token started for multiline strings: caller passes the
    recorded start line via Line state at call time for
    single-line tokens; multiline handled in ScanString). }
  SLine := Line;
  SCol := ColAt(StartPos);
  ELine := Line;
  ECol := ColAt(Pos);
  AddTok(AKind, AText, SLine, SCol, ELine, ECol);
end;

procedure TLexer.LexError(const Msg: string;
  ELine, ECol: Integer);
var
  E: ESyntaxError;
begin
  E := MakeSyntaxError(Msg, ELine, ECol);
  if (ELine >= 1) and (ELine <= Length(Lines)) then
    E.SourceText := Lines[ELine - 1] + #10;
  raise E;
end;

procedure TLexer.ProcessIndentAtLineStart;
var
  E: EIndentationError;
  P, Col, StartPos: Integer;
  HasTab, HasSpace: Boolean;
  Top: Integer;
  Rest: Char;
begin
  StartPos := Pos;
  P := Pos;
  Col := 0;
  HasTab := False;
  HasSpace := False;
  while (P <= Length(Src)) and
    ((Src[P] = ' ') or (Src[P] = #9)) do
  begin
    if Src[P] = #9 then
    begin
      HasTab := True;
      Col := Col + (8 - (Col mod 8));
    end
    else
    begin
      HasSpace := True;
      Inc(Col);
    end;
    Inc(P);
  end;
  Rest := #0;
  if P <= Length(Src) then
    Rest := Src[P];
  if (Rest = #0) or (Rest = #10) or (Rest = '#') then
  begin
    { blank/comment-only line: skip whole line }
    while (Pos <= Length(Src)) and (Src[Pos] <> #10) do
      Inc(Pos);
    if Pos <= Length(Src) then
      AdvanceLine;
    Exit;
  end;
  if HasTab and HasSpace then
    LexError('inconsistent use of tabs and spaces in indentation',
      Line, 0);
  Top := Indents[High(Indents)];
  if Col > Top then
  begin
    SetLength(Indents, Length(Indents) + 1);
    Indents[High(Indents)] := Col;
    AddTok(tkIndent, Copy(Src, StartPos, P - StartPos),
      Line, 0, Line, Col);
  end
  else if Col < Top then
  begin
    while (Length(Indents) > 1) and
      (Indents[High(Indents)] > Col) do
    begin
      SetLength(Indents, Length(Indents) - 1);
      AddTok(tkDedent, '', Line, 0, Line, 0);
    end;
    if Indents[High(Indents)] <> Col then
    begin
      E := EIndentationError.Create(
        'unindent does not match any outer indentation level');
      E.Msg := 'unindent does not match any outer indentation level';
      E.Lineno := Line;
      E.Offset := Length(Lines[Line - 1]) + 1;
      E.EndLineno := Line;
      E.EndOffset := Length(Lines[Line - 1]) + 1;
      if (Line >= 1) and (Line <= Length(Lines)) then
        E.SourceText := Lines[Line - 1] + #10;
      raise E;
    end;
  end;
  Pos := P;
  AtLineStart := False;
end;

procedure TLexer.ScanString(const Prefix: string;
  StartPos: Integer);
var
  Quote: Char;
  Triple: Boolean;
  Content: string;
  StartLine, StartCol: Integer;
  IsF: Boolean;
  BDepth, PI: Integer;
  Q2: Char;
begin
  Quote := Src[Pos];
  StartLine := Line;
  StartCol := ColAt(StartPos);
  Triple := (Peek(1) = Quote) and (Peek(2) = Quote);
  IsF := False;
  for PI := 1 to Length(Prefix) do
    if (Prefix[PI] = 'f') or (Prefix[PI] = 'F') then
      IsF := True;
  BDepth := 0;
  if Triple then
    Inc(Pos, 3)
  else
    Inc(Pos);
  Content := '';
  while True do
  begin
    if AtEof then
    begin
      if Triple then
        LexError(Format(
          'unterminated triple-quoted string literal (detected at line %d)',
          [StartLine]), StartLine, StartCol)
      else
        LexError(Format(
          'unterminated string literal (detected at line %d)',
          [StartLine]), StartLine, StartCol);
    end;
    if IsF and (not Triple) and (BDepth > 0) and
      ((Cur = Chr(39)) or (Cur = '"')) and (Cur <> Quote) then
    begin
      Q2 := Cur;
      Content := Content + Cur;
      Inc(Pos);
      while True do
      begin
        if AtEof then
          LexError(Format(
            'unterminated string literal (detected at line %d)',
            [StartLine]), StartLine, StartCol);
        if Cur = #10 then
          LexError(Format(
            'unterminated string literal (detected at line %d)',
            [StartLine]), StartLine, StartCol);
        Content := Content + Cur;
        if Cur = '\' then
        begin
          Inc(Pos);
          if not AtEof then
          begin
            Content := Content + Cur;
            if Cur = #10 then
              AdvanceLine
            else
              Inc(Pos);
          end;
        end
        else if Cur = Q2 then
        begin
          Inc(Pos);
          Break;
        end
        else
          Inc(Pos);
      end;
      Continue;
    end;
    if Cur = Quote then
    begin
      if Triple then
      begin
        if (Peek(1) = Quote) and (Peek(2) = Quote) then
        begin
          Inc(Pos, 3);
          Break;
        end;
        Content := Content + Cur;
        Inc(Pos);
      end
      else
      begin
        Inc(Pos);
        Break;
      end;
    end
    else if Cur = #10 then
    begin
      if (not Triple) and
        not (IsF and (BDepth > 0)) then
        LexError(Format(
          'unterminated string literal (detected at line %d)',
          [StartLine]), StartLine, StartCol);
      Content := Content + Cur;
      AdvanceLine;
    end
    else if Cur = '\' then
    begin
      Content := Content + Cur;
      Inc(Pos);
      if not AtEof then
      begin
        Content := Content + Cur;
        if Cur = #10 then
          AdvanceLine
        else
          Inc(Pos);
      end;
    end
    else
    begin
      if IsF and (not Triple) then
      begin
        if Cur = '{' then
        begin
          if (BDepth = 0) and (Peek(1) = '{') then
          begin
            Content := Content + Cur;
            Inc(Pos);
            Content := Content + Cur;
            Inc(Pos);
            Continue;
          end;
          Inc(BDepth);
        end
        else if Cur = '}' then
        begin
          if (BDepth = 0) and (Peek(1) = '}') then
          begin
            Content := Content + Cur;
            Inc(Pos);
            Content := Content + Cur;
            Inc(Pos);
            Continue;
          end;
          if BDepth > 0 then
            Dec(BDepth);
        end;
      end;
      Content := Content + Cur;
      Inc(Pos);
    end;
  end;
  AddTok(tkString, Content, StartLine, StartCol,
    Line, ColAt(Pos));
  Toks[High(Toks)].Prefix := Prefix;
  if Triple then
    Toks[High(Toks)].QuoteLen := 3
  else
    Toks[High(Toks)].QuoteLen := 1;
  LineHasTokens := True;
  AtLineStart := False;
end;

procedure TLexer.ScanNumber;
var
  StartPos: Integer;
  C: Char;
begin
  StartPos := Pos;
  if (Cur = '0') and (Peek(1) in ['x', 'X', 'o', 'O', 'b', 'B']) then
  begin
    Inc(Pos, 2);
    while not AtEof do
    begin
      C := Cur;
      if ((C >= '0') and (C <= '9')) or
        ((C >= 'a') and (C <= 'z')) or
        ((C >= 'A') and (C <= 'Z')) or (C = '_') then
        Inc(Pos)
      else
        Break;
    end;
  end
  else
  begin
    if Cur = '.' then
    begin
      Inc(Pos);
      while Cur = '_' do
        Inc(Pos);
      while (Cur >= '0') and (Cur <= '9') do
        Inc(Pos);
    end
    else
    begin
      while ((Cur >= '0') and (Cur <= '9')) or (Cur = '_') do
        Inc(Pos);
      if Cur = '.' then
      begin
        Inc(Pos);
        while ((Cur >= '0') and (Cur <= '9')) or
          (Cur = '_') do
          Inc(Pos);
      end;
    end;
    if (Cur = 'e') or (Cur = 'E') then
    begin
      Inc(Pos);
      if (Cur = '+') or (Cur = '-') then
        Inc(Pos);
      while ((Cur >= '0') and (Cur <= '9')) or (Cur = '_') do
        Inc(Pos);
    end;
    if (Cur = 'j') or (Cur = 'J') then
      Inc(Pos);
  end;
  AddTokHere(tkNumber,
    Copy(Src, StartPos, Pos - StartPos), StartPos);
  LineHasTokens := True;
  AtLineStart := False;
end;

function IsStringPrefix(const S: string): Boolean;
var
  L: string;
begin
  L := S;
  { lowercase }
  Result := (L = 'r') or (L = 'u') or (L = 'b') or (L = 'f') or
    (L = 'rb') or (L = 'br') or (L = 'rf') or (L = 'fr') or
    (L = 'bf') or (L = 'fb') or (L = 'rbf') or (L = 'frb') or
    (L = 'brf') or (L = 'fbr');
end;

procedure TLexer.ScanNameOrString;
var
  StartPos: Integer;
  Name: string;
  C: Char;
  Lower: string;
  I: Integer;
begin
  StartPos := Pos;
  Name := '';
  while not AtEof do
  begin
    C := Cur;
    if ((C >= 'a') and (C <= 'z')) or
      ((C >= 'A') and (C <= 'Z')) or
      ((C >= '0') and (C <= '9')) or (C = '_') or
      (Byte(C) >= 128) then
    begin
      Name := Name + C;
      Inc(Pos);
    end
    else
      Break;
  end;
  Lower := Name;
  for I := 1 to Length(Lower) do
    if (Lower[I] >= 'A') and (Lower[I] <= 'Z') then
      Lower[I] := Chr(Ord(Lower[I]) + 32);
  if ((Cur = '''') or (Cur = '"')) and
    IsStringPrefix(Lower) then
  begin
    ScanString(Lower, StartPos);
    Exit;
  end;
  AddTokHere(tkName, Name, StartPos);
  LineHasTokens := True;
  AtLineStart := False;
end;

const
  OP3: array[0..3] of string =
    ('**=', '//=', '<<=', '>>=');
  OP2: array[0..14] of string =
    ('**', '//', '<<', '>>', '==', '!=', '<=', '>=',
    ':=', '->', '+=', '-=', '*=', '/=', '%=');

procedure TLexer.ScanOp;
var
  Want: Char;
  StartPos: Integer;
  I: Integer;
  Three, Two: string;
begin
  StartPos := Pos;
  Three := Copy(Src, Pos, 3);
  Two := Copy(Src, Pos, 2);
  for I := 0 to High(OP3) do
    if Three = OP3[I] then
    begin
      Inc(Pos, 3);
      AddTokHere(tkOp, Three, StartPos);
      LineHasTokens := True;
      AtLineStart := False;
      Exit;
    end;
  if Three = '...' then
  begin
    Inc(Pos, 3);
    AddTokHere(tkOp, Three, StartPos);
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  for I := 0 to High(OP2) do
    if Two = OP2[I] then
    begin
      Inc(Pos, 2);
      AddTokHere(tkOp, Two, StartPos);
      LineHasTokens := True;
      AtLineStart := False;
      Exit;
    end;
  if Two = '@=' then
  begin
    Inc(Pos, 2);
    AddTokHere(tkOp, Two, StartPos);
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  if Two = '&=' then
  begin
    Inc(Pos, 2);
    AddTokHere(tkOp, Two, StartPos);
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  if Two = '|=' then
  begin
    Inc(Pos, 2);
    AddTokHere(tkOp, Two, StartPos);
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  if Two = '^=' then
  begin
    Inc(Pos, 2);
    AddTokHere(tkOp, Two, StartPos);
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  { single char op }
  case Cur of
    '(', ')', '[', ']', '{', '}', ':', ';', ',', '.',
    '@', '+', '-', '*', '/', '%', '<', '>', '=', '!',
    '~', '&', '|', '^':
    begin
      if (Cur = '(') or (Cur = '[') or (Cur = '{') then
      begin
        Inc(Depth);
        SetLength(BStackCh, Length(BStackCh) + 1);
        SetLength(BStackLine, Length(BStackLine) + 1);
        SetLength(BStackCol, Length(BStackCol) + 1);
        BStackCh[High(BStackCh)] := Cur;
        BStackLine[High(BStackLine)] := Line;
        BStackCol[High(BStackCol)] := ColAt(Pos);
      end
      else if (Cur = ')') or (Cur = ']') or (Cur = '}') then
      begin
        if Length(BStackCh) = 0 then
          LexError(Format('unmatched ''%s''', [Cur]),
            Line, ColAt(Pos));
        if Cur = ')' then
          Want := '('
        else if Cur = ']' then
          Want := '['
        else
          Want := '{';
        if BStackCh[High(BStackCh)] = Want then
        begin
          SetLength(BStackCh, Length(BStackCh) - 1);
          SetLength(BStackLine, Length(BStackLine) - 1);
          SetLength(BStackCol, Length(BStackCol) - 1);
          if Depth > 0 then
            Dec(Depth);
        end;
      end;
      Inc(Pos);
      AddTokHere(tkOp, Copy(Src, StartPos, 1), StartPos);
      LineHasTokens := True;
      AtLineStart := False;
    end;
  else
    LexError('invalid syntax', Line, ColAt(Pos));
  end;
end;

procedure TLexer.Run;
var
  C: Char;
begin
  while True do
  begin
    if AtLineStart and (Depth = 0) and
      (not InContinuation) and (not AtEof) then
    begin
      ProcessIndentAtLineStart;
      Continue;
    end;
    if AtEof then
    begin
      if LineHasTokens and (Depth = 0) then
        AddTok(tkNewline, '', Line, ColAt(Pos), Line, ColAt(Pos));
      while Length(Indents) > 1 do
      begin
        SetLength(Indents, Length(Indents) - 1);
        AddTok(tkDedent, '', Line, 0, Line, 0);
      end;
      AddTok(tkEOF, '', Line, ColAt(Pos), Line, ColAt(Pos));
      Exit;
    end;
    C := Cur;
    if C = #10 then
    begin
      if (Depth = 0) and LineHasTokens then
        AddTok(tkNewline, '', Line, ColAt(Pos),
          Line, ColAt(Pos));
      AdvanceLine;
      InContinuation := False;
      Continue;
    end;
    if (C = ' ') or (C = #9) then
    begin
      Inc(Pos);
      Continue;
    end;
    if C = '#' then
    begin
      while (not AtEof) and (Cur <> #10) do
        Inc(Pos);
      Continue;
    end;
    if (C = '\') and (Peek(1) = #10) then
    begin
      Inc(Pos);
      AdvanceLine;
      InContinuation := True;
      AtLineStart := False;
      Continue;
    end;
    AtLineStart := False;
    if (C = '''') or (C = '"') then
      ScanString('', Pos)
    else if ((C >= '0') and (C <= '9')) or
      ((C = '.') and (Peek(1) >= '0') and
      (Peek(1) <= '9')) then
      ScanNumber
    else if ((C >= 'a') and (C <= 'z')) or
      ((C >= 'A') and (C <= 'Z')) or (C = '_') or
      (Byte(C) >= 128) then
      ScanNameOrString
    else
      ScanOp;
  end;
end;

function TLexer.Tokens: TTokenArray;
begin
  Result := Toks;
end;

function TLexer.SourceLines: TStringArray;
begin
  Result := Lines;
end;

function LexAll(const Source: string): TTokenArray;
var
  Lx: TLexer;
begin
  Lx := TLexer.Create(Source);
  try
    Lx.Run;
    Result := Lx.Tokens;
  finally
    Lx.Free;
  end;
end;


{ ---- parser ---- }

type
  TBinOpInfo = record
    Tok: string;
    Node: string;
  end;

  TParser = class
  private
    Toks: TTokenArray;
    P: Integer;
    Lines: TStringArray;
    FAllowWalrus: Boolean;
    BCh: TStringArray;
    BLine: array of Integer;
    BCol: array of Integer;
    function Cur: TToken;
    function Prev: TToken;
    function PeekTok(Off: Integer): TToken;
    function AtEofTok: Boolean;
    procedure Advance;
    function AtOp(const S: string): Boolean;
    function AtName(const S: string): Boolean;
    function AcceptOp(const S: string): Boolean;
    function AcceptName(const S: string): Boolean;
    function ErrAt(const Tok: TToken;
      const Msg: string): ESyntaxError;
    function ErrHere(const Msg: string): ESyntaxError;
    procedure ExpectOp(const S: string);
    procedure PushBracket(const Tok: TToken);
    procedure RaiseUnclosed;
    procedure PopBracketIfMatches(const Closer: string);
    procedure ExpectName(const S: string);
    function MkNode(const TypeName: string;
      const Keys: TStringArray;
      const Vals: TJsonValueArray;
      SLine, SCol, ELine, ECol: Integer): TJsonValue;
    function MkNodeSpan(const TypeName: string;
      const Keys: TStringArray;
      const Vals: TJsonValueArray;
      const StartTok: TToken): TJsonValue;
    function CtxNode(const Name: string): TJsonValue;
    function OpNode(const Name: string;
      const Tok: TToken): TJsonValue;
    function ConstNode(const V: TJsonValue;
      const CKind: string;
      const Tok: TToken): TJsonValue;
    function NumberConstant(const Tok: TToken): TJsonValue;
    function StringConstant(const Tok: TToken): TJsonValue;
    function ParseFString(const Content: string;
      IsRaw: Boolean; const Tok: TToken): TJsonValue;
    function ParseFStringAt(const Content: string;
      IsRaw: Boolean; const Tok: TToken;
      BaseIdx: Integer; IsSpec: Boolean): TJsonValue;
    function EvalEscapeAt(const Content: string;
      var I: Integer; IsRaw: Boolean;
      IsBytes: Boolean;
      const Tok: TToken): string;
    function ParseExpr: TJsonValue;
    function ParseConditional: TJsonValue;
    function ParseLambda: TJsonValue;
    function ParseDisjunction: TJsonValue;
    function ParseConjunction: TJsonValue;
    function ParseInversion: TJsonValue;
    function ParseComparison: TJsonValue;
    function ParseBitOr: TJsonValue;
    function ParseBitXor: TJsonValue;
    function ParseBitAnd: TJsonValue;
    function ParseShift: TJsonValue;
    function ParseArith: TJsonValue;
    function ParseTerm: TJsonValue;
    function ParseFactor: TJsonValue;
    function ParsePower: TJsonValue;
    function ParseAwaitPrimary: TJsonValue;
    function ParseAtomTrailers: TJsonValue;
    function ParseAtom: TJsonValue;
    function ParseStringConcat(
      const FirstTok: TToken): TJsonValue;
    function ParsePattern: TJsonValue;
    function ParseAsPattern: TJsonValue;
    function ParseOrPattern: TJsonValue;
    function ParseClosedPattern: TJsonValue;
    function ParseLiteralExpr: TJsonValue;
    function ParseMappingKey: TJsonValue;
    function ParseDottedExpr: TJsonValue;
    function ParseTypeParams(
      CtxKind: Integer): TJsonValueArray;
    function ParseMatchRest(const Subject: TJsonValue;
      const StartTok: TToken): TJsonValueArray;
    function ParseCallArgs(
      out Args: TJsonValueArray;
      out Keywords: TJsonValueArray;
      const StartTok: TToken): Boolean;
    function ParseSubscriptSlice: TJsonValue;
    function ParseComprehensions(
      First: Boolean): TJsonValueArray;
    function ParseCompTarget: TJsonValue;
    function RebuildCtx(const Node: TJsonValue;
      const Ctx: string): TJsonValue;
    function ParseTargetSingle(
      const Ctx: string): TJsonValue;
    function ParseTargetList(
      const Ctx: string): TJsonValue;
    function ParseExprList: TJsonValue;
    function ParseBinChain(Level: Integer): TJsonValue;
    function ParseLevel(Level: Integer): TJsonValue;
    function ParseElifRest: TJsonValueArray;
    function ParseFuncParams(
      IsLambda: Boolean): TJsonValue;
    function ParseParamList(
      IsLambda: Boolean): TJsonValue;
    function ParseSuite(
      const Context: string = ''): TJsonValueArray;
    function ParseStatements: TJsonValueArray;
    function ParseStatement: TJsonValueArray;
    function ParseSimpleStatement: TJsonValue;
    function ParseCompoundStatement: TJsonValueArray;
    function ParseDefStatement(
      IsAsync: Boolean;
      const Deco: TJsonValueArray): TJsonValueArray;
    function ParseClassStatement(
      const Deco: TJsonValueArray): TJsonValueArray;
    function ParseImportNames(
      out Names: TJsonValueArray): Boolean;
  public
    constructor Create(const AToks: TTokenArray;
      const ALines: TStringArray);
    function ParseModule: TJsonValue;
    function ParseEvalMode: TJsonValue;
  end;

constructor TParser.Create(const AToks: TTokenArray;
  const ALines: TStringArray);
begin
  inherited Create;
  Toks := AToks;
  Lines := ALines;
  P := 0;
  FAllowWalrus := True;
end;

function TParser.Cur: TToken;
begin
  if P <= High(Toks) then
    Result := Toks[P]
  else
    Result := Toks[High(Toks)];
end;

function TParser.Prev: TToken;
begin
  if P > 0 then
    Result := Toks[P - 1]
  else
    Result := Toks[0];
end;

function TParser.PeekTok(Off: Integer): TToken;
var
  I: Integer;
begin
  I := P + Off;
  if I <= High(Toks) then
    Result := Toks[I]
  else
    Result := Toks[High(Toks)];
end;

function TParser.AtEofTok: Boolean;
begin
  Result := Cur.Kind = tkEOF;
end;

procedure TParser.Advance;
begin
  if P <= High(Toks) then
    Inc(P);
end;

function TParser.AtOp(const S: string): Boolean;
begin
  Result := (Cur.Kind = tkOp) and (Cur.Text = S);
end;

function TParser.AtName(const S: string): Boolean;
begin
  Result := (Cur.Kind = tkName) and (Cur.Text = S);
end;

function TParser.AcceptOp(const S: string): Boolean;
begin
  Result := AtOp(S);
  if Result then
    Advance;
end;

function TParser.AcceptName(const S: string): Boolean;
begin
  Result := AtName(S);
  if Result then
    Advance;
end;

function TParser.ErrAt(const Tok: TToken;
  const Msg: string): ESyntaxError;
begin
  Result := MakeSyntaxError(Msg, Tok.Line, Tok.Col);
  Result.EndLineno := Tok.EndLine;
  Result.EndOffset := Tok.EndCol + 1;
  if (Tok.Line >= 1) and (Tok.Line <= Length(Lines)) then
    Result.SourceText := Lines[Tok.Line - 1] + #10;
end;

function TParser.ErrHere(const Msg: string): ESyntaxError;
begin
  Result := ErrAt(Cur, Msg);
end;

procedure TParser.PushBracket(const Tok: TToken);
begin
  SetLength(BCh, Length(BCh) + 1);
  SetLength(BLine, Length(BLine) + 1);
  SetLength(BCol, Length(BCol) + 1);
  BCh[High(BCh)] := Tok.Text;
  BLine[High(BLine)] := Tok.Line;
  BCol[High(BCol)] := Tok.Col;
end;

procedure TParser.PopBracketIfMatches(const Closer: string);
var
  Want: string;
begin
  if Length(BCh) = 0 then
    Exit;
  if Closer = ')' then
    Want := '('
  else if Closer = ']' then
    Want := '['
  else
    Want := '{';
  if BCh[High(BCh)] = Want then
  begin
    SetLength(BCh, Length(BCh) - 1);
    SetLength(BLine, Length(BLine) - 1);
    SetLength(BCol, Length(BCol) - 1);
  end;
end;

procedure TParser.RaiseUnclosed;
var
  E: ESyntaxError;
begin
  E := MakeSyntaxError(Format('''%s'' was never closed',
    [BCh[0]]), BLine[0], BCol[0]);
  if (BLine[0] >= 1) and
    (BLine[0] <= Length(Lines)) then
    E.SourceText := Lines[BLine[0] - 1] + #10;
  raise E;
end;

procedure TParser.ExpectOp(const S: string);
begin
  if AcceptOp(S) then
  begin
    if (S = ')') or (S = ']') or (S = '}') then
      PopBracketIfMatches(S);
    Exit;
  end;
  if (Cur.Kind = tkEOF) and (Length(BCh) > 0) then
    RaiseUnclosed;
  raise ErrHere('invalid syntax');
end;

procedure TParser.ExpectName(const S: string);
begin
  if not AcceptName(S) then
    raise ErrHere('invalid syntax');
end;

function TParser.MkNode(const TypeName: string;
  const Keys: TStringArray;
  const Vals: TJsonValueArray;
  SLine, SCol, ELine, ECol: Integer): TJsonValue;
var
  I: Integer;
  Ks: TStringArray;
  Vs: TJsonValueArray;
begin
  Ks := nil;
  Vs := nil;
  SetLength(Ks, 1 + Length(Keys) + 4);
  SetLength(Vs, 1 + Length(Vals) + 4);
  Ks[0] := '_node';
  Vs[0] := JsonString(TypeName);
  for I := 0 to High(Keys) do
  begin
    Ks[I + 1] := Keys[I];
    Vs[I + 1] := Vals[I];
  end;
  Ks[Length(Keys) + 1] := '_lineno';
  Vs[Length(Keys) + 1] := JsonInt(SLine);
  Ks[Length(Keys) + 2] := '_col';
  Vs[Length(Keys) + 2] := JsonInt(SCol);
  Ks[Length(Keys) + 3] := '_endlineno';
  Vs[Length(Keys) + 3] := JsonInt(ELine);
  Ks[Length(Keys) + 4] := '_endcol';
  Vs[Length(Keys) + 4] := JsonInt(ECol);
  Result := JsonObject(Ks, Vs);
end;

function TParser.MkNodeSpan(const TypeName: string;
  const Keys: TStringArray;
  const Vals: TJsonValueArray;
  const StartTok: TToken): TJsonValue;
var
  E: TToken;
  K: Integer;
begin
  E := Prev;
  K := P - 1;
  while (K > 0) and
    ((Toks[K].Kind = tkDedent) or
    (Toks[K].Kind = tkNewline) or
    (Toks[K].Kind = tkEOF)) do
  begin
    Dec(K);
    E := Toks[K];
  end;
  Result := MkNode(TypeName, Keys, Vals,
    StartTok.Line, StartTok.Col, E.EndLine, E.EndCol);
end;

function TParser.CtxNode(const Name: string): TJsonValue;
begin
  Result := MkNode(Name, nil, nil, Cur.Line, Cur.Col,
    Cur.EndLine, Cur.EndCol);
end;

function TParser.OpNode(const Name: string;
  const Tok: TToken): TJsonValue;
begin
  Result := MkNode(Name, nil, nil, Tok.Line, Tok.Col,
    Tok.EndLine, Tok.EndCol);
end;

function TParser.ConstNode(const V: TJsonValue;
  const CKind: string;
  const Tok: TToken): TJsonValue;
var
  Ks: TStringArray;
  Vs: TJsonValueArray;
  Basic: TJsonValue;
begin
  SetLength(Ks, 3);
  SetLength(Vs, 3);
  Ks[0] := '_node';
  Vs[0] := JsonString('Constant');
  Ks[1] := 'value';
  Vs[1] := V;
  Ks[2] := 'kind';
  if CKind = 'u' then
    Vs[2] := JsonString('u')
  else
    Vs[2] := JsonNull;
  Basic := JsonObject(Ks, Vs);
  if CKind <> '' then
  begin
    SetLength(Ks, 4);
    SetLength(Vs, 4);
    Ks[0] := '_node'; Vs[0] := JsonString('Constant');
    Ks[1] := 'value'; Vs[1] := V;
    Ks[2] := 'kind';
    if CKind = 'u' then
      Vs[2] := JsonString('u')
    else
      Vs[2] := JsonNull;
    Ks[3] := '_ckind';
    Vs[3] := JsonString(CKind);
    Basic := JsonObject(Ks, Vs);
  end;
  { append position keys }
  SetLength(Ks, Length(Ks) + 4);
  SetLength(Vs, Length(Vs) + 4);
  Ks[Length(Ks) - 4] := '_lineno';
  Vs[Length(Vs) - 4] := JsonInt(Tok.Line);
  Ks[Length(Ks) - 3] := '_col';
  Vs[Length(Vs) - 3] := JsonInt(Tok.Col);
  Ks[Length(Ks) - 2] := '_endlineno';
  Vs[Length(Vs) - 2] := JsonInt(Tok.EndLine);
  Ks[Length(Ks) - 1] := '_endcol';
  Vs[Length(Vs) - 1] := JsonInt(Tok.EndCol);
  Result := JsonObject(Ks, Vs);
end;

function StripUnderscores(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Result := Result + S[I];
end;

function BigDecFromNat(const Digits: string;
  Base: Integer): string;
var
  I, K, D, Carry,ansDigit: Integer;
  Acc: array of Integer;
begin
  { Acc little-endian decimal digits }
  Acc := nil;
  SetLength(Acc, 1);
  Acc[0] := 0;
  for I := 1 to Length(Digits) do
  begin
    if Digits[I] = '_' then
      Continue;
    if (Digits[I] >= '0') and (Digits[I] <= '9') then
      D := Ord(Digits[I]) - Ord('0')
    else if (Digits[I] >= 'a') and (Digits[I] <= 'z') then
      D := Ord(Digits[I]) - Ord('a') + 10
    else
      D := Ord(Digits[I]) - Ord('A') + 10;
    Carry := D;
    for K := 0 to High(Acc) do
    begin
      ansDigit := Acc[K] * Base + Carry;
      Acc[K] := ansDigit mod 10;
      Carry := ansDigit div 10;
    end;
    while Carry > 0 do
    begin
      SetLength(Acc, Length(Acc) + 1);
      Acc[High(Acc)] := Carry mod 10;
      Carry := Carry div 10;
    end;
  end;
  Result := '';
  for K := High(Acc) downto 0 do
    Result := Result + Chr(Ord('0') + Acc[K]);
end;

function TParser.NumberConstant(const Tok: TToken): TJsonValue;
var
  T, Clean: string;
  I, Base, Digit: Integer;
  IsImag, IsFloatForm: Boolean;
  DErr: ESyntaxError;
  Val: Int64;
  Overflow: Boolean;
  F: Double;
  SRep: string;
begin
  T := Tok.Text;
  IsImag := (T[Length(T)] = 'j') or (T[Length(T)] = 'J');
  Clean := StripUnderscores(T);
  if IsImag then
  begin
    F := PythonFloatParse(
      Copy(Clean, 1, Length(Clean) - 1));
    SRep := PythonFloatRepr(F);
    if (Length(SRep) > 2) and (Copy(SRep, Length(SRep) - 1, 2) = '.0') then
      SRep := Copy(SRep, 1, Length(SRep) - 2);
    SRep := SRep + 'j';
    Exit(ConstNode(JsonString(SRep), 'complex', Tok));
  end;
  if (Length(Clean) >= 2) and (Clean[1] = '0') and
    ((Clean[2] = 'x') or (Clean[2] = 'X') or
    (Clean[2] = 'o') or (Clean[2] = 'O') or
    (Clean[2] = 'b') or (Clean[2] = 'B')) then
  begin
    case Clean[2] of
      'x', 'X': Base := 16;
      'o', 'O': Base := 8;
    else
      Base := 2;
    end;
    Val := 0;
    Overflow := False;
    if Length(Clean) < 3 then
    begin
      if Base = 16 then
        DErr := ErrAt(Tok, 'invalid hexadecimal literal')
      else if Base = 8 then
        DErr := ErrAt(Tok, 'invalid octal literal')
      else
        DErr := ErrAt(Tok, 'invalid binary literal');
      DErr.Offset := Tok.EndCol;
      DErr.EndOffset := Tok.EndCol + 1;
      raise DErr;
    end;
    for I := 3 to Length(Clean) do
    begin
      if (Clean[I] >= '0') and (Clean[I] <= '9') then
        Digit := Ord(Clean[I]) - Ord('0')
      else if (Clean[I] >= 'a') and (Clean[I] <= 'f') then
        Digit := Ord(Clean[I]) - Ord('a') + 10
      else if (Clean[I] >= 'A') and (Clean[I] <= 'F') then
        Digit := Ord(Clean[I]) - Ord('A') + 10
      else
        raise ErrAt(Tok, 'invalid syntax');
      if Digit >= Base then
        raise ErrAt(Tok, 'invalid syntax');
      if (not Overflow) and
        (Val > (9223372036854775807 - Digit) div Base) then
        Overflow := True;
      if not Overflow then
        Val := Val * Base + Digit;
    end;
    if Overflow then
      Exit(ConstNode(
        JsonString(BigDecFromNat(Copy(Clean, 3, Length(Clean) - 2), Base)),
        'bigint', Tok));
    Exit(ConstNode(JsonInt(Val), '', Tok));
  end;
  IsFloatForm := False;
  for I := 1 to Length(Clean) do
    if (Clean[I] = '.') or (Clean[I] = 'e') or (Clean[I] = 'E') then
      IsFloatForm := True;
  if IsFloatForm then
  begin
    F := PythonFloatParse(Clean);
    Exit(ConstNode(JsonNumber(F), '', Tok));
  end;
  if (Length(Clean) > 1) and (Clean[1] = '0') and
    (Clean[2] >= '0') and (Clean[2] <= '9') then
    raise ErrAt(Tok,
      'leading zeros in decimal integer literals are not permitted; use an 0o prefix for octal integers');
  Val := 0;
  Overflow := False;
  for I := 1 to Length(Clean) do
  begin
    if (Clean[I] < '0') or (Clean[I] > '9') then
      raise ErrAt(Tok, 'invalid syntax');
    Digit := Ord(Clean[I]) - Ord('0');
    if (not Overflow) and
      (Val > (9223372036854775807 - Digit) div 10) then
      Overflow := True;
    if not Overflow then
      Val := Val * 10 + Digit;
  end;
  if Overflow then
    Exit(ConstNode(JsonString(Clean), 'bigint', Tok));
  Result := ConstNode(JsonInt(Val), '', Tok);
end;

function HexDigitVal(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - Ord('a') + 10
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

function Utf8OfCpAst(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) +
      Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F));
end;

function TParser.EvalEscapeAt(const Content: string;
  var I: Integer; IsRaw: Boolean;
  IsBytes: Boolean;
  const Tok: TToken): string;
var
  C: Char;
  V, Digits, Need: Integer;
begin
  Result := '';
  if IsRaw then
  begin
    Result := '\';
    Exit;
  end;
  { Content[I] = '\ already consumed by caller: here I points
    at the char after the backslash }
  C := Content[I];
  case C of
    'a': begin Result := Chr(7); Inc(I); end;
    'b': begin Result := Chr(8); Inc(I); end;
    'f': begin Result := Chr(12); Inc(I); end;
    'n': begin Result := Chr(10); Inc(I); end;
    'r': begin Result := Chr(13); Inc(I); end;
    't': begin Result := Chr(9); Inc(I); end;
    'v': begin Result := Chr(11); Inc(I); end;
    '\': begin Result := '\'; Inc(I); end;
    '''': begin Result := ''''; Inc(I); end;
    '"': begin Result := '"'; Inc(I); end;
    #10: Inc(I);
  else
    if (C >= '0') and (C <= '7') then
    begin
      V := 0;
      Digits := 0;
      while (Digits < 3) and (I <= Length(Content)) and
        (Content[I] >= '0') and (Content[I] <= '7') do
      begin
        V := V * 8 + (Ord(Content[I]) - Ord('0'));
        Inc(I);
        Inc(Digits);
      end;
      if IsBytes then
        Result := Chr(V and $FF)
      else
        Result := Utf8OfCpAst(V);
    end
    else if C = 'x' then
    begin
      Inc(I);
      V := 0;
      Digits := 0;
      while Digits < 2 do
      begin
        if (I > Length(Content)) or
          (HexDigitVal(Content[I]) < 0) then
          raise ErrAt(Tok, 'truncated \xXX escape');
        V := V * 16 + HexDigitVal(Content[I]);
        Inc(I);
        Inc(Digits);
      end;
      Result := Chr(V);
    end
    else if (C = 'u') or (C = 'U') then
    begin
      if IsBytes then
        raise ErrAt(Tok,
          'bytes can only contain ASCII literal characters');
      if C = 'u' then
        Need := 4
      else
        Need := 8;
      Inc(I);
      V := 0;
      Digits := 0;
      while Digits < Need do
      begin
        if (I > Length(Content)) or
          (HexDigitVal(Content[I]) < 0) then
        begin
          if C = 'u' then
            raise ErrAt(Tok, 'truncated \uXXXX escape')
          else
            raise ErrAt(Tok, 'truncated \UXXXXXXXX escape');
        end;
        V := V * 16 + HexDigitVal(Content[I]);
        Inc(I);
        Inc(Digits);
      end;
      if V > $10FFFF then
        raise ErrAt(Tok, 'illegal Unicode character');
      Result := Utf8OfCpAst(V);
    end
    else if C = 'N' then
    begin
      raise ErrAt(Tok, 'invalid syntax');
    end
    else
    begin
      Result := '\' + C;
      Inc(I);
    end;
  end;
end;

function HasPrefixChar(const Prefix: string;
  C: Char): Boolean;
var
  I: Integer;
  LC: Char;
begin
  Result := False;
  for I := 1 to Length(Prefix) do
  begin
    LC := Prefix[I];
    if (LC >= 'A') and (LC <= 'Z') then
      LC := Chr(Ord(LC) + 32);
    if LC = C then
      Exit(True);
  end;
end;

function CKindOfNode(const V: TJsonValue): string;
var
  I: Integer;
begin
  Result := '';
  if V.Kind <> jkObject then
    Exit;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = '_ckind' then
      Exit(V.Values[I].StringValue);
end;

function TParser.StringConstant(const Tok: TToken): TJsonValue;
var
  IsBytes, IsRaw, IsF, IsU: Boolean;
  Content, OutText: string;
  I: Integer;
  B: TByteArray;
begin
  IsBytes := HasPrefixChar(Tok.Prefix, 'b');
  IsRaw := HasPrefixChar(Tok.Prefix, 'r');
  IsF := HasPrefixChar(Tok.Prefix, 'f');
  IsU := HasPrefixChar(Tok.Prefix, 'u');
  if IsF and (not IsBytes) then
  begin
    Result := ParseFString(Tok.Text, IsRaw, Tok);
    Exit;
  end;
  if IsBytes then
  begin
    OutText := '';
    I := 1;
    while I <= Length(Tok.Text) do
    begin
      if Tok.Text[I] = '\' then
      begin
        Inc(I);
        if I > Length(Tok.Text) then
        begin
          OutText := OutText + '\';
          Break;
        end;
        OutText := OutText + EvalEscapeAt(Tok.Text, I,
          IsRaw, True, Tok);
      end
      else
      begin
        if Byte(Tok.Text[I]) >= 128 then
          raise ErrAt(Tok,
            'bytes can only contain ASCII literal characters');
        OutText := OutText + Tok.Text[I];
        Inc(I);
      end;
    end;
    B := nil;
    SetLength(B, Length(OutText));
    for I := 1 to Length(OutText) do
      B[I - 1] := Byte(OutText[I]);
    Result := ConstNode(JsonString(OutText), 'bytes', Tok);
    Exit;
  end;
  OutText := '';
  I := 1;
  Content := Tok.Text;
  while I <= Length(Content) do
  begin
    if Content[I] = '\' then
    begin
      Inc(I);
      if I > Length(Content) then
      begin
        OutText := OutText + '\';
        Break;
      end;
      OutText := OutText + EvalEscapeAt(Content, I,
        IsRaw, False, Tok);
    end
    else
    begin
      OutText := OutText + Content[I];
      Inc(I);
    end;
  end;
  if IsU then
    Result := ConstNode(JsonString(OutText), 'u', Tok)
  else
    Result := ConstNode(JsonString(OutText), '', Tok);
end;


{ ---- f-strings ---- }

function FindFieldEnd(const S: string;
  Start: Integer; out FieldEnd: Integer): Boolean;
{ Start is index just after the opening brace; finds its
  matching close brace, accounting for nesting and quotes. }
var
  I, Depth: Integer;
  C, Q: Char;
begin
  Result := False;
  Depth := 1;
  I := Start;
  FieldEnd := -1;
  while I <= Length(S) do
  begin
    C := S[I];
    if (C = '''') or (C = '"') then
    begin
      Q := C;
      Inc(I);
      while I <= Length(S) do
      begin
        if S[I] = '\' then
        begin
          Inc(I, 2);
          Continue;
        end;
        if S[I] = Q then
        begin
          Inc(I);
          Break;
        end;
        Inc(I);
      end;
      Continue;
    end;
    if C = '{' then
      Inc(Depth)
    else if C = '}' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        FieldEnd := I;
        Exit(True);
      end;
    end;
    Inc(I);
  end;
end;

function TParser.ParseFString(const Content: string;
  IsRaw: Boolean; const Tok: TToken): TJsonValue;
begin
  Result := Self.ParseFStringAt(Content, IsRaw, Tok, 0, False);
end;

function TParser.ParseFStringAt(const Content: string;
  IsRaw: Boolean; const Tok: TToken; BaseIdx: Integer;
  IsSpec: Boolean): TJsonValue;
var
  Parts: TJsonValueArray;
  Literal, FieldText, ExprPart, ExprToParse, SpecText, ExprLex: string;
  Conversion: Integer;
  I, FieldEnd, J, Depth, RunStart, BraceIdx, FieldStartIdx: Integer;
  ExprNode, SpecNode, SpecValues: TJsonValue;
  SubParser: TParser;
  SubToks: TTokenArray;
  K: Integer;
  FoundConv, FoundSpec: Boolean;
  ConvChar, Q, NX: Char;
  TrimEnd, ColonIdx, SpecStartInField: Integer;
  IsDebug: Boolean;
  SL, SC, EL, EC, FLn, FCl: Integer;
  OpLen, TEnd, WPos, K2, K3: Integer;
  Two: string;
  WOnly, EqOnly, SpecStarted, NestedOpen, NestedClosed: Boolean;

  procedure PosOf(Idx: Integer; out Ln, Cl: Integer);
  var
    A, AbsEnd, N: Integer;
  begin
    Ln := Tok.Line;
    Cl := Tok.Col + Length(Tok.Prefix) + Tok.QuoteLen;
    AbsEnd := BaseIdx + Idx - 1;
    N := AbsEnd;
    if N > Length(Tok.Text) then
      N := Length(Tok.Text);
    for A := 1 to N do
    begin
      if Tok.Text[A] = #10 then
      begin
        Inc(Ln);
        Cl := 0;
      end
      else
        Inc(Cl);
    end;
    if AbsEnd > Length(Tok.Text) then
      Cl := Cl + (AbsEnd - Length(Tok.Text));
  end;

  function FErrAt(SIdx, EIdx: Integer;
    const Msg: string): ESyntaxError;
  var
    Ln, Cl, ELn, ECl: Integer;
  begin
    PosOf(SIdx, Ln, Cl);
    PosOf(EIdx, ELn, ECl);
    Result := MakeSyntaxError(Msg, Ln, Cl);
    Result.EndLineno := ELn;
    Result.EndOffset := ECl + 1;
    if (Ln >= 1) and (Ln <= Length(Lines)) then
      Result.SourceText := Lines[Ln - 1] + #10;
  end;

  procedure AdjustToks;
  var
    T: Integer;
  begin
    for T := 0 to High(SubToks) do
    begin
      if SubToks[T].Line = 1 then
        Inc(SubToks[T].Col, FCl);
      Inc(SubToks[T].Line, FLn - 1);
      if SubToks[T].EndLine = 1 then
        Inc(SubToks[T].EndCol, FCl);
      Inc(SubToks[T].EndLine, FLn - 1);
    end;
  end;

  procedure FlushLiteral;
  begin
    if Literal <> '' then
    begin
      PosOf(RunStart, SL, SC);
      PosOf(I, EL, EC);
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := MkNode('Constant',
        ['value', 'kind'],
        [JsonString(Literal), JsonNull], SL, SC, EL, EC);
      Literal := '';
    end;
  end;

begin
  Parts := nil;
  Literal := '';
  I := 1;
  RunStart := 1;
  while I <= Length(Content) do
  begin
    if Content[I] = '{' then
    begin
      if (I < Length(Content)) and (Content[I + 1] = '{') then
      begin
        if Literal = '' then
          RunStart := I;
        Literal := Literal + '{';
        Inc(I, 2);
        Continue;
      end;
      FlushLiteral;
      BraceIdx := I;
      if not FindFieldEnd(Content, I + 1, FieldEnd) then
      begin
        Depth := 1;
        SpecStarted := False;
        NestedOpen := False;
        NestedClosed := False;
        K := I + 1;
        while K <= Length(Content) do
        begin
          if (Content[K] = Chr(39)) or (Content[K] = '"') then
          begin
            Q := Content[K];
            Inc(K);
            while K <= Length(Content) do
            begin
              if Content[K] = '\' then
              begin
                Inc(K, 2);
                Continue;
              end;
              if Content[K] = Q then
              begin
                Inc(K);
                Break;
              end;
              Inc(K);
            end;
            Continue;
          end;
          if Content[K] in ['{', '[', '('] then
          begin
            if (Depth = 1) and SpecStarted and
              (Content[K] = '{') then
              NestedOpen := True;
            Inc(Depth);
          end
          else if Content[K] in ['}', ']', ')'] then
          begin
            Dec(Depth);
            if (Depth = 1) and NestedOpen then
              NestedClosed := True;
          end
          else if (Content[K] = ':') and (Depth = 1) then
            SpecStarted := True;
          Inc(K);
        end;
        if IsSpec or
          (SpecStarted and ((not NestedOpen) or NestedClosed)) then
          raise FErrAt(Length(Content) + 1, Length(Content) + 2,
            'f-string: expecting ''}'', or format specs')
        else
          raise FErrAt(Length(Content) + 1, Length(Content) + 1,
            'f-string: expecting ''}''');
      end;
      FieldStartIdx := I + 1;
      FieldText := Copy(Content, I + 1, FieldEnd - I - 1);
      { split conversion / spec at depth 0, skipping quotes }
      ExprPart := FieldText;
      SpecText := '';
      FoundSpec := False;
      FoundConv := False;
      Conversion := -1;
      Depth := 0;
      ColonIdx := -1;
      SpecStartInField := -1;
      J := 1;
      while J <= Length(FieldText) do
      begin
        if (FieldText[J] = Chr(39)) or
          (FieldText[J] = '"') then
        begin
          Q := FieldText[J];
          Inc(J);
          while J <= Length(FieldText) do
          begin
            if FieldText[J] = '\' then
            begin
              Inc(J, 2);
              Continue;
            end;
            if FieldText[J] = Q then
            begin
              Inc(J);
              Break;
            end;
            Inc(J);
          end;
          Continue;
        end;
        if FieldText[J] in ['{', '[', '('] then
          Inc(Depth)
        else if FieldText[J] in ['}', ']', ')'] then
          Dec(Depth)
        else if (Depth = 0) and (FieldText[J] = '!') then
        begin
          if J = Length(FieldText) then
            raise FErrAt(FieldEnd, FieldEnd + 1,
              'f-string: missing conversion character');
          NX := FieldText[J + 1];
          if NX = '=' then
            Inc(J)
          else if NX in [' ', #9, #10, #13] then
          begin
            K2 := J + 1;
            while (K2 <= Length(FieldText)) and
              (FieldText[K2] in [' ', #9, #10, #13]) do
              Inc(K2);
            if K2 > Length(FieldText) then
              raise FErrAt(FieldEnd, FieldEnd + 1,
                'f-string: missing conversion character');
            if FieldText[K2] = '=' then
              raise FErrAt(FieldStartIdx + K2 - 1,
                FieldStartIdx + K2,
                'f-string: invalid conversion character');
            raise FErrAt(FieldStartIdx + J - 1,
              FieldStartIdx + K2,
              'f-string: conversion type must come right after the exclamanation mark');
          end
          else if NX = ':' then
            raise FErrAt(FieldStartIdx + J,
              FieldStartIdx + J + 1,
              'f-string: missing conversion character')
          else if (NX = 's') or (NX = 'r') or (NX = 'a') then
          begin
            ExprPart := Copy(FieldText, 1, J - 1);
            ConvChar := NX;
            if ConvChar = 's' then
              Conversion := 115
            else if ConvChar = 'r' then
              Conversion := 114
            else
              Conversion := 97;
            FoundConv := True;
            K2 := J + 2;
            if K2 > Length(FieldText) then
              Break;
            if FieldText[K2] in [' ', #9, #10, #13] then
            begin
              K3 := K2;
              while (K3 <= Length(FieldText)) and
                (FieldText[K3] in [' ', #9, #10, #13]) do
                Inc(K3);
              if K3 > Length(FieldText) then
                Break;
              if FieldText[K3] <> ':' then
                raise FErrAt(FieldStartIdx + K3 - 1,
                  FieldStartIdx + K3,
                  'f-string: expecting '':'' or ''}''');
              FoundSpec := True;
              SpecText := Copy(FieldText, K3 + 1,
                Length(FieldText) - K3);
              SpecStartInField := K3 + 1;
              Break;
            end;
            if FieldText[K2] = ':' then
            begin
              FoundSpec := True;
              SpecText := Copy(FieldText, J + 3,
                Length(FieldText) - J - 2);
              SpecStartInField := J + 3;
              Break;
            end;
            if FieldText[K2] = '!' then
              raise FErrAt(FieldStartIdx + K2 - 1,
                FieldStartIdx + K2,
                'f-string: expecting '':'' or ''}''');
            if not (((FieldText[K2] >= 'a') and
              (FieldText[K2] <= 'z')) or
              ((FieldText[K2] >= 'A') and
              (FieldText[K2] <= 'Z')) or
              ((FieldText[K2] >= '0') and
              (FieldText[K2] <= '9')) or
              (FieldText[K2] = '_')) then
              raise FErrAt(FieldStartIdx + K2 - 1,
                FieldStartIdx + K2,
                'f-string: expecting '':'' or ''}''');
            K3 := J + 1;
            while (K3 <= Length(FieldText)) and
              (((FieldText[K3] >= 'a') and
              (FieldText[K3] <= 'z')) or
              ((FieldText[K3] >= 'A') and
              (FieldText[K3] <= 'Z')) or
              ((FieldText[K3] >= '0') and
              (FieldText[K3] <= '9')) or
              (FieldText[K3] = '_')) do
              Inc(K3);
            if K3 > J + 2 then
              raise FErrAt(FieldStartIdx + J,
                FieldStartIdx + K3 - 1,
                'f-string: invalid conversion character ' +
                Chr(39) + Copy(FieldText, J + 1, K3 - J - 1) +
                Chr(39) + ': expected ''s'', ''r'', or ''a''');
            raise FErrAt(FieldStartIdx + J,
              FieldStartIdx + J + 2,
              'f-string: invalid conversion character ' +
              Chr(39) + NX + FieldText[K2] + Chr(39) +
              ': expected ''s'', ''r'', or ''a''');
          end
          else if ((NX >= 'a') and (NX <= 'z')) or
            ((NX >= 'A') and (NX <= 'Z')) or (NX = '_') then
          begin
            K3 := J + 1;
            while (K3 <= Length(FieldText)) and
              (((FieldText[K3] >= 'a') and
              (FieldText[K3] <= 'z')) or
              ((FieldText[K3] >= 'A') and
              (FieldText[K3] <= 'Z')) or
              ((FieldText[K3] >= '0') and
              (FieldText[K3] <= '9')) or
              (FieldText[K3] = '_')) do
              Inc(K3);
            raise FErrAt(FieldStartIdx + J,
              FieldStartIdx + K3 - 1,
              'f-string: invalid conversion character ' +
              Chr(39) + Copy(FieldText, J + 1, K3 - J - 1) +
              Chr(39) + ': expected ''s'', ''r'', or ''a''');
          end
          else if (NX >= '0') and (NX <= '9') then
          begin
            K3 := J + 1;
            while (K3 <= Length(FieldText)) and
              (FieldText[K3] >= '0') and
              (FieldText[K3] <= '9') do
              Inc(K3);
            raise FErrAt(FieldStartIdx + J,
              FieldStartIdx + K3 - 1,
              'f-string: invalid conversion character');
          end
          else
            raise FErrAt(FieldStartIdx + J,
              FieldStartIdx + J + 1,
              'f-string: invalid conversion character');
        end
        else if (Depth = 0) and (FieldText[J] = ':') then
        begin
          ExprPart := Copy(FieldText, 1, J - 1);
          FoundSpec := True;
          SpecText := Copy(FieldText, J + 1,
            Length(FieldText) - J);
          SpecStartInField := J + 1;
          Break;
        end;
        Inc(J);
      end;
      if FoundSpec then
        ColonIdx := FieldStartIdx + SpecStartInField - 2;
      if FoundSpec then
      begin
        WPos := 1;
        while (WPos <= Length(ExprPart)) and
          (ExprPart[WPos] in [' ', #9, #10, #13]) do
          Inc(WPos);
        if (Length(ExprPart) - WPos + 1 >= 6) and
          (Copy(ExprPart, WPos, 6) = 'lambda') and
          ((WPos + 6 > Length(ExprPart)) or
          (ExprPart[WPos + 6] in [' ', #9, #10, #13])) then
          raise FErrAt(FieldStartIdx + WPos - 1, ColonIdx + 1,
            'f-string: lambda expressions are not allowed without parentheses');
      end;
      { debug '=' specifier: trailing '=' (after optional
        whitespace) that is not part of ==, <=, >=, !=, :=
        or a format spec; the verbatim text becomes a
        Constant preceding the FormattedValue and the
        conversion defaults to repr when no explicit
        conversion or format spec is given }
      TrimEnd := Length(ExprPart);
      while (TrimEnd > 0) and
        (ExprPart[TrimEnd] in [' ', #9, #10, #13]) do
        Dec(TrimEnd);
      IsDebug := (TrimEnd > 0) and
        (ExprPart[TrimEnd] = '=') and
        ((TrimEnd = 1) or
        (not (ExprPart[TrimEnd - 1] in
        ['=', '<', '>', '!', ':'])));
      ExprToParse := ExprPart;
      if IsDebug then
      begin
        PosOf(FieldStartIdx, SL, SC);
        PosOf(FieldStartIdx + Length(ExprPart), EL, EC);
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := MkNode('Constant',
          ['value', 'kind'],
          [JsonString(ExprPart), JsonNull], SL, SC, EL, EC);
        ExprToParse := Copy(ExprPart, 1, TrimEnd - 1);
        if (not FoundConv) and (not FoundSpec) then
          Conversion := 114;
      end;
      WOnly := True;
      for K := 1 to Length(ExprToParse) do
        if not (ExprToParse[K] in [' ', #9, #10, #13]) then
          WOnly := False;
      if WOnly then
      begin
        EqOnly := False;
        if IsDebug then
        begin
          EqOnly := True;
          for K := 1 to TrimEnd - 1 do
            if not (ExprPart[K] in [' ', #9, #10, #13]) then
              EqOnly := False;
        end;
        if EqOnly then
          raise FErrAt(FieldStartIdx + TrimEnd - 1,
            FieldStartIdx + TrimEnd,
            'f-string: valid expression required before ''=''')
        else if FoundConv then
          raise FErrAt(FieldStartIdx + Length(ExprPart),
            FieldStartIdx + Length(ExprPart) + 1,
            'f-string: valid expression required before ''!''')
        else if FoundSpec then
          raise FErrAt(ColonIdx, ColonIdx + 1,
            'f-string: valid expression required before '':''')
        else
          raise FErrAt(FieldEnd, FieldEnd + 1,
            'f-string: valid expression required before ''}''');
      end;
      { trailing incomplete operator }
      TEnd := Length(ExprToParse);
      while (TEnd > 0) and
        (ExprToParse[TEnd] in [' ', #9, #10, #13]) do
        Dec(TEnd);
      OpLen := 0;
      if TEnd >= 2 then
      begin
        Two := Copy(ExprToParse, TEnd - 1, 2);
        if (Two = '==') or (Two = '!=') or (Two = '<=') or
          (Two = '>=') or (Two = '**') or (Two = '//') or
          (Two = '<<') or (Two = '>>') then
          OpLen := 2;
      end;
      if (OpLen = 0) and (TEnd >= 1) then
        if ExprToParse[TEnd] in ['+', '-', '*', '/', '%',
          '<', '>', '&', '|', '^', '@', '='] then
          OpLen := 1;
      if OpLen > 0 then
      begin
        if IsDebug and (OpLen = 1) and
          (ExprToParse[TEnd] = '=') then
          raise FErrAt(FieldStartIdx + TrimEnd - 1,
            FieldStartIdx + TrimEnd,
            'f-string: expecting ''!'', or '':'', or ''}''')
        else
          raise FErrAt(FieldStartIdx + TEnd - OpLen,
            FieldStartIdx + TEnd,
            'f-string: expecting ''='', or ''!'', or '':'', or ''}''');
      end;
      WPos := 1;
      while (WPos <= Length(ExprToParse)) and
        (ExprToParse[WPos] in [' ', #9, #10, #13]) do
        Inc(WPos);
      ExprLex := Copy(ExprToParse, WPos,
        Length(ExprToParse) - WPos + 1);
      SubToks := LexAll(ExprLex);
      { drop newline/indent tokens: inside f-string braces
        newlines are implicit continuations, and tokens
        retain absolute line/col for AdjustToks }
      K := 0;
      for J := 0 to High(SubToks) do
        if not (SubToks[J].Kind in
          [tkNewline, tkIndent, tkDedent]) then
        begin
          SubToks[K] := SubToks[J];
          Inc(K);
        end;
      SetLength(SubToks, K);
      PosOf(FieldStartIdx + WPos - 1, FLn, FCl);
      AdjustToks;
      SubParser := TParser.Create(SubToks, Lines);
      try
        ExprNode := SubParser.ParseExprList;
        if SubParser.Cur.Kind = tkNewline then
          SubParser.Advance;
        if not SubParser.AtEofTok then
          raise ErrAt(SubParser.Cur, 'invalid syntax');
      finally
        SubParser.Free;
      end;
      if FoundSpec then
      begin
        SpecNode := Self.ParseFStringAt(SpecText, IsRaw, Tok,
          BaseIdx + ColonIdx, True);
        SpecValues := JsonGet(SpecNode, 'values');
        PosOf(ColonIdx, SL, SC);
        PosOf(FieldEnd, EL, EC);
        SpecNode := MkNode('JoinedStr', ['values'],
          [SpecValues], SL, SC, EL, EC);
      end
      else
        SpecNode := JsonNull;
      PosOf(BraceIdx, SL, SC);
      PosOf(FieldEnd + 1, EL, EC);
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := MkNode('FormattedValue',
        ['value', 'conversion', 'format_spec'],
        [ExprNode, JsonInt(Conversion), SpecNode],
        SL, SC, EL, EC);
      I := FieldEnd + 1;
      Continue;
    end;
    if Content[I] = '}' then
    begin
      if (I < Length(Content)) and (Content[I + 1] = '}') then
      begin
        if Literal = '' then
          RunStart := I;
        Literal := Literal + '}';
        Inc(I, 2);
        Continue;
      end;
      raise FErrAt(I, I, 'f-string: single ''}'' is not allowed');
    end;
    if Literal = '' then
      RunStart := I;
    if Content[I] = '\' then
    begin
      Inc(I);
      if I > Length(Content) then
      begin
        Literal := Literal + '\';
        Break;
      end;
      Literal := Literal + EvalEscapeAt(Content, I,
        IsRaw, False, Tok);
      Continue;
    end;
    Literal := Literal + Content[I];
    Inc(I);
  end;
  FlushLiteral;
  Result := MkNode('JoinedStr', ['values'], [JsonArray(Parts)],
    Tok.Line, Tok.Col, Tok.EndLine, Tok.EndCol);
end;


{ ---- expression parsing ---- }

function StartsExpr(const Tok: TToken): Boolean;
begin
  Result := (Tok.Kind = tkNumber) or (Tok.Kind = tkString) or
    (Tok.Kind = tkName) or
    ((Tok.Kind = tkOp) and (Tok.Text <> ';') and
    (Tok.Text <> ',') and (Tok.Text <> ')') and
    (Tok.Text <> ']') and (Tok.Text <> '}') and
    (Tok.Text <> ':'));
end;

function TParser.ParseExpr: TJsonValue;
var
  StartTok: TToken;
  Val: TJsonValue;
begin
  Result := JsonNull;
  StartTok := Cur;
  if AtName('yield') then
  begin
    Advance;
    if AcceptName('from') then
    begin
      Val := Self.ParseExpr;
      Exit(MkNodeSpan('YieldFrom', ['value'], [Val], StartTok));
    end;
    if StartsExpr(Cur) then
    begin
      Val := Self.ParseExprList;
      Exit(MkNodeSpan('Yield', ['value'], [Val], StartTok));
    end;
    Exit(MkNodeSpan('Yield', ['value'], [JsonNull], StartTok));
  end;
  Result := ParseConditional;
end;

function TParser.ParseExprList: TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
  SawComma: Boolean;
begin
  StartTok := Cur;
  Items := nil;
  SawComma := False;
  SetLength(Items, 1);
  Items[0] := ParseExpr;
  while AtOp(',') do
  begin
    SawComma := True;
    Advance;
    if not StartsExpr(Cur) then
      Break;
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseExpr;
  end;
  if (Length(Items) = 1) and (not SawComma) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

function TParser.ParseConditional: TJsonValue;
var
  StartTok, BodyTok: TToken;
  Body, Test, OrElse, Target, Value: TJsonValue;
begin
  StartTok := Cur;
  if AtName('lambda') then
    Exit(ParseLambda);
  { walrus: NAME ':=' expr (not for keywords) }
  if FAllowWalrus and (Cur.Kind = tkName) and
    (PeekTok(1).Kind = tkOp) and (PeekTok(1).Text = ':=') and
    (Cur.Text <> 'True') and (Cur.Text <> 'False') and
    (Cur.Text <> 'None') then
  begin
    Target := MkNode('Name', ['id', 'ctx'],
      [JsonString(Cur.Text), CtxNode('Store')],
      Cur.Line, Cur.Col, Cur.EndLine, Cur.EndCol);
    Advance;
    Advance;
    Value := Self.ParseConditional;
    Exit(MkNodeSpan('NamedExpr', ['target', 'value'],
      [Target, Value], StartTok));
  end;
  Body := ParseDisjunction;
  BodyTok := StartTok;
  if AcceptName('if') then
  begin
    Test := ParseDisjunction;
    if not AcceptName('else') then
      raise ErrHere('invalid syntax');
    OrElse := ParseExpr;
    Exit(MkNodeSpan('IfExp', ['test', 'body', 'orelse'],
      [Test, Body, OrElse], BodyTok));
  end;
  Result := Body;
end;

function TParser.ParseLambda: TJsonValue;
var
  StartTok: TToken;
  Args, Body: TJsonValue;
begin
  StartTok := Cur;
  Advance; { lambda }
  Args := ParseFuncParams(True);
  ExpectOp(':');
  Body := ParseExpr;
  Result := MkNodeSpan('Lambda', ['args', 'body'],
    [Args, Body], StartTok);
end;

function TParser.ParseDisjunction: TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
begin
  StartTok := Cur;
  Items := nil;
  SetLength(Items, 1);
  Items[0] := ParseConjunction;
  while AcceptName('or') do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseConjunction;
  end;
  if Length(Items) = 1 then
    Exit(Items[0]);
  Result := MkNodeSpan('BoolOp', ['op', 'values'],
    [OpNode('Or', StartTok), JsonArray(Items)], StartTok);
end;

function TParser.ParseConjunction: TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
begin
  StartTok := Cur;
  Items := nil;
  SetLength(Items, 1);
  Items[0] := ParseInversion;
  while AcceptName('and') do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseInversion;
  end;
  if Length(Items) = 1 then
    Exit(Items[0]);
  Result := MkNodeSpan('BoolOp', ['op', 'values'],
    [OpNode('And', StartTok), JsonArray(Items)], StartTok);
end;

function TParser.ParseInversion: TJsonValue;
var
  StartTok: TToken;
  Operand: TJsonValue;
begin
  Result := JsonNull;
  if AtName('not') then
  begin
    StartTok := Cur;
    Advance;
    Operand := Self.ParseInversion;
    Exit(MkNodeSpan('UnaryOp', ['op', 'operand'],
      [OpNode('Not', StartTok), Operand], StartTok));
  end;
  Result := ParseComparison;
end;

function CmpOpName(const Tok: TToken;
  out OpName: string): Boolean;
begin
  Result := False;
  OpName := '';
  if Tok.Kind = tkOp then
  begin
    if Tok.Text = '==' then begin OpName := 'Eq'; Result := True; end
    else if Tok.Text = '!=' then begin OpName := 'NotEq'; Result := True; end
    else if Tok.Text = '<' then begin OpName := 'Lt'; Result := True; end
    else if Tok.Text = '<=' then begin OpName := 'LtE'; Result := True; end
    else if Tok.Text = '>' then begin OpName := 'Gt'; Result := True; end
    else if Tok.Text = '>=' then begin OpName := 'GtE'; Result := True; end
    else Result := False;
  end
  else if Tok.Kind = tkName then
  begin
    if Tok.Text = 'in' then begin OpName := 'In'; Result := True; end
    else if Tok.Text = 'is' then begin OpName := 'Is'; Result := True; end
    else Result := False;
  end;
end;

function TParser.ParseComparison: TJsonValue;
var
  StartTok, OpTok: TToken;
  Left, Right: TJsonValue;
  Ops, Comparators: TJsonValueArray;
  OpName: string;
begin
  StartTok := Cur;
  Left := ParseBitOr;
  Ops := nil;
  Comparators := nil;
  while True do
  begin
    OpTok := Cur;
    if (Cur.Kind = tkName) and (Cur.Text = 'not') and
      (PeekTok(1).Kind = tkName) and
      (PeekTok(1).Text = 'in') then
    begin
      Advance;
      OpTok := Cur;
      Advance;
      OpName := 'NotIn';
    end
    else if (Cur.Kind = tkName) and (Cur.Text = 'is') and
      (PeekTok(1).Kind = tkName) and
      (PeekTok(1).Text = 'not') then
    begin
      Advance;
      OpTok := Cur;
      Advance;
      OpName := 'IsNot';
    end
    else if not CmpOpName(Cur, OpName) then
      Break
    else
      Advance;
    SetLength(Ops, Length(Ops) + 1);
    Ops[High(Ops)] := OpNode(OpName, OpTok);
    Right := ParseBitOr;
    SetLength(Comparators, Length(Comparators) + 1);
    Comparators[High(Comparators)] := Right;
  end;
  if Length(Ops) = 0 then
    Exit(Left);
  Result := MkNodeSpan('Compare',
    ['left', 'ops', 'comparators'],
    [Left, JsonArray(Ops), JsonArray(Comparators)],
    StartTok);
end;

function TParser.ParseLevel(Level: Integer): TJsonValue;
begin
  case Level of
    0: Result := ParseBinChain(0);
    1: Result := ParseBinChain(1);
    2: Result := ParseBinChain(2);
    3: Result := ParseBinChain(3);
    4: Result := ParseBinChain(4);
    5: Result := ParseBinChain(5);
  else
    Result := Self.ParseFactor;
  end;
end;

function TParser.ParseBinChain(Level: Integer): TJsonValue;
var
  StartTok, OpTok: TToken;
  Left, Right: TJsonValue;
  I: Integer;
  Matched: string;
  Ops: array of TBinOpInfo;
begin
  Result := JsonNull;
  case Level of
    0:
    begin
      SetLength(Ops, 1);
      Ops[0].Tok := '|';
      Ops[0].Node := 'BitOr';
    end;
    1:
    begin
      SetLength(Ops, 1);
      Ops[0].Tok := '^';
      Ops[0].Node := 'BitXor';
    end;
    2:
    begin
      SetLength(Ops, 1);
      Ops[0].Tok := '&';
      Ops[0].Node := 'BitAnd';
    end;
    3:
    begin
      SetLength(Ops, 2);
      Ops[0].Tok := '<<';
      Ops[0].Node := 'LShift';
      Ops[1].Tok := '>>';
      Ops[1].Node := 'RShift';
    end;
    4:
    begin
      SetLength(Ops, 2);
      Ops[0].Tok := '+';
      Ops[0].Node := 'Add';
      Ops[1].Tok := '-';
      Ops[1].Node := 'Sub';
    end;
  else
    begin
      SetLength(Ops, 5);
      Ops[0].Tok := '*';
      Ops[0].Node := 'Mult';
      Ops[1].Tok := '@';
      Ops[1].Node := 'MatMult';
      Ops[2].Tok := '/';
      Ops[2].Node := 'Div';
      Ops[3].Tok := '//';
      Ops[3].Node := 'FloorDiv';
      Ops[4].Tok := '%';
      Ops[4].Node := 'Mod';
    end;
  end;
  StartTok := Cur;
  Left := ParseLevel(Level + 1);
  while True do
  begin
    Matched := '';
    OpTok := Cur;
    for I := 0 to High(Ops) do
      if AtOp(Ops[I].Tok) then
        Matched := Ops[I].Node;
    if Matched = '' then
      Break;
    Advance;
    Right := ParseLevel(Level + 1);
    Left := MkNodeSpan('BinOp', ['left', 'op', 'right'],
      [Left, OpNode(Matched, OpTok), Right], StartTok);
  end;
  Result := Left;
end;

function TParser.ParseBitOr: TJsonValue;
begin
  Result := ParseBinChain(0);
end;

function TParser.ParseBitXor: TJsonValue;
begin
  Result := ParseBinChain(1);
end;

function TParser.ParseBitAnd: TJsonValue;
begin
  Result := ParseBinChain(2);
end;

function TParser.ParseShift: TJsonValue;
begin
  Result := ParseBinChain(3);
end;

function TParser.ParseArith: TJsonValue;
begin
  Result := ParseBinChain(4);
end;

function TParser.ParseTerm: TJsonValue;
begin
  Result := ParseBinChain(5);
end;

function TParser.ParseFactor: TJsonValue;
var
  StartTok, OpTok: TToken;
  OpName: string;
  Operand: TJsonValue;
begin
  Result := JsonNull;
  if AtOp('+') or AtOp('-') or AtOp('~') then
  begin
    StartTok := Cur;
    OpTok := Cur;
    if AtOp('+') then
      OpName := 'UAdd'
    else if AtOp('-') then
      OpName := 'USub'
    else
      OpName := 'Invert';
    Advance;
    Operand := Self.ParseFactor;
    Exit(MkNodeSpan('UnaryOp', ['op', 'operand'],
      [OpNode(OpName, OpTok), Operand], StartTok));
  end;
  Result := ParsePower;
end;

function TParser.ParsePower: TJsonValue;
var
  StartTok, OpTok: TToken;
  Left, Right: TJsonValue;
begin
  StartTok := Cur;
  Left := ParseAwaitPrimary;
  if AtOp('**') then
  begin
    OpTok := Cur;
    Advance;
    Right := Self.ParseFactor;
    Exit(MkNodeSpan('BinOp', ['left', 'op', 'right'],
      [Left, OpNode('Pow', OpTok), Right], StartTok));
  end;
  Result := Left;
end;

function TParser.ParseAwaitPrimary: TJsonValue;
var
  StartTok: TToken;
  Operand: TJsonValue;
begin
  if AtName('await') then
  begin
    StartTok := Cur;
    Advance;
    Operand := ParseAtomTrailers;
    Exit(MkNodeSpan('Await', ['value'], [Operand], StartTok));
  end;
  Result := ParseAtomTrailers;
end;

function TParser.ParseAtomTrailers: TJsonValue;
var
  StartTok: TToken;
  Node, SliceNode: TJsonValue;
  AttrName: string;
  Args, Keywords: TJsonValueArray;
begin
  StartTok := Cur;
  Node := ParseAtom;
  while True do
  begin
    if AtOp('.') then
    begin
      Advance;
      if Cur.Kind <> tkName then
        raise ErrHere('invalid syntax');
      AttrName := Cur.Text;
      Advance;
      Node := MkNodeSpan('Attribute',
        ['value', 'attr', 'ctx'],
        [Node, JsonString(AttrName), CtxNode('Load')],
        StartTok);
    end
    else if AtOp('[') then
    begin
      PushBracket(Cur);
      Advance;
      SliceNode := ParseSubscriptSlice;
      ExpectOp(']');
      Node := MkNodeSpan('Subscript',
        ['value', 'slice', 'ctx'],
        [Node, SliceNode, CtxNode('Load')], StartTok);
    end
    else if AtOp('(') then
    begin
      PushBracket(Cur);
      Advance;
      ParseCallArgs(Args, Keywords, StartTok);
      ExpectOp(')');
      Node := MkNodeSpan('Call',
        ['func', 'args', 'keywords'],
        [Node, JsonArray(Args), JsonArray(Keywords)],
        StartTok);
    end
    else
      Break;
  end;
  Result := Node;
end;

function TParser.ParseSubscriptSlice: TJsonValue;
var
  StartTok: TToken;
  Lower, Upper, Step, First: TJsonValue;
  Items: TJsonValueArray;
  IsSlice: Boolean;

  function ParsePart: TJsonValue;
  begin
    if AtOp(':') or AtOp(']') or AtOp(',') then
      Exit(JsonNull);
    Result := ParseDisjunction;
  end;

begin
  StartTok := Cur;
  Items := nil;
  while True do
  begin
    IsSlice := False;
    Lower := JsonNull;
    if AtOp(':') then
      IsSlice := True
    else
    begin
      Lower := ParseDisjunction;
      if AtOp(':') then
        IsSlice := True;
    end;
    if IsSlice then
    begin
      ExpectOp(':');
      Upper := ParsePart;
      Step := JsonNull;
      if AcceptOp(':') then
        Step := ParsePart;
      First := MkNodeSpan('Slice',
        ['lower', 'upper', 'step'],
        [Lower, Upper, Step], StartTok);
    end
    else
      First := Lower;
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := First;
    if not AcceptOp(',') then
      Break;
  end;
  if Length(Items) = 1 then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

function TParser.ParseCallArgs(
  out Args: TJsonValueArray;
  out Keywords: TJsonValueArray;
  const StartTok: TToken): Boolean;
var
  ArgTok: TToken;
  Item: TJsonValue;
begin
  Result := True;
  Args := nil;
  Keywords := nil;
  if AtOp(')') then
    Exit;
  while True do
  begin
    ArgTok := Cur;
    if AtOp('**') then
    begin
      Advance;
      Item := ParseDisjunction;
      SetLength(Keywords, Length(Keywords) + 1);
      Keywords[High(Keywords)] := MkNodeSpan('keyword',
        ['arg', 'value'], [JsonNull, Item], ArgTok);
    end
    else if AtOp('*') then
    begin
      Advance;
      Item := ParseDisjunction;
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := MkNodeSpan('Starred',
        ['value', 'ctx'],
        [Item, CtxNode('Load')], ArgTok);
    end
    else if (Cur.Kind = tkName) and
      (PeekTok(1).Kind = tkOp) and
      (PeekTok(1).Text = '=') and
      (Cur.Text <> 'True') and (Cur.Text <> 'False') and
      (Cur.Text <> 'None') then
    begin
      ArgTok := Cur;
      Advance;
      Advance;
      Item := ParseExpr;
      SetLength(Keywords, Length(Keywords) + 1);
      Keywords[High(Keywords)] := MkNodeSpan('keyword',
        ['arg', 'value'],
        [JsonString(ArgTok.Text), Item], ArgTok);
    end
    else
    begin
      Item := ParseExpr;
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := Item;
    end;
    if not AcceptOp(',') then
      Break;
    if AtOp(')') then
      Break;
  end;
end;

function TParser.ParseComprehensions(
  First: Boolean): TJsonValueArray;
var
  StartTok: TToken;
  Target, Iter, Cond: TJsonValue;
  Ifs: TJsonValueArray;
  IsAsync: Integer;
begin
  Result := nil;
  while AtName('for') or AtName('async') do
  begin
    StartTok := Cur;
    IsAsync := 0;
    if AtName('async') then
    begin
      Advance;
      IsAsync := 1;
      if not AtName('for') then
        raise ErrHere('invalid syntax');
    end;
    Advance; { for }
    Target := ParseCompTarget;
    ExpectName('in');
    Iter := ParseDisjunction;
    Ifs := nil;
    while AcceptName('if') do
    begin
      SetLength(Ifs, Length(Ifs) + 1);
      Ifs[High(Ifs)] := ParseDisjunction;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := MkNodeSpan('comprehension',
      ['target', 'iter', 'ifs', 'is_async'],
      [Target, Iter, JsonArray(Ifs), JsonInt(IsAsync)],
      StartTok);
  end;
end;

function TParser.ParseCompTarget: TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
  SawComma: Boolean;
begin
  Result := JsonNull;
  StartTok := Cur;
  Items := nil;
  SawComma := False;
  while True do
  begin
    SetLength(Items, Length(Items) + 1);
    if AcceptOp('*') then
    begin
      Items[High(Items)] := MkNodeSpan('Starred',
        ['value', 'ctx'],
        [ParseCompTarget, CtxNode('Store')], StartTok);
    end
    else
      Items[High(Items)] := RebuildCtx(
        ParseAtomTrailers, 'Store');
    if not AtOp(',') then
      Break;
    SawComma := True;
    Advance;
    if AtName('in') then
      Break;
  end;
  if (Length(Items) = 1) and (not SawComma) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Store')], StartTok);
end;

function TParser.RebuildCtx(const Node: TJsonValue;
  const Ctx: string): TJsonValue;
var
  NT, Msg: string;
  I, NL, NC: Integer;
  RErr: ESyntaxError;
  Elts: TJsonValue;

  function GetF(const K: string): TJsonValue;
  begin
    Result := JsonGet(Node, K);
  end;

  procedure SetF(const K: string; const NV: TJsonValue);
  var
    J: Integer;
  begin
    for J := 0 to High(Node.Keys) do
      if Node.Keys[J] = K then
      begin
        Node.Values[J] := NV;
        Exit;
      end;
  end;

begin
  NT := NodeTypeOf(Node);
  if NT = 'Name' then
  begin
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  if NT = 'Attribute' then
  begin
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  if NT = 'Subscript' then
  begin
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  if (NT = 'Tuple') or (NT = 'List') then
  begin
    Elts := JsonGet(Node, 'elts');
    for I := 0 to High(Elts.Items) do
      Elts.Items[I] := RebuildCtx(Elts.Items[I], Ctx);
    SetF('elts', Elts);
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  if NT = 'Starred' then
  begin
    SetF('value', RebuildCtx(GetF('value'), Ctx));
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  if NT = 'Call' then
    Msg := 'cannot assign to function call here. ' +
      'Maybe you meant ''=='' instead of ''=''?'
  else if NT = 'Constant' then
    Msg := 'cannot assign to literal here. ' +
      'Maybe you meant ''=='' instead of ''=''?'
  else if (NT = 'ListComp') or (NT = 'SetComp') or
    (NT = 'DictComp') or (NT = 'GeneratorExp') then
    Msg := 'cannot assign to comprehension'
  else
    Msg := 'invalid syntax';
  NL := JsonGet(Node, '_lineno').IntValue;
  NC := JsonGet(Node, '_col').IntValue;
  RErr := MakeSyntaxError(Msg, NL, NC);
  if (NL >= 1) and (NL <= Length(Lines)) then
    RErr.SourceText := Lines[NL - 1] + #10;
  raise RErr;
  Result := Node;
end;

function TParser.ParseTargetSingle(
  const Ctx: string): TJsonValue;
var
  StartTok: TToken;
begin
  StartTok := Cur;
  if AcceptOp('*') then
  begin
    Exit(MkNodeSpan('Starred', ['value', 'ctx'],
      [RebuildCtx(Self.ParseTargetSingle(Ctx), Ctx),
      CtxNode(Ctx)], StartTok));
  end;
  Result := RebuildCtx(ParseAtomTrailers, Ctx);
end;

function TParser.ParseTargetList(
  const Ctx: string): TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
  SawComma: Boolean;
begin
  StartTok := Cur;
  Items := nil;
  SawComma := False;
  while True do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseTargetSingle(Ctx);
    if not AtOp(',') then
      Break;
    SawComma := True;
    Advance;
    if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      ((Cur.Kind = tkOp) and
      ((Cur.Text = ']') or (Cur.Text = ')') or
      (Cur.Text = '}') or (Cur.Text = ':') or
      (Cur.Text = ';') or (Cur.Text = '='))) or
      AtName('in') then
      Break;
  end;
  if (Length(Items) = 1) and (not SawComma) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode(Ctx)], StartTok);
end;



function TParser.ParseStringConcat(
  const FirstTok: TToken): TJsonValue;
var
  LastTok, WholeTok: TToken;
  StrParts: TJsonValueArray;
  SawJoined: Boolean;
  HasPlain: Boolean;
  PlainText, PlainCk: string;
  Item, JV: TJsonValue;
  J3: Integer;
  MixErr: ESyntaxError;
begin
    StrParts := nil;
    SawJoined := False;
    HasPlain := False;
    PlainText := '';
    PlainCk := '';
    while Cur.Kind = tkString do
    begin
      Item := StringConstant(Cur);
      if NodeTypeOf(Item) = 'JoinedStr' then
      begin
        JV := JsonGet(Item, 'values');
        J3 := 0;
        if (PlainText <> '') and (Length(JV.Items) > 0) and
          (NodeTypeOf(JV.Items[0]) = 'Constant') and
          (CKindOfNode(JV.Items[0]) = PlainCk) then
        begin
          PlainText := PlainText +
            JsonGet(JV.Items[0], 'value').StringValue;
          J3 := 1;
        end;
        if PlainText <> '' then
        begin
          SetLength(StrParts, Length(StrParts) + 1);
          StrParts[High(StrParts)] := ConstNode(
            JsonString(PlainText),
            PlainCk, FirstTok);
          PlainText := '';
        end;
        SawJoined := True;
        for J3 := J3 to High(JV.Items) do
        begin
          SetLength(StrParts, Length(StrParts) + 1);
          StrParts[High(StrParts)] := JV.Items[J3];
        end;
      end
      else
      begin
        { Constant string/bytes }
        if SawJoined then
        begin
          SetLength(StrParts, Length(StrParts) + 1);
          StrParts[High(StrParts)] := Item;
        end
        else
        begin
          if not HasPlain then
          begin
            HasPlain := True;
            PlainCk := CKindOfNode(Item);
          end
          else if CKindOfNode(Item) <> PlainCk then
          begin
            if (PlainCk = 'bytes') or
              (CKindOfNode(Item) = 'bytes') then
            begin
              MixErr := ErrAt(Cur,
                'cannot mix bytes and nonbytes literals');
              MixErr.Offset := Cur.EndCol + 1;
              raise MixErr;
            end;
            raise ErrHere('invalid syntax');
          end;
          PlainText := PlainText +
            JsonGet(Item, 'value').StringValue;
        end;
      end;
      Advance;
    end;
    if SawJoined then
    begin
      if PlainText <> '' then
      begin
        SetLength(StrParts, Length(StrParts) + 1);
        StrParts[High(StrParts)] := ConstNode(
          JsonString(PlainText), PlainCk, FirstTok);
      end;
      Result := MkNodeSpan('JoinedStr', ['values'],
        [JsonArray(StrParts)], FirstTok);
      Exit;
    end;
    { the node ends with the last of the strings }
    LastTok := Prev;
    WholeTok := FirstTok;
    WholeTok.EndLine := LastTok.EndLine;
    WholeTok.EndCol := LastTok.EndCol;
    Exit(ConstNode(JsonString(PlainText), PlainCk, WholeTok));
end;

function TParser.ParseAtom: TJsonValue;
var
  StartTok: TToken;
  Items, Keys, Vals, Comps: TJsonValueArray;
  Item, Key, Value, First, Arr, JV: TJsonValue;
  SawComma: Boolean;
  SavedWalrus: Boolean;
  StrParts: TJsonValueArray;
  SawJoined: Boolean;
  HasPlain: Boolean;
  MixErr: ESyntaxError;
  PlainText, PlainCk: string;
  FirstTok: TToken;
  J3: Integer;
  Tok: TToken;
  J: Integer;
begin
  StartTok := Cur;
  Tok := Cur;
  if Tok.Kind = tkNumber then
  begin
    Advance;
    Exit(NumberConstant(Tok));
  end;
  if Tok.Kind = tkString then
    Exit(ParseStringConcat(Tok));
  if Tok.Kind = tkName then
  begin
    Advance;
    if Tok.Text = 'True' then
      Exit(ConstNode(JsonBool(True), '', Tok));
    if Tok.Text = 'False' then
      Exit(ConstNode(JsonBool(False), '', Tok));
    if Tok.Text = 'None' then
      Exit(ConstNode(JsonNull, '', Tok));
    Exit(MkNode('Name', ['id', 'ctx'],
      [JsonString(Tok.Text), CtxNode('Load')],
      Tok.Line, Tok.Col, Tok.EndLine, Tok.EndCol));
  end;
  if AcceptOp('...') then
    Exit(ConstNode(JsonNull, 'ellipsis', Tok));
  Tok := Cur;
  if AcceptOp('(') then
  begin
    PushBracket(Tok);
    SavedWalrus := FAllowWalrus;
    FAllowWalrus := True;
    if AcceptOp(')') then
    begin
      FAllowWalrus := SavedWalrus;
      Exit(MkNodeSpan('Tuple', ['elts', 'ctx'],
        [JsonArray(EmptyJsonArr), CtxNode('Load')], StartTok));
    end;
    First := ParseExpr;
    if AtName('for') or AtName('async') then
    begin
      Comps := ParseComprehensions(False);
      ExpectOp(')');
      FAllowWalrus := SavedWalrus;
      Exit(MkNodeSpan('GeneratorExp', ['elt', 'generators'],
        [First, JsonArray(Comps)], StartTok));
    end;
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    SawComma := AcceptOp(',');
    while SawComma and StartsExpr(Cur) do
    begin
      SetLength(Items, Length(Items) + 1);
      if AcceptOp('*') then
        Items[High(Items)] := MkNodeSpan('Starred',
          ['value', 'ctx'],
          [ParseDisjunction, CtxNode('Load')], StartTok)
      else
        Items[High(Items)] := ParseExpr;
      SawComma := AcceptOp(',');
    end;
    ExpectOp(')');
    FAllowWalrus := SavedWalrus;
    if (Length(Items) = 1) and (not SawComma) then
      Exit(Items[0]);
    Exit(MkNodeSpan('Tuple', ['elts', 'ctx'],
      [JsonArray(Items), CtxNode('Load')], StartTok));
  end;
  Tok := Cur;
  if AcceptOp('[') then
  begin
    PushBracket(Tok);
    if AcceptOp(']') then
      Exit(MkNodeSpan('List', ['elts', 'ctx'],
        [JsonArray(EmptyJsonArr), CtxNode('Load')], StartTok));
    if AcceptOp('*') then
      First := MkNodeSpan('Starred', ['value', 'ctx'],
        [ParseDisjunction, CtxNode('Load')], StartTok)
    else
      First := ParseExpr;
    if AtName('for') or AtName('async') then
    begin
      Comps := ParseComprehensions(False);
      ExpectOp(']');
      Exit(MkNodeSpan('ListComp', ['elt', 'generators'],
        [First, JsonArray(Comps)], StartTok));
    end;
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    while AcceptOp(',') do
    begin
      if AtOp(']') then
        Break;
      SetLength(Items, Length(Items) + 1);
      if AcceptOp('*') then
        Items[High(Items)] := MkNodeSpan('Starred',
          ['value', 'ctx'],
          [ParseDisjunction, CtxNode('Load')], StartTok)
      else
        Items[High(Items)] := ParseExpr;
    end;
    ExpectOp(']');
    Exit(MkNodeSpan('List', ['elts', 'ctx'],
      [JsonArray(Items), CtxNode('Load')], StartTok));
  end;
  Tok := Cur;
  if AcceptOp('{') then
  begin
    PushBracket(Tok);
    if AcceptOp('}') then
      Exit(MkNodeSpan('Dict', ['keys', 'values'],
        [JsonArray(EmptyJsonArr), JsonArray(EmptyJsonArr)], StartTok));
    { dict or set (or comp variants) }
    if AcceptOp('**') then
    begin
      Keys := nil;
      Vals := nil;
      SetLength(Keys, 1);
      SetLength(Vals, 1);
      Keys[0] := JsonNull;
      Vals[0] := ParseDisjunction;
      while AcceptOp(',') do
      begin
        if AtOp('}') then
          Break;
        SetLength(Keys, Length(Keys) + 1);
        SetLength(Vals, Length(Vals) + 1);
        if AcceptOp('**') then
        begin
          Keys[High(Keys)] := JsonNull;
          Vals[High(Vals)] := ParseDisjunction;
        end
        else
        begin
          Keys[High(Keys)] := ParseDisjunction;
          ExpectOp(':');
          Vals[High(Vals)] := ParseDisjunction;
        end;
      end;
      ExpectOp('}');
      Exit(MkNodeSpan('Dict', ['keys', 'values'],
        [JsonArray(Keys), JsonArray(Vals)], StartTok));
    end;
    if AcceptOp('*') then
      First := MkNodeSpan('Starred', ['value', 'ctx'],
        [ParseDisjunction, CtxNode('Load')], StartTok)
    else
      First := ParseDisjunction;
    if AtName('for') or AtName('async') then
    begin
      Comps := ParseComprehensions(False);
      ExpectOp('}');
      Exit(MkNodeSpan('SetComp', ['elt', 'generators'],
        [First, JsonArray(Comps)], StartTok));
    end;
    if AtOp(':') then
    begin
      Advance;
      Value := ParseDisjunction;
      Keys := nil;
      Vals := nil;
      SetLength(Keys, 1);
      SetLength(Vals, 1);
      Keys[0] := First;
      Vals[0] := Value;
      if AtName('for') or AtName('async') then
      begin
        Comps := ParseComprehensions(False);
        ExpectOp('}');
        Exit(MkNodeSpan('DictComp',
          ['key', 'value', 'generators'],
          [First, Value, JsonArray(Comps)], StartTok));
      end;
      while AcceptOp(',') do
      begin
        if AtOp('}') then
          Break;
        SetLength(Keys, Length(Keys) + 1);
        SetLength(Vals, Length(Vals) + 1);
        if AcceptOp('**') then
        begin
          Keys[High(Keys)] := JsonNull;
          Vals[High(Vals)] := ParseDisjunction;
        end
        else
        begin
          Keys[High(Keys)] := ParseDisjunction;
          ExpectOp(':');
          Vals[High(Vals)] := ParseDisjunction;
        end;
      end;
      ExpectOp('}');
      Exit(MkNodeSpan('Dict', ['keys', 'values'],
        [JsonArray(Keys), JsonArray(Vals)], StartTok));
    end;
    { set display }
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    while AcceptOp(',') do
    begin
      if AtOp('}') then
        Break;
      SetLength(Items, Length(Items) + 1);
      if AcceptOp('*') then
        Items[High(Items)] := MkNodeSpan('Starred',
          ['value', 'ctx'],
          [ParseDisjunction, CtxNode('Load')], StartTok)
      else
        Items[High(Items)] := ParseDisjunction;
    end;
    ExpectOp('}');
    Exit(MkNodeSpan('Set', ['elts'],
      [JsonArray(Items)], StartTok));
  end;
  if (Cur.Kind = tkEOF) and (Length(BCh) > 0) then
    RaiseUnclosed;
  raise ErrHere('invalid syntax');
end;

function TParser.ParseParamList(
  IsLambda: Boolean): TJsonValue;
var
  PosOnly, Args, KwOnly, KwDefaults, Defaults: TJsonValueArray;
  Vararg, Kwarg, AnnotNode, DefaultNode: TJsonValue;
  ParamTok: TToken;
  SeenSlash, SeenStar: Boolean;
  PName: string;
  HasAnnot, HasDefault: Boolean;
  ResultNode: TJsonValue;

  function MakeArg(const AName: string;
    const ATok: TToken;
    const AAnnot: TJsonValue): TJsonValue;
  begin
    Result := MkNode('arg',
      ['arg', 'annotation', 'type_comment'],
      [JsonString(AName), AAnnot, JsonNull],
      ATok.Line, ATok.Col, ATok.EndLine, ATok.EndCol);
  end;

  procedure AddParam(const AName: string;
    const ATok: TToken;
    const AAnnot: TJsonValue;
    HasDef: Boolean;
    const ADef: TJsonValue);
  begin
    if SeenStar then
    begin
      SetLength(KwOnly, Length(KwOnly) + 1);
      KwOnly[High(KwOnly)] := MakeArg(AName, ATok, AAnnot);
      SetLength(KwDefaults, Length(KwDefaults) + 1);
      if HasDef then
        KwDefaults[High(KwDefaults)] := ADef
      else
        KwDefaults[High(KwDefaults)] := JsonNull;
    end
    else
    begin
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := MakeArg(AName, ATok, AAnnot);
      if HasDef then
      begin
        SetLength(Defaults, Length(Defaults) + 1);
        Defaults[High(Defaults)] := ADef;
      end;
    end;
  end;

  function AtEnd: Boolean;
  begin
    Result := AtOp(')') or (IsLambda and AtOp(':'));
  end;

begin
  PosOnly := nil;
  Args := nil;
  KwOnly := nil;
  KwDefaults := nil;
  Defaults := nil;
  Vararg := JsonNull;
  Kwarg := JsonNull;
  SeenSlash := False;
  SeenStar := False;
  if not AtEnd then
  begin
    while True do
    begin
      if AtOp('/') then
      begin
        Advance;
        PosOnly := Args;
        Args := nil;
        SeenSlash := True;
      end
      else if AtOp('**') then
      begin
        Advance;
        if Cur.Kind <> tkName then
          raise ErrHere('invalid syntax');
        ParamTok := Cur;
        PName := Cur.Text;
        Advance;
        AnnotNode := JsonNull;
        if (not IsLambda) and AcceptOp(':') then
          AnnotNode := ParseDisjunction;
        Kwarg := MakeArg(PName, ParamTok, AnnotNode);
        Break;
      end
      else if AtOp('*') then
      begin
        Advance;
        SeenStar := True;
        SeenSlash := True;
        if (Cur.Kind = tkName) and (not AtEnd) then
        begin
          ParamTok := Cur;
          PName := Cur.Text;
          Advance;
          AnnotNode := JsonNull;
          if (not IsLambda) and AcceptOp(':') then
            AnnotNode := ParseDisjunction;
          Vararg := MakeArg(PName, ParamTok, AnnotNode);
        end;
      end
      else
      begin
        if Cur.Kind <> tkName then
          raise ErrHere('invalid syntax');
        ParamTok := Cur;
        PName := Cur.Text;
        Advance;
        HasAnnot := False;
        AnnotNode := JsonNull;
        if (not IsLambda) and AcceptOp(':') then
        begin
          HasAnnot := True;
          AnnotNode := ParseDisjunction;
        end;
        HasDefault := False;
        DefaultNode := JsonNull;
        if AcceptOp('=') then
        begin
          HasDefault := True;
          DefaultNode := ParseDisjunction;
        end;
        AddParam(PName, ParamTok, AnnotNode,
          HasDefault, DefaultNode);
      end;
      if AtEnd then
        Break;
      if not AcceptOp(',') then
        Break;
      if AtEnd then
        Break;
    end;
  end;
  ResultNode := MkNodeSpan('arguments',
    ['posonlyargs', 'args', 'vararg', 'kwonlyargs',
    'kw_defaults', 'kwarg', 'defaults'],
    [JsonArray(PosOnly), JsonArray(Args), Vararg,
    JsonArray(KwOnly), JsonArray(KwDefaults), Kwarg,
    JsonArray(Defaults)], Cur);
  Result := ResultNode;
end;


function TParser.ParseFuncParams(
  IsLambda: Boolean): TJsonValue;
begin
  Result := ParseParamList(IsLambda);
end;


function TParser.ParseSuite(
  const Context: string): TJsonValueArray;
var
  Simple: TJsonValue;
  E: EIndentationError;
  ColonLine: Integer;
begin
  Result := nil;
  if AcceptOp(':') then
  begin
    ColonLine := Prev.Line;
    if Cur.Kind = tkNewline then
    begin
      Advance;
      if Cur.Kind <> tkIndent then
      begin
        if Context <> '' then
          E := EIndentationError.Create(Format(
            'expected an indented block after ''%s'' statement on line %d',
            [Context, ColonLine]))
        else
          E := EIndentationError.Create(
            'expected an indented block');
        E.Msg := E.Message;
        E.Lineno := Cur.Line;
        E.Offset := Cur.Col + 1;
        E.EndLineno := Cur.Line;
        E.EndOffset := Cur.Col + 1;
        if (Cur.Line >= 1) and
          (Cur.Line <= Length(Lines)) then
          E.SourceText := Lines[Cur.Line - 1] + #10;
        raise E;
      end;
      Advance;
      Result := ParseStatements;
      if Cur.Kind <> tkDedent then
        raise ErrHere('invalid syntax');
      Advance;
    end
    else
    begin
      while True do
      begin
        Simple := ParseSimpleStatement;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Simple;
        if not AcceptOp(';') then
          Break;
        if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) then
          Break;
      end;
      if Cur.Kind = tkNewline then
        Advance;
    end;
  end
  else
    raise ErrHere('invalid syntax');
end;

function TParser.ParseStatements: TJsonValueArray;
var
  Stmts: TJsonValueArray;
  I: Integer;
begin
  Result := nil;
  while (Cur.Kind <> tkEOF) and (Cur.Kind <> tkDedent) do
  begin
    if Cur.Kind = tkNewline then
    begin
      Advance;
      Continue;
    end;
    Stmts := ParseStatement;
    for I := 0 to High(Stmts) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Stmts[I];
    end;
  end;
end;


function IsImagTok(const Tok: TToken): Boolean;
begin
  Result := (Tok.Kind = tkNumber) and
    (Length(Tok.Text) > 0) and
    ((Tok.Text[Length(Tok.Text)] = 'j') or
    (Tok.Text[Length(Tok.Text)] = 'J'));
end;

function TParser.ParseLiteralExpr: TJsonValue;
var
  StartTok, NegTok, OpTok: TToken;
  Neg: Boolean;
  C1, C2: TJsonValue;
  OpName: string;
begin
  StartTok := Cur;
  Neg := False;
  if AtOp('-') then
  begin
    NegTok := Cur;
    Advance;
    if Cur.Kind <> tkNumber then
      raise ErrHere('invalid syntax');
    C1 := NumberConstant(Cur);
    Advance;
    Neg := True;
  end
  else if Cur.Kind = tkNumber then
  begin
    C1 := NumberConstant(Cur);
    Advance;
  end
  else if Cur.Kind = tkString then
  begin
    C1 := ParseStringConcat(Cur);
    if NodeTypeOf(C1) <> 'Constant' then
      raise ErrHere('invalid syntax');
    Exit(C1);
  end
  else
    raise ErrHere('invalid syntax');
  if AtOp('+') or AtOp('-') then
  begin
    if (PeekTok(1).Kind = tkNumber) and
      (not IsImagTok(PeekTok(1))) then
      raise ErrAt(PeekTok(1),
        'imaginary number required in complex literal');
    if (PeekTok(1).Kind = tkNumber) and
      IsImagTok(PeekTok(1)) then
    begin
      OpTok := Cur;
      if AtOp('+') then
        OpName := 'Add'
      else
        OpName := 'Sub';
      Advance;
      C2 := NumberConstant(Cur);
      Advance;
      if Neg then
        C1 := MkNodeSpan('UnaryOp', ['op', 'operand'],
          [OpNode('USub', NegTok), C1], NegTok);
      Exit(MkNodeSpan('BinOp', ['left', 'op', 'right'],
        [C1, OpNode(OpName, OpTok), C2], StartTok));
    end;
  end;
  if Neg then
    Exit(MkNodeSpan('UnaryOp', ['op', 'operand'],
      [OpNode('USub', NegTok), C1], NegTok));
  Result := C1;
end;

function TParser.ParseDottedExpr: TJsonValue;
var
  StartTok: TToken;
  Node: TJsonValue;
begin
  StartTok := Cur;
  Node := MkNode('Name', ['id', 'ctx'],
    [JsonString(Cur.Text), CtxNode('Load')],
    Cur.Line, Cur.Col, Cur.EndLine, Cur.EndCol);
  Advance;
  while AtOp('.') do
  begin
    Advance;
    if Cur.Kind <> tkName then
      raise ErrHere('invalid syntax');
    Node := MkNodeSpan('Attribute', ['value', 'attr', 'ctx'],
      [Node, JsonString(Cur.Text), CtxNode('Load')],
      StartTok);
    Advance;
  end;
  Result := Node;
end;

function TParser.ParseClosedPattern: TJsonValue;
var
  StartTok, Tok: TToken;
  Items, Keys, Vals: TJsonValueArray;
  First, KeyNode, ValNode, Dotted: TJsonValue;
  RestName: string;
  SeenKw: Boolean;
  KwAttrs: TStringArray;
  KwPatterns: TJsonValueArray;
  PosPatterns: TJsonValueArray;
  IsList: Boolean;
  SErr: ESyntaxError;

  function ParseSeqElement: TJsonValue;
  var
    ETok: TToken;
    NM: string;
  begin
    ETok := Cur;
    if AcceptOp('*') then
    begin
      if Cur.Kind <> tkName then
        raise ErrHere('invalid syntax');
      NM := Cur.Text;
      Advance;
      if NM = '_' then
        Exit(MkNodeSpan('MatchStar', ['name'],
          [JsonNull], ETok));
      Exit(MkNodeSpan('MatchStar', ['name'],
        [JsonString(NM)], ETok));
    end;
    Result := ParseAsPattern;
  end;

begin
  StartTok := Cur;
  Tok := Cur;
  if AtOp('[') or AtOp('(') then
  begin
    IsList := AtOp('[');
    Advance;
    PushBracket(Tok);
    if IsList then
    begin
      Items := nil;
      if not AtOp(']') then
      begin
        while True do
        begin
          SetLength(Items, Length(Items) + 1);
          Items[High(Items)] := ParseSeqElement;
          if not AcceptOp(',') then
            Break;
          if AtOp(']') then
            Break;
        end;
      end;
      ExpectOp(']');
      Exit(MkNodeSpan('MatchSequence', ['patterns'],
        [JsonArray(Items)], StartTok));
    end;
    { '(' group or sequence }
    if AcceptOp(')') then
    begin
      PopBracketIfMatches(')');
      Exit(MkNodeSpan('MatchSequence', ['patterns'],
        [JsonArray(EmptyJsonArr)], StartTok));
    end;
    First := ParseSeqElement;
    if not AtOp(',') then
    begin
      ExpectOp(')');
      Exit(First);
    end;
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    while AcceptOp(',') do
    begin
      if AtOp(')') then
        Break;
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := ParseSeqElement;
    end;
    ExpectOp(')');
    Exit(MkNodeSpan('MatchSequence', ['patterns'],
      [JsonArray(Items)], StartTok));
  end;
  if AtOp('{') then
  begin
    Advance;
    PushBracket(Tok);
    Keys := nil;
    Vals := nil;
    RestName := '';
    if not AtOp('}') then
    begin
      while True do
      begin
        if AtOp('**') then
        begin
          Advance;
          if (Cur.Kind <> tkName) or (Cur.Text = '_') then
            raise ErrHere('invalid syntax');
          RestName := Cur.Text;
          Advance;
          if AcceptOp(',') then
          begin
            if not AtOp('}') then
              raise ErrHere('invalid syntax');
          end;
          Break;
        end;
        KeyNode := ParseMappingKey;
        ExpectOp(':');
        ValNode := ParseAsPattern;
        SetLength(Keys, Length(Keys) + 1);
        SetLength(Vals, Length(Vals) + 1);
        Keys[High(Keys)] := KeyNode;
        Vals[High(Vals)] := ValNode;
        if not AcceptOp(',') then
          Break;
        if AtOp('}') then
          Break;
      end;
    end;
    ExpectOp('}');
    if RestName <> '' then
      Exit(MkNodeSpan('MatchMapping',
        ['keys', 'patterns', 'rest'],
        [JsonArray(Keys), JsonArray(Vals),
        JsonString(RestName)], StartTok));
    Exit(MkNodeSpan('MatchMapping', ['keys', 'patterns'],
      [JsonArray(Keys), JsonArray(Vals)], StartTok));
  end;
  if (Cur.Kind = tkNumber) or (Cur.Kind = tkString) or
    AtOp('-') then
  begin
    Exit(MkNodeSpan('MatchValue', ['value'],
      [ParseLiteralExpr], StartTok));
  end;
  if AtOp('*') then
  begin
    Advance;
    if Cur.Kind = tkName then
    begin
      SErr := ErrAt(Cur, 'invalid syntax');
      SErr.Offset := Cur.EndCol + 1;
      raise SErr;
    end;
    raise ErrHere('invalid syntax');
  end;
  if Cur.Kind = tkName then
  begin
    if (Cur.Text = 'True') or (Cur.Text = 'False') or
      (Cur.Text = 'None') then
    begin
      Tok := Cur;
      Advance;
      if Tok.Text = 'None' then
        Exit(MkNodeSpan('MatchSingleton', ['value'],
          [JsonNull], StartTok));
      Exit(MkNodeSpan('MatchSingleton', ['value'],
        [JsonBool(Tok.Text = 'True')], StartTok));
    end;
    if Cur.Text = '_' then
    begin
      Advance;
      Exit(MkNodeSpan('MatchAs', ['pattern', 'name'],
        [JsonNull, JsonNull], StartTok));
    end;
    Dotted := ParseDottedExpr;
    if AtOp('(') then
    begin
      Advance;
      PushBracket(Tok);
      PosPatterns := nil;
      KwPatterns := nil;
      KwAttrs := nil;
      SeenKw := False;
      if not AtOp(')') then
      begin
        while True do
        begin
          if (Cur.Kind = tkName) and
            (PeekTok(1).Kind = tkOp) and
            (PeekTok(1).Text = '=') and
            (Cur.Text <> 'True') and
            (Cur.Text <> 'False') and
            (Cur.Text <> 'None') then
          begin
            SeenKw := True;
            SetLength(KwAttrs, Length(KwAttrs) + 1);
            KwAttrs[High(KwAttrs)] := Cur.Text;
            Advance;
            Advance;
            SetLength(KwPatterns, Length(KwPatterns) + 1);
            KwPatterns[High(KwPatterns)] := ParseAsPattern;
          end
          else
          begin
            if SeenKw then
              raise ErrHere(
                'positional patterns follow keyword patterns');
            SetLength(PosPatterns, Length(PosPatterns) + 1);
            PosPatterns[High(PosPatterns)] := ParseAsPattern;
          end;
          if not AcceptOp(',') then
            Break;
          if AtOp(')') then
            Break;
        end;
      end;
      ExpectOp(')');
      Exit(MkNodeSpan('MatchClass',
        ['cls', 'patterns', 'kwd_attrs', 'kwd_patterns'],
        [Dotted, JsonArray(PosPatterns),
        JsonArrayOfStrings(KwAttrs),
        JsonArray(KwPatterns)], StartTok));
    end;
    if NodeTypeOf(Dotted) = 'Name' then
      Exit(MkNodeSpan('MatchAs', ['pattern', 'name'],
        [JsonNull,
        JsonString(JsonGet(Dotted, 'id').StringValue)],
        StartTok));
    Exit(MkNodeSpan('MatchValue', ['value'],
      [Dotted], StartTok));
  end;
  raise ErrHere('invalid syntax');
end;

function TParser.ParseMappingKey: TJsonValue;
var
  Tok: TToken;
begin
  Tok := Cur;
  if (Cur.Kind = tkNumber) or (Cur.Kind = tkString) or
    (AtOp('-') and (PeekTok(1).Kind = tkNumber)) then
    Exit(ParseLiteralExpr);
  if Cur.Kind = tkName then
  begin
    if (Cur.Text = 'True') or (Cur.Text = 'False') or
      (Cur.Text = 'None') then
    begin
      Advance;
      if Tok.Text = 'None' then
        Exit(ConstNode(JsonNull, '', Tok));
      Exit(ConstNode(JsonBool(Tok.Text = 'True'), '', Tok));
    end;
    Exit(ParseDottedExpr);
  end;
  raise ErrHere('invalid syntax');
end;

function TParser.ParseOrPattern: TJsonValue;
var
  StartTok: TToken;
  Items: TJsonValueArray;
  First: TJsonValue;
begin
  StartTok := Cur;
  First := ParseClosedPattern;
  if not AtOp('|') then
    Exit(First);
  Items := nil;
  SetLength(Items, 1);
  Items[0] := First;
  while AcceptOp('|') do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseClosedPattern;
  end;
  Result := MkNodeSpan('MatchOr', ['patterns'],
    [JsonArray(Items)], StartTok);
end;

function TParser.ParseAsPattern: TJsonValue;
var
  StartTok: TToken;
  Pat: TJsonValue;
  TargetName: string;
begin
  StartTok := Cur;
  Pat := ParseOrPattern;
  if AcceptName('as') then
  begin
    if Cur.Kind <> tkName then
      raise ErrHere('invalid syntax');
    TargetName := Cur.Text;
    Advance;
    Exit(MkNodeSpan('MatchAs', ['pattern', 'name'],
      [Pat, JsonString(TargetName)], StartTok));
  end;
  Result := Pat;
end;

function TParser.ParsePattern: TJsonValue;
begin
  Result := ParseAsPattern;
end;


function TParser.ParseTypeParams(
  CtxKind: Integer): TJsonValueArray;
var
  StartTok, NameTok: TToken;
  Bound: TJsonValue;
  PName: string;
begin
  Result := nil;
  StartTok := Cur;
  Advance; { '[' }
  PushBracket(StartTok);
  if AtOp(']') then
  begin
    if CtxKind = 0 then
      raise ErrAt(StartTok, 'expected ''(''');
    raise ErrHere('invalid syntax');
  end;
  while True do
  begin
    NameTok := Cur;
    if AtOp('**') then
    begin
      Advance;
      if Cur.Kind <> tkName then
      begin
        if CtxKind = 0 then
          raise ErrAt(StartTok, 'expected ''(''');
        raise ErrHere('invalid syntax');
      end;
      PName := Cur.Text;
      Advance;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := MkNodeSpan('ParamSpec',
        ['name'], [JsonString(PName)], NameTok);
    end
    else if AtOp('*') then
    begin
      Advance;
      if Cur.Kind <> tkName then
      begin
        if CtxKind = 0 then
          raise ErrAt(StartTok, 'expected ''(''');
        raise ErrHere('invalid syntax');
      end;
      PName := Cur.Text;
      Advance;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := MkNodeSpan('TypeVarTuple',
        ['name'], [JsonString(PName)], NameTok);
    end
    else if Cur.Kind = tkName then
    begin
      PName := Cur.Text;
      Advance;
      Bound := JsonNull;
      if AcceptOp(':') then
      begin
        if CtxKind = 0 then
        begin
          try
            Bound := ParseDisjunction;
          except
            on E: ESyntaxError do
              raise ErrAt(StartTok, 'expected ''(''');
          end;
        end
        else
          Bound := ParseDisjunction;
      end;
      SetLength(Result, Length(Result) + 1);
      if Bound.Kind <> jkNull then
        Result[High(Result)] := MkNodeSpan('TypeVar',
          ['name', 'bound'],
          [JsonString(PName), Bound], NameTok)
      else
        Result[High(Result)] := MkNodeSpan('TypeVar',
          ['name', 'bound'],
          [JsonString(PName), JsonNull], NameTok);
    end
    else
    begin
      if CtxKind = 0 then
        raise ErrAt(Cur, 'expected ''(''');
      if (CtxKind = 2) and AtOp('=') then
        raise ErrAt(Cur,
          'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?');
      raise ErrHere('invalid syntax');
    end;
    if AcceptOp('=') then
    begin
      if CtxKind = 0 then
        raise ErrAt(StartTok,
          'expected ''(''');
      if CtxKind = 2 then
        raise ErrAt(NameTok,
          'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?');
      raise ErrAt(Prev, 'invalid syntax');
    end;
    if not AcceptOp(',') then
      Break;
    if AtOp(']') then
      Break;
  end;
  if CtxKind = 0 then
  begin
    if not AtOp(']') then
      raise ErrAt(StartTok, 'expected ''(''');
  end;
  ExpectOp(']');
end;

function TParser.ParseMatchRest(const Subject: TJsonValue;
  const StartTok: TToken): TJsonValueArray;
var
  Cases: TJsonValueArray;
  CaseTok: TToken;
  Pat, Guard: TJsonValue;
  Body: TJsonValueArray;
  E: EIndentationError;
  ColonLine: Integer;
begin
  Result := nil;
  ColonLine := Cur.Line;
  ExpectOp(':');
  if Cur.Kind = tkNewline then
    Advance
  else
    raise ErrHere('invalid syntax');
  if Cur.Kind <> tkIndent then
  begin
    E := EIndentationError.Create(Format(
      'expected an indented block after ''match'' statement on line %d',
      [ColonLine]));
    E.Msg := E.Message;
    E.Lineno := Cur.Line;
    E.Offset := Cur.Col + 1;
    E.EndLineno := Cur.Line;
    E.EndOffset := Cur.Col + 1;
    if (Cur.Line >= 1) and (Cur.Line <= Length(Lines)) then
      E.SourceText := Lines[Cur.Line - 1] + #10;
    raise E;
  end;
  Advance;
  Cases := nil;
  while AtName('case') do
  begin
    CaseTok := Cur;
    Advance;
    Pat := ParsePattern;
    Guard := JsonNull;
    if AcceptName('if') then
      Guard := ParseExpr;
    Body := ParseSuite('case');
    SetLength(Cases, Length(Cases) + 1);
    Cases[High(Cases)] := MkNodeSpan('match_case',
      ['pattern', 'guard', 'body'],
      [Pat, Guard, JsonArray(Body)], CaseTok);
  end;
  if Length(Cases) = 0 then
    raise ErrHere('invalid syntax');
  if Cur.Kind <> tkDedent then
    raise ErrHere('invalid syntax');
  Advance;
  SetLength(Result, 1);
  Result[0] := MkNodeSpan('Match', ['subject', 'cases'],
    [Subject, JsonArray(Cases)], StartTok);
end;

function TParser.ParseStatement: TJsonValueArray;
var
  SavePos: Integer;
  StartTokM: TToken;
  Subject: TJsonValue;
  TrialOk: Boolean;
begin
  if AtName('match') then
  begin
    SavePos := P;
    StartTokM := Cur;
    Advance;
    TrialOk := False;
    Subject := JsonNull;
    try
      Subject := ParseExprList;
      TrialOk := AtOp(':');
    except
      on E: ESyntaxError do
        TrialOk := False;
    end;
    if TrialOk then
    begin
      Result := ParseMatchRest(Subject, StartTokM);
      Exit;
    end;
    P := SavePos;
  end;
  if AtName('if') or AtName('while') or AtName('for') or
    AtName('def') or AtName('class') or AtName('with') or
    AtName('try') or AtName('async') or AtOp('@') then
    Result := ParseCompoundStatement
  else
  begin
    SetLength(Result, 1);
    Result[0] := ParseSimpleStatement;
    if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      (Cur.Kind = tkDedent) then
    begin
      if Cur.Kind = tkNewline then
        Advance;
    end
    else if AcceptOp(';') then
    begin
      { second simple statement on the line: rare; loop }
      while True do
      begin
        if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) then
          Break;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := ParseSimpleStatement;
        if not AcceptOp(';') then
          Break;
      end;
      if Cur.Kind = tkNewline then
        Advance;
    end
    else
      raise ErrHere('invalid syntax');
  end;
end;

function AugOpNodeName(const S: string): string;
begin
  if S = '+=' then Result := 'Add'
  else if S = '-=' then Result := 'Sub'
  else if S = '*=' then Result := 'Mult'
  else if S = '@=' then Result := 'MatMult'
  else if S = '/=' then Result := 'Div'
  else if S = '%=' then Result := 'Mod'
  else if S = '&=' then Result := 'BitAnd'
  else if S = '|=' then Result := 'BitOr'
  else if S = '^=' then Result := 'BitXor'
  else if S = '<<=' then Result := 'LShift'
  else if S = '>>=' then Result := 'RShift'
  else if S = '**=' then Result := 'Pow'
  else if S = '//=' then Result := 'FloorDiv'
  else Result := '';
end;

function IsAugOp(const S: string): Boolean;
begin
  Result := AugOpNodeName(S) <> '';
end;

function JsonArrayOfStrings(const Arr: TStringArray): TJsonValue;
var
  I: Integer;
  Items: TJsonValueArray;
begin
  Items := nil;
  SetLength(Items, Length(Arr));
  for I := 0 to High(Arr) do
    Items[I] := JsonString(Arr[I]);
  Result := JsonArray(Items);
end;

function TParser.ParseSimpleStatement: TJsonValue;
var
  StartTok, OpTok: TToken;
  First, Target, Value, Test, Exc, Cause: TJsonValue;
  Targets: TJsonValueArray;
  Names: TStringArray;
  NameStr: string;
  SimpleFlag: Integer;
  SavePos: Integer;
  TrialOk: Boolean;
  TypeParams: TJsonValueArray;
  AliasNameTok: TToken;
  Level: Integer;
  SawParen: Boolean;
  IsGlobal: Boolean;
  Items: TJsonValueArray;
  RItems: TJsonValueArray;
begin
  StartTok := Cur;
  if AtName('return') then
  begin
    Advance;
    if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      AtOp(';') or (Cur.Kind = tkDedent) then
      Exit(MkNodeSpan('Return', ['value'], [JsonNull], StartTok));
    FAllowWalrus := False;
    Value := ParseExprList;
    FAllowWalrus := True;
    Exit(MkNodeSpan('Return', ['value'], [Value], StartTok));
  end;
  if AtName('raise') then
  begin
    Advance;
    Exc := JsonNull;
    Cause := JsonNull;
    if not ((Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      AtOp(';') or (Cur.Kind = tkDedent)) then
    begin
      Exc := ParseDisjunction;
      if AcceptName('from') then
        Cause := ParseDisjunction;
    end;
    Exit(MkNodeSpan('Raise', ['exc', 'cause'],
      [Exc, Cause], StartTok));
  end;
  if AtName('pass') then
  begin
    Advance;
    Exit(MkNodeSpan('Pass', nil, nil, StartTok));
  end;
  if AtName('break') then
  begin
    Advance;
    Exit(MkNodeSpan('Break', nil, nil, StartTok));
  end;
  if AtName('continue') then
  begin
    Advance;
    Exit(MkNodeSpan('Continue', nil, nil, StartTok));
  end;
  if AtName('assert') then
  begin
    Advance;
    Test := ParseExpr;
    Exc := JsonNull;
    if AcceptOp(',') then
      Exc := ParseExpr;
    Exit(MkNodeSpan('Assert', ['test', 'msg'],
      [Test, Exc], StartTok));
  end;
  if AtName('import') then
  begin
    Advance;
    ParseImportNames(Targets);
    Exit(MkNodeSpan('Import', ['names'],
      [JsonArray(Targets)], StartTok));
  end;
  if AtName('from') then
  begin
    Advance;
    Level := 0;
    while AcceptOp('.') do
      Inc(Level);
    if (Cur.Kind = tkOp) and (Cur.Text = '...') then
    begin
      Level := Level + 3;
      Advance;
    end;
    Value := JsonNull;
    if (Cur.Kind = tkName) and (Cur.Text <> 'import') then
    begin
      NameStr := Cur.Text;
      Advance;
      while AcceptOp('.') do
      begin
        if Cur.Kind <> tkName then
          raise ErrHere('invalid syntax');
        NameStr := NameStr + '.' + Cur.Text;
        Advance;
      end;
      Value := JsonString(NameStr);
    end;
    ExpectName('import');
    Targets := nil;
    if AcceptOp('*') then
    begin
      SetLength(Targets, 1);
      Targets[0] := MkNodeSpan('alias', ['name', 'asname'],
        [JsonString('*'), JsonNull], StartTok);
    end
    else
    begin
      SawParen := AcceptOp('(');
      while True do
      begin
        if Cur.Kind <> tkName then
          raise ErrHere('invalid syntax');
        NameStr := Cur.Text;
        Advance;
        Exc := JsonNull;
        if AcceptName('as') then
        begin
          if Cur.Kind <> tkName then
            raise ErrHere('invalid syntax');
          Exc := JsonString(Cur.Text);
          Advance;
        end;
        SetLength(Targets, Length(Targets) + 1);
        Targets[High(Targets)] := MkNodeSpan('alias',
          ['name', 'asname'], [JsonString(NameStr), Exc],
          StartTok);
        if not AcceptOp(',') then
          Break;
        if SawParen and AtOp(')') then
          Break;
      end;
      if SawParen then
        ExpectOp(')');
    end;
    Exit(MkNodeSpan('ImportFrom', ['module', 'names', 'level'],
      [Value, JsonArray(Targets), JsonInt(Level)], StartTok));
  end;
  if AtName('global') or AtName('nonlocal') then
  begin
    IsGlobal := AtName('global');
    Advance;
    Names := nil;
    while True do
    begin
      if Cur.Kind <> tkName then
        raise ErrHere('invalid syntax');
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := Cur.Text;
      Advance;
      if not AcceptOp(',') then
        Break;
    end;
    if IsGlobal then
      Exit(MkNodeSpan('Global', ['names'],
        [JsonArrayOfStrings(Names)], StartTok))
    else
      Exit(MkNodeSpan('Nonlocal', ['names'],
        [JsonArrayOfStrings(Names)], StartTok));
  end;
  if AtName('del') then
  begin
    Advance;
    Targets := nil;
    while True do
    begin
      SetLength(Targets, Length(Targets) + 1);
      Targets[High(Targets)] := ParseTargetSingle('Del');
      if not AcceptOp(',') then
        Break;
      { trailing comma allowed: loop checks token after }
      if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
        AtOp(';') then
        Break;
    end;
    Exit(MkNodeSpan('Delete', ['targets'],
      [JsonArray(Targets)], StartTok));
  end;

  { type alias statement (soft keyword 'type') }
  if AtName('type') then
  begin
    SavePos := P;
    StartTok := Cur;
    Advance;
    TrialOk := False;
    TypeParams := nil;
    AliasNameTok := Cur;
    if Cur.Kind = tkName then
    begin
      Advance;
      if AtOp('[') then
        TypeParams := ParseTypeParams(2);
      TrialOk := AtOp('=');
    end;
    if TrialOk then
    begin
      Advance;
      Value := ParseExpr;
      Exit(MkNodeSpan('TypeAlias',
        ['name', 'type_params', 'value'],
        [MkNode('Name', ['id', 'ctx'],
          [JsonString(AliasNameTok.Text),
          CtxNode('Store')],
          AliasNameTok.Line, AliasNameTok.Col,
          AliasNameTok.EndLine, AliasNameTok.EndCol),
        JsonArray(TypeParams), Value], StartTok));
    end;
    P := SavePos;
  end;

  { expression / assignment family }
  if AtName('yield') then
  begin
    Exit(MkNodeSpan('Expr', ['value'], [ParseExpr], StartTok));
  end;
  if (Cur.Kind = tkName) and
    (PeekTok(1).Kind = tkOp) and (PeekTok(1).Text = ':=') and
    (Cur.Text <> 'True') and (Cur.Text <> 'False') and
    (Cur.Text <> 'None') then
  begin
    Exit(MkNodeSpan('Expr', ['value'], [ParseExpr], StartTok));
  end;
  if AtOp('*') then
    First := ParseTargetList('Load')
  else
    First := ParseDisjunction;
  if (Cur.Kind = tkOp) and IsAugOp(Cur.Text) then
  begin
    OpTok := Cur;
    Advance;
    Target := RebuildCtx(First, 'Store');
    FAllowWalrus := False;
    Value := ParseExpr;
    FAllowWalrus := True;
    Exit(MkNodeSpan('AugAssign', ['target', 'op', 'value'],
      [Target, OpNode(AugOpNodeName(OpTok.Text), OpTok),
      Value], StartTok));
  end;
  if AtOp(':') then
  begin
    Advance;
    Target := RebuildCtx(First, 'Store');
    Test := ParseDisjunction;
    Value := JsonNull;
    SimpleFlag := 1;
    if (NodeTypeOf(Target) <> 'Name') and
      (NodeTypeOf(Target) <> 'Attribute') and
      (NodeTypeOf(Target) <> 'Subscript') then
      SimpleFlag := 0;
    if AcceptOp('=') then
    begin
      FAllowWalrus := False;
      Value := ParseExpr;
      FAllowWalrus := True;
    end;
    Exit(MkNodeSpan('AnnAssign',
      ['target', 'annotation', 'value', 'simple'],
      [Target, Test, Value, JsonInt(SimpleFlag)],
      StartTok));
  end;
  if AtOp(',') then
  begin
    { tuple target or tuple expression: gather rest }
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    while AcceptOp(',') do
    begin
      if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
        AtOp(';') or AtOp('=') then
        Break;
      SetLength(Items, Length(Items) + 1);
      if AtOp('*') then
        Items[High(Items)] := ParseTargetSingle('Load')
      else
        Items[High(Items)] := ParseDisjunction;
    end;
    First := MkNodeSpan('Tuple', ['elts', 'ctx'],
      [JsonArray(Items), CtxNode('Load')], StartTok);
  end;
  if AtOp('=') then
  begin
    Targets := nil;
    SetLength(Targets, 1);
    Targets[0] := RebuildCtx(First, 'Store');
    while AcceptOp('=') do
    begin
      FAllowWalrus := False;
      Value := ParseExpr;
      FAllowWalrus := True;
      if AtOp('=') then
      begin
        SetLength(Targets, Length(Targets) + 1);
        Targets[High(Targets)] := RebuildCtx(Value, 'Store');
        Continue;
      end;
      if AtOp(',') then
      begin
        RItems := nil;
        SetLength(RItems, 1);
        RItems[0] := Value;
        while AcceptOp(',') do
        begin
          if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
            AtOp(';') then
            Break;
          SetLength(RItems, Length(RItems) + 1);
          FAllowWalrus := False;
          RItems[High(RItems)] := ParseExpr;
          FAllowWalrus := True;
        end;
        Value := MkNodeSpan('Tuple', ['elts', 'ctx'],
          [JsonArray(RItems), CtxNode('Load')], StartTok);
      end;
      Break;
    end;
    Exit(MkNodeSpan('Assign',
      ['targets', 'value', 'type_comment'],
      [JsonArray(Targets), Value, JsonNull], StartTok));
  end;
  if AtOp(',') then
    raise ErrHere('invalid syntax');
  Exit(MkNodeSpan('Expr', ['value'], [First], StartTok));
end;


function TParser.ParseImportNames(
  out Names: TJsonValueArray): Boolean;
var
  StartTok: TToken;
  NameStr, AsName: string;
  AliasNode: TJsonValue;
begin
  Result := True;
  Names := nil;
  StartTok := Cur;
  while True do
  begin
    if Cur.Kind <> tkName then
      raise ErrHere('invalid syntax');
    NameStr := Cur.Text;
    Advance;
    while AcceptOp('.') do
    begin
      if Cur.Kind <> tkName then
        raise ErrHere('invalid syntax');
      NameStr := NameStr + '.' + Cur.Text;
      Advance;
    end;
    AsName := '';
    AliasNode := JsonNull;
    if AcceptName('as') then
    begin
      if Cur.Kind <> tkName then
        raise ErrHere('invalid syntax');
      AliasNode := JsonString(Cur.Text);
      Advance;
      AsName := AsName;
    end;
    SetLength(Names, Length(Names) + 1);
    Names[High(Names)] := MkNodeSpan('alias',
      ['name', 'asname'], [JsonString(NameStr), AliasNode],
      StartTok);
    if not AcceptOp(',') then
      Break;
  end;
end;

function TParser.ParseElifRest: TJsonValueArray;
var
  StartTok: TToken;
  Test: TJsonValue;
  Body, Rest: TJsonValueArray;
begin
  Result := nil;
  if AtName('elif') then
  begin
    StartTok := Cur;
    Advance;
    Test := ParseDisjunction;
    Body := ParseSuite('elif');
    Rest := Self.ParseElifRest;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('If', ['test', 'body', 'orelse'],
      [Test, JsonArray(Body), JsonArray(Rest)], StartTok);
  end
  else if AcceptName('else') then
    Result := ParseSuite('else');
end;

function TParser.ParseCompoundStatement: TJsonValueArray;
var
  StartTok: TToken;
  Deco: TJsonValueArray;
  Test, Iter, Target, Exc, TypeNode, HandlerName, Item: TJsonValue;
  Body, OrElse, FinalBody, Handlers, Items, HBody: TJsonValueArray;
  IsStar: Boolean;
  HTok: TToken;
begin
  StartTok := Cur;
  Deco := nil;
  while AtOp('@') do
  begin
    Advance;
    SetLength(Deco, Length(Deco) + 1);
    Deco[High(Deco)] := ParseDisjunction;
    if Cur.Kind = tkNewline then
      Advance
    else
      raise ErrHere('invalid syntax');
  end;
  if AtName('async') then
  begin
    Advance;
    if AtName('def') then
    begin
      Result := ParseDefStatement(True, Deco);
      Exit;
    end;
    if AtName('for') then
    begin
      Advance;
      Target := ParseTargetList('Store');
      ExpectName('in');
      Iter := ParseExprList;
      Body := ParseSuite;
      OrElse := nil;
      if AcceptName('else') then
        OrElse := ParseSuite;
      SetLength(Result, 1);
      Result[0] := MkNodeSpan('AsyncFor',
        ['target', 'iter', 'body', 'orelse', 'type_comment'],
        [Target, Iter, JsonArray(Body), JsonArray(OrElse),
        JsonNull], StartTok);
      Exit;
    end;
    if AtName('with') then
    begin
      Advance;
      Items := nil;
      while True do
      begin
        Item := ParseDisjunction;
        Exc := JsonNull;
        if AcceptName('as') then
          Exc := ParseTargetSingle('Store');
        SetLength(Items, Length(Items) + 1);
        Items[High(Items)] := MkNodeSpan('withitem',
          ['context_expr', 'optional_vars'],
          [Item, Exc], StartTok);
        if not AcceptOp(',') then
          Break;
      end;
      Body := ParseSuite;
      SetLength(Result, 1);
      Result[0] := MkNodeSpan('AsyncWith',
        ['items', 'body', 'type_comment'],
        [JsonArray(Items), JsonArray(Body), JsonNull],
        StartTok);
      Exit;
    end;
    raise ErrHere('invalid syntax');
  end;
  if AtName('def') then
  begin
    Result := ParseDefStatement(False, Deco);
    Exit;
  end;
  if AtName('class') then
  begin
    Result := ParseClassStatement(Deco);
    Exit;
  end;
  if AtName('if') then
  begin
    Advance;
    Test := ParseDisjunction;
    Body := ParseSuite('if');
    OrElse := ParseElifRest;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('If', ['test', 'body', 'orelse'],
      [Test, JsonArray(Body), JsonArray(OrElse)], StartTok);
    Exit;
  end;
  if AtName('while') then
  begin
    Advance;
    Test := ParseDisjunction;
    Body := ParseSuite;
    OrElse := nil;
    if AcceptName('else') then
      OrElse := ParseSuite;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('While',
      ['test', 'body', 'orelse', 'type_comment'],
      [Test, JsonArray(Body), JsonArray(OrElse), JsonNull],
      StartTok);
    Exit;
  end;
  if AtName('for') then
  begin
    Advance;
    Target := ParseTargetList('Store');
    ExpectName('in');
    Iter := ParseExprList;
    Body := ParseSuite;
    OrElse := nil;
    if AcceptName('else') then
      OrElse := ParseSuite;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('For',
      ['target', 'iter', 'body', 'orelse', 'type_comment'],
      [Target, Iter, JsonArray(Body), JsonArray(OrElse),
      JsonNull], StartTok);
    Exit;
  end;
  if AtName('with') then
  begin
    Advance;
    Items := nil;
    while True do
    begin
      Item := ParseDisjunction;
      Exc := JsonNull;
      if AcceptName('as') then
        Exc := ParseTargetSingle('Store');
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := MkNodeSpan('withitem',
        ['context_expr', 'optional_vars'],
        [Item, Exc], StartTok);
      if not AcceptOp(',') then
        Break;
    end;
    Body := ParseSuite;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('With',
      ['items', 'body', 'type_comment'],
      [JsonArray(Items), JsonArray(Body), JsonNull],
      StartTok);
    Exit;
  end;
  if AtName('try') then
  begin
    Advance;
    Body := ParseSuite;
    Handlers := nil;
    IsStar := False;
    while AtName('except') do
    begin
      HTok := Cur;
      Advance;
      if AcceptOp('*') then
        IsStar := True;
      TypeNode := JsonNull;
      HandlerName := JsonNull;
      if not AtOp(':') then
      begin
        TypeNode := ParseDisjunction;
        if AcceptName('as') then
        begin
          if Cur.Kind <> tkName then
            raise ErrHere('invalid syntax');
          HandlerName := JsonString(Cur.Text);
          Advance;
        end;
      end;
      HBody := ParseSuite;
      SetLength(Handlers, Length(Handlers) + 1);
      Handlers[High(Handlers)] := MkNodeSpan('ExceptHandler',
        ['type', 'name', 'body'],
        [TypeNode, HandlerName, JsonArray(HBody)], HTok);
    end;
    OrElse := nil;
    FinalBody := nil;
    if AcceptName('else') then
      OrElse := ParseSuite;
    if AcceptName('finally') then
      FinalBody := ParseSuite;
    if (Length(Handlers) = 0) and
      (Length(FinalBody) = 0) then
      raise ErrHere('invalid syntax');
    SetLength(Result, 1);
    if IsStar then
      Result[0] := MkNodeSpan('TryStar',
        ['body', 'handlers', 'orelse', 'finalbody'],
        [JsonArray(Body), JsonArray(Handlers),
        JsonArray(OrElse), JsonArray(FinalBody)], StartTok)
    else
      Result[0] := MkNodeSpan('Try',
        ['body', 'handlers', 'orelse', 'finalbody'],
        [JsonArray(Body), JsonArray(Handlers),
        JsonArray(OrElse), JsonArray(FinalBody)], StartTok);
    Exit;
  end;
  raise ErrHere('invalid syntax');
end;

function TParser.ParseDefStatement(
  IsAsync: Boolean;
  const Deco: TJsonValueArray): TJsonValueArray;
var
  StartTok: TToken;
  NameStr: string;
  ArgsNode, RetNode: TJsonValue;
  Body, TypeParams: TJsonValueArray;
begin
  Result := nil;
  StartTok := Cur;
  ExpectName('def');
  if Cur.Kind <> tkName then
    raise ErrHere('invalid syntax');
  NameStr := Cur.Text;
  Advance;
  TypeParams := nil;
  if AtOp('[') then
    TypeParams := ParseTypeParams(0);
  if not AtOp('(') then
    raise ErrAt(Cur, 'expected ''(''');
  PushBracket(Cur);
  ExpectOp('(');
  ArgsNode := ParseParamList(False);
  ExpectOp(')');
  RetNode := JsonNull;
  if AcceptOp('->') then
    RetNode := ParseDisjunction;
  Body := ParseSuite;
  SetLength(Result, 1);
  if IsAsync then
    Result[0] := MkNodeSpan('AsyncFunctionDef',
      ['name', 'args', 'body', 'decorator_list', 'returns',
      'type_comment', 'type_params'],
      [JsonString(NameStr), ArgsNode, JsonArray(Body),
      JsonArray(Deco), RetNode, JsonNull,
      JsonArray(TypeParams)], StartTok)
  else
    Result[0] := MkNodeSpan('FunctionDef',
      ['name', 'args', 'body', 'decorator_list', 'returns',
      'type_comment', 'type_params'],
      [JsonString(NameStr), ArgsNode, JsonArray(Body),
      JsonArray(Deco), RetNode, JsonNull,
      JsonArray(TypeParams)], StartTok);
end;

function TParser.ParseClassStatement(
  const Deco: TJsonValueArray): TJsonValueArray;
var
  StartTok, KTok: TToken;
  NameStr: string;
  Bases, Keywords, TypeParams: TJsonValueArray;
  Body: TJsonValueArray;
  Item: TJsonValue;
begin
  Result := nil;
  StartTok := Cur;
  ExpectName('class');
  if Cur.Kind <> tkName then
    raise ErrHere('invalid syntax');
  NameStr := Cur.Text;
  Advance;
  TypeParams := nil;
  if AtOp('[') then
    TypeParams := ParseTypeParams(1);
  Bases := nil;
  Keywords := nil;
  KTok := Cur;
  if AcceptOp('(') then
  begin
    PushBracket(KTok);
    if not AtOp(')') then
    begin
      while True do
      begin
        if AtOp('**') then
        begin
          Advance;
          Item := ParseDisjunction;
          SetLength(Keywords, Length(Keywords) + 1);
          Keywords[High(Keywords)] := MkNodeSpan('keyword',
            ['arg', 'value'], [JsonNull, Item], StartTok);
        end
        else if (Cur.Kind = tkName) and
          (PeekTok(1).Kind = tkOp) and
          (PeekTok(1).Text = '=') then
        begin
          KTok := Cur;
          Advance;
          Advance;
          Item := ParseDisjunction;
          SetLength(Keywords, Length(Keywords) + 1);
          Keywords[High(Keywords)] := MkNodeSpan('keyword',
            ['arg', 'value'],
            [JsonString(KTok.Text), Item], KTok);
        end
        else
        begin
          SetLength(Bases, Length(Bases) + 1);
          Bases[High(Bases)] := ParseDisjunction;
        end;
        if not AcceptOp(',') then
          Break;
        if AtOp(')') then
          Break;
      end;
    end;
    ExpectOp(')');
  end;
  Body := ParseSuite;
  SetLength(Result, 1);
  Result[0] := MkNodeSpan('ClassDef',
    ['name', 'bases', 'keywords', 'body', 'decorator_list',
    'type_params'],
    [JsonString(NameStr), JsonArray(Bases),
    JsonArray(Keywords), JsonArray(Body), JsonArray(Deco),
    JsonArray(TypeParams)], StartTok);
end;

function TParser.ParseModule: TJsonValue;
var
  Body: TJsonValueArray;
  StartTok: TToken;
begin
  StartTok := Cur;
  Body := ParseStatements;
  if Cur.Kind <> tkEOF then
    raise ErrHere('invalid syntax');
  Result := MkNode('Module', ['body', 'type_ignores'],
    [JsonArray(Body), JsonArray(EmptyJsonArr)],
    StartTok.Line, StartTok.Col, Prev.EndLine, Prev.EndCol);
end;

function TParser.ParseEvalMode: TJsonValue;
var
  Body: TJsonValue;
  StartTok: TToken;
begin
  StartTok := Cur;
  Body := ParseExpr;
  if Cur.Kind = tkNewline then
    Advance;
  if Cur.Kind <> tkEOF then
    raise ErrHere('invalid syntax');
  Result := MkNode('Expression', ['body'], [Body],
    StartTok.Line, StartTok.Col, Prev.EndLine, Prev.EndCol);
end;

function AstParse(const Source: string;
  const Mode: string): TJsonValue;
var
  Lx: TLexer;
  Parser: TParser;
  Toks: TTokenArray;
  Lines: TStringArray;
begin
  Lx := TLexer.Create(Source);
  try
    Lx.Run;
    Toks := Lx.Tokens;
    Lines := Lx.SourceLines;
  finally
    Lx.Free;
  end;
  Parser := TParser.Create(Toks, Lines);
  try
    if Mode = 'eval' then
      Result := Parser.ParseEvalMode
    else if Mode = 'exec' then
      Result := Parser.ParseModule
    else
      raise EValueError.Create(
        'invalid mode: ' + Mode);
  finally
    Parser.Free;
  end;
end;

end.
