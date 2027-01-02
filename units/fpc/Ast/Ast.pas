
unit Ast;

{ Ast - Free Pascal port of Python's ast module.

  Lib/ast.py (CPython v3.12.13) translated in source order over a
  parser of the CPython 3.12 grammar: parse (modes exec, eval, single
  and func_type), dump, literal_eval, get_docstring (with
  inspect.cleandoc), get_source_segment, copy_location,
  fix_missing_locations, increment_lineno, iter_fields,
  iter_child_nodes, walk, NodeVisitor, NodeTransformer and unparse
  (the _Unparser class). The parser is hand-written recursive descent
  after Grammar/python.gram, with its own tokenizer after
  Parser/tokenizer.c (indentation with tab and alt-tab columns,
  numbers, line continuation, brackets, PEP 701 f-strings), and gives
  the positions of CPython (col_offset in UTF-8 bytes).

  Tests: test_Ast.pas holds 2,293 steps recorded from CPython 3.12.16
  by src/ast_goldens.py (grammar snippets and real statements of the
  standard library through parse with every dump option and unparse,
  the four modes, string escapes, 284 syntax and tokenizer
  errors with message, line and offset, literal_eval, docstrings,
  segments, traversal, locations, constructors, visitors and
  transformers, f-string format specs with a newline through parse and
  unparse, feature_version with a refused and an accepted version for
  every CHECK_VERSION, and type_comments at each place of the grammar
  with the grammar's errors, through parse, dump and unparse) besides
  its own checks.

  Adaptations, for want of Python objects:
  - A node is a TJsonValue object: '_node' is its class name, the
    fields follow in _fields order, positions sit under '_lineno',
    '_col', '_endlineno' and '_endcol', and '_ckind' marks a Constant
    whose value the JSON model cannot hold (bytes as their bytes,
    complex as the repr of its imaginary part, an int beyond Int64 as
    its decimal digits, Ellipsis, a u-prefixed str). Nodes are records
    whose arrays are shared: AstSetField / AstDelField and the location
    helpers copy what they change, and NodeTransformer.GenericVisit
    returns a changed copy instead of changing the node in place.
  - literal_eval returns values of this model (see AstLiteralEval);
    the items of a set keep their insertion order, as Pascal has no
    hash order to follow; AstLiteralRepr can sort them by repr.
  - NodeVisitor dispatches to published methods named 'visit_' plus the
    class name. The deprecated visit_Num, visit_Str, visit_Bytes,
    visit_NameConstant and visit_Ellipsis are still called for a
    Constant, now with the DeprecationWarning of Lib/ast.py
    visit_Constant; the deprecated classes Num, Str, Bytes,
    NameConstant and Ellipsis are provided: AstNew with one of these
    names makes a Constant and warns, AstIsDeprecatedInstance is the
    isinstance check (and warns), and the n and s attributes of a
    Constant alias its value (and warn).
  - parse takes filename, type_comments and feature_version. The
    filename is set on every SyntaxError. TypeComments works as
    CPython does: the tokenizer of Parser/tokenizer.c makes a
    TYPE_COMMENT token of a '# type: ...' comment and a TYPE_IGNORE
    token of a '# type: ignore' comment (with the rule for what may
    follow 'ignore'), and the parser takes them where Grammar/python.gram
    has TYPE_COMMENT, type_comment and func_type_comment (assignment,
    for, async for, with, async with, function, parameters with and
    without a comma), with the grammar's errors ('invalid syntax'
    where none is allowed, 'Cannot have two type comments on def',
    'bare * has associated type comment'); the mode func_type takes
    them as its grammar does. FeatureVersion is the minor version of
    the 3.x grammar (-1: the latest); every CHECK_VERSION of
    Grammar/python.gram and Parser/pegen.c raises '%s only supported in
    Python 3.%d and greater' with CPython's text and at the position
    _PyPegen_raise_error gives (the last token read): match (3.10),
    type statements and type parameter lists (3.12), exception groups
    (3.11), assignment expressions and positional-only parameters
    (3.8), variable annotations (3.6), async comprehensions (3.6),
    async functions, async for, async with, await and the '@' operator
    (3.5), underscores in numeric literals (3.6), and async and await
    as names below 3.7 (the tokenizer's async hacks). The overload
    with Major and Minor takes feature_version as a tuple and raises
    EValueError for a major version other than 3.
    AstParse takes the compile() flags that change parsing:
    PyCF_ALLOW_INCOMPLETE_INPUT ('incomplete input' when the parse fails
    at the end of the source, as _PyPegen_run_parser does),
    PyCF_DONT_IMPLY_DEDENT (the single mode's last DEDENTs) and
    CO_FUTURE_BARRY_AS_BDFL ('<>'), which an in-source
    'from __future__ import barry_as_FLUFL' also turns on. Outside exec
    mode the source gets no newline added. Code objects and the
    compiler's own errors are in the Code unit.
  - The offsets of a SyntaxError count characters, as CPython's do; the
    end positions follow CPython's, -1 where it has none.
  - Syntax errors: tokenizer errors and the common messages of the
    invalid_* rules follow CPython (indentation, numbers, brackets,
    strings and f-strings, assignment and deletion targets,
    augmented and annotated assignment, call arguments, parameters,
    missing ':' and blocks, try/except, dict displays, 'Perhaps you
    forgot a comma?', missing print parentheses). The rarer
    specialised messages are reported as 'invalid syntax', and where
    CPython's parser reads ahead of the failing token the offset of a
    plain 'invalid syntax' may differ. Of 2,400 randomly broken
    standard-library fragments, 2,397 give CPython's message, line
    and offset; of 6,000 random fragments compiled in the three modes
    with and without the incomplete-input flags, 5,988 give CPython's
    message and all four positions.
  - The names of \N escapes are looked up in the tables of ReTables
    (those of the Re port), with Hangul syllables and CJK ideographs
    computed as CPython does.
  - Two f-string corners differ: a format spec that is only a \N
    escape after a conversion (CPython makes it one Constant), and the
    offset of a field left open after a conversion. A literal newline
    in the format spec of a single-quoted f-string ends the spec text,
    as tok_get_fstring_mode does, and a nested field or the closing
    brace may follow it; the positions of what comes after the newline
    are CPython's.
  - ValueError of a bad mode is EValueError (its PyName ValueError). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json;

type
  ESyntaxError = class(Exception)
  public
    Msg: string;
    Lineno: Integer;
    Offset: Integer;
    EndLineno: Integer;
    EndOffset: Integer;
    SourceText: string;
    { the filename attribute; '' is the parser's '<unknown>' }
    Filename: string;
  end;

  EIndentationError = class(ESyntaxError);
  ETabError = class(ESyntaxError);

  EValueError = class(EPyValueError);

const
  { compile() flags of Include/cpython/compile.h that AstParse takes }
  PyCF_DONT_IMPLY_DEDENT = $0200;
  PyCF_ONLY_AST = $0400;
  PyCF_ALLOW_INCOMPLETE_INPUT = $4000;

{ ast.parse. A SyntaxWarning of the parser goes to Warnings.WarnExplicit
  for the file Filename; where a filter makes it an error, it is raised as
  an ESyntaxError. TypeComments reads '# type:' comments into the
  type_comment fields and the type_ignores of Module. FeatureVersion is
  the minor version of the Python 3.x grammar to use (-1: the latest); the
  overload with Major and Minor takes them as ast.parse takes a tuple,
  and raises EValueError for a major version other than 3. }
function AstParse(const Source: string;
  const Mode: string = 'exec'; Flags: Integer = 0;
  const Filename: string = '<unknown>';
  TypeComments: Boolean = False;
  FeatureVersion: Integer = -1): TJsonValue;
function AstParse(const Source: string;
  const Mode: string; Flags: Integer;
  const Filename: string;
  TypeComments: Boolean;
  FeatureVersionMajor: Integer;
  FeatureVersionMinor: Integer): TJsonValue; overload;
function AstDump(const Node: TJsonValue): string;
function AstDumpOpts(const Node: TJsonValue;
  AnnotateFields: Boolean;
  IncludeAttributes: Boolean;
  const Indent: string;
  HasIndent: Boolean): string;

{ ---- the rest of Lib/ast.py (CPython 3.12) over the TJsonValue node
  model; see the unit header for the model and its adaptations ---- }

type
  ETypeError = class(EPyTypeError);
  EAttributeError = class(EPyAttributeError);
  EOverflowError = class(EPyOverflowError);
  TAstNodeArray = array of TJsonValue;

{ node model access: AST._fields / _attributes, getattr / hasattr /
  setattr / delattr (attribute names such as 'lineno' map to the
  stored position keys), and the node constructor }
function AstIsNode(const V: TJsonValue): Boolean;
function AstNodeType(const V: TJsonValue): string;
function AstFields(const TypeName: string): TStringArray;
function AstAttributes(const TypeName: string): TStringArray;
function AstHasField(const Node: TJsonValue; const Name: string): Boolean;
function AstGetField(const Node: TJsonValue;
  const Name: string; const Filename: string = '';
  Lineno: Integer = 0; const ModuleName: string = ''): TJsonValue;
procedure AstSetField(var Node: TJsonValue; const Name: string;
  const Value: TJsonValue);
procedure AstDelField(var Node: TJsonValue; const Name: string);
function AstNew(const TypeName: string;
  const Positional: array of TJsonValue;
  const Filename: string = ''; Lineno: Integer = 0;
  const ModuleName: string = ''): TJsonValue; overload;
function AstNew(const TypeName: string;
  const Positional: array of TJsonValue;
  const Names: array of string;
  const Values: array of TJsonValue;
  const Filename: string = ''; Lineno: Integer = 0;
  const ModuleName: string = ''): TJsonValue; overload;
function AstConstant(const Value: TJsonValue;
  const CKind: string = ''): TJsonValue;

{ the deprecated node classes Num, Str, Bytes, NameConstant and Ellipsis
  of Lib/ast.py: AstNew with one of these names makes a Constant and
  warns; AstIsDeprecatedInstance tells whether a Constant is an instance
  of one of them (and warns); AstGetField with 'n' or 's' on a Constant
  returns its value (and warns). The DeprecationWarnings carry the call
  site the Filename, Lineno and ModuleName parameters give, as
  warnings._deprecated with stacklevel=3 attributes them to the caller's
  line; without them they carry none }
function AstIsDeprecatedClass(const TypeName: string): Boolean;
function AstIsDeprecatedInstance(const Node: TJsonValue;
  const TypeName: string; const Filename: string = '';
  Lineno: Integer = 0; const ModuleName: string = ''): Boolean;

{ iter_fields / iter_child_nodes / walk }
procedure AstIterFields(const Node: TJsonValue; out Names: TStringArray;
  out Values: TAstNodeArray);
function AstIterChildNodes(const Node: TJsonValue): TAstNodeArray;
function AstWalk(const Node: TJsonValue): TAstNodeArray;

{ copy_location / fix_missing_locations / increment_lineno: the node
  passed is changed in place and also returned }
function AstCopyLocation(var NewNode: TJsonValue;
  const OldNode: TJsonValue): TJsonValue;
function AstFixMissingLocations(var Node: TJsonValue): TJsonValue;
function AstIncrementLineno(var Node: TJsonValue;
  N: Integer = 1): TJsonValue;

{ get_docstring (Found is False where CPython returns None) and
  inspect.cleandoc, which it uses }
function AstGetDocstring(const Node: TJsonValue; Clean: Boolean;
  out Found: Boolean): string;
function InspectCleandoc(const Doc: string): string;

{ get_source_segment (Found is False where CPython returns None) }
function AstGetSourceSegment(const Source: string;
  const Node: TJsonValue; Padded: Boolean;
  out Found: Boolean): string;

{ literal_eval: the result is a Python value in this model - int
  (JsonInt, or an object tagged '_lit'='int' holding the decimal text
  'v' beyond Int64), float, str, bool, None (JsonNull), list (JsonArray),
  tuple (PyTuple), and objects tagged '_lit' = 'bytes' ('v'),
  'complex' ('re', 'im'), 'ellipsis', 'set' ('items') and 'dict'
  ('keys', 'values'), sets and dicts in insertion order.
  AstLiteralRepr is repr() of such a value; with SortSets the items
  of each set are listed sorted by their repr (CPython orders a set by
  hash, which is not modelled). }
function AstLiteralEval(const Source: string): TJsonValue; overload;
function AstLiteralEvalNode(const Node: TJsonValue): TJsonValue;
{ the value of a Constant node }
function AstConstantValue(const Node: TJsonValue): TJsonValue;
function AstLiteralRepr(const V: TJsonValue;
  SortSets: Boolean = False): string;

{ unparse }
function AstUnparse(const Node: TJsonValue): string;

type
  { NodeVisitor: Visit calls the published method named 'visit_' plus
    the node's class name, of type TAstVisitMethod, when the class
    declares one, and GenericVisit otherwise. JsonNull stands for
    None. }
  {$M+}
  TAstNodeVisitor = class
  public
    function Visit(const Node: TJsonValue): TJsonValue; virtual;
    function GenericVisit(const Node: TJsonValue): TJsonValue; virtual;
  published
    function visit_Constant(const Node: TJsonValue): TJsonValue; virtual;
  end;
  {$M-}

  TAstVisitMethod = function(const Node: TJsonValue): TJsonValue of object;

  { NodeTransformer: GenericVisit returns the node with each child
    replaced by what visiting it returned: JsonNull removes the child
    (or the field), a JSON array (not a node) is spliced into a list
    field. The input value itself is not changed. }
  TAstNodeTransformer = class(TAstNodeVisitor)
  public
    function GenericVisit(const Node: TJsonValue): TJsonValue; override;
  end;

implementation

uses
  Math, StringX, ReTables, UnicodeDataX, Warnings;

{ the table of node types with their fields, made from Python's own }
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
  { the parser counts columns from 0 and a SyntaxError from 1 }
  Result.Offset := Col + 1;
  Result.EndLineno := Line;
  Result.EndOffset := Col + 1;
  Result.SourceText := '';
end;

function MakeIndentationError(E: ESyntaxError): EIndentationError;
begin
  { the same error in the class that Python uses for indentation }
  Result := EIndentationError.Create(E.Msg);
  Result.Msg := E.Msg;
  Result.Lineno := E.Lineno;
  Result.Offset := E.Offset;
  Result.EndLineno := E.EndLineno;
  Result.EndOffset := E.EndOffset;
  Result.SourceText := E.SourceText;
  Result.Filename := E.Filename;
end;

function IsOptionalField(const NodeType, Field: string): Boolean;
var
  I, J: Integer;
  Parts: TStringArray;
  P: Integer;
begin
  Result := False;
  { look for the type in the table, then for the field in its list }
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
      { the fields are one string with spaces between them }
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
      { the position attributes of the type, stored in the same way }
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

function HasNodeKey(const E: TJsonValue; const K: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if E.Kind = jkObject then
    for I := 0 to High(E.Keys) do
      if E.Keys[I] = K then
        Exit(True);
end;

function NodeTypeOf(const V: TJsonValue): string;
begin
  Result := '';
  { every node is a JSON object with its type under "_node" }
  if (V.Kind = jkObject) and HasNodeKey(V, '_node') then
    Result := JsonGet(V, '_node').StringValue;
end;

{ Modules/unicodedata.c _getcode as reached through the \N escape
  (with_named_seq 0): Hangul syllable and CJK unified ideograph names
  computed as CPython does (case-sensitive), then a case-insensitive lookup of the listed names
  in the shared ReTables subset plus the CJK compatibility ideograph
  ranges; CPython's full name database and its aliases are not
  carried. }
const
  HangulL: array[0..18] of string = ('G', 'GG', 'N', 'D', 'DD', 'R',
    'M', 'B', 'BB', 'S', 'SS', '', 'J', 'JJ', 'C', 'K', 'T', 'P', 'H');
  HangulV: array[0..20] of string = ('A', 'AE', 'YA', 'YAE', 'EO', 'E',
    'YEO', 'YE', 'O', 'WA', 'WAE', 'OE', 'YO', 'U', 'WEO', 'WE', 'WI',
    'YU', 'EU', 'YI', 'I');
  HangulT: array[0..27] of string = ('', 'G', 'GG', 'GS', 'N', 'NJ',
    'NH', 'D', 'L', 'LG', 'LM', 'LB', 'LS', 'LT', 'LP', 'LH', 'M', 'B',
    'BS', 'S', 'SS', 'NG', 'J', 'C', 'K', 'T', 'P', 'H');

procedure FindSyllable(const S: string; Start: Integer;
  const Table: array of string; out Len, Index: Integer);
var
  I, L1: Integer;
begin
  { the longest entry that fits at Start wins; an empty entry fits everywhere
    }
  Len := -1;
  Index := -1;
  for I := 0 to High(Table) do
  begin
    L1 := Length(Table[I]);
    if L1 <= Len then
      Continue;
    if Copy(S, Start, L1) = Table[I] then
    begin
      Len := L1;
      Index := I;
    end;
  end;
  { no entry fits: nothing is consumed and Index stays -1 }
  if Len = -1 then
    Len := 0;
end;

function IsUnifiedIdeograph(V: Integer): Boolean;
begin
  Result := ((V >= $3400) and (V <= $4DBF)) or
    ((V >= $4E00) and (V <= $9FFF)) or
    ((V >= $20000) and (V <= $2A6DF)) or
    ((V >= $2A700) and (V <= $2B739)) or
    ((V >= $2B740) and (V <= $2B81D)) or
    ((V >= $2B820) and (V <= $2CEA1)) or
    ((V >= $2CEB0) and (V <= $2EBE0)) or
    ((V >= $30000) and (V <= $3134A)) or
    ((V >= $31350) and (V <= $323AF));
end;

function LookupCharNameAst(const Name: string): Integer;
var
  I, EqPos, V, P, Len, LI, VI, TI: Integer;
  U: string;
  Ch: Char;
begin
  Result := -1;
  { two of the three kinds of name are compared with their case, so both
    spellings are needed }
  U := UpperCase(Name);
  if Copy(Name, 1, 16) = 'HANGUL SYLLABLE ' then
  begin
    { a syllable's name is its lead, vowel and tail one after the other }
    P := 17;
    FindSyllable(Name, P, HangulL, Len, LI);
    Inc(P, Len);
    FindSyllable(Name, P, HangulV, Len, VI);
    Inc(P, Len);
    FindSyllable(Name, P, HangulT, Len, TI);
    Inc(P, Len);
    if (LI <> -1) and (VI <> -1) and (TI <> -1) and
      (P = Length(Name) + 1) then
      { the syllables stand in Unicode in the order of these three parts }
      Exit($AC00 + (LI * 21 + VI) * 28 + TI);
    Exit(-1);
  end;
  if Copy(Name, 1, 22) = 'CJK UNIFIED IDEOGRAPH-' then
  begin
    { four or five hex digits after the hyphen }
    if (Length(Name) <> 26) and (Length(Name) <> 27) then
      Exit(-1);
    V := 0;
    for I := 23 to Length(Name) do
    begin
      Ch := Name[I];
      if (Ch >= '0') and (Ch <= '9') then
        V := V * 16 + Ord(Ch) - Ord('0')
      else if (Ch >= 'A') and (Ch <= 'F') then
        V := V * 16 + Ord(Ch) - Ord('A') + 10
      else
        Exit(-1);
    end;
    if IsUnifiedIdeograph(V) then
      Exit(V);
    Exit(-1);
  end;
  if Copy(U, 1, 28) = 'CJK COMPATIBILITY IDEOGRAPH-' then
  begin
    { listed names in CPython's database, one per code point }
    if (Length(U) = 32) or (Length(U) = 33) then
    begin
      V := StrToIntDef('$' + Copy(U, 29, Length(U)), -1);
      if ((V >= $F900) and (V <= $FA6D)) or
        ((V >= $FA70) and (V <= $FAD9)) or
        ((V >= $2F800) and (V <= $2FA1D)) then
        { writing the number again refuses other spellings, such as extra
          zeros }
        if UpperCase(Format('%.4x', [V])) = Copy(U, 29, Length(U)) then
          Exit(V);
    end;
    Exit(-1);
  end;
  { the listed names have the form NAME=hex }
  for I := 0 to High(RE_UNICODE_NAMES) do
  begin
    EqPos := Pos('=', RE_UNICODE_NAMES[I]);
    if (EqPos - 1 = Length(U)) and
      (Copy(RE_UNICODE_NAMES[I], 1, EqPos - 1) = U) then
      Exit(StrToIntDef(Copy(RE_UNICODE_NAMES[I], EqPos + 1,
        Length(RE_UNICODE_NAMES[I])), -1));
  end;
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
  Quote: Char;
begin
  { Objects/bytesobject.c PyBytes_Repr: single quotes unless the
    value holds a single quote and no double quote }
  Quote := Chr(39);
  for I := 0 to High(B) do
    if B[I] = 39 then
      Quote := '"';
  if Quote = '"' then
    for I := 0 to High(B) do
      if B[I] = 34 then
      begin
        Quote := Chr(39);
        Break;
      end;
  Result := 'b' + Quote;
  for I := 0 to High(B) do
  begin
    V := B[I];
    if (V = Ord(Quote)) or (V = 92) then
      { the quote itself and the backslash get a backslash in front }
      Result := Result + Chr(92) + Chr(V)
    else if V = 9 then
      Result := Result + Chr(92) + 't'
    else if V = 10 then
      Result := Result + Chr(92) + 'n'
    else if V = 13 then
      Result := Result + Chr(92) + 'r'
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Chr(92) + 'x' +
        H[((V shr 4) and 15) + 1] + H[(V and 15) + 1];
  end;
  Result := Result + Quote;
end;

function StrBytesAst(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  { a string of bytes, copied one by one }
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
  { with an indent each level starts on a new line }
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

  { a node: its type and then its fields in brackets }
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
      { after a field that is left out, the rest must be named, because their
        place no longer says which they are }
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
      { the value of a constant is written as Python would write it, by the
        kind that was noted }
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
    { lineno and the like, always by name }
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
          { the parser stores the positions under short keys of its own }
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
        { None is left out where the class default is None: end_lineno
          and end_col_offset }
        if (FieldVal.Kind = jkNull) and (Copy(AttrName, 1, 4) = 'end_') then
          Continue;
        SetLength(Args, Length(Args) + 1);
        Args[High(Args)] := AttrName + '=' +
          ScalarRepr(FieldVal, '');
        Keywords := True;
      end;
    end;
    { up to three simple parts stay on one line, even with an indent }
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

  { a list, with each item on a line of its own when there is an indent }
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
    tkNumber, tkString, tkName, tkOp, tkTypeComment, tkAsync, tkAwait);

  TToken = record
    Kind: TTokKind;
    Text: string;   { op/name text, number raw, string content }
    Prefix: string; { string token prefix letters (lowercase) }
    QuoteLen: Integer; { string token quote length 1 or 3 }
    Quote: Char; { its quote character }
    Line: Integer;
    Col: Integer;
    EndLine: Integer;
    EndCol: Integer;
    Level: Integer; { the bracket depth after the token (tok->level) }
    { the tokenizer read past the end of the source to make the token
      (tok->done is E_EOF once it is fetched) }
    AtEnd: Boolean;
  end;

  TTokenArray = array of TToken;

  { a SyntaxWarning of the tokenizer or of the string decoder }
  TParseWarning = record
    { where the parser comes across it, for the order of the warnings: a
      line, a column of bytes and a place within the token }
    KeyLine, KeyCol, KeySub: Integer;
    Msg: string;
    Line: Integer;
    { the SyntaxError that it becomes under an "error" filter: byte columns
      from 1 }
    Offset, EndOffset: Integer;
    { it comes from the tokenizer, and from the middle of an f-string }
    Token, InFString: Boolean;
  end;
  TParseWarningArray = array of TParseWarning;

  TParseWarnings = class
  private
    FItems: TParseWarningArray;
  public
    { does nothing when the same warning is there: a rule that the parser
      tries again reads the string again }
    procedure Add(const W: TParseWarning);
    { gives those of the tokens up to a line and a column, in order, and
      behind them, if Rest is set, those of the tokenizer. With LexError an
      error of the tokenizer follows, which goes before one of the parser. }
    procedure Emit(const Filename: string; const Lines: TStringArray;
      MaxLine, MaxCol: Integer; Rest, LexError: Boolean);
  end;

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
    AltIndents: array of Integer;
    LastWasComma: Boolean;
    BStackCh: TStringArray;
    BStackLine: array of Integer;
    BStackCol: array of Integer;
    { exec input has a newline added at its end (translate_newlines);
      other modes read the text as it is }
    ExecInput: Boolean;
    FNoNl: Boolean; { the source does not end with a newline }
    { the error ended the tokenizer at the end of the source: E_EOF,
      E_EOFS or E_EOLS }
    ErrAtEnd: Boolean;
    { the indentation levels still open at the end (tok->indent), when
      the source does not end with a newline outside exec mode }
    EofIndents: Integer;
    { gets the warnings }
    FWarnings: TParseWarnings;
    { read '# type:' comments (PyCF_TYPE_COMMENTS) }
    FTypeComments: Boolean;
    { the '# type: ignore' comments seen, as line number and tag }
    FTypeIgnoreLines: array of Integer;
    FTypeIgnoreTags: array of string;
    { below Python 3.7 async and await are names outside an async def
      (PyPARSE_ASYNC_HACKS, Parser/tokenizer.c) }
    FAsyncHacks: Boolean;
    FAsyncDef: Boolean;
    FAsyncDefIndent: Integer;
    FAsyncDefNl: Boolean;
    { where the tokenizer's buffer starts: the first line of the token, or
      of the lines that a backslash joins }
    FBufStart: Integer;
    { the f-strings that Pos is in }
    FStrDepth: Integer;
    { a field scan met the closing quote with its brace still open:
      the scans around it must not read the quote again }
    FStrQuoteMet: Boolean;
    function ColAt(P: Integer): Integer;
    function Cur: Char;
    function Peek(Off: Integer): Char;
    function AtEof: Boolean;
    procedure AdvanceLine;
    procedure LineContError;
    procedure AddTok(AKind: TTokKind;
      const AText: string;
      SLine, SCol, ELine, ECol: Integer);
    procedure AddTokHere(AKind: TTokKind;
      const AText: string; StartPos: Integer);
    { LexError at a column of bytes }
    procedure LexErrorB(const Msg: string; ELine, EByteCol: Integer);
    function LineCharCol(ELine, EByteCol: Integer): Integer;
    procedure LexError(const Msg: string;
      ELine, ECol: Integer);
    function CharCol(P: Integer): Integer;
    procedure ProcessIndentAtLineStart;
    procedure TabError;
    procedure UnclosedError;
    function FStrAtClose(Quote: Char; Triple: Boolean): Boolean;
    procedure FStrUnterminated(Triple: Boolean;
      StartLine, StartCol, DetectLine: Integer);
    procedure FStrNestedString(var Content: string;
      OuterQuote: Char; OuterTriple: Boolean);
    procedure FStrScanField(var Content: string; Quote: Char;
      Triple, Raw: Boolean; StartLine, StartCol: Integer;
      FStringOpen: Boolean; var UpNl: Boolean);
    procedure FStrScanBody(var Content: string; Quote: Char;
      Triple, Raw: Boolean; StartLine, StartCol: Integer);
    procedure WarnBrace;
    procedure ScanString(const Prefix: string;
      StartPos: Integer);
    procedure ScanNumber;
    procedure VerifyIdentifier(const Name: string; StartPos: Integer);
    procedure ScanNameOrString;
    procedure ScanOp;
    { tok_get_normal_mode's comment rule with type comments on: 0 not a
      type comment, 1 a TYPE_COMMENT token was emitted, 2 a TYPE_IGNORE
      was recorded; Pos is left at the line end (past its newline for an
      ignore alone on its line) }
    function TryTypeComment: Integer;
    { the token kind of a name: async and await are keywords, except
      that below Python 3.7 they are names outside an async def }
    function NameKind(const Name: string): TTokKind;
    procedure Run;
  public
    constructor Create(const Source: string; AExecInput: Boolean = True);
    function Tokens: TTokenArray;
    function SourceLines: TStringArray;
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
    { the prefix may be in either case }
    LC := Prefix[I];
    if (LC >= 'A') and (LC <= 'Z') then
      LC := Chr(Ord(LC) + 32);
    if LC = C then
      Exit(True);
  end;
end;

{ ---- warnings ---- }

procedure TParseWarnings.Add(const W: TParseWarning);
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if (FItems[I].KeyLine = W.KeyLine) and (FItems[I].KeyCol = W.KeyCol) and
      (FItems[I].KeySub = W.KeySub) and (FItems[I].Msg = W.Msg) then
      Exit;
  { they come nearly in order }
  I := Length(FItems);
  while (I > 0) and ((FItems[I - 1].KeyLine > W.KeyLine) or
    ((FItems[I - 1].KeyLine = W.KeyLine) and
    ((FItems[I - 1].KeyCol > W.KeyCol) or
    ((FItems[I - 1].KeyCol = W.KeyCol) and
    (FItems[I - 1].KeySub > W.KeySub))))) do
    Dec(I);
  Insert(W, FItems, I);
end;

{ _PyPegen_byte_offset_to_character_offset, for an offset from 1 in a line
  that has its newline; one behind the end counts to the null byte }
function CharOffset(const Lines: TStringArray; Line, Offset: Integer): Integer;
var
  I: Integer;
  S: string;
begin
  if (Line < 1) or (Line > Length(Lines)) then
    Exit(Offset);
  S := Lines[Line - 1];
  Result := 0;
  for I := 1 to Math.Min(Offset, Length(S) + 2) do
    if (I > Length(S)) or ((Byte(S[I]) and $C0) <> $80) then
      Inc(Result);
end;

procedure TParseWarnings.Emit(const Filename: string;
  const Lines: TStringArray; MaxLine, MaxCol: Integer;
  Rest, LexError: Boolean);
var
  W: TParseWarning;
  E, Keep: ESyntaxError;
  Behind: Boolean;
begin
  E := nil;
  Behind := False;
  try
    for W in FItems do
    begin
      if (W.KeyLine > MaxLine) or
        ((W.KeyLine = MaxLine) and (W.KeyCol > MaxCol)) then
        Behind := True;
      { after an error only the tokenizer goes on, to look for errors of its
        own (_PyPegen_tokenize_full_source_to_check_for_errors) }
      if (Behind or (E <> nil)) and not (W.Token and (Rest or (E <> nil)))
        then
        Continue;
      Keep := E;
      try
        Warnings.WarnExplicit(W.Msg, ESyntaxWarning, Filename, W.Line, '');
      except
        on ESyntaxWarning do
        begin
          { a SyntaxError gives a more accurate report }
          E := ESyntaxError.Create(W.Msg);
          E.Msg := W.Msg;
          E.Lineno := W.Line;
          E.Offset := CharOffset(Lines, W.Line, W.Offset);
          E.EndLineno := W.Line;
          E.EndOffset := CharOffset(Lines, W.Line, W.EndOffset);
          E.Filename := Filename;
          if (W.Line >= 1) and (W.Line <= Length(Lines)) then
            E.SourceText := Lines[W.Line - 1] + #10;
        end;
      end;
      if (E = Keep) or not W.Token then
        Continue;
      if W.InFString and (Behind or (Keep <> nil)) then
      begin
        E.Free;
        E := Keep;
      end
      else
        Keep.Free;
      LexError := False;
      Break;
    end;
  except
    E.Free;
    raise;
  end;
  if (E <> nil) and LexError then
    FreeAndNil(E);
  if E <> nil then
    raise E;
end;

constructor TLexer.Create(const Source: string; AExecInput: Boolean);
var
  I: Integer;
  CurLine: string;
begin
  inherited Create;
  { build the text anew with every line end turned into a newline, and keep
    the lines for error messages }
  Src := '';
  CurLine := '';
  Lines := nil;
  FWarnings := nil;
  FBufStart := 1;
  FStrDepth := 0;
  FStrQuoteMet := False;
  I := 1;
  while I <= Length(Source) do
  begin
    if Source[I] = #13 then
    begin
      { a carriage return and a newline together are one line end }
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
  { the last line has no newline }
  if CurLine <> '' then
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := CurLine;
    Src := Src + CurLine;
  end;
  ExecInput := AExecInput;
  { LexError and Run need to know this, because exec mode acts as if the
    newline were there }
  FNoNl := (Src <> '') and (Src[Length(Src)] <> #10);
  ErrAtEnd := False;
  EofIndents := 0;
  Toks := nil;
  LastWasComma := False;
  BStackCh := nil;
  BStackLine := nil;
  BStackCol := nil;
  Indents := nil;
  { column 0 is always the outermost level }
  SetLength(Indents, 1);
  Indents[0] := 0;
  AltIndents := nil;
  SetLength(AltIndents, 1);
  AltIndents[0] := 0;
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
  { a column counts bytes from the start of the line, 0 for the first }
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
  { #0 stands for the end of the source, so callers need no range check }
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

procedure TLexer.LineContError;
begin
  { E_LINECONT: the column is where the tokenizer stands in its buffer, less
    one; at the end of the source it stands on the backslash's end }
  if Pos + 1 > Length(Src) then
    LexError('unexpected character after line continuation character',
      Line, CharOffset(Lines, Line, Pos - FBufStart + 1) - 1);
  LexError('unexpected character after line continuation character',
    Line, CharOffset(Lines, Line, Pos - FBufStart + 2) - 1);
end;

procedure TLexer.AdvanceLine;
begin
  { Pos is on the newline: step past it and note where the new line starts }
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
  { the parser's error rules look at whether a comma came just before }
  LastWasComma := (AKind = tkOp) and (AText = ',');
  SetLength(Toks, Length(Toks) + 1);
  Toks[High(Toks)].Kind := AKind;
  Toks[High(Toks)].Text := AText;
  Toks[High(Toks)].Prefix := '';
  Toks[High(Toks)].Quote := #0;
  Toks[High(Toks)].QuoteLen := 1;
  { the start is inclusive, the end is the column after the last character }
  Toks[High(Toks)].Line := SLine;
  Toks[High(Toks)].Col := SCol;
  Toks[High(Toks)].EndLine := ELine;
  Toks[High(Toks)].EndCol := ECol;
  { the depth of open brackets, for the errors about unclosed brackets }
  Toks[High(Toks)].Level := Depth;
  { a name, number or operator is ended by reading the character after
    it, which is the end itself when no newline follows }
  Toks[High(Toks)].AtEnd := (not ExecInput) and (Pos > Length(Src)) and
    (AKind in [tkName, tkNumber, tkOp, tkAsync, tkAwait]);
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
  I, N: Integer;
begin
  { tokenizer.c sets E_EOFS or E_EOLS for a string that the end of the
    source leaves open, and E_EOF after a line continuation; an exec
    source has its own newline at the end, where a single-quoted
    string stops unless a backslash goes before the newline }
  if Copy(Msg, 1, 26) = 'unterminated triple-quoted' then
    ErrAtEnd := True
  else if (Copy(Msg, 1, 27) = 'unterminated string literal') and AtEof then
  begin
    if ExecInput and FNoNl then
    { count the backslashes at the end: an odd number escapes the newline that
      the tokenizer adds }
    begin
      N := 0;
      I := Length(Src);
      while (I >= 1) and (Src[I] = '\') do
      begin
        Inc(N);
        Dec(I);
      end;
      ErrAtEnd := Odd(N);
    end
    else
      ErrAtEnd := True;
  end
  else if Msg = 'unexpected EOF while parsing' then
    ErrAtEnd := True;
  E := MakeSyntaxError(Msg, ELine, ECol);
  { the errors of tok_nextc's continuation check: E_EOF has no end
    column, E_LINECONT an end of 0 }
  if Msg = 'unexpected EOF while parsing' then
    E.EndOffset := -1
  else if Msg = 'unexpected character after line continuation character'
    then
    E.EndOffset := 0;
  { the exception carries the text of the line, as Python shows it under the
    message }
  if (ELine >= 1) and (ELine <= Length(Lines)) then
    E.SourceText := Lines[ELine - 1] + #10;
  raise E;
end;

{ a column of bytes in line ELine as characters }
function TLexer.LineCharCol(ELine, EByteCol: Integer): Integer;
var
  I: Integer;
begin
  Result := EByteCol;
  if (ELine < 1) or (ELine > Length(Lines)) or (EByteCol <= 0) then
    Exit;
  { count the bytes that start a character; UTF-8 follow bytes are 10xxxxxx }
  Result := 0;
  for I := 1 to EByteCol do
    { a column past the end of the line counts one for each byte }
    if (I > Length(Lines[ELine - 1])) or
      ((Byte(Lines[ELine - 1][I]) and $C0) <> $80) then
      Inc(Result);
end;

procedure TLexer.LexErrorB(const Msg: string; ELine, EByteCol: Integer);
begin
  LexError(Msg, ELine, LineCharCol(ELine, EByteCol));
end;

{ the characters (not bytes) of the current line before index P: the
  offsets of a SyntaxError count characters }
function TLexer.CharCol(P: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := LineStart to P - 1 do
    if (I <= Length(Src)) and ((Byte(Src[I]) and $C0) <> $80) then
      Inc(Result);
end;

procedure TLexer.ProcessIndentAtLineStart;
const
  TABSIZE = 8;
  ALTTABSIZE = 1;
var
  E: EIndentationError;
  P, Col, AltCol, StartPos, K, I: Integer;
  Rest: Char;
begin
  { tok_get of Parser/tokenizer.c at the start of a line: Col counts
    tabs to multiples of 8 and AltCol to multiples of 1; the two must
    order the indentation levels alike, or the indentation mixes tabs
    and spaces inconsistently. A form feed starts the count again. }
  { P reads ahead over the white space while Pos stays at the line start }
  StartPos := Pos;
  P := Pos;
  Col := 0;
  AltCol := 0;
  while (P <= Length(Src)) and (Src[P] in [' ', #9, #12]) do
  begin
    if Src[P] = ' ' then
    begin
      Inc(Col);
      Inc(AltCol);
    end
    else if Src[P] = #9 then
    begin
      Col := (Col div TABSIZE + 1) * TABSIZE;
      AltCol := (AltCol div ALTTABSIZE + 1) * ALTTABSIZE;
    end
    else
    begin
      Col := 0;
      AltCol := 0;
    end;
    Inc(P);
  end;
  { the first character after the indentation tells what kind of line it is }
  Rest := #0;
  if P <= Length(Src) then
    Rest := Src[P];
  if (Rest = '#') and FTypeComments then
  begin
    { a type comment on a line of its own is a token of its own, and an
      ignore alone on its line consumes the newline }
    Pos := P;
    case TryTypeComment of
      1:
        begin
          { the newline behind the comment is a NEWLINE token }
          LineHasTokens := True;
          AtLineStart := False;
          Exit;
        end;
      2: Exit;
    end;
    Pos := StartPos;
  end;
  { the end of the source is not a blank line when no newline ends the
    last line outside exec mode: its indentation counts }
  if ((Rest = #0) and (ExecInput or not FNoNl or (P = StartPos))) or
    (Rest = #10) or (Rest = #13) or (Rest = '#') then
  begin
    { blank/comment-only line: skip whole line }
    while (Pos <= Length(Src)) and (Src[Pos] <> #10) do
      Inc(Pos);
    if Pos <= Length(Src) then
      AdvanceLine;
    FBufStart := LineStart;
    Exit;
  end;
  { a backslash in the indentation must end the line }
  if (Rest = '\') and (P < Length(Src)) and (Src[P + 1] <> #10) and
    (Copy(Src, P + 1, 2) <> #13#10) then
  begin
    Pos := P;
    LineContError;
  end;
  if Col = Indents[High(Indents)] then
  begin
    { the same level: both ways of counting must agree }
    if AltCol <> AltIndents[High(AltIndents)] then
      TabError;
  end
  else if Col > Indents[High(Indents)] then
  begin
    { deeper: both counts must have grown, then a new level opens }
    if AltCol <= AltIndents[High(AltIndents)] then
      TabError;
    SetLength(Indents, Length(Indents) + 1);
    Indents[High(Indents)] := Col;
    SetLength(AltIndents, Length(AltIndents) + 1);
    AltIndents[High(AltIndents)] := AltCol;
    AddTok(tkIndent, Copy(Src, StartPos, P - StartPos),
      Line, 0, Line, Col);
    { the tokenizer is done (E_EOF) once it reads the indentation of a last
      line that is only whitespace }
    Toks[High(Toks)].AtEnd := Rest = #0;
  end
  else
  begin
    { shallower: tokenizer.c counts the levels to close in pendin and
      returns an ERRORTOKEN before any DEDENT is emitted when the line
      lies between two open levels or mixes tabs and spaces, so the
      dedents are only added once both checks have passed }
    K := 0;
    while (Length(Indents) - K > 1) and
      (Indents[High(Indents) - K] > Col) do
      Inc(K);
    { the line lies between two open levels }
    if Indents[High(Indents) - K] <> Col then
    begin
      E := EIndentationError.Create(
        'unindent does not match any outer indentation level');
      E.Msg := 'unindent does not match any outer indentation level';
      E.Lineno := Line;
      { where the tokenizer stands: after the line and its newline }
      E.Offset := Length(Lines[Line - 1]);
      if ExecInput or (Line < Length(Lines)) or not FNoNl then
        Inc(E.Offset);
      E.EndLineno := Line;
      { _PyPegen_raise_error: the error token has no end column }
      E.EndOffset := -1;
      if (Line >= 1) and (Line <= Length(Lines)) then
        E.SourceText := Lines[Line - 1] + #10;
      raise E;
    end;
    if AltCol <> AltIndents[High(AltIndents) - K] then
      TabError;
    { close the levels, one DEDENT token each }
    for I := 1 to K do
    begin
      SetLength(Indents, Length(Indents) - 1);
      SetLength(AltIndents, Length(AltIndents) - 1);
      { the text is the indentation of the line, for error offsets }
      AddTok(tkDedent, Copy(Src, StartPos, P - StartPos), Line, 0, Line, 0);
      Toks[High(Toks)].AtEnd := Rest = #0;
    end;
  end;
  { tokenizer.c: an async def ends when the indentation returns to the
    level of its outermost 'async', once past the signature's newline }
  if FAsyncDef and FAsyncDefNl and (Depth = 0) and (Rest <> #10) and
    (FAsyncDefIndent >= Length(Indents) - 1) then
  begin
    FAsyncDef := False;
    FAsyncDefIndent := 0;
    FAsyncDefNl := False;
  end;
  { step past the indentation; the first token is next }
  Pos := P;
  AtLineStart := False;
end;

{ '%c' was never closed, at the innermost open bracket }
procedure TLexer.UnclosedError;
var
  L, C, I, K: Integer;
  E: ESyntaxError;
begin
  K := High(BStackCh);
  L := BStackLine[K];
  C := 0;
  if (L >= 1) and (L <= Length(Lines)) then
    { the stack holds a column of bytes and the message needs characters }
    for I := 1 to BStackCol[K] do
      if (I > Length(Lines[L - 1])) or
        ((Byte(Lines[L - 1][I]) and $C0) <> $80) then
        Inc(C);
  ErrAtEnd := True;
  E := MakeSyntaxError(Format('''%s'' was never closed', [BStackCh[K]]),
    L, C);
  E.EndOffset := 0;
  if (L >= 1) and (L <= Length(Lines)) then
    E.SourceText := Lines[L - 1] + #10;
  raise E;
end;

{ indenterror: E_TABSPACE, reported at the start of the line }
procedure TLexer.TabError;
var
  E: ETabError;
begin
  E := ETabError.Create('inconsistent use of tabs and spaces in indentation');
  E.Msg := E.Message;
  E.Lineno := Line;
  E.Offset := 1;
  E.EndLineno := Line;
  E.EndOffset := 0;
  if (Line >= 1) and (Line <= Length(Lines)) then
    E.SourceText := Lines[Line - 1] + #10;
  raise E;
end;

{ PEP 701 f-string scanning (Parser/tokenizer.c tok_get_fstring_mode
  and the replacement-field states): the body of an f-string is
  copied into Content with its nested strings verbatim, so a field
  may hold any string literal, including one that reuses the outer
  quote. FStrAtClose tests for the closing quote(s) at Pos. }
function TLexer.FStrAtClose(Quote: Char; Triple: Boolean): Boolean;
begin
  if Cur <> Quote then
    Exit(False);
  if Triple then
    Result := (Peek(1) = Quote) and (Peek(2) = Quote)
  else
    Result := True;
end;

procedure TLexer.FStrUnterminated(Triple: Boolean;
  StartLine, StartCol, DetectLine: Integer);
begin
  { the position is the start of the f-string; the line of the message is
    where the tokenizer found the end, not the start line }
  if Triple then
    LexErrorB(Format(
      'unterminated triple-quoted f-string literal (detected at line %d)',
      [DetectLine]), StartLine, StartCol)
  else
    LexErrorB(Format(
      'unterminated f-string literal (detected at line %d)',
      [DetectLine]), StartLine, StartCol);
end;

{ a string literal nested in a replacement field: its prefix letters
  are already in Content; copy it, opening and closing quotes
  included }
procedure TLexer.FStrNestedString(var Content: string;
  OuterQuote: Char; OuterTriple: Boolean);
var
  Q: Char;
  Tri, NestF, NestRaw: Boolean;
  K, SL, SC: Integer;
begin
  Q := Cur;
  Tri := (Peek(1) = Q) and (Peek(2) = Q);
  NestF := False;
  NestRaw := False;
  { the letters just copied are the prefix; an "f" among them makes this an
    f-string too }
  K := Length(Content);
  while (K >= 1) and (Content[K] in ['a'..'z', 'A'..'Z']) do
  begin
    if Content[K] in ['f', 'F'] then
      NestF := True;
    if Content[K] in ['r', 'R'] then
      NestRaw := True;
    Dec(K);
  end;
  { where the string starts, for the errors below }
  SL := Line;
  SC := ColAt(Pos);
  if Tri then
  begin
    Content := Content + Q + Q + Q;
    Inc(Pos, 3);
  end
  else
  begin
    Content := Content + Q;
    Inc(Pos);
  end;
  { an f-string inside the field has fields of its own }
  if NestF then
  begin
    FStrScanBody(Content, Q, Tri, NestRaw, SL, SC);
    if Tri then
      Content := Content + Q + Q + Q
    else
      Content := Content + Q;
    Exit;
  end;
  while True do
  begin
    if (AtEof or ((Cur = #10) and (not Tri))) and
      (Q = OuterQuote) and (Tri = OuterTriple) then
      (* tokenizer.c: an unterminated string opened with the enclosing
         f-string's quote means the field's closing brace is missing *)
      LexErrorB('f-string: expecting ''}''', SL, SC);
    if AtEof then
    begin
      if Tri then
        LexErrorB(Format(
          'unterminated triple-quoted string literal (detected at line %d)',
          [Length(Lines)]), SL, SC)
      else
        LexErrorB(Format(
          'unterminated string literal (detected at line %d)',
          [SL]), SL, SC);
    end;
    if FStrAtClose(Q, Tri) then
    begin
      if Tri then
      begin
        Content := Content + Q + Q + Q;
        Inc(Pos, 3);
      end
      else
      begin
        Content := Content + Q;
        Inc(Pos);
      end;
      Exit;
    end;
    if Cur = #10 then
    begin
      if not Tri then
        LexErrorB(Format(
          'unterminated string literal (detected at line %d)',
          [SL]), SL, SC);
      Content := Content + Cur;
      AdvanceLine;
      Continue;
    end;
    Content := Content + Cur;
    { the character after a backslash never ends the string }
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
      Continue;
    end;
    Inc(Pos);
  end;
end;

{ a replacement field: Pos is just after its opening brace; copies up to and
  including the matching closing brace (or stops at the enclosing closing
  quote, leaving the parser to report the bad field). FStringOpen says
  whether the opening brace was seen in f-string mode (tok_get_fstring_mode):
  only then does a colon at the top level start a format specification and
  only then is a mismatched bracket the field's own brace (python.gram and
  tok_get_normal_mode count curly_bracket_expr_start_depth) }
procedure TLexer.FStrScanField(var Content: string; Quote: Char;
  Triple, Raw: Boolean; StartLine, StartCol: Integer;
  FStringOpen: Boolean; var UpNl: Boolean);
var
  StCh, Name: string;
  StLine, StCol: array of Integer;
  NameStart, DetectLine: Integer;
  InSpec, HadField, ExprStarted, Nl: Boolean;

  procedure PushOpen(C: Char; L, Col: Integer);
  begin
    { the open brackets as a string, with their positions beside it }
    StCh := StCh + C;
    SetLength(StLine, Length(StCh));
    SetLength(StCol, Length(StCh));
    StLine[High(StLine)] := L;
    StCol[High(StCol)] := Col;
  end;

  procedure NeverClosed;
  var
    E: ESyntaxError;
    K: Integer;
  begin
    { tokenizer.c at EOF with open brackets }
    ErrAtEnd := True;
    { the innermost bracket is the one to report }
    K := Length(StCh);
    E := MakeSyntaxError(Format('''%s'' was never closed',
      [StCh[K]]), StLine[K - 1], LineCharCol(StLine[K - 1], StCol[K - 1]));
    E.EndLineno := StLine[K - 1];
    E.EndOffset := 0;
    if (StLine[K - 1] >= 1) and (StLine[K - 1] <= Length(Lines)) then
      E.SourceText := Lines[StLine[K - 1] - 1] + #10;
    raise E;
  end;

  function Opener(C: Char): Char;
  begin
    case C of
      ')': Result := '(';
      ']': Result := '[';
    else
      Result := '{';
    end;
  end;

  { white space and comments behind a newline of a single-quoted spec:
    tok_get_fstring_mode skips them; a comment is kept as a row of "#",
    so that no bracket in it is taken for one of the field }
  procedure SkipSpecRest;
  begin
    while not AtEof do
    begin
      if Cur in [' ', #9, #12, #10] then
      begin
        Content := Content + Cur;
        if Cur = #10 then
        begin
          AdvanceLine;
          { the tokenizer refills its buffer at each line }
          FBufStart := LineStart;
        end
        else
          Inc(Pos);
      end
      else if Cur = '#' then
      begin
        while (not AtEof) and (Cur <> #10) do
        begin
          Content := Content + '#';
          Inc(Pos);
        end;
      end
      else
        Break;
    end;
  end;

  { the error behind a newline of a single-quoted spec spans the token
    that stands there (RAISE_SYNTAX_ERROR_ON_NEXT_TOKEN); a string that
    the end of the line or of the source leaves open is a tokenizer error
    of its own (tok_get_normal_mode) }
  procedure SpecTokenError;
  var
    E: ESyntaxError;
    I, EL, EC, SL, SC, DetectLine, L0, C0: Integer;
    C, Q, C2: Char;
    StrTriple, Terminated: Boolean;
    SawB, SawR, SawU, SawF: Boolean;

    procedure Step;
    begin
      { one character further; the follow bytes belong to it }
      if Src[I] = #10 then
      begin
        Inc(EL);
        EC := 0;
      end
      else
        Inc(EC);
      Inc(I);
      while (I <= Length(Src)) and
        ((Byte(Src[I]) and $C0) = $80) do
        Inc(I);
    end;

    { the string that starts at I: Q is its quote, StrTriple its quote
      size; scans to its end and says whether it closes }
    procedure ScanString;
    begin
      Q := Src[I];
      StrTriple := (I + 2 <= Length(Src)) and (Src[I + 1] = Q) and
        (Src[I + 2] = Q);
      Step;
      if StrTriple then
      begin
        Step;
        Step;
      end;
      Terminated := False;
      while I <= Length(Src) do
      begin
        if Src[I] = '\' then
        begin
          Step;
          if I <= Length(Src) then
            Step;
        end
        else if (Src[I] = Q) and
          ((not StrTriple) or
          ((I + 2 <= Length(Src)) and (Src[I + 1] = Q) and
          (Src[I + 2] = Q))) then
        begin
          Step;
          if StrTriple then
          begin
            Step;
            Step;
          end;
          Terminated := True;
          Break;
        end
        else if (Src[I] = #10) and (not StrTriple) then
          Break
        else
          Step;
      end;
    end;

    { the tokenizer's error for a string that the line end or the end of
      the source leaves open: at the start of the string, and the line of
      the message is where the scan stopped (tok_get_normal_mode) }
    procedure StringOpenError;
    begin
      if I > Length(Src) then
        DetectLine := Length(Lines)
      else
        DetectLine := EL;
      if (Q = Quote) and (StrTriple = Triple) then
        { the string opens with the enclosing f-string's own quote: the
          field's closing brace is missing }
        LexErrorB('f-string: expecting ''}''', SL, SC)
      else if StrTriple then
        LexErrorB(Format(
          'unterminated triple-quoted string literal (detected at line %d)',
          [DetectLine]), SL, SC)
      else
        LexErrorB(Format(
          'unterminated string literal (detected at line %d)',
          [DetectLine]), SL, SC);
    end;

  begin
    EL := Line;
    EC := CharCol(Pos);
    I := Pos;
    C := Cur;
    SL := Line;
    SC := ColAt(Pos);
    { the token starts here; a number scan moves Pos, so the start of
      the error is kept apart }
    L0 := Line;
    C0 := CharCol(Pos);
    if (C in ['a'..'z', 'A'..'Z', '_']) or (Byte(C) >= 128) then
    begin
      { a name, or the prefix of a string: the letters b, r, u and f in
        the order and combinations tok_get_normal_mode accepts }
      SawB := False;
      SawR := False;
      SawU := False;
      SawF := False;
      while I <= Length(Src) do
      begin
        C2 := Src[I];
        if (not (SawB or SawU or SawF)) and (C2 in ['b', 'B']) then
          SawB := True
        else if (not (SawB or SawU or SawR or SawF)) and
          (C2 in ['u', 'U']) then
          SawU := True
        else if (not (SawR or SawU)) and (C2 in ['r', 'R']) then
          SawR := True
        else if (not (SawF or SawB or SawU)) and (C2 in ['f', 'F']) then
          SawF := True
        else
          Break;
        Step;
        if (I <= Length(Src)) and (Src[I] in ['''', '"']) then
        begin
          if SawF then
          begin
            { an f-string: the token is FSTRING_START, the prefix and the
              opening quotes only }
            Step;
            if (I + 1 <= Length(Src)) and (Src[I] = Src[I - 1]) and
              (Src[I + 1] = Src[I - 1]) then
            begin
              Step;
              Step;
            end;
          end
          else
          begin
            { an ordinary string: the token is the whole string }
            ScanString;
            if not Terminated then
              StringOpenError;
          end;
          E := MakeSyntaxError('f-string: expecting ''}'', or format specs',
            Line, CharCol(Pos));
          E.EndLineno := EL;
          E.EndOffset := EC + 1;
          if (Line >= 1) and (Line <= Length(Lines)) then
            E.SourceText := Lines[Line - 1] + #10;
          raise E;
        end;
      end;
      { no quote behind the letters: a name }
      while (I <= Length(Src)) and
        ((Src[I] in ['a'..'z', 'A'..'Z', '0'..'9', '_']) or
        (Byte(Src[I]) >= 128)) do
        Step;
    end
    else if C in ['0'..'9'] then
    begin
      { a number: regular mode scans it with verify_end_of_number, so
        a bad number gives the tokenizer's own error, and a clean one
        is the token the parser refuses, with that token's span;
        ScanNumber leaves Pos at the character after the number }
      ScanNumber;
      EL := Line;
      EC := CharCol(Pos);
    end
    else if (C = '''') or (C = '"') then
    begin
      { a string without a prefix }
      ScanString;
      if not Terminated then
        StringOpenError;
    end
    else
    begin
      { an operator: one to three characters; a colon stands alone here,
        for it starts a format specification of its own }
      if (Pos + 2 <= Length(Src)) and
        ((Copy(Src, Pos, 3) = '...') or (Copy(Src, Pos, 3) = '**=') or
        (Copy(Src, Pos, 3) = '//=') or (Copy(Src, Pos, 3) = '<<=') or
        (Copy(Src, Pos, 3) = '>>=')) then
      begin
        Step;
        Step;
        Step;
      end
      else if (C <> ':') and (Pos + 1 <= Length(Src)) and
        ((Copy(Src, Pos, 2) = '==') or (Copy(Src, Pos, 2) = '!=') or
        (Copy(Src, Pos, 2) = '<=') or (Copy(Src, Pos, 2) = '>=') or
        (Copy(Src, Pos, 2) = '**') or (Copy(Src, Pos, 2) = '//') or
        (Copy(Src, Pos, 2) = '<<') or (Copy(Src, Pos, 2) = '>>') or
        (Copy(Src, Pos, 2) = '+=') or (Copy(Src, Pos, 2) = '-=') or
        (Copy(Src, Pos, 2) = '*=') or (Copy(Src, Pos, 2) = '/=') or
        (Copy(Src, Pos, 2) = '%=') or (Copy(Src, Pos, 2) = '&=') or
        (Copy(Src, Pos, 2) = '|=') or (Copy(Src, Pos, 2) = '^=') or
        (Copy(Src, Pos, 2) = '@=') or (Copy(Src, Pos, 2) = '->')) then
      begin
        Step;
        Step;
      end
      else
        Step;
    end;
    E := MakeSyntaxError('f-string: expecting ''}'', or format specs',
      L0, C0);
    E.EndLineno := EL;
    E.EndOffset := EC + 1;
    if (L0 >= 1) and (L0 <= Length(Lines)) then
      E.SourceText := Lines[L0 - 1] + #10;
    raise E;
  end;

  { the parser's report of an empty field, at the character that shows
    what is missing (python.gram, invalid_replacement_field); behind a
    spec-ending newline the tokenizer must raise it, because it reads
    ahead of the parser }
  procedure FieldOpenError(const Msg: string);
  var
    E: ESyntaxError;
  begin
    E := MakeSyntaxError(Msg, Line, CharCol(Pos));
    E.EndLineno := Line;
    E.EndOffset := E.Offset + 1;
    if (Line >= 1) and (Line <= Length(Lines)) then
      E.SourceText := Lines[Line - 1] + #10;
    raise E;
  end;

  { a colon at the top level of a field that regular mode opened (behind
    a spec-ending newline): python.gram takes it as the start of a format
    specification, but the specification is tokenized in regular mode, so
    only a nested replacement field may follow it; anything else is an
    error at that token }
  procedure SpecColonError;
  var
    SavePos, SaveLine, SaveLineStart, SaveBufStart: Integer;
  begin
    SavePos := Pos;
    SaveLine := Line;
    SaveLineStart := LineStart;
    SaveBufStart := FBufStart;
    { past the colon itself }
    Inc(Pos);
    { skip what regular mode skips between two tokens }
    while not AtEof do
    begin
      if Cur in [' ', #9, #12] then
        Inc(Pos)
      else if Cur = #10 then
      begin
        AdvanceLine;
        FBufStart := LineStart;
      end
      else if Cur = '#' then
      begin
        while (not AtEof) and (Cur <> #10) do
          Inc(Pos);
      end
      else if Cur = '\' then
      begin
        if Peek(1) = #10 then
        begin
          Inc(Pos);
          AdvanceLine;
          FBufStart := LineStart;
        end
        else if Peek(1) = #0 then
          NeverClosed
        else
          LineContError;
      end
      else
        Break;
    end;
    if AtEof then
      NeverClosed;
    if (Cur = '}') or (Cur = '{') then
    begin
      { an empty specification or a nested replacement field: the colon
        and what follows are copied, and the parser splits them }
      Pos := SavePos;
      Line := SaveLine;
      LineStart := SaveLineStart;
      FBufStart := SaveBufStart;
    end
    else
      SpecTokenError;
  end;

begin
  { the field's opening brace was just copied: it sits at Pos - 1 }
  StCh := '';
  StLine := nil;
  StCol := nil;
  PushOpen('{', Line, ColAt(Pos - 1));
  InSpec := False;
  HadField := False;
  ExprStarted := False;
  { newlines read in f-string mode on the way through this field and
    the fields inside it: UpNl carries them to the scan around this
    one, which starts with a clean slate of its own }
  Nl := False;
  while True do
  begin
    if AtEof then
    begin
      { the end of the source: in a triple-quoted specification the
        tokenizer reports the f-string itself; a single-quoted
        specification ends at the end of the input like at a newline,
        and the open bracket is reported instead }
      if InSpec and Triple then
        FStrUnterminated(Triple, StartLine, StartCol, Length(Lines));
      NeverClosed;
    end;
    if InSpec then
    begin
      { format spec: literal text with nested fields }
      if FStrAtClose(Quote, Triple) then
      begin
        { the string closes while this field is still open: its brace
          stays on the tokenizer's bracket stack, and when a newline
          was read in f-string mode on the way here the tokenizer
          reaches the end of the input with it open and reports the
          brace (tokenizer.c, E_EOF with level > 0); without one the
          parser reports the bad field itself, so the scans around
          this one must not read the quote again }
        if Nl then
          NeverClosed;
        FStrQuoteMet := True;
        Exit;
      end;
      if Cur = '{' then
      begin
        Content := Content + Cur;
        Inc(Pos);
        { a field inside the specification }
        FStrScanField(Content, Quote, Triple, Raw, StartLine, StartCol,
          True, Nl);
        if FStrQuoteMet then
        begin
          if Nl then
            UpNl := True;
          Exit;
        end;
        HadField := True;
        Continue;
      end;
      if Cur = '}' then
      begin
        Content := Content + Cur;
        Inc(Pos);
        if Nl then
          UpNl := True;
        Exit;
      end;
      if Cur = #10 then
      begin
        { a newline read in f-string mode: tok_get_fstring_mode }
        Nl := True;
        { a single-quoted f-string's format spec ends at the line
          end (tok_get_fstring_mode); what follows is the expression
          part again, where only white space, comments, a nested field
          or the closing brace may come }
        if not Triple then
        begin
          { after a field in the specification tok->in_format_spec is off }
          if HadField then
            FStrUnterminated(Triple, StartLine, StartCol, Line);
          SkipSpecRest;
          { after the newline only a nested field or the closing brace
            may follow; a nested field is scanned and the same rule
            applies to what comes after it }
          while True do
          begin
            if AtEof then
              NeverClosed;
            if Cur = '}' then
            begin
              Content := Content + Cur;
              Inc(Pos);
              if Nl then
                UpNl := True;
              Exit;
            end;
            if Cur = '\' then
            begin
              { regular mode reads a line continuation here }
              if Peek(1) = #10 then
              begin
                Content := Content + Cur;
                Inc(Pos);
                Content := Content + Cur;
                AdvanceLine;
                FBufStart := LineStart;
                Continue;
              end;
              if Peek(1) = #0 then
                NeverClosed;
              LineContError;
            end;
            if (Cur = ')') or (Cur = ']') then
              { the bracket on the stack is the field's own brace }
              LexErrorB(Format('f-string: unmatched ''%s''', [Cur]),
                Line, ColAt(Pos));
            if Cur <> '{' then
              SpecTokenError;
            Content := Content + Cur;
            Inc(Pos);
            { the brace stands in regular mode, so no format
              specification may start inside the field it opens }
            FStrScanField(Content, Quote, Triple, Raw, StartLine, StartCol,
              False, Nl);
            HadField := True;
            SkipSpecRest;
          end;
        end;
        Content := Content + Cur;
        AdvanceLine;
        Continue;
      end;
      Content := Content + Cur;
      if Cur = '\' then
      begin
        Inc(Pos);
        if AtEof then
          { an escape sequence at the very end of the input }
          FStrUnterminated(Triple, StartLine, StartCol, Line)
        else if Cur = #10 then
        begin
          { a line continuation: the newline is consumed, and the end of
            the input right behind it leaves the f-string open }
          DetectLine := Line;
          Content := Content + Cur;
          AdvanceLine;
          FBufStart := LineStart;
          if AtEof then
            FStrUnterminated(Triple, StartLine, StartCol, DetectLine);
        end
        else if Cur in ['{', '}'] then
        begin
          if not Raw then
            WarnBrace;
        end
        else
        begin
          Content := Content + Cur;
          Inc(Pos);
        end;
        Continue;
      end;
      Inc(Pos);
      Continue;
    end;
    { expression part }
    { a string inside the field may hold brackets and colons of its own }
    if (Cur = Chr(39)) or (Cur = '"') then
    begin
      FStrNestedString(Content, Quote, Triple);
      ExprStarted := True;
      Continue;
    end;
    if Cur = #10 then
    begin
      Content := Content + Cur;
      AdvanceLine;
      FBufStart := LineStart;
      Continue;
    end;
    if Cur = '\' then
    begin
      { a line continuation; at the end of the input the tokenizer stops
        with E_EOF, and the open bracket is reported }
      if Peek(1) = #0 then
        NeverClosed
      else if Peek(1) <> #10 then
        LineContError;
      Content := Content + Cur;
      Inc(Pos);
      Continue;
    end;
    { a comment goes up to the end of the line; it is kept as a row of "#",
      so that no quote or bracket in it is taken for one of the field }
    if Cur = '#' then
    begin
      while (not AtEof) and (Cur <> #10) do
      begin
        Content := Content + '#';
        Inc(Pos);
      end;
      Continue;
    end;
    { an empty field behind a spec-ending newline is reported where the
      parser's invalid rules report it, before the tokenizer reads on }
    if (not FStringOpen) and (not ExprStarted) then
    begin
      if Cur = '}' then
        FieldOpenError('f-string: valid expression required before ''}''')
      else if Cur = '!' then
        FieldOpenError('f-string: valid expression required before ''!''')
      else if Cur = ':' then
        FieldOpenError('f-string: valid expression required before '':''');
    end;
    { a name, whose characters are checked here, where the position is known }
    if (Cur in ['a'..'z', 'A'..'Z', '0'..'9', '_']) or (Byte(Cur) >= 128) then
    begin
      NameStart := Pos;
      while (not AtEof) and ((Cur in ['a'..'z', 'A'..'Z', '0'..'9', '_']) or
        (Byte(Cur) >= 128)) do
        Inc(Pos);
      Name := Copy(Src, NameStart, Pos - NameStart);
      VerifyIdentifier(Name, NameStart);
      Content := Content + Name;
      ExprStarted := True;
      Continue;
    end;
    { brackets must match before the field can end }
    if Cur in ['(', '[', '{'] then
    begin
      PushOpen(Cur, Line, ColAt(Pos));
      ExprStarted := True;
    end
    else if Cur in [')', ']', '}'] then
    begin
      if StCh[Length(StCh)] <> Opener(Cur) then
      begin
        if (Length(StCh) = 1) and FStringOpen then
          { the bracket on the stack is the field's own brace }
          LexErrorB(Format('f-string: unmatched ''%s''', [Cur]),
            Line, ColAt(Pos))
        else
          LexErrorB(Format(
            'closing parenthesis ''%s'' does not match opening ' +
            'parenthesis ''%s''', [Cur, StCh[Length(StCh)]]),
            Line, ColAt(Pos));
      end;
      SetLength(StCh, Length(StCh) - 1);
      SetLength(StLine, Length(StCh));
      SetLength(StCol, Length(StCh));
      { the field's own brace was closed }
      if StCh = '' then
      begin
        if (not ExprStarted) and (not FStringOpen) then
          FieldOpenError('f-string: valid expression required before ''}''');
        Content := Content + Cur;
        Inc(Pos);
        if Nl then
          UpNl := True;
        Exit;
      end;
      ExprStarted := True;
    end
    { a colon outside all inner brackets starts the format specification }
    else if (Cur = ':') and (Length(StCh) = 1) then
    begin
      if FStringOpen then
        InSpec := True
      else
        SpecColonError;
      ExprStarted := True;
    end
    else if not (Cur in [' ', #9, #12]) then
      ExprStarted := True;
    Content := Content + Cur;
    Inc(Pos);
  end;
end;

{ a backslash before the brace at Pos: warn_invalid_escape_sequence }
procedure TLexer.WarnBrace;
var
  W: TParseWarning;
begin
  if FWarnings = nil then
    Exit;
  W.KeyLine := Line;
  W.KeyCol := ColAt(Pos);
  W.KeySub := 0;
  W.Msg := Format('invalid escape sequence ''\%s''', [Cur]);
  W.Line := Line;
  W.Offset := ColAt(Pos) + 1;
  W.EndOffset := W.Offset;
  W.Token := True;
  W.InFString := True;
  FWarnings.Add(W);
end;

{ the literal part of an f-string body (Pos after the opening
  quotes); stops at, and consumes, the closing quotes }
procedure TLexer.FStrScanBody(var Content: string; Quote: Char;
  Triple, Raw: Boolean; StartLine, StartCol: Integer);
var
  Nl: Boolean;
begin
  { an error leaves it as it is, so that InFString tells of it }
  Inc(FStrDepth);
  while True do
  begin
    if AtEof then
      FStrUnterminated(Triple, StartLine, StartCol, Length(Lines));
    if FStrAtClose(Quote, Triple) then
    begin
      if Triple then
        Inc(Pos, 3)
      else
        Inc(Pos);
      Dec(FStrDepth);
      Exit;
    end;
    { only triple quotes may go over several lines }
    if Cur = #10 then
    begin
      if not Triple then
        FStrUnterminated(Triple, StartLine, StartCol, Line);
      Content := Content + Cur;
      AdvanceLine;
      Continue;
    end;
    { copy the backslash and the next character; they are decoded later }
    if Cur = '\' then
    begin
      Content := Content + Cur;
      Inc(Pos);
      { a brace keeps its meaning after a backslash }
      if (not AtEof) and (Cur in ['{', '}']) then
      begin
        if not Raw then
          WarnBrace;
      end
      else if not AtEof then
      begin
        Content := Content + Cur;
        if Cur = #10 then
          AdvanceLine
        else
          Inc(Pos);
      end;
      Continue;
    end;
    if (Cur = '{') or (Cur = '}') then
    begin
      { a doubled brace is text }
      if Peek(1) = Cur then
      begin
        Content := Content + Cur + Cur;
        Inc(Pos, 2);
        Continue;
      end;
      if Cur = '}' then
        LexError('f-string: single ''}'' is not allowed', Line,
          CharCol(Pos));
      Content := Content + Cur;
      Inc(Pos);
      { a single opening brace starts a field; each field starts with
        a clean slate of its own for the newlines read in f-string
        mode, and for a closing quote a field inside it has met }
      Nl := False;
      FStrQuoteMet := False;
      FStrScanField(Content, Quote, Triple, Raw, StartLine, StartCol,
        True, Nl);
      Continue;
    end;
    Content := Content + Cur;
    Inc(Pos);
  end;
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
  { Pos is on the opening quote and StartPos on the prefix }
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
  { an f-string is scanned by its own routines, and the token holds its raw
    text }
  if IsF then
  begin
    FStrScanBody(Content, Quote, Triple, HasPrefixChar(Prefix, 'r'),
      StartLine, StartCol);
    AddTok(tkString, Content, StartLine, StartCol,
      Line, ColAt(Pos));
    Toks[High(Toks)].Prefix := Prefix;
    Toks[High(Toks)].Quote := Quote;
    if Triple then
      Toks[High(Toks)].QuoteLen := 3
    else
      Toks[High(Toks)].QuoteLen := 1;
    LineHasTokens := True;
    AtLineStart := False;
    Exit;
  end;
  { an ordinary string: copy up to the closing quote, with the escapes
    untouched }
  while True do
  begin
    if AtEof then
    begin
      if Triple then
        LexErrorB(Format(
          'unterminated triple-quoted string literal (detected at line %d)',
          [Length(Lines)]), StartLine, StartCol)
      else
        LexErrorB(Format(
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
          LexErrorB(Format(
            'unterminated string literal (detected at line %d)',
            [StartLine]), StartLine, StartCol);
        if Cur = #10 then
          LexErrorB(Format(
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
    { with triple quotes a single quote is just text }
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
    { a newline ends a single-quoted string too early }
    else if Cur = #10 then
    begin
      if (not Triple) and
        not (IsF and (BDepth > 0)) then
        LexErrorB(Format(
          'unterminated string literal (detected at line %d)',
          [StartLine]), StartLine, StartCol);
      Content := Content + Cur;
      AdvanceLine;
    end
    { the character after a backslash is always copied, so an escaped quote
      does not end the string }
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
      { IsF is always False here, so this part does nothing }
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
  { the token spans the prefix and both quotes }
  AddTok(tkString, Content, StartLine, StartCol,
    Line, ColAt(Pos));
  Toks[High(Toks)].Prefix := Prefix;
  Toks[High(Toks)].Quote := Quote;
  if Triple then
    Toks[High(Toks)].QuoteLen := 3
  else
    Toks[High(Toks)].QuoteLen := 1;
  LineHasTokens := True;
  AtLineStart := False;
end;

procedure TLexer.ScanNumber;
{ the number part of tok_get in Parser/tokenizer.c, with
  tok_decimal_tail and verify_end_of_number; NextC and Backup stand for
  tok_nextc and tok_backup. A literal followed by a keyword that may
  follow it ('1if') is let through, with a SyntaxWarning. }
type
  TNumState = (nsDone, nsFraction, nsAfterFraction, nsExponent,
    nsImaginary);
var
  StartPos, ZerosEnd: Integer;
  C, E: Char;
  NonZero: Boolean;
  State: TNumState;
  Err: ESyntaxError;

  function NextC: Char;
  begin
    if Pos > Length(Src) then
      { at the end no character was read, so Backup must not step back }
      Exit(#0);
    Result := Src[Pos];
    Inc(Pos);
  end;

  procedure Backup(Ch: Char);
  begin
    if Ch <> #0 then
      Dec(Pos);
  end;

  { syntaxerror(): at the characters read so far }
  procedure Error(const Msg: string);
  begin
    LexError(Msg, Line, CharCol(Pos) - 1);
  end;

  function IsDigit(Ch: Char): Boolean;
  begin
    Result := Ch in ['0'..'9'];
  end;

  function IsXDigit(Ch: Char): Boolean;
  begin
    Result := Ch in ['0'..'9', 'a'..'f', 'A'..'F'];
  end;

  function IsIdentChar(Ch: Char): Boolean;
  begin
    Result := (Ch in ['a'..'z', 'A'..'Z', '_', '0'..'9']) or
      (Byte(Ch) >= 128);
  end;

  { lookahead(): Test follows, and then no identifier character }
  function LookAhead(const Test: string): Boolean;
  begin
    Result := (Copy(Src, Pos, Length(Test)) = Test) and
      not ((Pos + Length(Test) <= Length(Src)) and
      IsIdentChar(Src[Pos + Length(Test)]));
  end;

  function DecimalTail: Char;
  begin
    while True do
    begin
      { digits with single underscores between them }
      repeat
        Result := NextC;
      until not IsDigit(Result);
      if Result <> '_' then
        Break;
      Result := NextC;
      if not IsDigit(Result) then
      begin
        Backup(Result);
        Error('invalid decimal literal');
      end;
    end;
  end;

  procedure VerifyEnd(Ch: Char; const Kind: string);
  var
    R: Boolean;
    W: TParseWarning;
  begin
    { the letter starts a keyword such as "and" or "else", which may follow a
      number }
    case Ch of
      'a': R := LookAhead('nd');
      'e': R := LookAhead('lse');
      'f': R := LookAhead('or');
      'i': R := (Pos <= Length(Src)) and (Src[Pos] in ['f', 'n', 's']);
      'o': R := LookAhead('r');
      'n': R := LookAhead('ot');
    else
      R := False;
    end;
    if R then
    begin
      if FWarnings = nil then
        Exit;
      Backup(Ch);
      W.KeyLine := Line;
      W.KeyCol := ColAt(Pos);
      W.KeySub := 0;
      W.Msg := Format('invalid %s literal', [Kind]);
      W.Line := Line;
      W.Offset := ColAt(Pos);
      W.EndOffset := W.Offset;
      W.Token := True;
      W.InFString := False;
      FWarnings.Add(W);
      NextC;
      Exit;
    end;
    { any other letter right after the number is an error }
    if (Byte(Ch) < 128) and IsIdentChar(Ch) then
    begin
      Backup(Ch);
      Error(Format('invalid %s literal', [Kind]));
    end;
  end;

  { the digits of a hexadecimal, octal or binary literal }
  procedure RadixDigits(const Digits: TSysCharSet; const Kind: string;
    CheckDecimal: Boolean);
  begin
    C := NextC;
    repeat
      { one underscore may stand before each group of digits }
      if C = '_' then
        C := NextC;
      if not (C in Digits) then
      begin
        if CheckDecimal and IsDigit(C) then
          Error(Format('invalid digit ''%s'' in %s literal', [C, Kind]));
        Backup(C);
        Error(Format('invalid %s literal', [Kind]));
      end;
      repeat
        C := NextC;
      until not (C in Digits);
    until C <> '_';
    if CheckDecimal and IsDigit(C) then
      Error(Format('invalid digit ''%s'' in %s literal', [C, Kind]));
    VerifyEnd(C, Kind);
  end;

begin
  StartPos := Pos;
  State := nsDone;
  C := NextC;
  if C = '.' then
  begin
    { a number that starts with a period }
    C := NextC;
    State := nsFraction;
  end
  else if C = '0' then
  begin
    C := NextC;
    if C in ['x', 'X'] then
      RadixDigits(['0'..'9', 'a'..'f', 'A'..'F'], 'hexadecimal', False)
    else if C in ['o', 'O'] then
      RadixDigits(['0'..'7'], 'octal', True)
    else if C in ['b', 'B'] then
      RadixDigits(['0', '1'], 'binary', True)
    else
    begin
      NonZero := False;
      { maybe old-style octal; in any case, allow '0' as a literal }
      while True do
      begin
        if C = '_' then
        begin
          C := NextC;
          if not IsDigit(C) then
          begin
            Backup(C);
            Error('invalid decimal literal');
          end;
        end;
        { zeros in front, as in 00 or 0_0 }
        if C <> '0' then
          Break;
        C := NextC;
      end;
      ZerosEnd := Pos;
      { a digit other than 0 follows: right only as part of a float or an
        imaginary number }
      if IsDigit(C) then
      begin
        NonZero := True;
        C := DecimalTail;
      end;
      if C = '.' then
      begin
        C := NextC;
        State := nsFraction;
      end
      else if C in ['e', 'E'] then
        State := nsExponent
      else if C in ['j', 'J'] then
        State := nsImaginary
      else if NonZero then
      begin
        { old-style octal: now disallowed }
        Backup(C);
        Err := MakeSyntaxError('leading zeros in decimal integer ' +
          'literals are not permitted; use an 0o prefix for octal ' +
          'integers', Line, CharCol(StartPos));
        Err.EndOffset := CharCol(ZerosEnd);
        if (Line >= 1) and (Line <= Length(Lines)) then
          Err.SourceText := Lines[Line - 1] + #10;
        raise Err;
      end
      else
        VerifyEnd(C, 'decimal');
    end;
  end
  else
  begin
    C := DecimalTail;
    if C = '.' then
    begin
      C := NextC;
      State := nsFraction;
    end
    else
      State := nsAfterFraction;
  end;
  { the digits after the period may be missing }
  if State = nsFraction then
  begin
    if IsDigit(C) then
      C := DecimalTail;
    State := nsAfterFraction;
  end;
  if State = nsAfterFraction then
  begin
    if C in ['e', 'E'] then
      State := nsExponent
    else if C in ['j', 'J'] then
      State := nsImaginary
    else
    begin
      VerifyEnd(C, 'decimal');
      State := nsDone;
    end;
  end;
  if State = nsExponent then
  begin
    { E keeps the letter, in case it is not an exponent after all }
    E := C;
    C := NextC;
    if C in ['+', '-'] then
    begin
      C := NextC;
      if not IsDigit(C) then
      begin
        Backup(C);
        Error('invalid decimal literal');
      end;
    end
    else if not IsDigit(C) then
    begin
      { 'e' starts the next token }
      Backup(C);
      VerifyEnd(E, 'decimal');
      Backup(E);
      C := #0;
      State := nsDone;
    end;
    if State = nsExponent then
    begin
      C := DecimalTail;
      if C in ['j', 'J'] then
        State := nsImaginary
      else
      begin
        VerifyEnd(C, 'decimal');
        State := nsDone;
      end;
    end;
  end;
  if State = nsImaginary then
  begin
    C := NextC;
    VerifyEnd(C, 'imaginary');
  end;
  { the character after the number belongs to the next token }
  Backup(C);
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
    (L = 'rb') or (L = 'br') or (L = 'rf') or (L = 'fr');
end;

{ verify_identifier: every character of a name must be one that a name may
  hold (XID_Start for the first, XID_Continue for the others) }
procedure TLexer.VerifyIdentifier(const Name: string; StartPos: Integer);
var
  I, N, Cp: Integer;
  Ch, Before: string;
begin
  I := 1;
  Before := '';
  while I <= Length(Name) do
  begin
    N := 1;
    while (I + N <= Length(Name)) and
      ((Byte(Name[I + N]) and $C0) = $80) do
      Inc(N);
    if N > 1 then
    begin
      Ch := Copy(Name, I, N);
      if not StringX.PythonIsIdentifier(Before + Ch) then
      begin
        Cp := Byte(Ch[1]) and ($FF shr (N + 1));
        for N := 2 to Length(Ch) do
          Cp := (Cp shl 6) or (Byte(Ch[N]) and $3F);
        if StringX.FmtIsPrintableCp(Cp) then
          LexError(Format('invalid character ''%s'' (U+%.4x)', [Ch, Cp]),
            Line, CharCol(StartPos + I - 1))
        else
          LexError(Format('invalid non-printable character U+%.4x', [Cp]),
            Line, CharCol(StartPos + I - 1));
      end;
    end;
    Before := 'a';
    Inc(I, N);
  end;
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
  { bytes from 128 on are parts of letters outside ASCII }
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
  { a quote right after a short name may make it a string prefix }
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
  VerifyIdentifier(Name, StartPos);
  AddTokHere(NameKind(Name), Name, StartPos);
  LineHasTokens := True;
  AtLineStart := False;
end;

const
  OP3: array[0..3] of string =
    ('**=', '//=', '<<=', '>>=');
  OP2: array[0..15] of string =
    ('**', '//', '<<', '>>', '==', '!=', '<=', '>=',
    ':=', '->', '+=', '-=', '*=', '/=', '%=', '<>');

procedure TLexer.ScanOp;
var
  Want: Char;
  StartPos: Integer;
  I: Integer;
  Three, Two: string;
begin
  { the longest operator that fits is taken }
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
  { three periods are the ellipsis }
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
      { remember where the bracket was opened }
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
        { a closing bracket with none open }
        if Length(BStackCh) = 0 then
          LexErrorB(Format('unmatched ''%s''', [Cur]),
            Line, ColAt(Pos));
        if Cur = ')' then
          Want := '('
        else if Cur = ']' then
          Want := '['
        else
          Want := '{';
        if BStackCh[High(BStackCh)] <> Want then
        begin
          { the message names the line when it is another one }
          if BStackLine[High(BStackLine)] <> Line then
            LexError(Format('closing parenthesis ''%s'' does not match ' +
              'opening parenthesis ''%s'' on line %d',
              [Cur, BStackCh[High(BStackCh)], BStackLine[High(BStackLine)]]),
              Line, CharCol(Pos))
          else
            LexError(Format('closing parenthesis ''%s'' does not match ' +
              'opening parenthesis ''%s''', [Cur, BStackCh[High(BStackCh)]]),
              Line, CharCol(Pos));
        end;
        SetLength(BStackCh, Length(BStackCh) - 1);
        SetLength(BStackLine, Length(BStackLine) - 1);
        SetLength(BStackCol, Length(BStackCol) - 1);
        if Depth > 0 then
          Dec(Depth);
      end;
      Inc(Pos);
      AddTokHere(tkOp, Copy(Src, StartPos, 1), StartPos);
      LineHasTokens := True;
      AtLineStart := False;
    end;
    '$', '?', '`':
    begin
      { PyToken_OneChar gives OP for them; no rule takes one }
      Inc(Pos);
      AddTokHere(tkOp, Copy(Src, StartPos, 1), StartPos);
      LineHasTokens := True;
      AtLineStart := False;
    end;
  else
    { what is left is a control character }
    LexError(Format('invalid non-printable character U+%.4x', [Ord(Cur)]),
      Line, CharCol(Pos));
  end;
end;

{ tok_get_normal_mode's comment rule with PyCF_TYPE_COMMENTS: the
  comment at Pos must start with '# type:', whose spaces may be any run
  of spaces and tabs. When the text behind the prefix begins with
  'ignore' followed by nothing or by a character that is not
  alphanumeric ASCII, it is a TYPE_IGNORE, recorded with its line and
  the tag behind 'ignore'; otherwise it is a TYPE_COMMENT token carrying
  the text behind the prefix. Returns 0 when the comment is not a type
  comment (Pos unmoved), 1 for a TYPE_COMMENT (Pos at the line end), 2
  for a TYPE_IGNORE (Pos at the line end, or past its newline when the
  comment alone fills its line). }
function TLexer.TryTypeComment: Integer;
var
  LineEnd, I, StartCol, TypeCol, CommentLine: Integer;
  Alone, IsIgnore: Boolean;
  Rest, Tag: string;
begin
  Result := 0;
  CommentLine := Line;
  { the end of the comment: the newline or the end of the source }
  LineEnd := Pos;
  while (LineEnd <= Length(Src)) and (Src[LineEnd] <> #10) do
    Inc(LineEnd);
  { alone on its line: only white space before the '#' }
  Alone := True;
  for I := LineStart to Pos - 1 do
    if not (Src[I] in [' ', #9, #12]) then
    begin
      Alone := False;
      Break;
    end;
  { the prefix '# type: ', whose spaces match any run of spaces/tabs }
  I := Pos + 1;
  StartCol := ColAt(Pos);
  while (I < LineEnd) and (Src[I] in [' ', #9]) do
    Inc(I);
  if (I + 4 >= LineEnd) or (Copy(Src, I, 5) <> 'type:') then
    Exit;
  Inc(I, 5);
  while (I < LineEnd) and (Src[I] in [' ', #9]) do
    Inc(I);
  TypeCol := StartCol + (I - Pos);
  Rest := Copy(Src, I, LineEnd - I);
  IsIgnore := (Length(Rest) >= 6) and (Copy(Rest, 1, 6) = 'ignore') and
    ((Length(Rest) = 6) or
    not ((Rest[7] in ['0'..'9', 'a'..'z', 'A'..'Z']) or
    (Byte(Rest[7]) >= 128)));
  Pos := LineEnd;
  if IsIgnore then
  begin
    Tag := Copy(Rest, 7, MaxInt);
    if Alone and (LineEnd <= Length(Src)) then
    begin
      { the newline of an ignore alone on its line is consumed, and it
        belongs to the tag }
      Tag := Tag + #10;
      AdvanceLine;
    end
    else if Alone and ExecInput and FNoNl then
      { exec mode acts as if the newline were there (tokenizer.c fakes
        it on a last line without one), and it belongs to the tag too }
      Tag := Tag + #10;
    SetLength(FTypeIgnoreLines, Length(FTypeIgnoreLines) + 1);
    FTypeIgnoreLines[High(FTypeIgnoreLines)] := CommentLine;
    SetLength(FTypeIgnoreTags, Length(FTypeIgnoreTags) + 1);
    FTypeIgnoreTags[High(FTypeIgnoreTags)] := Tag;
    Exit(2);
  end;
  AddTok(tkTypeComment, Rest, CommentLine, TypeCol, CommentLine,
    ColAt(LineEnd));
  Exit(1);
end;

{ async and await are keywords, except that below Python 3.7 they are
  ordinary names outside an async def, and 'async' is a keyword only
  when 'def' follows (Parser/tokenizer.c tok_get_normal_mode) }
function TLexer.NameKind(const Name: string): TTokKind;
var
  SavePos, I: Integer;
begin
  Result := tkName;
  if (Name <> 'async') and (Name <> 'await') then
    Exit;
  if (not FAsyncHacks) or FAsyncDef then
  begin
    if Name = 'async' then
      Exit(tkAsync);
    Exit(tkAwait);
  end;
  if Name = 'await' then
    Exit;
  { 'async' is a keyword only when the next token is the name 'def' }
  SavePos := Pos;
  while (Pos <= Length(Src)) and (Src[Pos] in [' ', #9]) do
    Inc(Pos);
  I := Pos;
  while I <= Length(Src) do
  begin
    if (Src[I] in ['a'..'z', 'A'..'Z', '0'..'9', '_']) or
      (Byte(Src[I]) >= 128) then
      Inc(I)
    else
      Break;
  end;
  if (I - Pos = 3) and (Copy(Src, Pos, 3) = 'def') then
  begin
    { the outermost async def sets the level the state ends at }
    if not FAsyncDef then
    begin
      FAsyncDef := True;
      FAsyncDefIndent := Length(Indents) - 1;
    end;
    Result := tkAsync;
  end;
  Pos := SavePos;
end;

procedure TLexer.Run;
var
  C: Char;
  CommentCol: Integer;
  Had: Boolean;

  procedure AddNewline;
  var
    C0: Integer;
  begin
    C0 := ColAt(Pos);
    { after a comment the newline token starts where the comment does }
    if CommentCol >= 0 then
      C0 := CommentCol;
    if FAsyncDef then
      FAsyncDefNl := True;
    AddTok(tkNewline, '', Line, C0, Line, ColAt(Pos) + 1);
  end;

begin
  CommentCol := -1;
  Had := False;
  while True do
  begin
    { at the start of a line, outside brackets, the indentation counts }
    if AtLineStart and (Depth = 0) and
      (not InContinuation) and (not AtEof) then
    begin
      ProcessIndentAtLineStart;
      Continue;
    end;
    if AtEof then
    begin
      { E_EOF inside brackets: raise_unclosed_parentheses_error }
      if Length(BStackCh) > 0 then
        UnclosedError;
      if FNoNl and not ExecInput then
      begin
        { no newline to end the last line: the ENDMARKER comes at once }
        EofIndents := Length(Indents) - 1;
        AddTok(tkEOF, '', Length(Lines), -1, Length(Lines), -1);
        Toks[High(Toks)].AtEnd := True;
        Exit;
      end;
      if LineHasTokens and (Depth = 0) then
        AddNewline;
      { close the levels that are still open }
      while Length(Indents) > 1 do
      begin
        SetLength(Indents, Length(Indents) - 1);
        AddTok(tkDedent, '', Length(Lines), -1, Length(Lines), -1);
        Toks[High(Toks)].AtEnd := True;
      end;
      { the ENDMARKER is on the last line read, with no position on it
        (col_offset -1) }
      AddTok(tkEOF, '', Length(Lines), -1, Length(Lines), -1);
      Toks[High(Toks)].AtEnd := True;
      Exit;
    end;
    C := Cur;
    if C = #10 then
    begin
      { no newline token for an empty line or inside brackets }
      if (Depth = 0) and LineHasTokens then
        AddNewline;
      CommentCol := -1;
      AdvanceLine;
      FBufStart := LineStart;
      InContinuation := False;
      Continue;
    end;
    if (C = ' ') or (C = #9) or (C = #12) then
    begin
      Inc(Pos);
      Continue;
    end;
    if C = '#' then
    begin
      if FTypeComments and (TryTypeComment <> 0) then
        { a TYPE_COMMENT token was emitted or an ignore recorded; Pos is
          at the line end, whose newline is read next }
        Continue;
      { tok->start stays at the comment, so the NEWLINE starts there }
      CommentCol := ColAt(Pos);
      while (not AtEof) and (Cur <> #10) do
        Inc(Pos);
      Continue;
    end;
    if C = '\' then
    begin
      { line continuation: only a newline may follow the backslash }
      if Peek(1) = #10 then
      begin
        if Pos + 2 > Length(Src) then
          LexError('unexpected EOF while parsing', Line, CharCol(Pos + 1));
        Inc(Pos);
        { the logical line goes on: its tokens still need a NEWLINE }
        Had := LineHasTokens;
        AdvanceLine;
        LineHasTokens := Had;
        InContinuation := True;
        AtLineStart := False;
        Continue;
      end;
      if (Pos + 1 > Length(Src)) and ExecInput then
        LexError('unexpected EOF while parsing', Line, CharCol(Pos + 1));
      LineContError;
    end;
    AtLineStart := False;
    { the first character tells the kind of token }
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

{ _PyPegen_new_identifier: a name with letters outside ASCII is normalized
  to NFKC }
function IdentOf(const Tok: TToken): string;
var
  I: Integer;
begin
  Result := Tok.Text;
  for I := 1 to Length(Result) do
    if Byte(Result[I]) >= $80 then
      Exit(UnicodeDataX.Normalize('NFKC', Tok.Text));
end;

{ set_fstring_expr: the text that "=" shows goes without its comments; as in
  Python a "#" in a string counts as one too }
function WithoutComments(const S: string): string;
var
  I: Integer;
  Skip: Boolean;
begin
  Result := '';
  Skip := False;
  for I := 1 to Length(S) do
  begin
    if S[I] = '#' then
      Skip := True
    else if S[I] = #10 then
      Skip := False;
    if not Skip then
      Result := Result + S[I];
  end;
end;

function LexAll(const Source: string;
  Found: TParseWarnings; AsyncHacks: Boolean;
  InAsyncDef: Boolean): TTokenArray;
var
  Lx: TLexer;
begin
  Lx := TLexer.Create(Source);
  try
    Lx.FWarnings := Found;
    { the fields of an f-string are lexed with the state the tokenizer
      has around them: below Python 3.7 async and await are soft
      keywords, and inside an async def they are keywords }
    Lx.FAsyncHacks := AsyncHacks;
    if InAsyncDef then
    begin
      Lx.FAsyncDef := True;
      Lx.FAsyncDefNl := True;
      { the state never ends inside the field }
      Lx.FAsyncDefIndent := -1;
    end;
    Lx.Run;
    Result := Lx.Tokens;
  finally
    Lx.Free;
  end;
end;


{ ---- parser ---- }

const
  MultipleStatementsMsg =
    'multiple statements found while compiling a single statement';

type
  TBinOpInfo = record
    Tok: string;
    Node: string;
  end;

  TParser = class
  private
    Toks: TTokenArray;
    P: Integer;
    FMaxP: Integer; { the furthest token read }
    FSeen: Integer; { the furthest token looked at (p->fill - 1) }
    FSeenAll: Integer; { the same, with the invalid_* checks }
    FExecInput: Boolean; { exec mode: the source has a newline at its end }
    { inside the checks of the invalid_* rules, which CPython's first
      parser pass does not run: what they read is not counted in FSeen }
    FFrozen: Integer;
    { the token that stands for the tokenizer's error, or -1 }
    FErrTok: Integer;
    Lines: TStringArray;
    FAllowWalrus: Boolean;
    FSrcEndsNl: Boolean; { the source text ends with a newline }
    FBarry: Boolean; { PyPARSE_BARRY_AS_BDFL }
    { parse '# type:' comments (PyCF_TYPE_COMMENTS) }
    FTypeComments: Boolean;
    { the '# type: ignore' comments the tokenizer saw, as line and tag }
    FTypeIgnoreLines: array of Integer;
    FTypeIgnoreTags: array of string;
    { the type comment after the colon of a for, with or def, taken by
      ParseSuite when FTakeColonTypeComment is set }
    FColonTypeComment: string;
    FTakeColonTypeComment: Boolean;
    { a for or a with takes a type comment after its colon }
    FTakeColonTC: Boolean;
    { whether ParseSuite took a type comment after the colon }
    FColonTCFound: Boolean;
    { a type comment that no rule takes is an error at the comment;
      counted up while a rule that does take one is checked }
    FTCLegal: Integer;
    { inside the body of an async def (for the lexing of f-string
      fields) }
    FInAsyncDef: Boolean;
    { the debug text buffer of tokenizer.c (last_expr_buffer): the
      index in Tok.Text where its text starts (0: no brace has set it
      yet), and f_string_debug, set by a standalone '=' in a field }
    FStrBufAbs: Integer;
    FStrDebug: Boolean;
    { the minor version of the 3.x grammar to accept (-1: the latest) }
    FFeatureVersion: Integer;
    FEscBase: Integer; { content index where the escape-decoded
      segment starts (positions in escape errors count from it) }
    FWarnings: TParseWarnings;
    { the first invalid escape sequence after FEscBase: the index of the
      character after the backslash, or 0 }
    FBadEscape: Integer;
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
    function ErrLast(const Tok: TToken; const Msg: string): ESyntaxError;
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
    { CHECK_VERSION of the grammar: raise the syntax error when the
      feature needs a newer Python than FFeatureVersion, at the last
      token read, as _PyPegen_raise_error gives it }
    procedure CheckVersion(Version: Integer; const Msg: string);
    { a TYPE_COMMENT token stands here }
    function AtTypeComment: Boolean;
    function ColonTCNode: TJsonValue;
    procedure WarnEscape(Found: TParseWarnings;
      const Content, Quotes: string;
      TokLine, TokCol, KeyLine, KeyCol, KeySub: Integer);
    function StringConstant(const Tok: TToken): TJsonValue;
    function ParseFString(const Content: string;
      IsRaw: Boolean; const Tok: TToken): TJsonValue;
    function ParseFStringAt(const Content: string;
      IsRaw: Boolean; const Tok: TToken;
      BaseIdx: Integer; IsSpec: Boolean;
      CurlyDepth: Integer = 1; PostNl: Boolean = False): TJsonValue;
    function EvalEscapeAt(const Content: string;
      var I: Integer; IsRaw: Boolean;
      IsBytes: Boolean;
      const Tok: TToken): string;
    { for_if_clauses followed by Close, looked at without moving on }
    function TryComprehensions(const Close: string): Boolean;
    procedure InvalidComprehension(const A: TJsonValue);
    { invalid_assignment: the ':' expression after a target that cannot
      be annotated; without one the error is the generic one }
    procedure AnnotationAfterBadTarget;
    function TryAfterOp: Boolean;
    function CharCol(L, ByteCol: Integer): Integer;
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
    function FoldStrings(const Flat: TJsonValueArray;
      FStringFound: Boolean; const Tok: TToken): TJsonValueArray;
    function ParseStringConcat(
      const FirstTok: TToken): TJsonValue;
    function ParsePattern: TJsonValue;
    function ParseCasePatterns: TJsonValue;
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
    function NodeError(const Node: TJsonValue;
      const Msg: string): ESyntaxError;
    function NodeRangeError(const A, B: TJsonValue;
      const Msg: string): ESyntaxError;
    procedure CheckMissingComma(StartP: Integer; const A: TJsonValue);
    procedure CheckKvValue;
    procedure ParseKvPair(out Key, Value: TJsonValue; AfterComma: Boolean);
    function TokIndexAfter(const Tok: TToken): Integer;
    function PeekTokBack(const Tok: TToken): TToken;
    function TokRangeError(const A, B: TToken;
      const Msg: string): ESyntaxError;
    procedure CheckAssignTargets(const Chunks: TJsonValueArray;
      const ChunkToks: array of Integer; FirstEq: Integer);
    function ParseTargetSingle(
      const Ctx: string): TJsonValue;
    function ParseTargetList(
      const Ctx: string): TJsonValue;
    function ParseExprList: TJsonValue;
    function ParseStarExpression: TJsonValue;
    function ParseStarExpressions: TJsonValue;
    function ParseStarNamedExpression: TJsonValue;
    function ParseYieldOrStarExpressions: TJsonValue;
    function ParseBinChain(Level: Integer): TJsonValue;
    function ParseLevel(Level: Integer): TJsonValue;
    function ParseElifRest: TJsonValueArray;
    function ParseFuncParams(
      IsLambda: Boolean): TJsonValue;
    function ParseParamList(
      IsLambda: Boolean): TJsonValue;
    function ParseSuite(const Context: string;
      KwLine: Integer; Forced: Boolean = False): TJsonValueArray;
    { the long indentation error of the invalid_*_stmt rules, at the
      current token (RAISE_INDENTATION_ERROR) }
    procedure BlockIndentError(const Context: string;
      KwLine, ColonLine: Integer);
    function ParseWithItems: TJsonValueArray;
    function AtSourceEnd: Boolean;
    function AtIdent: Boolean;
    function TryBlockError: ESyntaxError;
    procedure ForceColon;
    function ParseStatements: TJsonValueArray;
    function ParseStatement: TJsonValueArray;
    function ParseStatementRest: TJsonValueArray;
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
    function ParseExpressions: TJsonValue;
    function ParseInteractive: TJsonValue;
    function ParseFuncType: TJsonValue;
  end;

constructor TParser.Create(const AToks: TTokenArray;
  const ALines: TStringArray);
begin
  inherited Create;
  { the parser takes all tokens at once and moves with an index }
  Toks := AToks;
  Lines := ALines;
  P := 0;
  { ":=" is allowed until a rule forbids it }
  FAllowWalrus := True;
  FErrTok := -1;
end;

function TParser.Cur: TToken;
begin
  { note how far the parser has looked, for the choice of the error message }
  if P > FSeenAll then
    FSeenAll := P;
  if (P > FSeen) and (FFrozen = 0) then
    FSeen := P;
  { past the end the last token repeats }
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
  if I > FSeenAll then
    FSeenAll := I;
  if (I > FSeen) and (FFrozen = 0) then
    FSeen := I;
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
  { one step past the last token is allowed }
  if P <= High(Toks) then
    Inc(P);
  if P > FMaxP then
    FMaxP := P;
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

{ _PyPegen_byte_offset_to_character_offset: a column of UTF-8 bytes in
  line L as characters }
function TParser.CharCol(L, ByteCol: Integer): Integer;
var
  I: Integer;
begin
  Result := ByteCol;
  if (L < 1) or (L > Length(Lines)) or (ByteCol <= 0) then
    Exit;
  Result := 0;
  { count the bytes that start a character }
  for I := 1 to ByteCol do
    if (I > Length(Lines[L - 1])) or
      ((Byte(Lines[L - 1][I]) and $C0) <> $80) then
      Inc(Result);
end;

function TParser.ErrAt(const Tok: TToken;
  const Msg: string): ESyntaxError;
begin
  Result := MakeSyntaxError(Msg, Tok.Line, CharCol(Tok.Line, Tok.Col));
  Result.EndLineno := Tok.EndLine;
  Result.EndOffset := CharCol(Tok.EndLine, Tok.EndCol) + 1;
  { an f-string starts with a token of its own, the prefix and the quote }
  if (Tok.Kind = tkString) and (Pos('f', Tok.Prefix) > 0) and
    (Msg = 'invalid syntax') then
  begin
    Result.EndLineno := Tok.Line;
    Result.EndOffset := Result.Offset + Length(Tok.Prefix) + Tok.QuoteLen;
  end;
  if (Tok.Line >= 1) and (Tok.Line <= Length(Lines)) then
    Result.SourceText := Lines[Tok.Line - 1] + #10;
end;

function TParser.ErrHere(const Msg: string): ESyntaxError;
begin
  Result := ErrAt(Cur, Msg);
end;

{ CHECK_VERSION of Grammar/python.gram: INVALID_VERSION_CHECK raises
  "%s only supported in Python 3.%i and greater" when the feature
  needs a newer version than the parser's. RAISE_SYNTAX_ERROR reports
  the last token read (p->tokens[p->fill - 1]), which is FSeen here }
procedure TParser.CheckVersion(Version: Integer; const Msg: string);
var
  S: Integer;
begin
  if (FFeatureVersion >= 0) and (FFeatureVersion < Version) then
  begin
    S := FSeen;
    if S > High(Toks) then
      S := High(Toks);
    raise ErrLast(Toks[S],
      Format('%s only supported in Python 3.%d and greater',
      [Msg, Version]));
  end;
end;

function TParser.AtTypeComment: Boolean;
begin
  Result := Cur.Kind = tkTypeComment;
end;

{ the type comment ParseSuite took after the colon, as a node field }
function TParser.ColonTCNode: TJsonValue;
begin
  if FColonTCFound then
    Result := JsonString(FColonTypeComment)
  else
    Result := JsonNull;
end;

{ _PyPegen_raise_error: RAISE_SYNTAX_ERROR with no location, at the last
  token read; a token with no column (the ENDMARKER, a DEDENT at the end)
  puts the offset where the tokenizer stopped, after the last line and
  its newline }
function TParser.ErrLast(const Tok: TToken; const Msg: string): ESyntaxError;
var
  I, N: Integer;
begin
  Result := ErrAt(Tok, Msg);
  if (Tok.Kind in [tkDedent, tkIndent]) and (Tok.Col <> -1) then
  begin
    { an INDENT or a DEDENT has no column: the tokenizer stands after the
      indentation of the line }
    Result.Offset := Length(Tok.Text);
    Result.EndOffset := -1;
    Exit;
  end;
  if Tok.Col = -1 then
  begin
    N := 0;
    if (Tok.Line >= 1) and (Tok.Line <= Length(Lines)) then
    begin
      for I := 1 to Length(Lines[Tok.Line - 1]) do
        if (Byte(Lines[Tok.Line - 1][I]) and $C0) <> $80 then
          Inc(N);
      if FExecInput or FSrcEndsNl then
        Inc(N);
    end;
    Result.Offset := N;
  end;
  if Tok.EndCol = -1 then
    Result.EndOffset := -1;
end;

procedure TParser.PushBracket(const Tok: TToken);
begin
  { the parser keeps its own list of open brackets for "was never closed" }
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
  { the outermost open bracket is reported }
  E := MakeSyntaxError(Format('''%s'' was never closed',
    [BCh[0]]), BLine[0], CharCol(BLine[0], BCol[0]));
  if (BLine[0] >= 1) and
    (BLine[0] <= Length(Lines)) then
    E.SourceText := Lines[BLine[0] - 1] + #10;
  raise E;
end;

procedure TParser.ExpectOp(const S: string);
begin
  if AcceptOp(S) then
  begin
    { a closing bracket also leaves the list }
    if (S = ')') or (S = ']') or (S = '}') then
      PopBracketIfMatches(S);
    Exit;
  end;
  { the source ended inside a bracket }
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
  { one JSON object: the type, the fields, then the four positions }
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
  { the node ends at the last token that has text, not at a line end or a
    DEDENT }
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
  { a context has no position in Python; the current token only fills the
    place }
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
  { only the "u" prefix is kept as Python's kind field }
  if CKind = 'u' then
    Vs[2] := JsonString('u')
  else
    Vs[2] := JsonNull;
  Basic := JsonObject(Ks, Vs);
  { "_ckind" notes what JSON cannot tell apart: bytes, complex numbers, big
    integers and the ellipsis }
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
  { multiply the number so far by the base and add the digit }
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
  { underscores in numeric literals need Python 3.6 (Parser/pegen.c,
    _PyPegen_number_token) }
  if (FFeatureVersion >= 0) and (FFeatureVersion < 6) and
    (Pos('_', T) > 0) then
    raise ErrAt(Tok, 'Underscores in numeric literals are only ' +
      'supported in Python 3.6 and greater');
  IsImag := (T[Length(T)] = 'j') or (T[Length(T)] = 'J');
  Clean := StripUnderscores(T);
  { an imaginary number is kept as the text that repr would give }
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
  { a prefix gives the base }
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
      { stop before the value gets too big for an Int64 }
      if (not Overflow) and
        (Val > (9223372036854775807 - Digit) div Base) then
        Overflow := True;
      if not Overflow then
        Val := Val * Base + Digit;
    end;
    { a big integer is kept as decimal text }
    if Overflow then
      Exit(ConstNode(
        JsonString(BigDecFromNat(Copy(Clean, 3, Length(Clean) - 2), Base)),
        'bigint', Tok));
    Exit(ConstNode(JsonInt(Val), '', Tok));
  end;
  { a period or an exponent makes it a float }
  IsFloatForm := False;
  for I := 1 to Length(Clean) do
    if (Clean[I] = '.') or (Clean[I] = 'e') or (Clean[I] = 'E') then
      IsFloatForm := True;
  if IsFloatForm then
  begin
    F := PythonFloatParse(Clean);
    Exit(ConstNode(JsonNumber(F), '', Tok));
  end;
  { leading zeros were refused by the tokenizer; '00' is 0 }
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
  { one to four bytes, by the size of the code point }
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
  V, Digits, Need, BsIdx, NameStart: Integer;
  Msg: string;

  function EscErr(const AMsg: string; StopIdx: Integer): ESyntaxError;
  begin
    { Objects/unicodeobject.c _PyUnicode_DecodeUnicodeEscapeInternal:
      the error spans the backslash up to the character before the
      one the decoder stopped at, counted from the segment start;
      Parser/string_parser.c prefixes '(unicode error)' }
    Result := ErrAt(Tok, Format(
      '(unicode error) ''unicodeescape'' codec can''t decode bytes ' +
      'in position %d-%d: %s', [BsIdx - FEscBase,
      StopIdx - FEscBase - 1, AMsg]));
  end;

begin
  Result := '';
  { in a raw string the backslash is an ordinary character }
  if IsRaw then
  begin
    Result := '\';
    Exit;
  end;
  { Content[I] = '\ already consumed by caller: here I points
    at the char after the backslash }
  BsIdx := I - 1;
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
    { a backslash at the end of a line joins it to the next, with nothing
      between }
    #10: Inc(I);
  else
    if (C >= '0') and (C <= '7') then
    begin
      { one to three octal digits }
      V := 0;
      Digits := 0;
      while (Digits < 3) and (I <= Length(Content)) and
        (Content[I] >= '0') and (Content[I] <= '7') do
      begin
        V := V * 8 + (Ord(Content[I]) - Ord('0'));
        Inc(I);
        Inc(Digits);
      end;
      if (V > 255) and (FBadEscape = 0) then
        FBadEscape := BsIdx + 1;
      { bytes keep only the low eight bits }
      if IsBytes then
        Result := Chr(V and $FF)
      else
        Result := Utf8OfCpAst(V);
    end
    else if (C = 'x') and IsBytes then
    begin
      { Objects/bytesobject.c _PyBytes_DecodeEscape }
      if (I + 2 <= Length(Content)) and
        (HexDigitVal(Content[I + 1]) >= 0) and
        (HexDigitVal(Content[I + 2]) >= 0) then
      begin
        Result := Chr(HexDigitVal(Content[I + 1]) * 16 +
          HexDigitVal(Content[I + 2]));
        Inc(I, 3);
      end
      else
        raise ErrAt(Tok, Format(
          '(value error) invalid \x escape at position %d',
          [BsIdx - FEscBase]));
    end
    else if (not IsBytes) and ((C = 'x') or (C = 'u') or (C = 'U')) then
    begin
      if C = 'x' then
      begin
        Need := 2;
        Msg := 'truncated \xXX escape';
      end
      else if C = 'u' then
      begin
        Need := 4;
        Msg := 'truncated \uXXXX escape';
      end
      else
      begin
        Need := 8;
        Msg := 'truncated \UXXXXXXXX escape';
      end;
      Inc(I);
      V := 0;
      Digits := 0;
      while Digits < Need do
      begin
        { all the digits must be there }
        if (I > Length(Content)) or
          (HexDigitVal(Content[I]) < 0) then
          raise EscErr(Msg, I);
        V := V * 16 + HexDigitVal(Content[I]);
        Inc(I);
        Inc(Digits);
      end;
      { past the last code point of Unicode }
      if V > $10FFFF then
        raise EscErr('illegal Unicode character', I);
      Result := Utf8OfCpAst(V);
    end
    else if (C = 'N') and (not IsBytes) then
    begin
      Inc(I);
      Msg := 'malformed \N character escape';
      if I > Length(Content) then
        raise EscErr(Msg, I);
      { the name stands in braces }
      if Content[I] = '{' then
      begin
        Inc(I);
        NameStart := I;
        while (I <= Length(Content)) and (Content[I] <> '}') do
          Inc(I);
        if I > Length(Content) then
          raise EscErr(Msg, I);
        if I > NameStart then
        begin
          Inc(I);
          V := LookupCharNameAst(Copy(Content, NameStart,
            I - 1 - NameStart));
          if V >= 0 then
            Exit(Utf8OfCpAst(V));
          raise EscErr('unknown Unicode character name', I);
        end;
      end;
      raise EscErr(Msg, I);
    end
    else
    begin
      { not an escape: the backslash stays, as in Python }
      if (FBadEscape = 0) and (Byte(C) < 128) then
        FBadEscape := I;
      Result := '\' + C;
      Inc(I);
    end;
  end;
end;

{ warn_invalid_escape_sequence of string_parser.c, for the text of Content
  from FEscBase on. The place is counted as there: from the start of the
  token, over a text in which a character outside ASCII takes ten places,
  and with the quotes that the token starts with. }
procedure TParser.WarnEscape(Found: TParseWarnings;
  const Content, Quotes: string;
  TokLine, TokCol, KeyLine, KeyCol, KeySub: Integer);
var
  W: TParseWarning;
  I, Ln, Cl, Slashes: Integer;
begin
  { what only the invalid_* rules read gives no warnings }
  if (FBadEscape = 0) or (FWarnings = nil) or (FFrozen > 0) then
    Exit;
  if Content[FBadEscape] in ['4'..'7'] then
    W.Msg := Format('invalid octal escape sequence ''\%s''',
      [Copy(Content, FBadEscape, 3)])
  else
    W.Msg := Format('invalid escape sequence ''\%s''',
      [Content[FBadEscape]]);
  Ln := TokLine;
  Cl := TokCol;
  for I := FEscBase to FBadEscape - 1 do
    if Content[I] = #10 then
    begin
      Inc(Ln);
      Cl := 0;
    end
    else if Byte(Content[I]) < 128 then
      Inc(Cl)
    else if (Byte(Content[I]) and $C0) <> $80 then
    begin
      Inc(Cl, 10);
      { a backslash before it is written as one with five more places }
      Slashes := 0;
      while (I - Slashes > FEscBase) and (Content[I - Slashes - 1] = '\') do
        Inc(Slashes);
      if Odd(Slashes) then
        Inc(Cl, 5);
    end;
  if Ln = TokLine then
    for I := 1 to Length(Quotes) do
    begin
      if not (Quotes[I] in ['''', '"']) then
        Break;
      if Quotes[I] = Quotes[1] then
        Inc(Cl);
    end;
  W.KeyLine := KeyLine;
  W.KeyCol := KeyCol;
  W.KeySub := KeySub;
  W.Line := Ln;
  W.Offset := Cl;
  W.EndOffset := Cl + 2;
  W.Token := False;
  W.InFString := False;
  Found.Add(W);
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
  { positions in escape errors count from here }
  FEscBase := 1;
  FBadEscape := 0;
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
        { I moves to the character after the backslash }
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
      { an ordinary character; bytes take only ASCII }
      begin
        if Byte(Tok.Text[I]) >= 128 then
          raise ErrAt(Tok,
            'bytes can only contain ASCII literal characters');
        OutText := OutText + Tok.Text[I];
        Inc(I);
      end;
    end;
    { the token starts with its prefix, so no quotes are counted }
    Self.WarnEscape(FWarnings, Tok.Text, '', Tok.Line, Tok.Col,
      Tok.EndLine, Tok.EndCol, 0);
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
  if (FBadEscape > 0) and (Tok.Prefix = '') then
    Self.WarnEscape(FWarnings, Content,
      StringOfChar(Tok.Quote, Tok.QuoteLen) + Content,
      Tok.Line, Tok.Col, Tok.EndLine, Tok.EndCol, 0)
  else
    Self.WarnEscape(FWarnings, Content, '', Tok.Line, Tok.Col,
      Tok.EndLine, Tok.EndCol, 0);
  if IsU then
    Result := ConstNode(JsonString(OutText), 'u', Tok)
  else
    Result := ConstNode(JsonString(OutText), '', Tok);
end;


{ ---- f-strings ---- }

function FindFieldEnd(const S: string;
  Start: Integer; out FieldEnd: Integer): Boolean; forward;

{ the place after the string literal whose opening quote is at I; the letters
  before it tell whether it is an f-string, whose fields may hold the same
  quotes again }
function AfterString(const S: string; I: Integer): Integer;
var
  Q: Char;
  Triple, IsF: Boolean;
  K, FieldEnd: Integer;
begin
  Q := S[I];
  Triple := Copy(S, I, 3) = StringOfChar(Q, 3);
  IsF := False;
  K := I - 1;
  while (K >= 1) and (S[K] in ['a'..'z', 'A'..'Z']) do
  begin
    IsF := IsF or (S[K] in ['f', 'F']);
    Dec(K);
  end;
  if Triple then
    Inc(I, 3)
  else
    Inc(I);
  while I <= Length(S) do
  begin
    if S[I] = '\' then
    begin
      { a brace of an f-string keeps its meaning after a backslash }
      if IsF and (I < Length(S)) and (S[I + 1] in ['{', '}']) then
        Inc(I)
      else
        Inc(I, 2);
      Continue;
    end;
    if (S[I] = Q) and (not Triple or (Copy(S, I, 3) = StringOfChar(Q, 3)))
    then
    begin
      if Triple then
        Exit(I + 3);
      Exit(I + 1);
    end;
    if IsF and (S[I] = '{') then
    begin
      if (I < Length(S)) and (S[I + 1] = '{') then
        Inc(I, 2)
      else if FindFieldEnd(S, I + 1, FieldEnd) then
        I := FieldEnd + 1
      else
        Exit(Length(S) + 1);
      Continue;
    end;
    Inc(I);
  end;
  Result := I;
end;

{ Start is index just after the opening brace; finds its
  matching close brace, accounting for nesting and quotes. }
function FindFieldEnd(const S: string;
  Start: Integer; out FieldEnd: Integer): Boolean;
var
  I, Depth, Inner: Integer;
  C: Char;
  InSpec: Boolean;
begin
  Result := False;
  { one brace is open }
  Depth := 1;
  InSpec := False;
  I := Start;
  FieldEnd := -1;
  while I <= Length(S) do
  begin
    C := S[I];
    if InSpec then
    begin
      { a quote is plain text in a format specification }
      if C = '{' then
      begin
        if not FindFieldEnd(S, I + 1, Inner) then
          Exit(False);
        I := Inner;
      end
      else if C = '}' then
      begin
        FieldEnd := I;
        Exit(True);
      end
      else if (C = '\') and (I < Length(S)) and
        not (S[I + 1] in ['{', '}']) then
        Inc(I);
      Inc(I);
      Continue;
    end;
    { braces inside a string do not count }
    if (C = '''') or (C = '"') then
    begin
      I := AfterString(S, I);
      Continue;
    end;
    { inner braces are those of dicts, sets and nested fields }
    if C in ['{', '[', '('] then
      Inc(Depth)
    else if C in ['}', ']', ')'] then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        FieldEnd := I;
        Exit(True);
      end;
    end
    else if (C = ':') and (Depth = 1) then
      InSpec := True;
    Inc(I);
  end;
end;

{ where the first newline outside the fields of a format specification is,
  or 0 }
function NewlineOfSpec(const S: string): Integer;
var
  FieldEnd: Integer;
begin
  Result := 1;
  while Result <= Length(S) do
  begin
    if S[Result] = #10 then
      Exit;
    if (S[Result] = '{') and FindFieldEnd(S, Result + 1, FieldEnd) then
      Result := FieldEnd;
    Inc(Result);
  end;
  Result := 0;
end;

{ f_string_debug of tokenizer.c: whether the expression text holds a
  standalone '=' token, that is one that is not part of ==, :=, <= and
  the other two-character operators; strings and comments are skipped }
function HasStandaloneEqual(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = Chr(39)) or (S[I] = '"') then
    begin
      I := AfterString(S, I);
      Continue;
    end;
    if S[I] = '#' then
    begin
      while (I <= Length(S)) and (S[I] <> #10) do
        Inc(I);
      Continue;
    end;
    if S[I] = '=' then
      if ((I = Length(S)) or (S[I + 1] <> '=')) and
        ((I = 1) or not (S[I - 1] in
        ['=', '!', '<', '>', ':', '+', '-', '*', '/', '%', '&', '|',
         '^', '@'])) then
        Exit(True);
    Inc(I);
  end;
end;

function TParser.ParseFString(const Content: string;
  IsRaw: Boolean; const Tok: TToken): TJsonValue;
begin
  { each f-string is a tokenizer mode of its own, with its own debug
    text buffer and debug flag }
  FStrBufAbs := 0;
  FStrDebug := False;
  Result := Self.ParseFStringAt(Content, IsRaw, Tok, 0, False);
end;

function TParser.ParseFStringAt(const Content: string;
  IsRaw: Boolean; const Tok: TToken; BaseIdx: Integer;
  IsSpec: Boolean; CurlyDepth: Integer; PostNl: Boolean): TJsonValue;
var
  Parts: TJsonValueArray;
  Literal, FieldText, ExprPart, ExprToParse, SpecText, ExprLex: string;
  Conversion: Integer;
  I, FieldEnd, J, Depth, RunStart, BraceIdx, FieldStartIdx: Integer;
  RunOpen: Boolean;
  ExprNode, SpecNode, SpecValues: TJsonValue;
  SubParser: TParser;
  SubToks: TTokenArray;
  SubWarnings: TParseWarnings;
  SubWarning, Moved: TParseWarning;
  Pending: TParseWarnings;
  K, ChunkStart, BadEscape: Integer;
  FoundConv, FoundSpec: Boolean;
  ConvChar, Q, NX: Char;
  TrimEnd, ColonIdx, SpecStartInField: Integer;
  IsDebug: Boolean;
  SL, SC, EL, EC, FLn, FCl: Integer;
  OpLen, TEnd, WPos, K2, K3: Integer;
  AllValues, HeadValues: TJsonValueArray;
  LastEnd, FieldEnd2, J2: Integer;
  Two: string;
  WOnly, EqOnly, SpecStarted, NestedOpen, NestedClosed: Boolean;
  ConvIdx, TokIdx, BufStart: Integer;
  DebugText: string;

  procedure PosOf(Idx: Integer; out Ln, Cl: Integer);
  var
    A, AbsEnd, N: Integer;
  { turn an index into Content into a line and a byte column of the source }
  begin
    Ln := Tok.Line;
    { the text starts after the prefix and the quotes }
    Cl := Tok.Col + Length(Tok.Prefix) + Tok.QuoteLen;
    { a format specification is a part of the string, so its own start is
      added }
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
    { an error at the source between two indexes }
    PosOf(SIdx, Ln, Cl);
    PosOf(EIdx, ELn, ECl);
    Result := MakeSyntaxError(Msg, Ln, CharCol(Ln, Cl));
    Result.EndLineno := ELn;
    Result.EndOffset := CharCol(ELn, ECl) + 1;
    if (Ln >= 1) and (Ln <= Length(Lines)) then
      Result.SourceText := Lines[Ln - 1] + #10;
  end;

  procedure AdjustToks;
  var
    T: Integer;
  begin
    for T := 0 to High(SubToks) do
    begin
      { only tokens on the first line of the field are moved to the right }
      if SubToks[T].Line = 1 then
        Inc(SubToks[T].Col, FCl);
      Inc(SubToks[T].Line, FLn - 1);
      if SubToks[T].EndLine = 1 then
        Inc(SubToks[T].EndCol, FCl);
      Inc(SubToks[T].EndLine, FLn - 1);
    end;
  end;

  { the tokenizer ends a token at each field and after the first of two
    braces, and the decoder tells of the first invalid escape of a token }
  procedure EndChunk(Next: Integer);
  var
    Ln, Cl: Integer;
  begin
    if BadEscape > 0 then
    begin
      FBadEscape := BadEscape;
      FEscBase := ChunkStart;
      if IsSpec then
      begin
        PosOf(ChunkStart, Ln, Cl);
        Self.WarnEscape(FWarnings, Content, Copy(Content, ChunkStart, MaxInt),
          Ln, Cl, Ln, Cl, 0);
      end
      else
        { the parts of an f-string are decoded when it is complete, at the
          place of its closing quotes }
        Self.WarnEscape(Pending, Content, StringOfChar('"', Tok.QuoteLen),
          Tok.EndLine, Tok.EndCol - Tok.QuoteLen, Tok.EndLine, Tok.EndCol,
          BadEscape);
    end;
    BadEscape := 0;
    ChunkStart := Next;
  end;

  procedure FlushLiteral;
  begin
    { the text between two fields becomes one constant }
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
    RunOpen := False;
  end;

begin
  Pending := TParseWarnings.Create;
  try
    Parts := nil;
    Literal := '';
    I := 1;
    RunStart := 1;
    RunOpen := False;
    ChunkStart := 1;
    BadEscape := 0;
    ConvIdx := 0;
    while I <= Length(Content) do
    begin
      if Content[I] = '{' then
      begin
        { a doubled brace is one brace of text }
        if (I < Length(Content)) and (Content[I + 1] = '{') and not IsSpec then
        begin
          if not RunOpen then
          begin
            RunStart := I;
            RunOpen := True;
          end;
          Literal := Literal + '{';
          { update_fstring_expr runs at the first brace, so the buffer
            starts at the second one }
          FStrBufAbs := BaseIdx + I + 1;
          Inc(I, 2);
          EndChunk(I);
          Continue;
        end;
        EndChunk(I);
        FlushLiteral;
        BraceIdx := I;
        { update_fstring_expr of tokenizer.c: a brace seen in f-string
          mode resets the debug text buffer to the text behind it;
          behind a spec-ending newline the brace stands in regular mode
          and resets only at depth 1 with the debug flag set }
        if (not PostNl) or ((CurlyDepth = 2) and FStrDebug) then
          FStrBufAbs := BaseIdx + I + 1;
        { no closing brace: find out what is missing, for the right message }
        if not FindFieldEnd(Content, I + 1, FieldEnd) then
        begin
          Depth := 1;
          SpecStarted := False;
          NestedOpen := False;
          NestedClosed := False;
          K := I + 1;
          while K <= Length(Content) do
          begin
            { skip strings }
            if (Content[K] = Chr(39)) or (Content[K] = '"') then
            begin
              K := AfterString(Content, K);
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
          { inside a specification Python names it as well }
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
          { skip strings, which may hold a colon or an exclamation mark }
          if (FieldText[J] = Chr(39)) or
            (FieldText[J] = '"') then
          begin
            J := AfterString(FieldText, J);
            Continue;
          end;
          { only a mark outside inner brackets splits the field }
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
            { "!=" is the operator, not a conversion }
            if NX = '=' then
              Inc(J)
            else if NX in [' ', '#', #9, #10, #13] then
            begin
              K2 := J + 1;
              while (K2 <= Length(FieldText)) and
                (FieldText[K2] in [' ', '#', #9, #10, #13]) do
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
                'f-string: conversion type must come right after ' +
                'the exclamanation mark');
            end
            else if NX = ':' then
              raise FErrAt(FieldStartIdx + J,
                FieldStartIdx + J + 1,
                'f-string: missing conversion character')
            { one of the three conversions; the numbers are the codes of the
              letters }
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
              ConvIdx := FieldStartIdx + J - 1;
              { after the letter only the end, a space or a colon may follow }
              K2 := J + 2;
              if K2 > Length(FieldText) then
                Break;
              if FieldText[K2] in [' ', '#', #9, #10, #13] then
              begin
                K3 := K2;
                while (K3 <= Length(FieldText)) and
                  (FieldText[K3] in [' ', '#', #9, #10, #13]) do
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
              { the rest of this branch only builds the error for a longer name
                }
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
          { a colon starts the specification, and the rest of the field belongs
            to it }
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
        { the colon as an index into the whole string }
        if FoundSpec then
          ColonIdx := FieldStartIdx + SpecStartInField - 2;
        if FoundSpec then
        begin
          { the colon of a lambda without brackets was taken for the one that
            starts the specification }
          WPos := 1;
          while (WPos <= Length(ExprPart)) and
            (ExprPart[WPos] in [' ', '#', #9, #10, #13]) do
            Inc(WPos);
          if (Length(ExprPart) - WPos + 1 >= 6) and
            (Copy(ExprPart, WPos, 6) = 'lambda') and
            ((WPos + 6 > Length(ExprPart)) or
            (ExprPart[WPos + 6] in [' ', '#', #9, #10, #13])) then
            raise FErrAt(FieldStartIdx + WPos - 1, ColonIdx + 1,
              'f-string: lambda expressions are not allowed without ' +
              'parentheses');
        end;
        { f_string_debug of tokenizer.c: a standalone '=' in the
          expression part sets the debug flag of this f-string, which
          decides whether a brace behind a spec-ending newline resets
          the debug text buffer }
        if HasStandaloneEqual(ExprPart) then
          FStrDebug := True;
        { debug '=' specifier: trailing '=' (after optional
          whitespace) that is not part of ==, <=, >=, !=, :=
          or a format spec; the verbatim text becomes a
          Constant preceding the FormattedValue and the
          conversion defaults to repr when no explicit
          conversion or format spec is given }
        TrimEnd := Length(ExprPart);
        while (TrimEnd > 0) and
          (ExprPart[TrimEnd] in [' ', '#', #9, #10, #13]) do
          Dec(TrimEnd);
        IsDebug := (TrimEnd > 0) and
          (ExprPart[TrimEnd] = '=') and
          ((TrimEnd = 1) or
          (not (ExprPart[TrimEnd - 1] in
          ['=', '<', '>', '!', ':'])));
        ExprToParse := ExprPart;
        if IsDebug then
        begin
          { "=" at the end of the field: its text is shown as well.
            tokenizer.c keeps the text in last_expr_buffer, from the
            last brace that reset the buffer to the token the parser
            reads it from; behind a spec-ending newline that brace may
            belong to an outer field }
          if FoundConv then
            TokIdx := ConvIdx
          else if FoundSpec then
            TokIdx := ColonIdx
          else
            TokIdx := FieldEnd;
          { at depth 3 or deeper the token gets no metadata, and
            CPython's validator refuses the Constant with a ValueError }
          if CurlyDepth >= 3 then
            raise EValueError.Create(
              'field ''value'' is required for Constant');
          if FStrBufAbs > 0 then
            BufStart := FStrBufAbs
          else
            BufStart := BaseIdx + FieldStartIdx;
          DebugText := WithoutComments(Copy(Tok.Text, BufStart,
            BaseIdx + TokIdx - BufStart));
          PosOf(FieldStartIdx, SL, SC);
          PosOf(FieldStartIdx + Length(ExprPart), EL, EC);
          SetLength(Parts, Length(Parts) + 1);
          Parts[High(Parts)] := MkNode('Constant',
            ['value', 'kind'],
            [Json.JsonString(DebugText), JsonNull],
            SL, SC, EL, EC);
          ExprToParse := Copy(ExprPart, 1, TrimEnd - 1);
          { without anything else the value is shown with repr }
          if (not FoundConv) and (not FoundSpec) then
            Conversion := 114;
        end;
        { an empty expression has its own message for what follows it }
        WOnly := True;
        for K := 1 to Length(ExprToParse) do
          if not (ExprToParse[K] in [' ', '#', #9, #10, #13]) then
            WOnly := False;
        if WOnly then
        begin
          EqOnly := False;
          if IsDebug then
          begin
            EqOnly := True;
            for K := 1 to TrimEnd - 1 do
              if not (ExprPart[K] in [' ', '#', #9, #10, #13]) then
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
          (ExprToParse[TEnd] in [' ', '#', #9, #10, #13]) do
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
        { white space in front would be an indentation error }
        WPos := 1;
        while (WPos <= Length(ExprToParse)) and
          (ExprToParse[WPos] in [' ', '#', #9, #10, #13]) do
          Inc(WPos);
        ExprLex := Copy(ExprToParse, WPos,
          Length(ExprToParse) - WPos + 1);
        SubWarnings := TParseWarnings.Create;
        try
          SubToks := LexAll(ExprLex, SubWarnings,
            (FFeatureVersion >= 0) and (FFeatureVersion < 7), FInAsyncDef);
          { the warnings get their true positions, like the tokens below }
          PosOf(FieldStartIdx + WPos - 1, FLn, FCl);
          if FWarnings <> nil then
            for SubWarning in SubWarnings.FItems do
            begin
              Moved := SubWarning;
              Moved.InFString := True;
              { the braces of an f-string in it were seen with the outer
                one }
              if Copy(Moved.Msg, 1, 14) = 'invalid escape' then
                Continue;
              if Moved.Line = 1 then
              begin
                Inc(Moved.KeyCol, FCl);
                Inc(Moved.Offset, FCl);
                Inc(Moved.EndOffset, FCl);
              end;
              Inc(Moved.KeyLine, FLn - 1);
              Inc(Moved.Line, FLn - 1);
              FWarnings.Add(Moved);
            end;
        finally
          SubWarnings.Free;
        end;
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
        { the tokens of the field get their true positions in the source }
        PosOf(FieldStartIdx + WPos - 1, FLn, FCl);
        AdjustToks;
        { the braces of the field are brackets as well }
        for J := 0 to High(SubToks) do
          Inc(SubToks[J].Level);
        { a field is parsed on its own, by a parser of its own }
        SubParser := TParser.Create(SubToks, Lines);
        SubParser.FBarry := FBarry;
        SubParser.FWarnings := FWarnings;
        SubParser.FTypeComments := FTypeComments;
        SubParser.FFeatureVersion := FFeatureVersion;
        SubParser.FInAsyncDef := FInAsyncDef;
        try
          ExprNode := SubParser.ParseYieldOrStarExpressions;
          if SubParser.Cur.Kind = tkNewline then
            SubParser.Advance;
          { something is left behind the expression }
          if not SubParser.AtEofTok then
            raise ErrAt(SubParser.Cur, 'invalid syntax');
        finally
          SubParser.Free;
        end;
        if FoundSpec then
        begin
          K := 0;
          if Tok.QuoteLen <> 3 then
            K := NewlineOfSpec(SpecText);
          if K = 0 then
          begin
            { no newline: the whole text is the specification }
            SpecNode := Self.ParseFStringAt(SpecText, False, Tok,
              BaseIdx + ColonIdx, True, CurlyDepth + 1, False);
            SpecValues := Json.JsonArray(Self.FoldStrings(
              Json.JsonGet(SpecNode, 'values').Items, True, Tok));
            PosOf(ColonIdx, SL, SC);
            PosOf(ColonIdx + 1 + Length(SpecText), EL, EC);
          end
          else
          begin
            { a newline in a single-quoted spec ends its literal text
              (tok_get_fstring_mode); behind it only white space,
              comments and nested fields count }
            AllValues := nil;
            if K > 1 then
            begin
              { the literal text before the newline }
              SpecNode := Self.ParseFStringAt(Copy(SpecText, 1, K - 1),
                False, Tok, BaseIdx + ColonIdx, True,
                CurlyDepth + 1, False);
              HeadValues := Json.JsonGet(SpecNode, 'values').Items;
              for J := 0 to High(HeadValues) do
              begin
                SetLength(AllValues, Length(AllValues) + 1);
                AllValues[High(AllValues)] := HeadValues[J];
              end;
            end
            else
            begin
              { the tokenizer emits an empty FSTRING_MIDDLE at the
                newline; the fold of the constants takes its position }
              PosOf(ColonIdx + 1, SL, SC);
              SetLength(AllValues, 1);
              AllValues[0] := MkNode('Constant', ['value', 'kind'],
                [JsonString(''), JsonNull], SL, SC, SL, SC);
            end;
            LastEnd := ColonIdx + K;
            J := K + 1;
            while J <= Length(SpecText) do
            begin
              if SpecText[J] in [' ', #9, #12, #10, #13] then
                Inc(J)
              else if SpecText[J] = '#' then
              begin
                { a comment runs to the end of the line }
                while (J <= Length(SpecText)) and
                  (SpecText[J] <> #10) do
                  Inc(J);
              end
              else if SpecText[J] = '{' then
              begin
                { a nested field behind the newline }
                if not FindFieldEnd(SpecText, J + 1, FieldEnd2) then
                  raise FErrAt(ColonIdx + J, ColonIdx + J + 1,
                    'f-string: expecting ''}''');
                SpecNode := Self.ParseFStringAt(
                  Copy(SpecText, J, FieldEnd2 - J + 1), False, Tok,
                  BaseIdx + ColonIdx + J - 1, True,
                  CurlyDepth + 1, True);
                HeadValues := Json.JsonGet(SpecNode, 'values').Items;
                for J2 := 0 to High(HeadValues) do
                begin
                  SetLength(AllValues, Length(AllValues) + 1);
                  AllValues[High(AllValues)] := HeadValues[J2];
                end;
                LastEnd := ColonIdx + FieldEnd2 + 1;
                J := FieldEnd2 + 1;
              end
              else
                Inc(J);
            end;
            { _PyPegen_setup_full_format_spec }
            SpecValues := Json.JsonArray(Self.FoldStrings(AllValues,
              True, Tok));
            PosOf(ColonIdx, SL, SC);
            PosOf(LastEnd, EL, EC);
          end;
          SpecNode := MkNode('JoinedStr', ['values'],
            [SpecValues], SL, SC, EL, EC);
        end
        else
          SpecNode := JsonNull;
        PosOf(BraceIdx, SL, SC);
        PosOf(FieldEnd + 1, EL, EC);
        SetLength(Parts, Length(Parts) + 1);
        { one field: its value, conversion and specification }
        Parts[High(Parts)] := MkNode('FormattedValue',
          ['value', 'conversion', 'format_spec'],
          [ExprNode, Json.JsonInt(Conversion), SpecNode],
          SL, SC, EL, EC);
        I := FieldEnd + 1;
        ChunkStart := I;
        Continue;
      end;
      if Content[I] = '}' then
      begin
        if (I < Length(Content)) and (Content[I + 1] = '}') then
        begin
          if not RunOpen then
          begin
            RunStart := I;
            RunOpen := True;
          end;
          Literal := Literal + '}';
          Inc(I, 2);
          EndChunk(I);
          Continue;
        end;
        { a closing brace alone }
        raise FErrAt(I, I, 'f-string: single ''}'' is not allowed');
      end;
      if not RunOpen then
      begin
        RunStart := I;
        RunOpen := True;
      end;
      if Content[I] = '\' then
      begin
        Inc(I);
        if I > Length(Content) then
        begin
          Literal := Literal + '\';
          Break;
        end;
        { a backslash does not hide a brace }
        if Content[I] in ['{', '}'] then
        begin
          Literal := Literal + '\';
          Continue;
        end;
        FEscBase := RunStart;
        FBadEscape := 0;
        { positions in escape errors count from the start of this run of text }
        Literal := Literal + EvalEscapeAt(Content, I,
          IsRaw, False, Tok);
        if BadEscape = 0 then
          BadEscape := FBadEscape;
        { the tokenizer ends a token after a named character }
        if (not IsRaw) and (Content[I - 1] = '}') then
          EndChunk(I);
        Continue;
      end;
      Literal := Literal + Content[I];
      Inc(I);
    end;
    EndChunk(I);
    if (Pending <> nil) and (FWarnings <> nil) then
      for SubWarning in Pending.FItems do
        FWarnings.Add(SubWarning);
    FlushLiteral;
    Result := MkNode('JoinedStr', ['values'], [Json.JsonArray(Parts)],
      Tok.Line, Tok.Col, Tok.EndLine, Tok.EndCol);
  finally
    Pending.Free;
  end;
end;


{ ---- expression parsing ---- }

{ Lib/keyword.py kwlist }
function IsHardKeyword(const S: string): Boolean;
const
  KW: array[0..32] of string = ('False', 'None', 'True', 'and', 'as',
    'assert', 'break', 'class', 'continue', 'def', 'del', 'elif',
    'else', 'except', 'finally', 'for', 'from', 'global', 'if',
    'import', 'in', 'is', 'lambda', 'nonlocal', 'not', 'or', 'pass',
    'raise', 'return', 'try', 'while', 'with', 'yield');
var
  I: Integer;
begin
  for I := 0 to High(KW) do
    if KW[I] = S then
      Exit(True);
  Result := False;
end;

{ a NAME token: an identifier that is not a keyword }
function TParser.AtIdent: Boolean;
begin
  { soft keywords such as "match" are ordinary names here }
  Result := (Cur.Kind = tkName) and not IsHardKeyword(Cur.Text);
end;

function StartsExpr(const Tok: TToken): Boolean;
begin
  { The tokens that can begin an expression (or a starred one):
    a closing keyword such as 'in' or 'else' cannot. }
  case Tok.Kind of
    tkNumber, tkString:
      Result := True;
    tkName:
      Result := (Tok.Text <> 'in') and (Tok.Text <> 'for') and
        (Tok.Text <> 'if') and (Tok.Text <> 'else') and
        (Tok.Text <> 'and') and (Tok.Text <> 'or') and
        (Tok.Text <> 'is') and (Tok.Text <> 'from') and
        (Tok.Text <> 'as') and (Tok.Text <> 'import');
    tkOp:
      Result := (Tok.Text = '(') or (Tok.Text = '[') or
        (Tok.Text = '{') or (Tok.Text = '-') or (Tok.Text = '+') or
        (Tok.Text = '~') or (Tok.Text = '*') or (Tok.Text = '...');
    tkAwait:
      Result := True;
  else
    Result := False;
  end;
end;

function TParser.ParseStarExpression: TJsonValue;
var
  StarTok: TToken;
  V: TJsonValue;
begin
  { star_expression: '*' bitwise_or | expression }
  if AtOp('*') then
  begin
    StarTok := Cur;
    Advance;
    V := ParseBitOr;
    Exit(MkNodeSpan('Starred', ['value', 'ctx'],
      [V, CtxNode('Load')], StarTok));
  end;
  Result := ParseConditional;
end;

{ a failure of the parse rather than an error that an invalid_* rule
  raises }
function IsGenericError(E: ESyntaxError): Boolean;
begin
  Result := (E.ClassType = ESyntaxError) and (E.Msg = 'invalid syntax');
end;

function ExprName(const E: TJsonValue): string; forward;

function TParser.ParseStarNamedExpression: TJsonValue;
var
  StarTok: TToken;
  V: TJsonValue;
  Saved: Boolean;
begin
  { star_named_expression: '*' bitwise_or | named_expression }
  if AtOp('*') then
  begin
    StarTok := Cur;
    Advance;
    V := ParseBitOr;
    Exit(MkNodeSpan('Starred', ['value', 'ctx'],
      [V, CtxNode('Load')], StarTok));
  end;
  { inside a display ":=" needs no brackets of its own }
  Saved := FAllowWalrus;
  FAllowWalrus := True;
  try
    Result := ParseConditional;
    { invalid_named_expression: expression ':=' expression; after
      NAME ':=' ~ expression the cut leaves no other alternative }
    if AtOp(':=') and (NodeTypeOf(Result) <> 'NamedExpr') and TryAfterOp
      then
      raise NodeError(Result, Format('cannot use assignment expressions ' +
        'with %s', [ExprName(Result)]));
  finally
    FAllowWalrus := Saved;
  end;
end;

function TParser.ParseStarExpressions: TJsonValue;
var
  StartTok: TToken;
  Items: TJsonValueArray;
  First: TJsonValue;
begin
  { star_expressions: star_expression (',' star_expression)* [','] }
  StartTok := Cur;
  First := ParseStarExpression;
  if not AtOp(',') then
    Exit(First);
  Items := nil;
  SetLength(Items, 1);
  Items[0] := First;
  while AcceptOp(',') do
  begin
    { a comma at the end, with nothing behind it }
    if not StartsExpr(Cur) then
      Break;
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseStarExpression;
  end;
  { commas without brackets make a tuple }
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

function TParser.ParseYieldOrStarExpressions: TJsonValue;
begin
  { yield_expr | star_expressions }
  if AtName('yield') then
    Result := ParseExpr
  else
    Result := ParseStarExpressions;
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
    { "yield from" takes one value }
    if AcceptName('from') then
    begin
      Val := Self.ParseExpr;
      Exit(MkNodeSpan('YieldFrom', ['value'], [Val], StartTok));
    end;
    { "yield" may have a list of values or none }
    if StartsExpr(Cur) then
    begin
      Val := Self.ParseStarExpressions;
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
  { a comma makes it a tuple, even with one item }
  if (Length(Items) = 1) and (not SawComma) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

{ an error of a string itself (_PyPegen_concatenate_strings and
  _PyPegen_parse_string), which the parser cannot go back over }
function IsStringError(const Msg: string): Boolean;
begin
  Result := (Msg = 'cannot mix bytes and nonbytes literals') or
    (Msg = 'bytes can only contain ASCII literal characters') or
    (Pos('(unicode error) ', Msg) = 1) or (Pos('(value error) ', Msg) = 1);
end;

{ invalid_legacy_expression: a=NAME !'(' b=star_expressions for print
  and exec; invalid_expression: !(NAME STRING | SOFT_KEYWORD)
  a=disjunction b=expression_without_invalid inside brackets - two
  expressions with nothing between them. StartP is the index of the
  first token of A. }
procedure TParser.CheckMissingComma(StartP: Integer; const A: TJsonValue);
var
  SaveP: Integer;
  B: TJsonValue;
  Starts, Fires, Legacy, Silent: Boolean;
  StartTok: TToken;
begin
  Inc(FFrozen);
  try
  { first see whether the current token can start another expression }
  StartTok := Toks[StartP];
  case Cur.Kind of
    tkNumber, tkString:
      Starts := True;
    tkName:
      Starts := not IsHardKeyword(Cur.Text) or (Cur.Text = 'not') or
        (Cur.Text = 'lambda') or (Cur.Text = 'await') or
        (Cur.Text = 'None') or (Cur.Text = 'True') or (Cur.Text = 'False');
    tkOp:
      Starts := (Cur.Text = '{') or (Cur.Text = '~') or (Cur.Text = '...') or
        (Cur.Text = '*');
    tkAwait:
      Starts := True;
  else
    Starts := False;
  end;
  if not Starts then
    Exit;
  { "print x" and "exec x" from Python 2 get a message of their own }
  Legacy := (P = StartP + 1) and (StartTok.Kind = tkName) and
    ((StartTok.Text = 'print') or (StartTok.Text = 'exec'));
  { outside brackets two expressions side by side are an ordinary error,
    but a wrong string in the second one is told all the same }
  Silent := (not Legacy) and ((P = 0) or (Toks[P - 1].Level = 0) or
    (Cur.Text = '*') or
    ((StartTok.Kind = tkName) and ((Toks[StartP + 1].Kind = tkString) or
    (StartTok.Text = 'match') or (StartTok.Text = 'case') or
    (StartTok.Text = '_') or (StartTok.Text = 'type'))));
  SaveP := P;
  Fires := False;
  B := JsonNull;
  try
    { only a whole second expression proves that a comma is missing }
    if Legacy then
      B := ParseStarExpressions
    else
      B := ParseConditional;
    Fires := True;
  except
    on E: ESyntaxError do
      if IsStringError(E.Msg) then
        raise
      else
        Fires := False;
  end;
  { go back; this was only a look ahead }
  P := SaveP;
  if Silent or not Fires then
    Exit;
  if Legacy then
    raise NodeRangeError(A, B, Format('Missing parentheses in call to ' +
      '''%s''. Did you mean %s(...)?', [StartTok.Text, StartTok.Text]));
  raise NodeRangeError(A, B, 'invalid syntax. Perhaps you forgot a comma?');
  finally
    Dec(FFrozen);
  end;
end;

function TParser.NodeRangeError(const A, B: TJsonValue;
  const Msg: string): ESyntaxError;
var
  EB: ESyntaxError;
begin
  Inc(FFrozen);
  try
  { start at the first node and end at the second }
  Result := NodeError(A, Msg);
  EB := NodeError(B, Msg);
  try
    Result.EndLineno := EB.EndLineno;
    Result.EndOffset := EB.EndOffset;
  finally
    EB.Free;
  end;
  finally
    Dec(FFrozen);
  end;
end;

{ the value after a dictionary key's ':' (invalid_double_starred_kvpairs
  and invalid_kvpair) }
procedure TParser.CheckKvValue;
begin
  Inc(FFrozen);
  try
  if AtOp('*') then
    raise ErrHere('cannot use a starred expression in a dictionary value');
  if AtOp('}') or AtOp(',') then
    raise ErrAt(Prev, 'expression expected after dictionary key and '':''');
  finally
    Dec(FFrozen);
  end;
end;

{ a key: value pair after a ',' of a dict display }
procedure TParser.ParseKvPair(out Key, Value: TJsonValue;
  AfterComma: Boolean);
var
  E: ESyntaxError;
begin
  Key := ParseConditional;
  if not AtOp(':') then
  begin
    if not AfterComma then
      raise ErrHere('invalid syntax');
    { at the last character of the key }
    E := NodeError(Key, ''':'' expected after dictionary key');
    E.Offset := E.EndOffset - 1;
    E.EndLineno := E.Lineno;
    E.EndOffset := 0;
    raise E;
  end;
  Advance;
  CheckKvValue;
  Value := ParseConditional;
end;

function TParser.ParseConditional: TJsonValue;
var
  StartP: Integer;
  StartTok, BodyTok: TToken;
  Body, Test, OrElse, Target, Value: TJsonValue;
  SavedWalrus: Boolean;
begin
  StartTok := Cur;
  if AtName('lambda') then
    Exit(ParseLambda);
  { walrus: NAME ':=' expr (not for keywords) }
  { "name := value" is a named expression where the rules allow it }
  if FAllowWalrus and AtIdent and
    (PeekTok(1).Kind = tkOp) and (PeekTok(1).Text = ':=') then
  begin
    Target := MkNode('Name', ['id', 'ctx'],
      [Json.JsonString(IdentOf(Cur)), CtxNode('Store')],
      Cur.Line, Cur.Col, Cur.EndLine, Cur.EndCol);
    { past the name and the ":=" }
    Advance;
    Advance;
    { NAME ':=' ~ expression }
    SavedWalrus := FAllowWalrus;
    FAllowWalrus := False;
    try
      Value := Self.ParseConditional;
    finally
      FAllowWalrus := SavedWalrus;
    end;
    { the action runs when the whole expression stands, so the error
      reports the last token read behind it }
    CheckVersion(8, 'Assignment expressions are');
    Exit(MkNodeSpan('NamedExpr', ['target', 'value'],
      [Target, Value], StartTok));
  end;
  StartP := P;
  Body := ParseDisjunction;
  { the node starts at the body, which stands before its condition }
  BodyTok := StartTok;
  CheckMissingComma(StartP, Body);
  { "a if test else b" }
  if AcceptName('if') then
  begin
    Test := ParseDisjunction;
    if not AtName('else') and not AtOp(':') then
      raise NodeRangeError(Body, Test,
        'expected ''else'' after ''if'' expression');
    if not AcceptName('else') then
      raise ErrHere('invalid syntax');
    OrElse := ParseExpr;
    Result := MkNodeSpan('IfExp', ['test', 'body', 'orelse'],
      [Test, Body, OrElse], BodyTok);
  end
  else
    Result := Body;
end;

{ the operator at Cur, then an expression, looked at without moving on }
function TParser.TryAfterOp: Boolean;
var
  SaveP, SaveMax: Integer;
begin
  { the place and the furthest token are put back, as if nothing was read }
  SaveP := P;
  SaveMax := FMaxP;
  Inc(FFrozen);
  try
    try
      Advance;
      ParseExpr;
      Result := True;
    except
      on E: ESyntaxError do
        if IsGenericError(E) then
          { a general error only means that the expression does not fit }
          Result := False
        else
          raise;
    end;
  finally
    Dec(FFrozen);
  end;
  P := SaveP;
  FMaxP := SaveMax;
end;

function TParser.ParseLambda: TJsonValue;
var
  StartTok: TToken;
  Args, Body: TJsonValue;
  Saved: Boolean;
begin
  StartTok := Cur;
  Advance; { lambda }
  Args := ParseFuncParams(True);
  ExpectOp(':');
  Saved := FAllowWalrus;
  FAllowWalrus := False;
  try
    Body := ParseExpr;
  finally
    FAllowWalrus := Saved;
  end;
  Result := MkNodeSpan('Lambda', ['args', 'body'],
    [Args, Body], StartTok);
end;

function TParser.ParseDisjunction: TJsonValue;
var
  Items: TJsonValueArray;
  StartTok: TToken;
begin
  StartTok := Cur;
  { all parts of "a or b or c" go into one node }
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
    { "not not x" nests }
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
    else if (Tok.Text = '!=') or (Tok.Text = '<>') then
    begin
      OpName := 'NotEq';
      Result := True;
    end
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
  { "a < b < c" is one node with two operators }
  while True do
  begin
    OpTok := Cur;
    { "not in" and "is not" are two tokens }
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
    begin
      { _PyPegen_check_barry_as_flufl: NOTEQUAL is '!=', or '<>' after
        from __future__ import barry_as_FLUFL }
      if (Cur.Text = '<>') and not FBarry then
        Break;
      if (Cur.Text = '!=') and FBarry then
        raise ErrAt(Cur, 'with Barry as BDFL, use ''<>'' instead of ''!=''');
      Advance;
    end;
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
  { past the last level come the signs }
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
  { the operators of each level, from the loosest to the tightest }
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
  { each operand is made of the tighter levels }
  Left := ParseLevel(Level + 1);
  while True do
  begin
    Matched := '';
    OpTok := Cur;
    for I := 0 to High(Ops) do
      if AtOp(Ops[I].Tok) then
        { an operator of this level goes on with the chain }
        Matched := Ops[I].Node;
    if Matched = '' then
      Break;
    Advance;
    Right := ParseLevel(Level + 1);
    if Matched = 'MatMult' then
      CheckVersion(5, 'The ''@'' operator is');
    { the node so far becomes the left side, so equal operators group from the
      left }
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
    { "- -x" nests }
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
    { the right side may have a sign, and "**" groups from the right }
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
  if Cur.Kind = tkAwait then
  begin
    StartTok := Cur;
    Advance;
    Operand := ParseAtomTrailers;
    CheckVersion(5, 'Await expressions are');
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
  Saved: Boolean;
begin
  StartTok := Cur;
  Node := ParseAtom;
  { attributes, indexes and calls follow one another in any order }
  while True do
  begin
    if AtOp('.') then
    begin
      Advance;
      if not AtIdent then
        raise ErrHere('invalid syntax');
      AttrName := IdentOf(Cur);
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
      { the brackets of a call allow ":=" again }
      Saved := FAllowWalrus;
      FAllowWalrus := True;
      try
        ParseCallArgs(Args, Keywords, StartTok);
      finally
        FAllowWalrus := Saved;
      end;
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
  StartTok, ItemTok: TToken;
  Lower, Upper, Step, First: TJsonValue;
  Items: TJsonValueArray;
  IsSlice, SawComma, SawStar, Saved: Boolean;

  function ParsePart: TJsonValue;
  begin
    { the parts of a slice may be left out }
    if AtOp(':') or AtOp(']') or AtOp(',') then
      Exit(JsonNull);
    Result := ParseConditional;
  end;

begin
  { slices: slice !',' | ','.(slice | starred_expression)+ [','] }
  StartTok := Cur;
  Items := nil;
  SawComma := False;
  SawStar := False;
  { inside square brackets ":=" is allowed }
  Saved := FAllowWalrus;
  FAllowWalrus := True;
  try
    while True do
    begin
      ItemTok := Cur;
      if AtOp('*') then
      begin
        Advance;
        SawStar := True;
        First := ParseConditional;
        First := MkNodeSpan('Starred', ['value', 'ctx'],
          [First, CtxNode('Load')], ItemTok);
      end
      else
      begin
        IsSlice := False;
        Lower := JsonNull;
        { a colon, first or after an expression, makes it a slice }
        if AtOp(':') then
          IsSlice := True
        else
        begin
          Lower := ParseConditional;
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
            [Lower, Upper, Step], ItemTok);
        end
        else
          First := Lower;
      end;
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := First;
      if not AcceptOp(',') then
        Break;
      SawComma := True;
      if AtOp(']') then
        Break;
    end;
  finally
    FAllowWalrus := Saved;
  end;
  { one plain index stays as it is; a comma or a star makes a tuple }
  if (Length(Items) = 1) and (not SawComma) and (not SawStar) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

function TParser.ParseCallArgs(
  out Args: TJsonValueArray;
  out Keywords: TJsonValueArray;
  const StartTok: TToken): Boolean;
var
  ArgTok, ParenTok, CommaTok: TToken;
  Item, Last: TJsonValue;
  Comps: TJsonValueArray;
  SawKeyword, SawDoubleStar, PositionalAfter, IsGen: Boolean;
  KwUnpacking: Boolean;

  { _PyPegen_get_last_comprehension_item }
  function LastCompItem(const C: TJsonValue): TJsonValue;
  var
    Ifs: TJsonValue;
  begin
    Ifs := JsonGet(C, 'ifs');
    if Length(Ifs.Items) > 0 then
      Result := Ifs.Items[High(Ifs.Items)]
    else
      Result := JsonGet(C, 'iter');
  end;

  procedure GenNotAlone(const A: TJsonValue;
    const C: TJsonValueArray);
  begin
    raise NodeRangeError(A, LastCompItem(C[High(C)]),
      'Generator expression must be parenthesized');
  end;

begin
  Result := True;
  Args := nil;
  Keywords := nil;
  { a bare generator starts at this bracket }
  ParenTok := Prev;
  SawKeyword := False;
  SawDoubleStar := False;
  PositionalAfter := False;
  KwUnpacking := False;
  CommaTok := Cur;
  if AtOp(')') then
    Exit;
  while True do
  begin
    ArgTok := Cur;
    IsGen := False;
    { "**mapping" is a keyword without a name }
    if AtOp('**') then
    begin
      Advance;
      Item := ParseConditional;
      if AtOp('=') then
        raise ErrAt(ArgTok, 'cannot assign to keyword argument unpacking');
      SetLength(Keywords, Length(Keywords) + 1);
      Keywords[High(Keywords)] := MkNodeSpan('keyword',
        ['arg', 'value'], [JsonNull, Item], ArgTok);
      SawDoubleStar := True;
      KwUnpacking := True;
    end
    else if AtOp('*') then
    begin
      { invalid_arguments: iterable unpacking after '**' }
      if SawDoubleStar then
        raise ErrAt(CommaTok,
          'iterable argument unpacking follows keyword argument unpacking');
      Advance;
      Item := ParseConditional;
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := MkNodeSpan('Starred',
        ['value', 'ctx'],
        [Item, CtxNode('Load')], ArgTok);
      { invalid_comprehension, through the genexp of a call }
      if (Length(Args) = 1) and (Length(Keywords) = 0) then
        InvalidComprehension(Args[0]);
    end
    { "name=value" }
    else if AtIdent and
      (PeekTok(1).Kind = tkOp) and
      (PeekTok(1).Text = '=') then
    begin
      ArgTok := Cur;
      Advance;
      Advance;
      if AtOp(',') or AtOp(')') then
        raise TokRangeError(ArgTok, Prev,
          'expected argument value expression');
      Item := ParseExpr;
      { "f(a=b for b in c)" was probably meant as a comparison }
      if AtName('for') or (Cur.Kind = tkAsync) then
        raise TokRangeError(ArgTok, PeekTokBack(ArgTok),
          'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?');
      SetLength(Keywords, Length(Keywords) + 1);
      Keywords[High(Keywords)] := MkNodeSpan('keyword',
        ['arg', 'value'],
        [Json.JsonString(IdentOf(ArgTok)), Item], ArgTok);
      SawKeyword := True;
    end
    else
    begin
      Item := ParseExpr;
      if AtOp('=') then
      begin
        { invalid_kwarg }
        if (Item.Kind = jkObject) and (NodeTypeOf(Item) = 'Constant') and
          (ArgTok.Kind = tkName) and ((ArgTok.Text = 'True') or
          (ArgTok.Text = 'False') or (ArgTok.Text = 'None')) and
          (P = TokIndexAfter(ArgTok)) then
          raise TokRangeError(ArgTok, Cur, Format('cannot assign to %s',
            [ArgTok.Text]));
        raise TokRangeError(ArgTok, Cur, 'expression cannot contain ' +
          'assignment, perhaps you meant "=="?');
      end;
      if (AtName('for') or (Cur.Kind = tkAsync)) then
      begin
        { args: a bare generator expression spans the call's
          parentheses (CPython's genexp-as-argument rule) }
        Last := Item;
        Comps := ParseComprehensions(False);
        if (Length(Args) > 0) or (Length(Keywords) > 0) or AtOp(',') then
          GenNotAlone(Last, Comps);
        Item := MkNode('GeneratorExp', ['elt', 'generators'],
          [Item, JsonArray(Comps)], ParenTok.Line, ParenTok.Col,
          Cur.EndLine, Cur.EndCol);
        IsGen := True;
      end;
      { noted now and reported after the list, as in Python }
      if SawKeyword or SawDoubleStar then
        PositionalAfter := True;
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := Item;
    end;
    { a bare generator must be the only argument }
    if IsGen then
      Break;
    CommaTok := Cur;
    if not AcceptOp(',') then
      Break;
    if AtOp(')') then
      Break;
  end;
  { _PyPegen_arguments_parsing_error, at the last token read }
  if PositionalAfter then
  begin
    if KwUnpacking then
      raise ErrHere('positional argument follows keyword argument unpacking');
    raise ErrHere('positional argument follows keyword argument');
  end;
end;

{ the index of the token after Tok }
function TParser.TokIndexAfter(const Tok: TToken): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Toks) do
    if (Toks[I].Line = Tok.Line) and (Toks[I].Col = Tok.Col) and
      (Toks[I].Kind = Tok.Kind) then
      Exit(I + 1);
  Result := -1;
end;

{ the token after Tok }
function TParser.PeekTokBack(const Tok: TToken): TToken;
var
  I: Integer;
begin
  I := TokIndexAfter(Tok);
  if (I < 0) or (I > High(Toks)) then
    Result := Tok
  else
    Result := Toks[I];
end;

{ RAISE_SYNTAX_ERROR_KNOWN_RANGE between two tokens }
function TParser.TokRangeError(const A, B: TToken;
  const Msg: string): ESyntaxError;
begin
  Inc(FFrozen);
  try
  Result := ErrAt(A, Msg);
  Result.EndLineno := B.EndLine;
  Result.EndOffset := CharCol(B.EndLine, B.EndCol) + 1;
  finally
    Dec(FFrozen);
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
  while AtName('for') or (Cur.Kind = tkAsync) do
  begin
    StartTok := Cur;
    IsAsync := 0;
    if Cur.Kind = tkAsync then
    begin
      Advance;
      IsAsync := 1;
      if not AtName('for') then
        raise ErrHere('invalid syntax');
    end;
    Advance; { for }
    { each "for" has a target, a source and any number of conditions }
    Target := ParseCompTarget;
    ExpectName('in');
    Iter := ParseDisjunction;
    Ifs := nil;
    while AcceptName('if') do
    begin
      SetLength(Ifs, Length(Ifs) + 1);
      Ifs[High(Ifs)] := ParseDisjunction;
    end;
    { the action of the grammar runs behind the whole clause }
    if IsAsync = 1 then
      CheckVersion(6, 'Async comprehensions are');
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
  StartTok, StarTok: TToken;
  SawComma: Boolean;
begin
  Result := JsonNull;
  StartTok := Cur;
  Items := nil;
  SawComma := False;
  while True do
  begin
    SetLength(Items, Length(Items) + 1);
    if AtOp('*') then
    begin
      StarTok := Cur;
      Advance;
      Items[High(Items)] := MkNodeSpan('Starred',
        ['value', 'ctx'],
        [RebuildCtx(ParseAtomTrailers, 'Store'), CtxNode('Store')],
        StarTok);
    end
    else
      Items[High(Items)] := RebuildCtx(
        ParseAtomTrailers, 'Store');
    if not AtOp(',') then
      Break;
    SawComma := True;
    Advance;
    { a comma before "in" is allowed }
    if AtName('in') then
      Break;
  end;
  { one target without a comma is not a tuple }
  if (Length(Items) = 1) and (not SawComma) then
    Exit(Items[0]);
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Store')], StartTok);
end;

{ _PyPegen_get_expr_name }
function ExprName(const E: TJsonValue): string;
var
  T: string;
  V: TJsonValue;
begin
  T := NodeTypeOf(E);
  if T = 'Attribute' then Result := 'attribute'
  else if T = 'Subscript' then Result := 'subscript'
  else if T = 'Starred' then Result := 'starred'
  else if T = 'Name' then Result := 'name'
  else if T = 'List' then Result := 'list'
  else if T = 'Tuple' then Result := 'tuple'
  else if T = 'Lambda' then Result := 'lambda'
  else if T = 'Call' then Result := 'function call'
  else if (T = 'BoolOp') or (T = 'BinOp') or (T = 'UnaryOp') then
    Result := 'expression'
  else if T = 'GeneratorExp' then Result := 'generator expression'
  else if (T = 'Yield') or (T = 'YieldFrom') then
    Result := 'yield expression'
  else if T = 'Await' then Result := 'await expression'
  else if T = 'ListComp' then Result := 'list comprehension'
  else if T = 'SetComp' then Result := 'set comprehension'
  else if T = 'DictComp' then Result := 'dict comprehension'
  else if T = 'Dict' then Result := 'dict literal'
  else if T = 'Set' then Result := 'set display'
  else if (T = 'JoinedStr') or (T = 'FormattedValue') then
    Result := 'f-string expression'
  else if T = 'Constant' then
  begin
    { a constant is named by its value }
    V := JsonGet(E, 'value');
    if HasNodeKey(E, '_ckind') then
    begin
      if JsonGet(E, '_ckind').StringValue = 'ellipsis' then
        Exit('ellipsis');
      Exit('literal');
    end;
    if V.Kind = jkNull then
      Result := 'None'
    else if V.Kind = jkBool then
    begin
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    end
    else
      Result := 'literal';
  end
  else if T = 'Compare' then Result := 'comparison'
  else if T = 'IfExp' then Result := 'conditional expression'
  else if T = 'NamedExpr' then Result := 'named expression'
  else
    Result := T;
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
    { replace the field in the node itself }
    for J := 0 to High(Node.Keys) do
      if Node.Keys[J] = K then
      begin
        Node.Values[J] := NV;
        Exit;
      end;
  end;

begin
  { Name, Attribute and Subscript can be targets as they are }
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
  { every item of a tuple or a list must be a target too }
  if (NT = 'Tuple') or (NT = 'List') then
  begin
    Elts := JsonGet(Node, 'elts');
    for I := 0 to High(Elts.Items) do
      Elts.Items[I] := RebuildCtx(Elts.Items[I], Ctx);
    SetF('elts', Elts);
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  { a starred target is fine in an assignment but not in "del" }
  if (NT = 'Starred') and (Ctx <> 'Del') then
  begin
    SetF('value', RebuildCtx(GetF('value'), Ctx));
    SetF('ctx', CtxNode(Ctx));
    Exit(Node);
  end;
  { RAISE_SYNTAX_ERROR_INVALID_TARGET: the recursion above stops at the
    invalid target (_PyPegen_get_invalid_target) }
  if Ctx = 'Del' then
    Msg := 'cannot delete %s'
  else
    Msg := 'cannot assign to %s';
  raise NodeError(Node, Format(Msg, [ExprName(Node)]));
end;

{ a SyntaxError at the span of a node (RAISE_SYNTAX_ERROR_KNOWN_LOCATION),
  its offsets counted in characters }
function TParser.NodeError(const Node: TJsonValue;
  const Msg: string): ESyntaxError;

  function CharOffset(L, ByteCol: Integer): Integer;
  var
    I: Integer;
  begin
    { a column outside the known lines stays as it is }
    Result := ByteCol;
    if (L < 1) or (L > Length(Lines)) then
      Exit;
    Result := 0;
    for I := 1 to ByteCol do
      if (I > Length(Lines[L - 1])) or
        ((Byte(Lines[L - 1][I]) and $C0) <> $80) then
        Inc(Result);
  end;

var
  NL, NEL: Integer;
begin
  Inc(FFrozen);
  try
  NL := JsonGet(Node, '_lineno').IntValue;
  NEL := JsonGet(Node, '_endlineno').IntValue;
  Result := MakeSyntaxError(Msg, NL,
    CharOffset(NL, JsonGet(Node, '_col').IntValue));
  Result.EndLineno := NEL;
  Result.EndOffset := CharOffset(NEL, JsonGet(Node, '_endcol').IntValue) + 1;
  if (NL >= 1) and (NL <= Length(Lines)) then
    Result.SourceText := Lines[NL - 1] + #10;
  finally
    Dec(FFrozen);
  end;
end;

{ the errors of a failed assignment statement, in the order of the
  CPython grammar: invalid_named_expression on the element before the
  first '=' (the "Maybe you meant" messages), then invalid_assignment:
  an unparenthesized yield as a target, then the first invalid target.
  Chunks are the parts between the '=' tokens, ChunkToks the index of
  the first token of each, FirstEq that of the first '='. }
procedure TParser.CheckAssignTargets(const Chunks: TJsonValueArray;
  const ChunkToks: array of Integer; FirstEq: Integer);
var
  A, Left, B: TJsonValue;
  SaveP, I: Integer;
  NT: string;
  Bare, IsBitOr, Fires: Boolean;
  E: ESyntaxError;
begin
  Inc(FFrozen);
  try
  A := Chunks[0];
  { a tuple without brackets starts where its first item does }
  Bare := (NodeTypeOf(A) = 'Tuple') and (Length(JsonGet(A, 'elts').Items) > 0)
    and (JsonGet(A, '_col').IntValue =
    JsonGet(JsonGet(A, 'elts').Items[0], '_col').IntValue) and
    (JsonGet(A, '_lineno').IntValue =
    JsonGet(JsonGet(A, 'elts').Items[0], '_lineno').IntValue);
  if Bare then
    { then only its last item stands next to the "=" }
    A := JsonGet(A, 'elts').Items[High(JsonGet(A, 'elts').Items)];
  NT := NodeTypeOf(A);
  { only an operand of the bitwise level can be meant here }
  IsBitOr := (Toks[ChunkToks[0]].Text <> 'yield') and
    (NT <> 'Compare') and (NT <> 'BoolOp') and (NT <> 'IfExp') and
    (NT <> 'Lambda') and (NT <> 'Starred') and
    not ((NT = 'UnaryOp') and
    (NodeTypeOf(JsonGet(A, 'op')) = 'Not')) and
    not (Bare and (NT = 'Tuple'));
  if IsBitOr then
  begin
    { b=bitwise_or !('='|':=') after the first '=' }
    SaveP := P;
    Fires := False;
    B := JsonNull;
    try
      P := FirstEq + 1;
      if not AtName('yield') then
      begin
        B := ParseBitOr;
        Fires := not (AtOp('=') or AtOp(':='));
      end;
    except
      on ESyntaxError do
        Fires := False;
    end;
    P := SaveP;
    if Fires then
    begin
      if NT = 'Name' then
      begin
        E := NodeError(A, 'invalid syntax. Maybe you meant ''=='' or ' +
          ''':='' instead of ''=''?');
        E.EndLineno := JsonGet(B, '_endlineno').IntValue;
        E.EndOffset := JsonGet(B, '_endcol').IntValue + 1;
        raise E;
      end;
      { !(list|tuple|genexp|'True'|'None'|'False') at its start }
      Left := A;
      { go down to the leftmost part of the expression }
      while True do
      begin
        NT := NodeTypeOf(Left);
        if (NT = 'Attribute') or (NT = 'Subscript') then
          Left := JsonGet(Left, 'value')
        else if NT = 'Call' then
          Left := JsonGet(Left, 'func')
        else if NT = 'BinOp' then
          Left := JsonGet(Left, 'left')
        else
          Break;
      end;
      NT := NodeTypeOf(Left);
      if not ((NT = 'List') or (NT = 'Tuple') or (NT = 'GeneratorExp') or
        ((NT = 'Constant') and ((JsonGet(Left, 'value').Kind = jkNull) or
        (JsonGet(Left, 'value').Kind = jkBool)) and
        not HasNodeKey(Left, '_ckind'))) then
        raise NodeError(A, Format('cannot assign to %s here. Maybe you ' +
          'meant ''=='' instead of ''=''?', [ExprName(A)]));
    end;
  end;
  { no such message: report the first target that is not allowed }
  for I := 0 to High(Chunks) - 1 do
  begin
    if Toks[ChunkToks[I]].Text = 'yield' then
      raise NodeError(Chunks[I], 'assignment to yield expression not possible');
    RebuildCtx(Chunks[I], 'Store');
  end;
  finally
    Dec(FFrozen);
  end;
end;

function TParser.ParseTargetSingle(
  const Ctx: string): TJsonValue;
var
  StartTok: TToken;
begin
  StartTok := Cur;
  if AcceptOp('*') then
  begin
    { the starred part must be a target as well }
    Result := MkNodeSpan('Starred', ['value', 'ctx'],
      [RebuildCtx(Self.ParseTargetSingle(Ctx), Ctx),
      CtxNode(Ctx)], StartTok);
    if Ctx = 'Del' then
      raise NodeError(Result, 'cannot delete starred');
    Exit;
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
    { a comma at the end, with nothing behind it }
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



{ the second half of _PyPegen_concatenate_strings: strings and the parts of
  f-strings in a row, with the strings side by side joined. Tok gives the kind
  of the token for the new nodes }
function TParser.FoldStrings(const Flat: TJsonValueArray;
  FStringFound: Boolean; const Tok: TToken): TJsonValueArray;
var
  SpanTok: TToken;
  Values: TJsonValueArray;
  Elem, FirstElem, LastElem: TJsonValue;
  I, J, N: Integer;
  Concat: string;

  function IsConst(const V: TJsonValue): Boolean;
  begin
    Result := NodeTypeOf(V) = 'Constant';
  end;

  function IsEmptyStr(const V: TJsonValue): Boolean;
  begin
    Result := IsConst(V) and (CKindOfNode(V) <> 'bytes') and
      (JsonGet(V, 'value').StringValue = '');
  end;

begin
  { fold runs of constants; drop empty ones beside f-strings }
  Values := nil;
  N := Length(Flat);
  I := 0;
  while I < N do
  begin
    Elem := Flat[I];
    if IsConst(Elem) then
    begin
      { two or more constants side by side become one }
      if (I + 1 < N) and IsConst(Flat[I + 1]) then
      begin
        FirstElem := Elem;
        LastElem := Elem;
        Concat := '';
        J := I;
        while (J < N) and IsConst(Flat[J]) do
        begin
          Concat := Concat + Json.JsonGet(Flat[J], 'value').StringValue;
          LastElem := Flat[J];
          Inc(J);
        end;
        { the last one that was used; the loop adds one }
        I := J - 1;
        SpanTok := Tok;
        SpanTok.Line := Json.JsonGet(FirstElem, '_lineno').IntValue;
        SpanTok.Col := Json.JsonGet(FirstElem, '_col').IntValue;
        SpanTok.EndLine := Json.JsonGet(LastElem, '_endlineno').IntValue;
        SpanTok.EndCol := Json.JsonGet(LastElem, '_endcol').IntValue;
        Elem := ConstNode(Json.JsonString(Concat), CKindOfNode(FirstElem),
          SpanTok);
      end;
      if FStringFound and IsEmptyStr(Elem) then
      begin
        Inc(I);
        Continue;
      end;
    { an f-string's fields are kept as they are }
    end;
    SetLength(Values, Length(Values) + 1);
    Values[High(Values)] := Elem;
    Inc(I);
  end;
  Result := Values;
end;

function TParser.ParseStringConcat(
  const FirstTok: TToken): TJsonValue;
var
  WholeTok: TToken;
  Strings, Flat, Values: TJsonValueArray;
  FStringFound, FirstIsBytes, Mixed: Boolean;
  Item, JV: TJsonValue;
  I, J: Integer;
  Concat: string;

  function IsConst(const V: TJsonValue): Boolean;
  begin
    Result := NodeTypeOf(V) = 'Constant';
  end;

begin
  { Parser/action_helpers.c _PyPegen_concatenate_strings }
  Strings := nil;
  FStringFound := False;
  FirstIsBytes := False;
  Mixed := False;
  while Cur.Kind = tkString do
  begin
    Item := StringConstant(Cur);
    { the first string decides whether all must be bytes }
    if Length(Strings) = 0 then
      FirstIsBytes := CKindOfNode(Item) = 'bytes'
    else if (CKindOfNode(Item) = 'bytes') <> FirstIsBytes then
      Mixed := True;
    if NodeTypeOf(Item) = 'JoinedStr' then
      FStringFound := True;
    SetLength(Strings, Length(Strings) + 1);
    Strings[High(Strings)] := Item;
    Advance;
  end;
  if Mixed then
    raise ErrLast(Cur, 'cannot mix bytes and nonbytes literals');
  { the whole runs from the first string to the last }
  WholeTok := FirstTok;
  WholeTok.EndLine := Prev.EndLine;
  WholeTok.EndCol := Prev.EndCol;
  if FirstIsBytes then
  begin
    if Length(Strings) = 1 then
      Exit(Strings[0]);
    { bytes are simply joined }
    Concat := '';
    for I := 0 to High(Strings) do
      Concat := Concat + JsonGet(Strings[I], 'value').StringValue;
    Exit(ConstNode(JsonString(Concat), 'bytes', WholeTok));
  end;
  if (not FStringFound) and (Length(Strings) = 1) then
    Exit(Strings[0]);
  { flatten the JoinedStr values }
  Flat := nil;
  for I := 0 to High(Strings) do
    if IsConst(Strings[I]) then
    begin
      SetLength(Flat, Length(Flat) + 1);
      Flat[High(Flat)] := Strings[I];
    end
    else
    begin
      JV := JsonGet(Strings[I], 'values');
      for J := 0 to High(JV.Items) do
      begin
        SetLength(Flat, Length(Flat) + 1);
        Flat[High(Flat)] := JV.Items[J];
      end;
    end;
  Values := FoldStrings(Flat, FStringFound, FirstTok);
  if not FStringFound then
    Exit(Values[0]);
  Result := MkNode('JoinedStr', ['values'], [JsonArray(Values)],
    WholeTok.Line, WholeTok.Col, WholeTok.EndLine, WholeTok.EndCol);
end;

procedure TParser.AnnotationAfterBadTarget;
var
  SaveP, SaveMax: Integer;
  Generic: Boolean;
begin
  SaveP := P;
  SaveMax := FMaxP;
  Generic := False;
  Inc(FFrozen);
  { look ahead without counting it as read }
  try
    Advance;
    try
      ParseExpr;
    except
      on E: ESyntaxError do
        if IsGenericError(E) then
          Generic := True
        else
          raise;
    end;
  finally
    Dec(FFrozen);
  end;
  P := SaveP;
  FMaxP := SaveMax;
  if Generic then
    raise ErrAt(Toks[FSeen], 'invalid syntax');
end;

function TParser.TryComprehensions(const Close: string): Boolean;
var
  SaveP, SaveMax: Integer;
begin
  Result := False;
  { no comprehension can start here }
  if not (AtName('for') or (Cur.Kind = tkAsync)) then
    Exit;
  SaveP := P;
  SaveMax := FMaxP;
  Inc(FFrozen);
  try
    try
      ParseComprehensions(False);
      Result := (Close = '') or AtOp(Close);
    except
      on E: ESyntaxError do
        if IsGenericError(E) then
          Result := False
        else
          raise;
    end;
  finally
    Dec(FFrozen);
  end;
  P := SaveP;
  FMaxP := SaveMax;
end;

{ invalid_comprehension: a starred_expression after an opening bracket,
  then for_if_clauses }
procedure TParser.InvalidComprehension(const A: TJsonValue);
begin
  if not (AstIsNode(A) and (AstNodeType(A) = 'Starred') and
    (AtName('for') or (Cur.Kind = tkAsync))) then
    Exit;
  if TryComprehensions('') then
    raise NodeError(A, 'iterable unpacking cannot be used in comprehension');
  { a comprehension cannot start with a starred expression }
  raise ErrHere('invalid syntax');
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
  SaveP, SaveMax: Integer;
  Matched: Boolean;
begin
  { a number, a string, a name or a bracket }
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
    { a keyword cannot be a value, but for the three constants }
    if IsHardKeyword(Tok.Text) and (Tok.Text <> 'True') and
      (Tok.Text <> 'False') and (Tok.Text <> 'None') then
      raise ErrHere('invalid syntax');
    Advance;
    if Tok.Text = 'True' then
      Exit(ConstNode(JsonBool(True), '', Tok));
    if Tok.Text = 'False' then
      Exit(ConstNode(JsonBool(False), '', Tok));
    if Tok.Text = 'None' then
      Exit(ConstNode(JsonNull, '', Tok));
    Exit(MkNode('Name', ['id', 'ctx'],
      [Json.JsonString(IdentOf(Tok)), CtxNode('Load')],
      Tok.Line, Tok.Col, Tok.EndLine, Tok.EndCol));
  end;
  if AcceptOp('...') then
    Exit(ConstNode(JsonNull, 'ellipsis', Tok));
  Tok := Cur;
  if AcceptOp('(') then
  begin
    { round brackets: a group, a tuple or a generator }
    PushBracket(Tok);
    SavedWalrus := FAllowWalrus;
    { inside brackets ":=" is allowed again }
    FAllowWalrus := True;
    if AcceptOp(')') then
    begin
      FAllowWalrus := SavedWalrus;
      Exit(MkNodeSpan('Tuple', ['elts', 'ctx'],
        [JsonArray(EmptyJsonArr), CtxNode('Load')], StartTok));
    end;
    { a yield needs brackets inside an expression }
    if AtName('yield') then
    begin
      { group: '(' yield_expr ')' }
      First := ParseExpr;
      ExpectOp(')');
      FAllowWalrus := SavedWalrus;
      Exit(First);
    end;
    { invalid_group: '(' '**' expression ')' }
    if AtOp('**') then
    begin
      Tok := Cur;
      SaveP := P;
      SaveMax := FMaxP;
      Matched := False;
      Inc(FFrozen);
      try
        try
          Advance;
          ParseExpr;
          Matched := AtOp(')');
        except
          on E: ESyntaxError do
            if IsGenericError(E) then
              Matched := False
            else
              raise;
        end;
      finally
        Dec(FFrozen);
      end;
      P := SaveP;
      FMaxP := SaveMax;
      if Matched then
        raise TokRangeError(Tok, Tok,
          'cannot use double starred expression here');
    end;
    First := ParseStarNamedExpression;
    { invalid_group: '(' starred_expression ')' }
    if AstIsNode(First) and (AstNodeType(First) = 'Starred') and
      AtOp(')') then
      raise NodeError(First, 'cannot use starred expression here');
    InvalidComprehension(First);
    { a "for" after the first item makes a generator }
    if AtName('for') or (Cur.Kind = tkAsync) then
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
    { without a comma the brackets only group }
    SawComma := AcceptOp(',');
    while SawComma and StartsExpr(Cur) do
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := ParseStarNamedExpression;
      SawComma := AcceptOp(',');
    end;
    ExpectOp(')');
    FAllowWalrus := SavedWalrus;
    { the group itself leaves no node }
    if (Length(Items) = 1) and (not SawComma) then
      Exit(Items[0]);
    Exit(MkNodeSpan('Tuple', ['elts', 'ctx'],
      [JsonArray(Items), CtxNode('Load')], StartTok));
  end;
  Tok := Cur;
  if AcceptOp('[') then
  begin
    { square brackets: a list or a list comprehension }
    PushBracket(Tok);
    if AcceptOp(']') then
      Exit(MkNodeSpan('List', ['elts', 'ctx'],
        [JsonArray(EmptyJsonArr), CtxNode('Load')], StartTok));
    First := ParseStarNamedExpression;
    InvalidComprehension(First);
    if AtName('for') or (Cur.Kind = tkAsync) then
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
      Items[High(Items)] := ParseStarNamedExpression;
    end;
    ExpectOp(']');
    Exit(MkNodeSpan('List', ['elts', 'ctx'],
      [JsonArray(Items), CtxNode('Load')], StartTok));
  end;
  Tok := Cur;
  if AcceptOp('{') then
  begin
    { braces: a dict, a set or a comprehension of either }
    PushBracket(Tok);
    if AcceptOp('}') then
      Exit(MkNodeSpan('Dict', ['keys', 'values'],
        [JsonArray(EmptyJsonArr), JsonArray(EmptyJsonArr)], StartTok));
    { dict or set (or comp variants) }
    Tok := Cur;
    { "**mapping" first: it must be a dict }
    if AcceptOp('**') then
    begin
      Keys := nil;
      Vals := nil;
      SetLength(Keys, 1);
      SetLength(Vals, 1);
      Keys[0] := JsonNull;
      Vals[0] := ParseBitOr;
      { invalid_dict_comprehension }
      if TryComprehensions('}') then
        raise TokRangeError(Tok, Tok,
          'dict unpacking cannot be used in dict comprehension');
      while AcceptOp(',') do
      begin
        if AtOp('}') then
          Break;
        SetLength(Keys, Length(Keys) + 1);
        SetLength(Vals, Length(Vals) + 1);
        if AcceptOp('**') then
        begin
          Keys[High(Keys)] := JsonNull;
          Vals[High(Vals)] := ParseBitOr;
        end
        else
          ParseKvPair(Keys[High(Keys)], Vals[High(Vals)], True);
      end;
      ExpectOp('}');
      Exit(MkNodeSpan('Dict', ['keys', 'values'],
        [JsonArray(Keys), JsonArray(Vals)], StartTok));
    end;
    { the first item could be a key or a member of a set; the next token tells
      }
    First := ParseStarNamedExpression;
    InvalidComprehension(First);
    if AtName('for') or (Cur.Kind = tkAsync) then
    begin
      Comps := ParseComprehensions(False);
      ExpectOp('}');
      Exit(MkNodeSpan('SetComp', ['elt', 'generators'],
        [First, JsonArray(Comps)], StartTok));
    end;
    if AtOp(':') then
    begin
      Advance;
      CheckKvValue;
      Value := ParseConditional;
      Keys := nil;
      { the first pair is already read; the rest go behind it }
      Vals := nil;
      SetLength(Keys, 1);
      SetLength(Vals, 1);
      Keys[0] := First;
      Vals[0] := Value;
      { one pair and then a "for" makes a dict comprehension }
      if AtName('for') or (Cur.Kind = tkAsync) then
      begin
        Comps := ParseComprehensions(False);
        ExpectOp('}');
        Exit(MkNodeSpan('DictComp',
          ['key', 'value', 'generators'],
          [First, Value, JsonArray(Comps)], StartTok));
      end;
      while AcceptOp(',') do
      begin
        { a comma before the closing brace is allowed }
        if AtOp('}') then
          Break;
        SetLength(Keys, Length(Keys) + 1);
        SetLength(Vals, Length(Vals) + 1);
        { "**mapping" is stored with an empty key }
        if AcceptOp('**') then
        begin
          Keys[High(Keys)] := JsonNull;
          Vals[High(Vals)] := ParseBitOr;
        end
        else
          ParseKvPair(Keys[High(Keys)], Vals[High(Vals)], True);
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
      Items[High(Items)] := ParseStarNamedExpression;
    end;
    ExpectOp('}');
    Exit(MkNodeSpan('Set', ['elts'],
      [JsonArray(Items)], StartTok));
  end;
  { a bracket still open at the end is a better message than the general one }
  if (Cur.Kind = tkEOF) and (Length(BCh) > 0) then
    RaiseUnclosed;
  raise ErrHere('invalid syntax');
end;

function TParser.ParseParamList(
  IsLambda: Boolean): TJsonValue;
var
  PosOnly, Args, KwOnly, KwDefaults, Defaults: TJsonValueArray;
  Vararg, Kwarg, AnnotNode, DefaultNode: TJsonValue;
  ParamTok, StarTok: TToken;
  SeenSlash, SeenStar, RealSlash, SawDefault: Boolean;
  AllowTC, BareStar: Boolean;
  LastKind: Integer;
  PName: string;
  HasAnnot, HasDefault: Boolean;
  ResultNode, ArgNode: TJsonValue;

  function MakeArg(const AName: string;
    const ATok: TToken;
    const AAnnot: TJsonValue): TJsonValue;
  begin
    { the node ends at the token before the current one: the name or its
      annotation }
    Result := MkNode('arg',
      ['arg', 'annotation', 'type_comment'],
      [JsonString(AName), AAnnot, JsonNull],
      ATok.Line, ATok.Col, Prev.EndLine, Prev.EndCol);
  end;

  procedure AddParam(const ArgNode: TJsonValue;
    HasDef: Boolean;
    const ADef: TJsonValue);
  begin
    { every parameter after a "*" can only be given by keyword }
    if SeenStar then
    begin
      LastKind := 1;
      SetLength(KwOnly, Length(KwOnly) + 1);
      KwOnly[High(KwOnly)] := ArgNode;
      SetLength(KwDefaults, Length(KwDefaults) + 1);
      if HasDef then
        { each keyword-only parameter needs an entry here, None when it has no
          default }
        KwDefaults[High(KwDefaults)] := ADef
      else
        KwDefaults[High(KwDefaults)] := JsonNull;
    end
    else
    begin
      LastKind := 0;
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := ArgNode;
      if HasDef then
      begin
        { defaults belong to the last parameters, so only the given ones are
          kept }
        SetLength(Defaults, Length(Defaults) + 1);
        Defaults[High(Defaults)] := ADef;
      end;
    end;
  end;

  { the type comment behind the parameter belongs to that parameter }
  procedure AttachTC;
  begin
    case LastKind of
      0: AstSetField(Args[High(Args)], 'type_comment',
          JsonString(Cur.Text));
      1: AstSetField(KwOnly[High(KwOnly)], 'type_comment',
          JsonString(Cur.Text));
      2: AstSetField(Vararg, 'type_comment', JsonString(Cur.Text));
    else
      AstSetField(Kwarg, 'type_comment', JsonString(Cur.Text));
    end;
  end;

  { the token N places on is the operator Text }
  function AfterStar(N: Integer; const Text: string): Boolean;
  begin
    Result := (PeekTok(N).Kind = tkOp) and (PeekTok(N).Text = Text);
  end;

  function AtEnd: Boolean;
  begin
    { a lambda's list ends at its colon, a function's at the bracket }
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
  RealSlash := False;
  SawDefault := False;
  if not AtEnd then
  begin
    while True do
    begin
      { no type comment is taken unless the branch below says so }
      AllowTC := False;
      BareStar := False;
      if AtOp('(') and (PeekTok(1).Kind = tkName) then
      begin
        if IsLambda then
          raise ErrHere('Lambda expression parameters cannot be parenthesized');
        raise ErrHere('Function parameters cannot be parenthesized');
      end;
      if AtOp('/') then
      begin
        { invalid_parameters }
        if SeenStar then
          raise ErrHere('/ must be ahead of *');
        if RealSlash then
          raise ErrHere('/ may appear only once');
        if Length(Args) = 0 then
        begin
          if (PeekTok(1).Kind = tkOp) and (PeekTok(1).Text = ',') then
            raise ErrHere('at least one argument must precede /');
          raise ErrHere('invalid syntax');
        end;
        RealSlash := True;
        Advance;
        { the parameters so far become positional-only and the list starts
          again }
        PosOnly := Args;
        Args := nil;
        SeenSlash := True;
      end
      else if AtOp('**') then
      begin
        { "**kwargs" must be the last parameter }
        Advance;
        if not AtIdent then
          raise ErrHere('invalid syntax');
        ParamTok := Cur;
        PName := IdentOf(Cur);
        Advance;
        AnnotNode := JsonNull;
        { a lambda cannot have annotations, because its colon ends the list }
        if (not IsLambda) and AcceptOp(':') then
          AnnotNode := ParseConditional;
        Kwarg := MakeArg(PName, ParamTok, AnnotNode);
        LastKind := 3;
        if AtOp('=') then
          raise ErrHere('var-keyword argument cannot have default value');
        if not IsLambda then
        begin
          { kwds takes param_no_default, with its comma and comment }
          Inc(FTCLegal);
          try
            if AcceptOp(',') then
            begin
              if Cur.Kind = tkTypeComment then
              begin
                AttachTC;
                Advance;
              end;
              { invalid_kwds; a trailing comma may follow **kwargs }
              if (Cur.Kind = tkName) or AtOp('*') or AtOp('**') or
                AtOp('/') then
                raise ErrHere('arguments cannot follow var-keyword ' +
                  'argument');
            end
            else if Cur.Kind = tkTypeComment then
            begin
              { without the comma the comment must stand before the end }
              AttachTC;
              Advance;
              if not AtEnd then
                raise ErrHere('invalid syntax');
            end;
          finally
            Dec(FTCLegal);
          end;
        end
        else if AcceptOp(',') and ((Cur.Kind = tkName) or AtOp('*') or
          AtOp('**') or AtOp('/')) then
          raise ErrHere('arguments cannot follow var-keyword argument');
        Break;
      end
      else if AtOp('*') then
      begin
        { invalid_star_etc }
        if SeenStar then
        begin
          { the rule wants "*" and then a comma, or a name without a
            starred annotation, at both places }
          if (AstIsNode(Vararg) and AstIsNode(AstGetField(Vararg,
            'annotation')) and (AstNodeType(AstGetField(Vararg,
            'annotation')) = 'Starred')) or AfterStar(1, ')') or
            ((PeekTok(1).Kind = tkName) and AfterStar(2, ':') and
            AfterStar(3, '*')) then
            raise ErrHere('invalid syntax');
          raise ErrHere('* argument may appear only once');
        end;
        { a "*" alone needs a named parameter after it }
        StarTok := Cur;
        Advance;
        { nothing named follows: the end, or a comma and then "**" or the end
          }
        if AtEnd or (AtOp(',') and ((PeekTok(1).Kind = tkOp) and
          ((PeekTok(1).Text = '**') or (PeekTok(1).Text = ')') or
          (IsLambda and (PeekTok(1).Text = ':'))))) then
        begin
          { the two forms report the error at different places }
          if not IsLambda then
            raise ErrAt(StarTok, 'named arguments must follow bare *');
          if AtOp(',') then
            Advance;
          raise ErrHere('named arguments must follow bare *');
        end;
        SeenStar := True;
        SeenSlash := True;
        BareStar := True;
        { a name right after the star collects the extra positional arguments
          }
        if AtIdent and (not AtEnd) then
        begin
          ParamTok := Cur;
          PName := IdentOf(Cur);
          Advance;
          AnnotNode := JsonNull;
          { star_annotation: ':' star_expression }
          if (not IsLambda) and AcceptOp(':') then
            AnnotNode := ParseStarExpression;
          Vararg := MakeArg(PName, ParamTok, AnnotNode);
          LastKind := 2;
          AllowTC := not IsLambda;
          BareStar := False;
          if AtOp('=') then
          begin
            if AstIsNode(AnnotNode) and (AstNodeType(AnnotNode) = 'Starred')
            then
              raise ErrHere('invalid syntax');
            raise ErrHere('var-positional argument cannot have default value');
          end;
        end;
      end
      else
      begin
        { an ordinary parameter, with an annotation and a default if they are
          there }
        if not AtIdent then
          raise ErrHere('invalid syntax');
        ParamTok := Cur;
        PName := IdentOf(Cur);
        Advance;
        HasAnnot := False;
        AnnotNode := JsonNull;
        if (not IsLambda) and AcceptOp(':') then
        begin
          HasAnnot := True;
          AnnotNode := ParseConditional;
        end;
        ArgNode := MakeArg(PName, ParamTok, AnnotNode);
        HasDefault := False;
        DefaultNode := JsonNull;
        if AtOp('=') then
        begin
          { "=" with nothing after it }
          if (PeekTok(1).Kind = tkOp) and ((PeekTok(1).Text = ',') or
            (PeekTok(1).Text = ')') or (PeekTok(1).Text = ':')) then
          begin
            { invalid_default; a lambda says invalid syntax after it }
            if IsLambda then
            begin
              Advance;
              raise ErrHere('invalid syntax');
            end;
            raise ErrHere('expected default value expression');
          end;
          Advance;
          HasDefault := True;
          DefaultNode := ParseConditional;
        end;
        { keyword-only parameters may mix the two kinds freely }
        if HasDefault and not SeenStar then
          SawDefault := True
        else if SawDefault and not SeenStar then
          raise ErrAt(ParamTok, 'parameter without a default follows ' +
            'parameter with a default');
        AddParam(ArgNode, HasDefault, DefaultNode);
        AllowTC := not IsLambda;
      end;
      { a type comment behind the parameter: the parameter rules of the
        grammar take it behind the comma, or alone before the end }
      Inc(FTCLegal);
      try
        if Cur.Kind = tkTypeComment then
        begin
          { without a comma the comment must stand before the end }
          if not AllowTC then
            raise ErrAt(Cur, 'invalid syntax');
          AttachTC;
          Advance;
          if not AtEnd then
            raise ErrHere('invalid syntax');
          Break;
        end;
        if AtEnd then
          Break;
        if AcceptOp(',') then
        begin
          if Cur.Kind = tkTypeComment then
          begin
            if BareStar then
              raise ErrAt(Cur, 'bare * has associated type comment');
            if not AllowTC then
              raise ErrAt(Cur, 'invalid syntax');
            AttachTC;
            Advance;
          end;
          { a comma before the end is allowed }
          if AtEnd then
            Break;
        end
        else
          Break;
      finally
        Dec(FTCLegal);
      end;
    end;
  end;
  { the check of the grammar runs when the whole list stands, at the
    token that follows it }
  if RealSlash then
    CheckVersion(8, 'Positional-only parameters are');
  { the seven lists of Python's arguments node, in its order }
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


{ invalid_try_stmt: 'try' ':' block !('except' | 'finally'), at the
  next token (at the end of the source: the end of the last line) }
function TParser.TryBlockError: ESyntaxError;
var
  K: Integer;
begin
  { looking ahead must not count as reading: FFrozen stops the record of the
    furthest token }
  Inc(FFrozen);
  try
  if AtSourceEnd then
    Exit(ErrLast(Cur, 'expected ''except'' or ''finally'' block'));
  { skip the DEDENTs that close the block, to report the error at the next
    real token }
  K := P;
  while Toks[K].Kind = tkDedent do
    Inc(K);
  Result := ErrAt(Toks[K], 'expected ''except'' or ''finally'' block');
  finally
    Dec(FFrozen);
  end;
end;

{ only DEDENTs and the end follow }
function TParser.AtSourceEnd: Boolean;
var
  K: Integer;
begin
  K := P;
  while (K < High(Toks)) and (Toks[K].Kind = tkDedent) do
    Inc(K);
  { or the NEWLINE that single mode reads for the ENDMARKER }
  Result := (K > High(Toks)) or (Toks[K].Kind = tkEOF) or
    ((Toks[K].Kind = tkNewline) and (Toks[K].Col = -1));
end;

{ _PyPegen_expect_forced_token: ':' must follow }
procedure TParser.ForceColon;
begin
  if not AtOp(':') then
    raise ErrHere('expected '':''');
end;

{ the long indentation error of the invalid_*_stmt rules:
  RAISE_INDENTATION_ERROR at the current token, which is the token
  behind the header's newline (at the end of the source, the last
  token read) }
procedure TParser.BlockIndentError(const Context: string;
  KwLine, ColonLine: Integer);
var
  E: EIndentationError;
  KW: Integer;
begin
  KW := KwLine;
  if KW = 0 then
    KW := ColonLine;
  E := EIndentationError.Create(Format(
    'expected an indented block after %s on line %d',
    [Context, KW]));
  E.Msg := E.Message;
  E.Lineno := Cur.Line;
  { a DEDENT has no position: the offset is where the tokenizer
    stands, after the indentation, without the 1 added; at the
    end of the source it stands at the end of the last line }
  if AtSourceEnd then
  begin
    { build a throw-away error at the last token and take its position }
    with ErrLast(Cur, '') do
    begin
      E.Lineno := Lineno;
      E.Offset := Offset;
      E.EndLineno := EndLineno;
      E.EndOffset := EndOffset;
      Free;
    end;
  end
  else if Cur.Kind = tkDedent then
  begin
    E.Offset := Length(Cur.Text);
    E.EndLineno := Cur.Line;
    E.EndOffset := -1;
  end
  else
  begin
    { RAISE_INDENTATION_ERROR at the token that follows }
    E.Offset := CharCol(Cur.Line, Cur.Col) + 1;
    E.EndLineno := Cur.EndLine;
    E.EndOffset := CharCol(Cur.EndLine, Cur.EndCol) + 1;
  end;
  if (Cur.Line >= 1) and
    (Cur.Line <= Length(Lines)) then
    E.SourceText := Lines[Cur.Line - 1] + #10;
  raise E;
end;

function TParser.ParseSuite(const Context: string;
  KwLine: Integer; Forced: Boolean): TJsonValueArray;
var
  Simple: TJsonValue;
  ColonLine: Integer;
  SameLineTC, HasTC: Boolean;
  TCText: string;
  S: Integer;

  { an indentation error at the furthest token read (p->fill - 1) }
  procedure BlockIndentErrorAtSeen(const Msg: string);
  var
    SE: ESyntaxError;
  begin
    S := FSeen;
    if S > High(Toks) then
      S := High(Toks);
    SE := ErrLast(Toks[S], Msg);
    try
      raise MakeIndentationError(SE);
    finally
      SE.Free;
    end;
  end;

begin
  Result := nil;
  SameLineTC := False;
  HasTC := False;
  TCText := '';
  if Forced then
    ForceColon;
  if AcceptOp(':') then
  { a block on lines of its own, or simple statements on the same line }
  begin
    ColonLine := Prev.Line;
    { a type comment on the line of the colon: only a for, a with and
      a def take one (Grammar/python.gram) }
    Inc(FTCLegal);
    try
      if FTakeColonTC or FTakeColonTypeComment then
        if Cur.Kind = tkTypeComment then
        begin
          HasTC := True;
          TCText := Cur.Text;
          Advance;
          { a taken comment leaves the short block error behind }
          SameLineTC := True;
          if FTakeColonTypeComment then
          begin
            { func_type_comment: a second type comment on the line
              behind it is an error of its own
              (invalid_double_type_comments) }
            if (Cur.Kind = tkNewline) and
              (PeekTok(1).Kind = tkTypeComment) and
              (PeekTok(2).Kind = tkNewline) and
              (PeekTok(3).Kind = tkIndent) then
              raise ErrLast(PeekTok(3),
                'Cannot have two type comments on def');
          end;
        end;
    finally
      Dec(FTCLegal);
    end;
    if Cur.Kind = tkNewline then
    begin
      Advance;
      { a type comment on the line after the colon }
      Inc(FTCLegal);
      try
        if not SameLineTC then
          if Cur.Kind = tkTypeComment then
          begin
            if FTakeColonTypeComment then
            begin
              if (PeekTok(1).Kind = tkNewline) and
                (PeekTok(2).Kind = tkIndent) then
              begin
                { func_type_comment: NEWLINE TYPE_COMMENT
                  &(NEWLINE INDENT) }
                HasTC := True;
                TCText := Cur.Text;
                Advance; { past the comment }
                Advance; { past the newline behind it, onto the INDENT }
              end
              else
                { invalid_def_raw: the long message at the furthest
                  token read }
                BlockIndentErrorAtSeen(Format(
                  'expected an indented block after %s on line %d',
                  [Context, KwLine]));
            end
            else
              { no rule takes the comment: the block fails, and the
                invalid_*_stmt rule gives the long message at it }
              BlockIndentError(Context, KwLine, ColonLine);
          end;
      finally
        Dec(FTCLegal);
      end;
      { the line after the header must be deeper }
      if Cur.Kind <> tkIndent then
      begin
        if SameLineTC then
          { a taken type comment leaves invalid_block, with the short
            message at the furthest token read }
          BlockIndentErrorAtSeen('expected an indented block')
        else
          BlockIndentError(Context, KwLine, ColonLine);
      end;
      { past the INDENT }
      Advance;
      Result := ParseStatements;
      { block: NEWLINE INDENT statements DEDENT, statements: statement+ }
      if (Result = nil) or (Cur.Kind <> tkDedent) then
        raise ErrHere('invalid syntax');
      Advance;
    end
    else
    begin
      { "if x: a; b" and the like: statements split by semicolons }
      while True do
      begin
        Simple := ParseSimpleStatement;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Simple;
        if not AcceptOp(';') then
          Break;
        { a semicolon at the end of the line is allowed }
        if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) then
          Break;
      end;
      if Cur.Kind = tkNewline then
        Advance
      else if not (Cur.Kind in [tkEOF, tkDedent]) then
        { simple_stmts ends with a NEWLINE }
        raise ErrHere('invalid syntax');
    end;
  end
  else if Cur.Kind = tkNewline then
    { the invalid_*_stmt rules: the header ends at the line end
      (RAISE_SYNTAX_ERROR, at the last token) }
    raise ErrLast(Cur, 'expected '':''')
  else
    raise ErrHere('invalid syntax');
  { publish the comment this call took: the suites of the body may have
    taken ones of their own meanwhile }
  FColonTCFound := HasTC;
  FColonTypeComment := TCText;
end;


{ with_stmt: 'with' '(' ','.with_item+ ','? ')' ':' is tried first, then
  the items without parentheses }
function TParser.ParseWithItems: TJsonValueArray;

  procedure AddItem(var Items: TJsonValueArray);
  var
    Item, Target: TJsonValue;
    ItemTok: TToken;
  begin
    { one "expression as target" }
    ItemTok := Cur;
    Item := ParseConditional;
    Target := JsonNull;
    if AcceptName('as') then
      Target := ParseTargetSingle('Store');
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := MkNodeSpan('withitem',
      ['context_expr', 'optional_vars'], [Item, Target], ItemTok);
  end;

var
  SaveP: Integer;
  TCTok: TToken;
  HasTCTok: Boolean;
begin
  Result := nil;
  HasTCTok := False;
  if AtOp('(') then
  begin
    { try the form with brackets and come back here if it does not fit }
    SaveP := P;
    try
      Advance;
      repeat
        AddItem(Result);
        if not AcceptOp(',') then
          Break;
      until AtOp(')');
      { only ")" followed by ":" proves that the brackets hold the item list }
      if AtOp(')') then
        if (PeekTok(1).Kind = tkOp) and (PeekTok(1).Text = ':') then
        begin
          if PeekTok(2).Kind = tkTypeComment then
          begin
            { the bracketed form takes no type comment (with_stmt):
              the grammar tries the form without brackets, and a
              failure there reports the error at the comment }
            TCTok := PeekTok(2);
            HasTCTok := True;
          end
          else
          begin
            Advance;
            Exit;
          end;
        end;
    except
      { a failure only means that the bracket starts an expression }
      on ESyntaxError do
        ;
    end;
    P := SaveP;
    Result := nil;
  end;
  { the form without brackets, or a single item that starts with one }
  try
    repeat
      AddItem(Result);
    until not AcceptOp(',');
  except
    on E: ESyntaxError do
      { a generic failure after a rejected bracketed form stands at the
        type comment, where the parser stopped }
      if HasTCTok and IsGenericError(E) then
        raise ErrAt(TCTok, 'invalid syntax')
      else
        raise;
  end;
end;

function TParser.ParseStatements: TJsonValueArray;
var
  Stmts: TJsonValueArray;
  I: Integer;
begin
  Result := nil;
  { the statements of one block, up to the DEDENT that closes it or the end }
  while (Cur.Kind <> tkEOF) and (Cur.Kind <> tkDedent) do
  begin
    { no statement starts with the NEWLINE that single mode reads for
      the ENDMARKER }
    if (Cur.Kind = tkNewline) and (Cur.Col = -1) then
      Break;
    { an empty line between statements }
    if Cur.Kind = tkNewline then
    begin
      Advance;
      Continue;
    end;
    Stmts := ParseStatement;
    { one line can hold several statements }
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
  { a literal in a pattern: a number with an optional minus sign, a complex
    number such as 1+2j, or a string }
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
    { an f-string is no constant, but only the compiler refuses it }
    Exit(ParseStringConcat(Cur));
  end
  else
    raise ErrHere('invalid syntax');
  if AtOp('+') or AtOp('-') then
  begin
    { the part after the sign must be imaginary }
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
      { the minus belongs to the real part only }
      if Neg then
        C1 := MkNodeSpan('UnaryOp', ['op', 'operand'],
          [OpNode('USub', NegTok), C1], NegTok);
      Exit(MkNodeSpan('BinOp', ['left', 'op', 'right'],
        [C1, OpNode(OpName, OpTok), C2], StartTok));
    end;
  end;
  { no complex part follows }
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
  { a dotted name as nested attribute nodes, the first name innermost }
  StartTok := Cur;
  Node := MkNode('Name', ['id', 'ctx'],
    [Json.JsonString(IdentOf(Cur)), CtxNode('Load')],
    Cur.Line, Cur.Col, Cur.EndLine, Cur.EndCol);
  Advance;
  while AtOp('.') do
  begin
    Advance;
    if not AtIdent then
      raise ErrHere('invalid syntax');
    Advance;
    { each node starts at the first name and wraps the one before }
    Node := MkNodeSpan('Attribute', ['value', 'attr', 'ctx'],
      [Node, Json.JsonString(IdentOf(Prev)), CtxNode('Load')],
      StartTok);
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
    { "*rest" or an ordinary pattern }
    ETok := Cur;
    if AcceptOp('*') then
    begin
      if not AtIdent then
        raise ErrHere('invalid syntax');
      NM := IdentOf(Cur);
      Advance;
      { "_" matches without keeping the value, so the node has no name }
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
  { a sequence in square brackets, a group or a sequence in round ones }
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
    { no comma: the brackets only group, so the inner pattern is the result }
    if not AtOp(',') then
    begin
      ExpectOp(')');
      Exit(First);
    end;
    { one comma or more makes it a sequence }
    Items := nil;
    SetLength(Items, 1);
    Items[0] := First;
    while AcceptOp(',') do
    begin
      { "(a,)" is a sequence of one }
      if AtOp(')') then
        Break;
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := ParseSeqElement;
    end;
    ExpectOp(')');
    Exit(MkNodeSpan('MatchSequence', ['patterns'],
      [JsonArray(Items)], StartTok));
  end;
  { a mapping: key and pattern pairs, with "**rest" as the last entry }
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
          { "**_" is not allowed, because ignored keys need no mention }
          if not AtIdent or (Cur.Text = '_') then
            raise ErrHere('invalid syntax');
          RestName := IdentOf(Cur);
          Advance;
          if AcceptOp(',') then
          begin
            { only a comma may follow "**rest" }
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
    { the rest field is present only when it was given }
    if RestName <> '' then
      Exit(MkNodeSpan('MatchMapping',
        ['keys', 'patterns', 'rest'],
        [JsonArray(Keys), JsonArray(Vals),
        JsonString(RestName)], StartTok));
    Exit(MkNodeSpan('MatchMapping', ['keys', 'patterns'],
      [JsonArray(Keys), JsonArray(Vals)], StartTok));
  end;
  { a literal is compared by value }
  if (Cur.Kind = tkNumber) or (Cur.Kind = tkString) or
    AtOp('-') then
  begin
    Exit(MkNodeSpan('MatchValue', ['value'],
      [ParseLiteralExpr], StartTok));
  end;
  { a star is only allowed inside a sequence, so this is always an error }
  if AtOp('*') then
  begin
    Advance;
    if Cur.Kind = tkName then
    begin
      { Python marks the end of the name here, not its start }
      SErr := ErrAt(Cur, 'invalid syntax');
      SErr.Offset := Cur.EndCol + 1;
      raise SErr;
    end;
    raise ErrHere('invalid syntax');
  end;
  { a keyword cannot be a name to bind }
  if (Cur.Kind = tkName) and IsHardKeyword(Cur.Text) and
    (Cur.Text <> 'True') and (Cur.Text <> 'False') and
    (Cur.Text <> 'None') then
    raise ErrHere('invalid syntax');
  if Cur.Kind = tkName then
  begin
    { the three singletons are compared by identity }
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
    { "_" matches everything and binds nothing }
    if Cur.Text = '_' then
    begin
      Advance;
      Exit(MkNodeSpan('MatchAs', ['pattern', 'name'],
        [JsonNull, JsonNull], StartTok));
    end;
    Dotted := ParseDottedExpr;
    { "Name(...)": a class pattern }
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
          { "name=pattern" fills a named attribute }
          if AtIdent and
            (PeekTok(1).Kind = tkOp) and
            (PeekTok(1).Text = '=') and
            (Cur.Text <> 'True') and
            (Cur.Text <> 'False') and
            (Cur.Text <> 'None') then
          begin
            SeenKw := True;
            SetLength(KwAttrs, Length(KwAttrs) + 1);
            KwAttrs[High(KwAttrs)] := IdentOf(Cur);
            { past the name and the "=" }
            Advance;
            Advance;
            SetLength(KwPatterns, Length(KwPatterns) + 1);
            KwPatterns[High(KwPatterns)] := ParseAsPattern;
          end
          else
          begin
            { after the first named one, all must be named }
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
    { a plain name binds the value; a dotted name is a constant to compare
      with }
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
  { a mapping key is a literal, a singleton or a dotted name }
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
  { a single alternative is returned as it is }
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
  { "pattern as name" also keeps the matched value }
  if AcceptName('as') then
  begin
    if not AtIdent then
      raise ErrHere('invalid syntax');
    TargetName := IdentOf(Cur);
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

{ patterns: open_sequence_pattern | pattern, the pattern of a case }
function TParser.ParseCasePatterns: TJsonValue;
var
  StartTok: TToken;
  Items: TJsonValueArray;

  { maybe_star_pattern }
  function Element: TJsonValue;
  var
    ETok: TToken;
    NM: string;
  begin
    ETok := Cur;
    if AcceptOp('*') then
    begin
      if not AtIdent then
        raise ErrHere('invalid syntax');
      NM := IdentOf(Cur);
      Advance;
      if NM = '_' then
        Exit(MkNodeSpan('MatchStar', ['name'], [JsonNull], ETok));
      Exit(MkNodeSpan('MatchStar', ['name'], [JsonString(NM)], ETok));
    end;
    Result := ParsePattern;
  end;

{ the pattern of a case may be a sequence without brackets }
begin
  StartTok := Cur;
  Items := nil;
  SetLength(Items, 1);
  Items[0] := Element;
  if not AtOp(',') then
  begin
    { a star pattern alone needs a comma: "case *a," is right, "case *a" is
      not }
    if NodeTypeOf(Items[0]) = 'MatchStar' then
      raise ErrHere('invalid syntax');
    Exit(Items[0]);
  end;
  while AcceptOp(',') do
  begin
    { a comma at the end, then the guard or the colon }
    if AtOp(':') or AtName('if') then
      Break;
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := Element;
  end;
  Result := MkNodeSpan('MatchSequence', ['patterns'], [JsonArray(Items)],
    StartTok);
end;


function TParser.ParseTypeParams(
  CtxKind: Integer): TJsonValueArray;
var
  StartTok, NameTok: TToken;
  Bound: TJsonValue;
  PName: string;
begin
  { CtxKind says who asks: 0 a function, 1 a class, 2 a type alias. Python's
    messages differ between them, because its parser gives up on a function's
    list and then misses the "(" }
  Result := nil;
  StartTok := Cur;
  Advance; { '[' }
  { for the message about a bracket that is never closed }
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
    { "**P" is a ParamSpec }
    if AtOp('**') then
    begin
      Advance;
      if not AtIdent then
      begin
        if CtxKind = 0 then
          raise ErrAt(StartTok, 'expected ''(''');
        raise ErrHere('invalid syntax');
      end;
      PName := IdentOf(Cur);
      Advance;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := MkNodeSpan('ParamSpec',
        ['name'], [JsonString(PName)], NameTok);
    end
    { "*Ts" is a TypeVarTuple }
    else if AtOp('*') then
    begin
      Advance;
      if not AtIdent then
      begin
        if CtxKind = 0 then
          raise ErrAt(StartTok, 'expected ''(''');
        raise ErrHere('invalid syntax');
      end;
      PName := IdentOf(Cur);
      Advance;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := MkNodeSpan('TypeVarTuple',
        ['name'], [JsonString(PName)], NameTok);
    end
    { a plain name is a TypeVar, with an optional bound after the colon }
    else if AtIdent then
    begin
      PName := IdentOf(Cur);
      Advance;
      Bound := JsonNull;
      if AcceptOp(':') then
      begin
        if CtxKind = 0 then
        begin
          try
            Bound := ParseConditional;
          except
            on E: ESyntaxError do
              raise ErrAt(StartTok, 'expected ''(''');
          end;
        end
        else
          Bound := ParseConditional;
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
    { defaults for type parameters came with Python 3.13, so "=" is an error
      here }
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
  { the action of the grammar runs behind the bracket }
  CheckVersion(12, 'Type parameter lists are');
end;

function TParser.ParseMatchRest(const Subject: TJsonValue;
  const StartTok: TToken): TJsonValueArray;
var
  Cases: TJsonValueArray;
  CaseTok: TToken;
  Pat, Guard: TJsonValue;
  Body: TJsonValueArray;
  ColonLine: Integer;
begin
  Result := nil;
  { this is called after "match subject", with the colon as the current token
    }
  ColonLine := Cur.Line;
  ExpectOp(':');
  if Cur.Kind = tkNewline then
    Advance
  else
    raise ErrHere('invalid syntax');
  if Cur.Kind <> tkIndent then
    { invalid_match_stmt: a="match" subject ':' NEWLINE !INDENT }
    BlockIndentError('''match'' statement', StartTok.Line, ColonLine);
  { past the INDENT }
  Advance;
  Cases := nil;
  { every statement of the block must be a case }
  while AtName('case') do
  begin
    CaseTok := Cur;
    Advance;
    Pat := ParseCasePatterns;
    { "if" after the pattern adds a condition }
    Guard := JsonNull;
    if AcceptName('if') then
      Guard := ParseExpr;
    Body := ParseSuite('''case'' statement', CaseTok.Line);
    SetLength(Cases, Length(Cases) + 1);
    Cases[High(Cases)] := MkNodeSpan('match_case',
      ['pattern', 'guard', 'body'],
      [Pat, Guard, JsonArray(Body)], CaseTok);
  end;
  if Length(Cases) = 0 then
    raise ErrHere('invalid syntax');
  { something other than a case in the block }
  if Cur.Kind <> tkDedent then
    raise ErrHere('invalid syntax');
  Advance;
  CheckVersion(10, 'Pattern matching is');
  SetLength(Result, 1);
  Result[0] := MkNodeSpan('Match', ['subject', 'cases'],
    [Subject, JsonArray(Cases)], StartTok);
end;

function TParser.ParseStatement: TJsonValueArray;
var
  SavePos: Integer;
  StartTokM, NlTok: TToken;
  Subject: TJsonValue;
  TrialOk: Boolean;
  TrialNl: Boolean;
  IE: EIndentationError;
begin
  if Cur.Kind = tkIndent then
  begin
    { _PyPegen_set_syntax_error: an INDENT where a statement starts;
      the offset is the end of the indentation }
    IE := EIndentationError.Create('unexpected indent');
    IE.Msg := IE.Message;
    IE.Lineno := Cur.Line;
    IE.Offset := Length(Cur.Text);
    IE.EndLineno := Cur.Line;
    IE.EndOffset := -1;
    if (Cur.Line >= 1) and (Cur.Line <= Length(Lines)) then
      IE.SourceText := Lines[Cur.Line - 1] + #10;
    raise IE;
  end;
  { "match" is only a keyword in front of a subject and a colon; elsewhere it
    is an ordinary name, so try and go back when it does not fit }
  if AtName('match') then
  begin
    SavePos := P;
    StartTokM := Cur;
    Advance;
    TrialOk := False;
    TrialNl := False;
    Subject := JsonNull;
    try
      Subject := ParseExprList;
      TrialOk := AtOp(':');
      TrialNl := Cur.Kind = tkNewline;
    except
      on E: ESyntaxError do
        TrialOk := False;
    end;
    if TrialOk then
    begin
      Result := ParseMatchRest(Subject, StartTokM);
      Exit;
    end;
    { not a match statement: read it again as an expression }
    NlTok := Cur;
    P := SavePos;
    if TrialNl then
    begin
      { invalid_match_stmt: "match" subject_expr NEWLINE raises
        "expected ':'" at the newline, but only in the second pass,
        when no other reading of the line has succeeded; the
        CHECK_VERSION behind the raise never fires, for the raise
        comes first }
      try
        Result := ParseStatementRest;
      except
        on E: ESyntaxError do
          raise ErrAt(NlTok, 'expected '':''');
      end;
      Exit;
    end;
  end;
  Result := ParseStatementRest;
end;

function TParser.ParseStatementRest: TJsonValueArray;
var
  S: Integer;
begin
  { the keywords that start a statement with a block }
  if AtName('if') or AtName('while') or AtName('for') or
    AtName('def') or AtName('class') or AtName('with') or
    AtName('try') or (Cur.Kind = tkAsync) or AtOp('@') then
    Result := ParseCompoundStatement
  else
  begin
    SetLength(Result, 1);
    Result[0] := ParseSimpleStatement;
    { a simple statement ends at the line end, at a semicolon or with its
      block }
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
      { simple_stmts: simple_stmt (';' simple_stmt)* [';'] NEWLINE }
      if Cur.Kind = tkNewline then
        Advance
      else if not (Cur.Kind in [tkEOF, tkDedent]) then
      begin
        { _PyPegen_raise_error reports the last token read, which a
          failed "match" trial may have read past the current token }
        S := FSeen;
        if S > High(Toks) then
          S := High(Toks);
        raise ErrLast(Toks[S], 'invalid syntax');
      end;
    end
    else
    begin
      S := FSeen;
      if S > High(Toks) then
        S := High(Toks);
      raise ErrLast(Toks[S], 'invalid syntax');
    end;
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
  StartTok, OpTok, AliasTok: TToken;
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
  Chunks: TJsonValueArray;
  ChunkToks: array of Integer;
  StartP, FirstEq, I: Integer;
  NT, TCText: string;
  HasTC: Boolean;
begin
  { each branch below handles one keyword; what is left is an expression or an
    assignment }
  StartTok := Cur;
  StartP := P;
  if AtName('return') then
  begin
    Advance;
    { "return" without a value }
    if (Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      AtOp(';') or (Cur.Kind = tkDedent) then
      Exit(MkNodeSpan('Return', ['value'], [JsonNull], StartTok));
    { ":=" needs brackets at the top level of a statement }
    FAllowWalrus := False;
    Value := ParseStarExpressions;
    FAllowWalrus := True;
    Exit(MkNodeSpan('Return', ['value'], [Value], StartTok));
  end;
  if AtName('raise') then
  begin
    Advance;
    Exc := JsonNull;
    Cause := JsonNull;
    { "raise" alone raises the current exception again }
    if not ((Cur.Kind = tkNewline) or (Cur.Kind = tkEOF) or
      AtOp(';') or (Cur.Kind = tkDedent)) then
    begin
      Exc := ParseConditional;
      if AcceptName('from') then
        Cause := ParseConditional;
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
    { import_from: 'from' ('.' | '...')* dotted_name 'import' ... |
      'from' ('.' | '...')+ 'import' ... }
    { count the dots of a relative import; the tokenizer reads three as one
      "..." }
    Level := 0;
    while AtOp('.') or AtOp('...') do
    begin
      { "..." counts for three }
      Level := Level + Length(Cur.Text);
      Advance;
    end;
    { the module is None in "from . import x" }
    Value := JsonNull;
    if (Level = 0) and not AtIdent then
      raise ErrHere('invalid syntax');
    if AtIdent then
    begin
      NameStr := IdentOf(Cur);
      Advance;
      while AcceptOp('.') do
      begin
        if not AtIdent then
          raise ErrHere('invalid syntax');
        NameStr := NameStr + '.' + IdentOf(Cur);
        Advance;
      end;
      Value := JsonString(NameStr);
    end;
    ExpectName('import');
    Targets := nil;
    if AtOp('*') then
    begin
      AliasTok := Cur;
      Advance;
      SetLength(Targets, 1);
      Targets[0] := MkNodeSpan('alias', ['name', 'asname'],
        [JsonString('*'), JsonNull], AliasTok);
    end
    else
    begin
      { brackets around the names allow several lines and a comma at the end }
      SawParen := AcceptOp('(');
      while True do
      begin
        if not AtIdent then
          raise ErrHere('invalid syntax');
        AliasTok := Cur;
        NameStr := IdentOf(Cur);
        Advance;
        { Exc holds the "as" name here, or None }
        Exc := JsonNull;
        if AcceptName('as') then
        begin
          if not AtIdent then
            raise ErrHere('invalid syntax');
          Exc := Json.JsonString(IdentOf(Cur));
          Advance;
        end;
        SetLength(Targets, Length(Targets) + 1);
        Targets[High(Targets)] := MkNodeSpan('alias',
          ['name', 'asname'], [JsonString(NameStr), Exc],
          AliasTok);
        if not AcceptOp(',') then
          Break;
        if SawParen and AtOp(')') then
          Break;
      end;
      if SawParen then
        ExpectOp(')');
    end;
    { _PyPegen_checked_future_import }
    { this joke import swaps "!=" for "<>", and the parser must know at once }
    if (Level = 0) and (Value.Kind = jkString) and
      (Value.StringValue = '__future__') then
      for I := 0 to High(Targets) do
        if JsonGet(Targets[I], 'name').StringValue = 'barry_as_FLUFL' then
          FBarry := True;
    Exit(MkNodeSpan('ImportFrom', ['module', 'names', 'level'],
      [Value, JsonArray(Targets), JsonInt(Level)], StartTok));
  end;
  if AtName('global') or AtName('nonlocal') then
  begin
    { the two statements differ only in the node's name }
    IsGlobal := AtName('global');
    Advance;
    Names := nil;
    while True do
    begin
      if not AtIdent then
        raise ErrHere('invalid syntax');
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := IdentOf(Cur);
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
  { "type X = ..." is tried first, because "type" can also be a name }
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
      { only the "=" proves that this is a type alias }
      TrialOk := AtOp('=');
    end;
    if TrialOk then
    begin
      Advance;
      Value := ParseExpr;
      CheckVersion(12, 'Type statement is');
      Exit(MkNodeSpan('TypeAlias',
        ['name', 'type_params', 'value'],
        [MkNode('Name', ['id', 'ctx'],
          [Json.JsonString(IdentOf(AliasNameTok)),
          CtxNode('Store')],
          AliasNameTok.Line, AliasNameTok.Col,
          AliasNameTok.EndLine, AliasNameTok.EndCol),
        JsonArray(TypeParams), Value], StartTok));
    end;
    { an ordinary use of the name "type" }
    P := SavePos;
  end;

  { expression / assignment family: the assignment rules then
    star_expressions (CPython's Grammar/python.gram) }
  FAllowWalrus := False;
  try
    First := ParseYieldOrStarExpressions;
    { a walrus at the top level of a statement. With a plain name target
      it is the assignment_expression rule: too old a version raises its
      CHECK_VERSION at the last token read, and a sufficient version
      leaves the statement to reject the walrus at the ":=" itself. Any
      other target is invalid_named_expression, which names the target
      when an expression follows the ":=". }
    if AtOp(':=') and StartsExpr(Toks[P + 1]) then
    begin
      if (StartTok.Kind = tkName) and (NodeTypeOf(First) = 'Name') then
      begin
        if (FFeatureVersion >= 0) and (FFeatureVersion < 8) then
        begin
          { reach the rule, so that its CHECK_VERSION fires at the last
            token read; the value's own generic error does not stand
            in front of it }
          Advance;
          try
            Value := ParseConditional;
          except
            on E: ESyntaxError do
              if not IsGenericError(E) then
                raise;
          end;
          CheckVersion(8, 'Assignment expressions are');
        end;
      end
      else
        raise NodeError(First, Format('cannot use assignment expressions ' +
          'with %s', [ExprName(First)]));
    end;
    if (Cur.Kind = tkOp) and IsAugOp(Cur.Text) then
    begin
      OpTok := Cur;
      { '@=' needs Python 3.5: the check of the grammar runs when the
        operator is read (the augassign rule of python.gram) }
      if OpTok.Text = '@=' then
        CheckVersion(5, 'The ''@'' operator is');
      { only these three can be changed in place, not a tuple or a list }
      NT := NodeTypeOf(First);
      if (NT <> 'Name') and (NT <> 'Attribute') and (NT <> 'Subscript') then
        raise NodeError(First, Format('''%s'' is an illegal expression ' +
          'for augmented assignment', [ExprName(First)]));
      Advance;
      { the target was parsed as a value; its context changes from Load to
        Store }
      Target := RebuildCtx(First, 'Store');
      Value := ParseYieldOrStarExpressions;
      Exit(MkNodeSpan('AugAssign', ['target', 'op', 'value'],
        [Target, OpNode(AugOpNodeName(OpTok.Text), OpTok),
        Value], StartTok));
    end;
    if AtOp(':') then
    begin
      NT := NodeTypeOf(First);
      if (NT = 'List') or (NT = 'Tuple') then
      begin
        AnnotationAfterBadTarget;
        { a tuple without brackets: Python marks its first item }
        if (NT = 'Tuple') and (StartTok.Kind <> tkOp) then
          raise NodeError(JsonGet(First, 'elts').Items[0],
            'only single target (not tuple) can be annotated');
        raise NodeError(First, Format('only single target (not %s) can ' +
          'be annotated', [LowerCase(NT)]));
      end;
      if (NT <> 'Name') and (NT <> 'Attribute') and (NT <> 'Subscript') then
      begin
        AnnotationAfterBadTarget;
        raise NodeError(First, 'illegal target for annotation');
      end;
      Advance;
      { "target: annotation" with an optional value }
      Target := RebuildCtx(First, 'Store');
      Test := ParseConditional;
      Value := JsonNull;
      { the simple flag is 1 for a plain name without brackets }
      SimpleFlag := 1;
      if (NodeTypeOf(Target) <> 'Name') or
        (StartTok.Kind = tkOp) then
        SimpleFlag := 0;
      if AcceptOp('=') then
        Value := ParseYieldOrStarExpressions;
      { a plain name says "syntax", any other target "annotations" }
      if SimpleFlag = 1 then
        CheckVersion(6, 'Variable annotation syntax is')
      else
        CheckVersion(6, 'Variable annotations syntax is');
      Exit(MkNodeSpan('AnnAssign',
        ['target', 'annotation', 'value', 'simple'],
        [Target, Test, Value, JsonInt(SimpleFlag)],
        StartTok));
    end;
    if AtOp('=') then
    begin
      { a = b = value: collect the parts between the "=" signs, with the token
        where each starts }
      Chunks := nil;
      ChunkToks := nil;
      SetLength(Chunks, 1);
      SetLength(ChunkToks, 1);
      Chunks[0] := First;
      ChunkToks[0] := StartP;
      FirstEq := P;
      while AcceptOp('=') do
      begin
        SetLength(ChunkToks, Length(ChunkToks) + 1);
        ChunkToks[High(ChunkToks)] := P;
        SetLength(Chunks, Length(Chunks) + 1);
        Chunks[High(Chunks)] := ParseYieldOrStarExpressions;
      end;
      { the last part is the value and all before it are targets }
      Value := Chunks[High(Chunks)];
      Targets := nil;
      SetLength(Targets, Length(Chunks) - 1);
      try
        for I := 0 to High(Targets) do
          Targets[I] := RebuildCtx(Chunks[I], 'Store');
        { "yield" cannot be a target; the message itself is chosen below }
        for I := 0 to High(Targets) do
          if Toks[ChunkToks[I]].Text = 'yield' then
            raise NodeError(Chunks[I], 'yield');
      except
        on ESyntaxError do
        begin
          { this finds the message that Python gives for a wrong target, and
            raises it }
          CheckAssignTargets(Chunks, ChunkToks, FirstEq);
          raise;
        end;
      end;
      { a type comment at the end of the line belongs to the assignment
        (assignment: (star_targets '=')+ value !'=' [TYPE_COMMENT]) }
      HasTC := False;
      TCText := '';
      Inc(FTCLegal);
      try
        if Cur.Kind = tkTypeComment then
        begin
          HasTC := True;
          TCText := Cur.Text;
          Advance;
        end;
      finally
        Dec(FTCLegal);
      end;
      if HasTC then
        Exit(MkNodeSpan('Assign',
          ['targets', 'value', 'type_comment'],
          [JsonArray(Targets), Value, JsonString(TCText)], StartTok));
      Exit(MkNodeSpan('Assign',
        ['targets', 'value', 'type_comment'],
        [JsonArray(Targets), Value, JsonNull], StartTok));
    end;
    { an expression used as a statement }
    Exit(MkNodeSpan('Expr', ['value'], [First], StartTok));
  finally
    FAllowWalrus := True;
  end;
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
  { "import a.b as c, d": each entry becomes one alias node }
  begin
    if not AtIdent then
      raise ErrHere('invalid syntax');
    StartTok := Cur;
    NameStr := IdentOf(Cur);
    Advance;
    { the dotted parts are joined into one name }
    while AcceptOp('.') do
    begin
      if not AtIdent then
        raise ErrHere('invalid syntax');
      NameStr := NameStr + '.' + IdentOf(Cur);
      Advance;
    end;
    AsName := '';
    AliasNode := JsonNull;
    if AcceptName('as') then
    begin
      if not AtIdent then
        raise ErrHere('invalid syntax');
      AliasNode := Json.JsonString(IdentOf(Cur));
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
  { "elif" is an if statement inside the else branch of the one before it }
  Result := nil;
  if AtName('elif') then
  begin
    StartTok := Cur;
    Advance;
    Test := ParseConditional;
    Body := ParseSuite('''elif'' statement', StartTok.Line);
    Rest := Self.ParseElifRest;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('If', ['test', 'body', 'orelse'],
      [Test, JsonArray(Body), JsonArray(Rest)], StartTok);
  end
  { the "else" that ends the chain }
  else if AcceptName('else') then
    Result := ParseSuite('''else'' statement', Prev.Line, True);
end;

function TParser.ParseCompoundStatement: TJsonValueArray;
var
  StartTok: TToken;
  Deco: TJsonValueArray;
  Test, Iter, Target, Exc, TypeNode, HandlerName, Item, TCS: TJsonValue;
  Body, OrElse, FinalBody, Handlers, Items, HBody: TJsonValueArray;
  IsStar, SawPlain: Boolean;
  HTok: TToken;
begin
  StartTok := Cur;
  { decorators, one on each line, belong to the def or class that follows }
  Deco := nil;
  while AtOp('@') do
  begin
    Advance;
    SetLength(Deco, Length(Deco) + 1);
    Deco[High(Deco)] := ParseConditional;
    if Cur.Kind = tkNewline then
      Advance
    else
      raise ErrHere('invalid syntax');
  end;
  if Cur.Kind = tkAsync then
  begin
    Advance;
    { async is allowed before def, for and with only }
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
      Iter := ParseStarExpressions;
      FTakeColonTC := True;
      try
        Body := ParseSuite('''for'' statement', StartTok.Line);
      finally
        FTakeColonTC := False;
      end;
      TCS := ColonTCNode;
      OrElse := nil;
      { the else of a loop runs when the loop ends without break }
      if AcceptName('else') then
        OrElse := ParseSuite('''else'' statement', Prev.Line, True);
      { the action of the grammar runs behind the else }
      CheckVersion(5, 'Async for loops are');
      SetLength(Result, 1);
      Result[0] := MkNodeSpan('AsyncFor',
        ['target', 'iter', 'body', 'orelse', 'type_comment'],
        [Target, Iter, JsonArray(Body), JsonArray(OrElse),
        TCS], StartTok);
      Exit;
    end;
    if AtName('with') then
    begin
      Advance;
      Items := ParseWithItems;
      FTakeColonTC := True;
      try
        Body := ParseSuite('''with'' statement', StartTok.Line);
      finally
        FTakeColonTC := False;
      end;
      { the action of the grammar runs behind the block }
      CheckVersion(5, 'Async with statements are');
      TCS := ColonTCNode;
      SetLength(Result, 1);
      Result[0] := MkNodeSpan('AsyncWith',
        ['items', 'body', 'type_comment'],
        [JsonArray(Items), JsonArray(Body), TCS],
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
    Test := ParseConditional;
    Body := ParseSuite('''if'' statement', StartTok.Line);
    OrElse := ParseElifRest;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('If', ['test', 'body', 'orelse'],
      [Test, JsonArray(Body), JsonArray(OrElse)], StartTok);
    Exit;
  end;
  if AtName('while') then
  begin
    Advance;
    Test := ParseConditional;
    Body := ParseSuite('''while'' statement', StartTok.Line);
    OrElse := nil;
    if AcceptName('else') then
      OrElse := ParseSuite('''else'' statement', Prev.Line, True);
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
    Iter := ParseStarExpressions;
    FTakeColonTC := True;
    try
      Body := ParseSuite('''for'' statement', StartTok.Line);
    finally
      FTakeColonTC := False;
    end;
    TCS := ColonTCNode;
    OrElse := nil;
    if AcceptName('else') then
      OrElse := ParseSuite('''else'' statement', Prev.Line, True);
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('For',
      ['target', 'iter', 'body', 'orelse', 'type_comment'],
      [Target, Iter, JsonArray(Body), JsonArray(OrElse),
      TCS], StartTok);
    Exit;
  end;
  if AtName('with') then
  begin
    Advance;
    Items := ParseWithItems;
    FTakeColonTC := True;
    try
      Body := ParseSuite('''with'' statement', StartTok.Line);
    finally
      FTakeColonTC := False;
    end;
    TCS := ColonTCNode;
    SetLength(Result, 1);
    Result[0] := MkNodeSpan('With',
      ['items', 'body', 'type_comment'],
      [JsonArray(Items), JsonArray(Body), TCS],
      StartTok);
    Exit;
  end;
  if AtName('try') then
  begin
    Advance;
    Body := ParseSuite('''try'' statement', StartTok.Line, True);
    { a try needs at least one handler or a finally }
    if not AtName('except') and not AtName('finally') then
      raise TryBlockError;
    Handlers := nil;
    IsStar := False;
    SawPlain := False;
    { "except" and "except*" cannot be mixed in one statement }
    while AtName('except') do
    begin
      HTok := Cur;
      Advance;
      if AtOp('*') then
      begin
        if SawPlain then
          raise ErrAt(HTok, 'cannot have both ''except'' and ''except*'' ' +
            'on the same ''try''');
        IsStar := True;
        Advance;
        { "except*" needs a type }
        if AtOp(':') then
          raise ErrHere('expected one or more exception types');
      end
      else if IsStar then
        raise ErrAt(HTok, 'cannot have both ''except'' and ''except*'' ' +
          'on the same ''try''')
      else
        SawPlain := True;
      TypeNode := JsonNull;
      HandlerName := JsonNull;
      { a bare "except:" has no type and no name }
      if not AtOp(':') then
      begin
        TypeNode := ParseConditional;
        { "except A, B:" was Python 2; now the types need brackets }
        if AtOp(',') then
          raise NodeError(TypeNode,
            'multiple exception types must be parenthesized');
        if AcceptName('as') then
        begin
          if not AtIdent then
            raise ErrHere('invalid syntax');
          HandlerName := Json.JsonString(IdentOf(Cur));
          Advance;
        end;
      end;
      if IsStar then
        HBody := ParseSuite('''except*'' statement', HTok.Line)
      else
        HBody := ParseSuite('''except'' statement', HTok.Line);
      SetLength(Handlers, Length(Handlers) + 1);
      Handlers[High(Handlers)] := MkNodeSpan('ExceptHandler',
        ['type', 'name', 'body'],
        [TypeNode, HandlerName, JsonArray(HBody)], HTok);
    end;
    OrElse := nil;
    FinalBody := nil;
    if AcceptName('else') then
      OrElse := ParseSuite('''else'' statement', Prev.Line, True);
    if AcceptName('finally') then
      FinalBody := ParseSuite('''finally'' statement', Prev.Line, True);
    SetLength(Result, 1);
    { the two kinds of try share their fields and differ in the node's name }
    if IsStar then
    begin
      CheckVersion(11, 'Exception groups are');
      Result[0] := MkNodeSpan('TryStar',
        ['body', 'handlers', 'orelse', 'finalbody'],
        [JsonArray(Body), JsonArray(Handlers),
        JsonArray(OrElse), JsonArray(FinalBody)], StartTok);
    end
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
  StartTok, ArrowTok: TToken;
  NameStr: string;
  ArgsNode, RetNode, TCS: TJsonValue;
  Body, TypeParams: TJsonValueArray;
  SavedInAsync: Boolean;
begin
  Result := nil;
  { inside an async def, await and async are keywords for the tokenizer,
    also in the f-strings of the signature and the body }
  SavedInAsync := FInAsyncDef;
  if IsAsync then
    FInAsyncDef := True;
  StartTok := Cur;
  if IsAsync then
    StartTok := Prev; { the 'async' keyword starts the node }
  { the name, type parameters, arguments, return annotation and body, in the
    order in which they are written }
  ExpectName('def');
  if not AtIdent then
    raise ErrHere('invalid syntax');
  NameStr := IdentOf(Cur);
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
  { "-> type" before the colon }
  if AtOp('->') then
  begin
    ArrowTok := Cur;
    Advance;
    try
      RetNode := ParseConditional;
    except
      { without a valid type the arrow is not read, and &&':' fails there }
      on E: ESyntaxError do
        if IsGenericError(E) or ((E.ClassType = ESyntaxError) and
          (E.Msg = 'invalid syntax. Perhaps you forgot a comma?')) then
          raise ErrAt(ArrowTok, 'expected '':''')
        else
          raise;
    end;
  end;
  FTakeColonTypeComment := True;
  try
    Body := ParseSuite('function definition', StartTok.Line, True);
  finally
    FTakeColonTypeComment := False;
  end;
  { the action of the grammar runs behind the block }
  if IsAsync then
    CheckVersion(5, 'Async functions are');
  TCS := ColonTCNode;
  SetLength(Result, 1);
  if IsAsync then
    Result[0] := MkNodeSpan('AsyncFunctionDef',
      ['name', 'args', 'body', 'decorator_list', 'returns',
      'type_comment', 'type_params'],
      [JsonString(NameStr), ArgsNode, JsonArray(Body),
      JsonArray(Deco), RetNode, TCS,
      JsonArray(TypeParams)], StartTok)
  else
    Result[0] := MkNodeSpan('FunctionDef',
      ['name', 'args', 'body', 'decorator_list', 'returns',
      'type_comment', 'type_params'],
      [JsonString(NameStr), ArgsNode, JsonArray(Body),
      JsonArray(Deco), RetNode, TCS,
      JsonArray(TypeParams)], StartTok);
  FInAsyncDef := SavedInAsync;
end;

function TParser.ParseClassStatement(
  const Deco: TJsonValueArray): TJsonValueArray;
var
  StartTok, KTok: TToken;
  NameStr: string;
  Bases, Keywords, TypeParams: TJsonValueArray;
  Body: TJsonValueArray;
  I: Integer;
begin
  Result := nil;
  StartTok := Cur;
  { the bases and keywords use the grammar of call arguments }
  ExpectName('class');
  if not AtIdent then
    raise ErrHere('invalid syntax');
  NameStr := IdentOf(Cur);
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
    { class arguments are the arguments of a call, without the bare
      generator expression of primary genexp }
    ParseCallArgs(Bases, Keywords, KTok);
    for I := 0 to High(Bases) do
      if (NodeTypeOf(Bases[I]) = 'GeneratorExp') and
        { a generator that starts at the bracket itself has no brackets of its
          own }
        (JsonGet(Bases[I], '_col').IntValue = KTok.Col) and
        (JsonGet(Bases[I], '_lineno').IntValue = KTok.Line) then
        raise NodeError(JsonGet(Bases[I], 'generators').Items[0],
          'invalid syntax');
    ExpectOp(')');
  end;
  Body := ParseSuite('class definition', StartTok.Line);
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
  Body, Ignores: TJsonValueArray;
  StartTok: TToken;
  I: Integer;
begin
  StartTok := Cur;
  { the whole file: statements up to the end }
  Body := ParseStatements;
  if Cur.Kind <> tkEOF then
    raise ErrHere('invalid syntax');
  { the '# type: ignore' comments the tokenizer recorded and skipped }
  Ignores := nil;
  SetLength(Ignores, Length(FTypeIgnoreLines));
  for I := 0 to High(FTypeIgnoreLines) do
    Ignores[I] := AstNew('TypeIgnore', [], ['lineno', 'tag'],
      [JsonInt(FTypeIgnoreLines[I]), JsonString(FTypeIgnoreTags[I])]);
  Result := MkNode('Module', ['body', 'type_ignores'],
    [JsonArray(Body), JsonArray(Ignores)],
    StartTok.Line, StartTok.Col, Prev.EndLine, Prev.EndCol);
end;

function TParser.ParseExpressions: TJsonValue;
var
  StartTok: TToken;
  Items: TJsonValueArray;
  First: TJsonValue;
begin
  { expressions: expression (',' expression)* [','] }
  StartTok := Cur;
  First := ParseConditional;
  if not AtOp(',') then
    Exit(First);
  Items := nil;
  SetLength(Items, 1);
  Items[0] := First;
  while AcceptOp(',') do
  begin
    { a comma at the end, with nothing behind it }
    if not StartsExpr(Cur) then
      Break;
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ParseConditional;
  end;
  Result := MkNodeSpan('Tuple', ['elts', 'ctx'],
    [JsonArray(Items), CtxNode('Load')], StartTok);
end;

function TParser.ParseEvalMode: TJsonValue;
var
  Body: TJsonValue;
  StartTok: TToken;
begin
  { eval: expressions NEWLINE* ENDMARKER }
  StartTok := Cur;
  FAllowWalrus := False;
  try
    Body := ParseExpressions;
  finally
    FAllowWalrus := True;
  end;
  { empty lines after the expression are allowed }
  while Cur.Kind = tkNewline do
    Advance;
  if Cur.Kind <> tkEOF then
    raise ErrHere('invalid syntax');
  Result := MkNode('Expression', ['body'], [Body],
    StartTok.Line, StartTok.Col, Prev.EndLine, Prev.EndCol);
end;

function TParser.ParseInteractive: TJsonValue;
var
  Body: TJsonValueArray;
  Kind: string;
  I, K: Integer;
begin
  { interactive: statement_newline (Grammar/python.gram)
      compound_stmt NEWLINE | simple_stmts | NEWLINE | ENDMARKER
    where the ENDMARKER alternative is _PyPegen_interactive_exit, which
    fails }
  if Cur.Kind = tkEOF then
    raise ErrHere('invalid syntax');
  if Cur.Kind = tkNewline then
  { an empty line gives a "pass" }
  begin
    SetLength(Body, 1);
    Body[0] := MkNode('Pass', [], [], Cur.Line, Cur.Col, Cur.EndLine,
      Cur.EndCol);
    Advance;
  end
  else
  begin
    Body := ParseStatement;
    { a compound statement must be followed by an empty line, as in the
      interactive shell }
    Kind := '';
    if (Length(Body) = 1) and HasNodeKey(Body[0], '_node') then
      Kind := JsonGet(Body[0], '_node').StringValue;
    if (Kind = 'If') or (Kind = 'While') or (Kind = 'For') or
      (Kind = 'AsyncFor') or (Kind = 'Try') or (Kind = 'TryStar') or
      (Kind = 'With') or (Kind = 'AsyncWith') or (Kind = 'FunctionDef') or
      (Kind = 'AsyncFunctionDef') or (Kind = 'ClassDef') or
      (Kind = 'Match') then
    begin
      if Cur.Kind <> tkNewline then
        raise ErrHere('invalid syntax');
      Advance;
    end;
  end;
  { _PyPegen_run_parser: bad_single_statement looks at the text after
    the last token read; anything but whitespace and comments is a
    second statement, reported at that token }
  for I := FSeen + 1 to High(Toks) do
    if (I = FErrTok) or
      not (Toks[I].Kind in [tkNewline, tkEOF, tkIndent, tkDedent]) then
    begin
      K := FSeen;
      if K > High(Toks) then
        K := High(Toks);
      raise ErrLast(Toks[K], MultipleStatementsMsg);
    end;
  Result := MkNode('Interactive', ['body'], [JsonArray(Body)],
    1, 0, 1, 0);
end;

function TParser.ParseFuncType: TJsonValue;
var
  ArgTypes: TJsonValueArray;
  Returns: TJsonValue;
  SawStar, SawDStar: Boolean;

  procedure Add(const V: TJsonValue);
  begin
    SetLength(ArgTypes, Length(ArgTypes) + 1);
    ArgTypes[High(ArgTypes)] := V;
  end;

begin
  { func_type: '(' [type_expressions] ')' '->' expression NEWLINE*
    ENDMARKER; '*' and '**' entries add their expression alone }
  ArgTypes := nil;
  FAllowWalrus := False;
  try
    ExpectOp('(');
    SawStar := False;
    SawDStar := False;
    if not AtOp(')') then
      while True do
      begin
        if AtOp('**') then
        begin
          Advance;
          Add(ParseConditional);
          SawDStar := True;
          { "**" ends the list }
          Break;
        end;
        { only "**" may follow the "*" entry }
        if SawStar then
          raise ErrHere('invalid syntax');
        if AtOp('*') then
        begin
          Advance;
          SawStar := True;
        end;
        Add(ParseConditional);
        if not AcceptOp(',') then
          Break;
        if AtOp(')') then
          raise ErrHere('invalid syntax');
      end;
    if SawDStar and (not AtOp(')')) then
      raise ErrHere('invalid syntax');
    ExpectOp(')');
    ExpectOp('->');
    Returns := ParseConditional;
  finally
    FAllowWalrus := True;
  end;
  while Cur.Kind = tkNewline do
    Advance;
  if Cur.Kind <> tkEOF then
    raise ErrHere('invalid syntax');
  Result := MkNode('FunctionType', ['argtypes', 'returns'],
    [JsonArray(ArgTypes), Returns], 1, 0, 1, 0);
end;

{ a tokenizer error that sets tok->done without raising }
function IsDoneCodeError(E: ESyntaxError): Boolean;
begin
  Result := (E.Msg = 'unindent does not match any outer indentation level')
    or (E.Msg = 'inconsistent use of tabs and spaces in indentation') or
    (E.Msg = 'unexpected character after line continuation character') or
    (E.Msg = 'unexpected EOF while parsing') or
    (Copy(E.Msg, Length(E.Msg) - 15, 16) = 'was never closed');
end;

{ the column in bytes of the character column C of line L }
function ByteColOf(const Lines: TStringArray; L, C: Integer): Integer;
var
  I, N: Integer;
begin
  { the reverse of LineCharCol: step over C characters and count their bytes }
  Result := C;
  if (L < 1) or (L > Length(Lines)) or (C <= 0) then
    Exit;
  N := 0;
  I := 1;
  while (I <= Length(Lines[L - 1])) and (N < C) do
  begin
    Inc(I);
    { the follow bytes belong to the same character }
    while (I <= Length(Lines[L - 1])) and
      ((Byte(Lines[L - 1][I]) and $C0) = $80) do
      Inc(I);
    Inc(N);
  end;
  { a column past the end of the line counts one byte for each character }
  Result := I - 1 + (C - N);
end;

{ the tree, with the warnings in Found; at an error MaxLine and MaxCol are the
  end of the last token that the parser has read, and LexError tells of a true
  error of the tokenizer }
function ParseSource(const Source, Mode: string; Flags: Integer;
  Found: TParseWarnings; out SourceLines: TStringArray;
  out MaxLine, MaxCol: Integer; out LexError: Boolean;
  TypeComments: Boolean; FeatureVersion: Integer): TJsonValue;
var
  Lx: TLexer;
  Parser: TParser;
  Toks: TTokenArray;
  Lines: TStringArray;
  LexErr: ESyntaxError;
  LexAtEnd, LexInFString: Boolean;
  EofIndents, N, I, K, Seen: Integer;
  IgnLines: array of Integer;
  IgnTags: TStringArray;

  procedure NoteSeen;
  var
    S: Integer;
  begin
    S := Parser.FSeen;
    if S > High(Toks) then
      S := High(Toks);
    MaxLine := Toks[S].EndLine;
    MaxCol := Toks[S].EndCol;
    { a token with no column stands at the end }
    if MaxCol = -1 then
      MaxCol := MaxInt;
    if (LexErr <> nil) and (S = High(Toks)) then
      MaxLine := MaxInt;
  end;

  function ParseMode: TJsonValue;
  begin
    Parser.FWarnings := Found;
    Parser.FExecInput := Mode = 'exec';
    { the flag of "from __future__ import barry_as_FLUFL" }
    Parser.FBarry := (Flags and $400000) <> 0;
    Parser.FSrcEndsNl := (Source <> '') and
      (Source[Length(Source)] in [#10, #13]);
    if Mode = 'eval' then
      Result := Parser.ParseEvalMode
    else if Mode = 'exec' then
      Result := Parser.ParseModule
    else if Mode = 'single' then
      Result := Parser.ParseInteractive
    else
      Result := Parser.ParseFuncType;
  end;

  { _PyPegen_run_parser: with PyCF_ALLOW_INCOMPLETE_INPUT, a parse that
    fails once the tokenizer has reached the end of the source (E_EOF,
    E_EOFS, E_EOLS) is "incomplete input" }
  procedure CheckIncomplete(PE: ESyntaxError);
  var
    S: Integer;
    AtEnd: Boolean;
  begin
    if (Flags and PyCF_ALLOW_INCOMPLETE_INPUT) = 0 then
      Exit;
    if PE.Msg = MultipleStatementsMsg then
      Exit;
    { the furthest token that the parser has looked at }
    S := Parser.FSeen;
    if S > High(Parser.Toks) then
      S := High(Parser.Toks);
    { N is the place of the tokenizer's error behind the good tokens }
    if (LexErr <> nil) and (S >= N) then
      AtEnd := LexAtEnd
    else
      AtEnd := Parser.Toks[S].AtEnd;
    if not AtEnd then
      Exit;
    LexErr.Free;
    LexErr := nil;
    raise Parser.ErrLast(Parser.Toks[S], 'incomplete input');
  end;

  { _PyPegen_set_syntax_error: a generic error whose last token is a
    DEDENT is an unexpected unindent }
  procedure CheckUnindent(PE: ESyntaxError);
  var
    S: Integer;
    IE: ESyntaxError;
  begin
    { only the general message is replaced, never one that says more }
    if (PE.ClassType <> ESyntaxError) or (PE.Msg <> 'invalid syntax') then
      Exit;
    S := Parser.FSeen;
    if S > High(Parser.Toks) then
      S := High(Parser.Toks);
    if Parser.Toks[S].Kind = tkIndent then
    begin
      IE := Parser.ErrLast(Parser.Toks[S], 'unexpected indent');
      { the offset is at the end of the indentation }
      IE.Offset := Length(Parser.Toks[S].Text);
      IE.EndOffset := -1;
      try
        raise MakeIndentationError(IE);
      finally
        IE.Free;
      end;
    end;
    if Parser.Toks[S].Kind <> tkDedent then
      Exit;
    IE := Parser.ErrLast(Parser.Toks[S], 'unexpected unindent');
    try
      raise MakeIndentationError(IE);
    finally
      IE.Free;
    end;
  end;

begin
  if (Mode <> 'eval') and (Mode <> 'exec') and (Mode <> 'single') and
    (Mode <> 'func_type') then
    raise EValueError.Create(
      'compile() mode must be ''exec'', ''eval'', ''single'' or ' +
      '''func_type''');
  LexErr := nil;
  SourceLines := nil;
  MaxLine := 0;
  MaxCol := 0;
  LexError := False;
  { all tokens are read before the parser starts; an error is kept for later,
    because the parser may find an earlier one }
  Lx := TLexer.Create(Source, Mode = 'exec');
  Lx.FWarnings := Found;
  Lx.FTypeComments := TypeComments;
  { below Python 3.7 async and await are soft keywords (pegen.c) }
  Lx.FAsyncHacks := (FeatureVersion >= 0) and (FeatureVersion < 7);
  try
    try
      Lx.Run;
    except
      on ESyntaxError do
        { keep the exception alive after this except block }
        LexErr := ESyntaxError(AcquireExceptionObject);
    end;
    Toks := Lx.Tokens;
    Lines := Lx.SourceLines;
    SourceLines := Lines;
    LexAtEnd := Lx.ErrAtEnd;
    LexInFString := (LexErr <> nil) and (Lx.FStrDepth > 0);
    EofIndents := Lx.EofIndents;
    { the '# type: ignore' comments go to the parser }
    IgnLines := Lx.FTypeIgnoreLines;
    IgnTags := Lx.FTypeIgnoreTags;
  finally
    Lx.Free;
  end;
  if LexErr = nil then
  begin
    { _PyPegen_fill_token: in single mode an ENDMARKER after the first
      token is read as a NEWLINE, and the indentation still open is
      closed with DEDENTs (unless PyCF_DONT_IMPLY_DEDENT), after which
      the next ENDMARKER is a NEWLINE once more }
    N := High(Toks);
    if (Mode = 'single') and (N > 0) then
    begin
      { the number of blocks still open at the end }
      K := EofIndents;
      if (Flags and PyCF_DONT_IMPLY_DEDENT) <> 0 then
        K := 0;
      if K > 0 then
        SetLength(Toks, Length(Toks) + K + 2)
      else
        SetLength(Toks, Length(Toks) + 1);
      Toks[High(Toks)] := Toks[N];
      Toks[N].Kind := tkNewline;
      for I := 1 to K do
      begin
        Toks[N + I] := Toks[N];
        Toks[N + I].Kind := tkDedent;
      end;
      if K > 0 then
      begin
        Toks[N + K + 1] := Toks[N];
        Toks[N + K + 1].Kind := tkNewline;
      end;
    end;
    Parser := TParser.Create(Toks, Lines);
    Parser.FTypeComments := TypeComments;
    Parser.FFeatureVersion := FeatureVersion;
    Parser.FTypeIgnoreLines := IgnLines;
    Parser.FTypeIgnoreTags := IgnTags;
    try
      try
        Result := ParseMode;
      except
        on PE: ESyntaxError do
        begin
          { either of these may raise a better error than the parser's own }
          CheckIncomplete(PE);
          CheckUnindent(PE);
          raise;
        end;
      end;
    finally
      NoteSeen;
      Parser.Free;
    end;
    Exit;
  end;
  { CPython's parser reads tokens as it goes, so it may fail in the
    tokens before the tokenizer's error; then the rest of the source is
    tokenized (_PyPegen_tokenize_full_source_to_check_for_errors) and
    a tokenizer error that raises (syntaxerror()) replaces the parser's.
    The errors that only end the tokenizer (E_DEDENT, E_TABSPACE,
    E_LINECONT, E_EOF) do not, except an unclosed bracket opened on a
    line before the parser's error. }
  { put a token at the end that stands for the tokenizer's error }
  N := Length(Toks);
  SetLength(Toks, N + 1);
  Toks[N].Kind := tkEOF;
  Toks[N].Text := '';
  Toks[N].AtEnd := LexAtEnd;
  if N > 0 then
  begin
    Toks[N].Line := Toks[N - 1].EndLine;
    Toks[N].Col := Toks[N - 1].EndCol;
  end
  else
  begin
    Toks[N].Line := 1;
    Toks[N].Col := 0;
  end;
  if LexAtEnd then
  begin
    { the ERRORTOKEN at the end of the source: an open string is
      reported from its quote, the rest where the tokenizer stopped }
    if Copy(LexErr.Msg, 1, 12) = 'unterminated' then
    begin
      Toks[N].Line := LexErr.Lineno;
      { the error's offset counts characters, a token's column bytes }
      Toks[N].Col := ByteColOf(Lines, LexErr.Lineno, LexErr.Offset - 1);
    end
    else
    begin
      Toks[N].Line := Length(Lines);
      Toks[N].Col := -1;
    end;
  end;
  Toks[N].EndLine := Toks[N].Line;
  Toks[N].EndCol := Toks[N].Col;
  { the ERRORTOKEN of an open string has no end column }
  if LexAtEnd then
    Toks[N].EndCol := -1;
  Parser := TParser.Create(Toks, Lines);
  Parser.FTypeComments := TypeComments;
  Parser.FFeatureVersion := FeatureVersion;
  Parser.FTypeIgnoreLines := IgnLines;
  Parser.FTypeIgnoreTags := IgnTags;
  try
    { the parser notes when it reaches this token }
    Parser.FErrTok := N;
    try
      Result := ParseMode;
      Seen := Parser.FSeen;
    except
      on PE: ESyntaxError do
      begin
        Seen := Parser.FSeen;
        { found after a parse that succeeded, before the tokenizer's
          error was reached }
        if PE.Msg = MultipleStatementsMsg then
        begin
          { the parser's error wins, so the tokenizer's is released }
          LexErr.Free;
          raise;
        end;
        CheckIncomplete(PE);
        try
          CheckUnindent(PE);
        except
          on IE: EIndentationError do
          begin
            { set_syntax_error returns before the rest of the source is
              tokenized }
            if (Parser.FMaxP < N) and (Parser.FSeenAll < N) then
            begin
              LexErr.Free;
              raise;
            end;
            IE.Free;
          end;
        end;
        { a token the parser fetched raised the tokenizer's error }
        if (Parser.FMaxP < N) and (Parser.FSeenAll < N) and
          ((PE.Msg = 'unexpected indent') or LexInFString or
          IsDoneCodeError(LexErr) and
          not ((Copy(LexErr.Msg, Length(LexErr.Msg) - 15, 16) =
          'was never closed') and
          (Toks[Parser.FMaxP].Line > LexErr.Lineno))) then
        begin
          LexErr.Free;
          raise;
        end;
      end;
    end;
  { done with the parser; what is left is the tokenizer's error }
  finally
    NoteSeen;
    Parser.Free;
  end;
  { the parser read up to the tokenizer's error }
  if ((Flags and PyCF_ALLOW_INCOMPLETE_INPUT) <> 0) and LexAtEnd and
    (Seen >= N) then
  begin
    LexErr.Free;
    Parser := TParser.Create(Toks, Lines);
    Parser.FTypeComments := TypeComments;
    Parser.FFeatureVersion := FeatureVersion;
    Parser.FTypeIgnoreLines := IgnLines;
    Parser.FTypeIgnoreTags := IgnTags;
    try
      Parser.FExecInput := Mode = 'exec';
      Parser.FSrcEndsNl := (Source <> '') and
        (Source[Length(Source)] in [#10, #13]);
      raise Parser.ErrLast(Toks[N], 'incomplete input');
    finally
      Parser.Free;
    end;
  end;
  { no better error was found }
  LexError := not IsDoneCodeError(LexErr) and not LexInFString;
  { syntaxerror() of the tokenizer shows the line without its end }
  if not IsDoneCodeError(LexErr) and (LexErr.SourceText <> '') and
    (LexErr.SourceText[Length(LexErr.SourceText)] = #10) then
    LexErr.SourceText := Copy(LexErr.SourceText, 1,
      Length(LexErr.SourceText) - 1);
  raise LexErr;
end;

function AstParse(const Source: string; const Mode: string; Flags: Integer;
  const Filename: string; TypeComments: Boolean;
  FeatureVersion: Integer): TJsonValue;
var
  Found: TParseWarnings;
  Lines: TStringArray;
  Line, Col: Integer;
  LexError: Boolean;
begin
  Found := TParseWarnings.Create;
  try
    try
      Result := ParseSource(Source, Mode, Flags, Found, Lines, Line, Col,
        LexError, TypeComments, FeatureVersion);
    except
      on PE: ESyntaxError do
      begin
        { those that the parser met before the error come first, and one of
          them may be an error itself }
        PE.Filename := Filename;
        Found.Emit(Filename, Lines, Line, Col,
          not (PE is EIndentationError), LexError);
        raise;
      end;
    end;
    Found.Emit(Filename, Lines, MaxInt, MaxInt, False, False);
  finally
    Found.Free;
  end;
end;

{ ast.parse with feature_version as a (major, minor) tuple }
function AstParse(const Source: string; const Mode: string; Flags: Integer;
  const Filename: string; TypeComments: Boolean;
  FeatureVersionMajor: Integer; FeatureVersionMinor: Integer): TJsonValue;
begin
  if FeatureVersionMajor <> 3 then
    raise EValueError.Create(Format(
      'Unsupported major version: %d', [FeatureVersionMajor]));
  Result := AstParse(Source, Mode, Flags, Filename, TypeComments,
    FeatureVersionMinor);
end;


{ ---- the rest of Lib/ast.py (CPython 3.12) ---- }

{ attribute names that live under the parser's position keys }
function AttrStoreKey(const TypeName, Name: string): string;
var
  Attrs: TStringArray;
  I: Integer;
  InAttrs: Boolean;
begin
  { only the four position attributes are stored under other names, and only
    for node types that have them }
  Result := Name;
  Attrs := NodeAttrs(TypeName);
  InAttrs := False;
  for I := 0 to High(Attrs) do
    if Attrs[I] = Name then
      InAttrs := True;
  if not InAttrs then
    Exit;
  if Name = 'lineno' then
    Result := '_lineno'
  else if Name = 'col_offset' then
    Result := '_col'
  else if Name = 'end_lineno' then
    Result := '_endlineno'
  else if Name = 'end_col_offset' then
    Result := '_endcol';
end;

function KeyIndex(const Node: TJsonValue; const Key: string): Integer;
var
  I: Integer;
begin
  { -1 when the node has no such key }
  Result := -1;
  if Node.Kind <> jkObject then
    Exit;
  for I := 0 to High(Node.Keys) do
    if Node.Keys[I] = Key then
      Exit(I);
end;

function InList(const L: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(L) do
    if L[I] = S then
      Exit(True);
  Result := False;
end;

{ the class-level None defaults of 3.12: optional ('?') fields and the
  end_lineno / end_col_offset attributes }
function HasNoneDefault(const TypeName, Name: string): Boolean;
begin
  Result := IsOptionalField(TypeName, Name) or
    (((Name = 'end_lineno') or (Name = 'end_col_offset')) and
    InList(NodeAttrs(TypeName), Name));
end;

function AstIsNode(const V: TJsonValue): Boolean;
begin
  Result := IsAstNode(V);
end;

function AstNodeType(const V: TJsonValue): string;
begin
  Result := NodeTypeOf(V);
end;

function AstFields(const TypeName: string): TStringArray;
begin
  Result := NodeFields(TypeName);
end;

function AstAttributes(const TypeName: string): TStringArray;
begin
  Result := NodeAttrs(TypeName);
end;

function AstHasField(const Node: TJsonValue; const Name: string): Boolean;
var
  T: string;
begin
  { a field that may be None always counts as present, as in Python }
  T := NodeTypeOf(Node);
  Result := (KeyIndex(Node, AttrStoreKey(T, Name)) >= 0) or
    HasNoneDefault(T, Name);
end;

{ the deprecated-class helpers, defined with AstNew below }
procedure WarnDeprecatedAttribute(const Name: string;
  const Filename: string; Lineno: Integer;
  const ModuleName: string); forward;

function AstGetField(const Node: TJsonValue;
  const Name: string; const Filename: string;
  Lineno: Integer; const ModuleName: string): TJsonValue;
var
  T: string;
  K: Integer;
begin
  T := NodeTypeOf(Node);
  { the deprecated n and s attributes of a Constant alias its value,
    with a DeprecationWarning (Lib/ast.py _n_getter and _s_getter) }
  if (T = 'Constant') and ((Name = 'n') or (Name = 's')) then
  begin
    WarnDeprecatedAttribute(Name, Filename, Lineno, ModuleName);
    Exit(AstGetField(Node, 'value'));
  end;
  K := KeyIndex(Node, AttrStoreKey(T, Name));
  { the stored value, then the None default, then an error }
  if K >= 0 then
    Exit(Node.Values[K]);
  if HasNoneDefault(T, Name) then
    Exit(JsonNull);
  raise EAttributeError.CreateFmt('''%s'' object has no attribute ''%s''',
    [T, Name]);
end;

procedure AstSetField(var Node: TJsonValue; const Name: string;
  const Value: TJsonValue);
var
  K: Integer;
  Key: string;
begin
  { replace the value, or add the field at the end }
  Key := AttrStoreKey(NodeTypeOf(Node), Name);
  K := KeyIndex(Node, Key);
  if K >= 0 then
  begin
    { a fresh Values array, so other copies of the node keep theirs }
    Node.Values := Copy(Node.Values, 0, Length(Node.Values));
    Node.Values[K] := Value;
    Exit;
  end;
  Node.Keys := Copy(Node.Keys, 0, Length(Node.Keys));
  Node.Values := Copy(Node.Values, 0, Length(Node.Values));
  SetLength(Node.Keys, Length(Node.Keys) + 1);
  SetLength(Node.Values, Length(Node.Values) + 1);
  Node.Keys[High(Node.Keys)] := Key;
  Node.Values[High(Node.Values)] := Value;
end;

procedure AstDelField(var Node: TJsonValue; const Name: string);
var
  K, I: Integer;
  NK: TStringArray;
  NV: TJsonValueArray;
begin
  K := KeyIndex(Node, AttrStoreKey(NodeTypeOf(Node), Name));
  if K < 0 then
    raise EAttributeError.CreateFmt(
      '''%s'' object has no attribute ''%s''', [NodeTypeOf(Node), Name]);
  NK := nil;
  NV := nil;
  { copy everything but the one field into new arrays }
  for I := 0 to High(Node.Keys) do
    if I <> K then
    begin
      SetLength(NK, Length(NK) + 1);
      SetLength(NV, Length(NV) + 1);
      NK[High(NK)] := Node.Keys[I];
      NV[High(NV)] := Node.Values[I];
    end;
  Node.Keys := NK;
  Node.Values := NV;
end;

{ ---- the deprecated node classes of Lib/ast.py ---- }

{ the deprecated class names and the Python types they match;
  _const_node_type_names of Lib/ast.py }
function AstIsDeprecatedClass(const TypeName: string): Boolean;
begin
  Result := (TypeName = 'Num') or (TypeName = 'Str') or
    (TypeName = 'Bytes') or (TypeName = 'NameConstant') or
    (TypeName = 'Ellipsis');
end;

{ warnings._deprecated: the message of the deprecated classes and of
  the n and s attributes. stacklevel=3 attributes the warning to the
  line that called the ast function, so the call site comes in as
  parameters, as the Warnings unit documents }
procedure WarnDeprecatedClass(const TypeName: string;
  const Filename: string; Lineno: Integer;
  const ModuleName: string);
begin
  Warnings.WarnExplicit(
    Format('%s is deprecated and will be removed in Python 3.14; ' +
      'use ast.Constant instead', ['ast.' + TypeName]),
    Warnings.EDeprecationWarning, Filename, Lineno, ModuleName);
end;

procedure WarnDeprecatedAttribute(const Name: string;
  const Filename: string; Lineno: Integer;
  const ModuleName: string);
begin
  Warnings.WarnExplicit(
    Format('Attribute %s is deprecated and will be removed in ' +
      'Python 3.14; use value instead', [Name]),
    Warnings.EDeprecationWarning, Filename, Lineno, ModuleName);
end;

{ the Python type of a Constant's value, for the isinstance checks of
  the deprecated classes: _const_types and _const_types_not }
function DeprecatedClassMatches(const TypeName: string;
  const Node: TJsonValue): Boolean;
var
  V: TJsonValue;
  CK: string;
begin
  Result := False;
  if AstNodeType(Node) <> 'Constant' then
    Exit;
  V := AstGetField(Node, 'value');
  CK := CKindOfNode(Node);
  { _const_types and _const_types_not of Lib/ast.py, on the Python type
    of the value: '_ckind' marks the values the JSON model keeps as
    something else (bytes, complex numbers and big integers as text,
    the ellipsis as null), and a u-prefixed str is a str }
  if TypeName = 'Num' then
    { int, float, complex, but not bool }
    Result := ((V.Kind = jkNumber) or (CK = 'complex') or
      (CK = 'bigint')) and (V.Kind <> jkBool)
  else if TypeName = 'Str' then
    Result := (V.Kind = jkString) and (CK <> 'bytes') and
      (CK <> 'complex') and (CK <> 'bigint')
  else if TypeName = 'Bytes' then
    Result := CK = 'bytes'
  else if TypeName = 'NameConstant' then
    { None and bool; the ellipsis is kept as null but is neither }
    Result := ((V.Kind = jkBool) or (V.Kind = jkNull)) and
      (CK <> 'ellipsis')
  else if TypeName = 'Ellipsis' then
    Result := CK = 'ellipsis';
end;

function AstIsDeprecatedInstance(const Node: TJsonValue;
  const TypeName: string; const Filename: string;
  Lineno: Integer; const ModuleName: string): Boolean;
begin
  if AstIsDeprecatedClass(TypeName) then
    WarnDeprecatedClass(TypeName, Filename, Lineno, ModuleName);
  Result := DeprecatedClassMatches(TypeName, Node);
end;

function AstNew(const TypeName: string;
  const Positional: array of TJsonValue;
  const Filename: string; Lineno: Integer;
  const ModuleName: string): TJsonValue;
begin
  Result := AstNew(TypeName, Positional, [], [], Filename, Lineno,
    ModuleName);
end;

function AstNew(const TypeName: string;
  const Positional: array of TJsonValue;
  const Names: array of string;
  const Values: array of TJsonValue;
  const Filename: string; Lineno: Integer;
  const ModuleName: string): TJsonValue;
var
  Fields: TStringArray;
  I: Integer;
  RealName: string;
begin
  { the deprecated classes Num, Str, Bytes, NameConstant and Ellipsis
    make a Constant, with a DeprecationWarning (Lib/ast.py _new) }
  RealName := TypeName;
  if AstIsDeprecatedClass(TypeName) then
  begin
    WarnDeprecatedClass(TypeName, Filename, Lineno, ModuleName);
    RealName := 'Constant';
  end;
  { Python/Python-ast.c ast_type_init: positional arguments fill
    _fields in order, keywords set any attribute }
  Fields := NodeFields(RealName);
  if Length(Positional) > Length(Fields) then
    raise ETypeError.CreateFmt(
      '%s constructor takes at most %d positional argument%s',
      [TypeName, Length(Fields), Copy('s', 1, Ord(Length(Fields) <> 1))]);
  Result := JsonObject(['_node'], [JsonString(RealName)]);
  { fields first by position, then by name }
  for I := 0 to High(Positional) do
    AstSetField(Result, Fields[I], Positional[I]);
  for I := 0 to High(Names) do
    AstSetField(Result, Names[I], Values[I]);
end;

function AstConstant(const Value: TJsonValue;
  const CKind: string): TJsonValue;
begin
  Result := AstNew('Constant', [Value]);
  { "u" is Python's own kind field; other kinds are this unit's note on how
    the value is stored }
  if CKind = 'u' then
    AstSetField(Result, 'kind', JsonString('u'))
  else if CKind <> '' then
    AstSetField(Result, '_ckind', JsonString(CKind));
end;

procedure AstIterFields(const Node: TJsonValue; out Names: TStringArray;
  out Values: TAstNodeArray);
var
  Fields: TStringArray;
  I, K: Integer;
  T: string;
begin
  { iter_fields: getattr over _fields, skipping AttributeError }
  Names := nil;
  Values := nil;
  T := NodeTypeOf(Node);
  Fields := NodeFields(T);
  for I := 0 to High(Fields) do
  begin
    K := KeyIndex(Node, Fields[I]);
    { a field that is missing and not optional is skipped, as in Python }
    if (K < 0) and (not IsOptionalField(T, Fields[I])) then
      Continue;
    SetLength(Names, Length(Names) + 1);
    SetLength(Values, Length(Values) + 1);
    Names[High(Names)] := Fields[I];
    if K >= 0 then
      Values[High(Values)] := Node.Values[K]
    else
      Values[High(Values)] := JsonNull;
  end;
end;

function AstIterChildNodes(const Node: TJsonValue): TAstNodeArray;
var
  Names: TStringArray;
  Vals: TAstNodeArray;
  I, J: Integer;
begin
  Result := nil;
  AstIterFields(Node, Names, Vals);
  { a field holds one node, a list of nodes, or something else }
  for I := 0 to High(Vals) do
    if IsAstNode(Vals[I]) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Vals[I];
    end
    else if Vals[I].Kind = jkArray then
      for J := 0 to High(Vals[I].Items) do
        if IsAstNode(Vals[I].Items[J]) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Vals[I].Items[J];
        end;
end;

function AstWalk(const Node: TJsonValue): TAstNodeArray;
var
  Todo, Kids: TAstNodeArray;
  Head, I: Integer;
begin
  { breadth first, as the deque in walk() }
  Result := nil;
  Todo := nil;
  SetLength(Todo, 1);
  Todo[0] := Node;
  Head := 0;
  { Todo grows while Head moves on, so it is a queue and no item is moved }
  while Head < Length(Todo) do
  begin
    Kids := AstIterChildNodes(Todo[Head]);
    for I := 0 to High(Kids) do
    begin
      SetLength(Todo, Length(Todo) + 1);
      Todo[High(Todo)] := Kids[I];
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Todo[Head];
    Inc(Head);
  end;
end;

function AstCopyLocation(var NewNode: TJsonValue;
  { the four position attributes }
  const OldNode: TJsonValue): TJsonValue;
const
  AttrNames: array[0..3] of string = ('lineno', 'col_offset',
    'end_lineno', 'end_col_offset');
var
  I, K: Integer;
  OldAttrs, NewAttrs: TStringArray;
  V: TJsonValue;
  Has: Boolean;
begin
  OldAttrs := NodeAttrs(NodeTypeOf(OldNode));
  NewAttrs := NodeAttrs(NodeTypeOf(NewNode));
  for I := 0 to High(AttrNames) do
    { both node types must have the attribute }
    if InList(OldAttrs, AttrNames[I]) and InList(NewAttrs, AttrNames[I]) then
    begin
      K := KeyIndex(OldNode, AttrStoreKey(NodeTypeOf(OldNode),
        AttrNames[I]));
      Has := (K >= 0) or HasNoneDefault(NodeTypeOf(OldNode), AttrNames[I]);
      if K >= 0 then
        V := OldNode.Values[K]
      else
        V := JsonNull;
      { None is copied only for the two end attributes, which allow it }
      if (V.Kind <> jkNull) or
        (Has and (Copy(AttrNames[I], 1, 4) = 'end_')) then
        AstSetField(NewNode, AttrNames[I], V);
    end;
  Result := NewNode;
end;

{ the in-place helpers recurse through Node.Values so the change lands
  in the tree that was passed }
procedure FixLocations(var Node: TJsonValue;
  Lineno, ColOffset, EndLineno, EndColOffset: Integer);
var
  T: string;
  Attrs, Fields: TStringArray;
  K, I, J: Integer;
begin
  { a missing position is taken from the parent; one that is there is passed
    down to the children }
  T := NodeTypeOf(Node);
  Attrs := NodeAttrs(T);
  if InList(Attrs, 'lineno') then
  begin
    K := KeyIndex(Node, '_lineno');
    if K < 0 then
      AstSetField(Node, 'lineno', JsonInt(Lineno))
    else
      Lineno := Node.Values[K].IntValue;
  end;
  if InList(Attrs, 'end_lineno') then
  begin
    K := KeyIndex(Node, '_endlineno');
    { the end positions may also be there as None }
    if (K < 0) or (Node.Values[K].Kind = jkNull) then
      AstSetField(Node, 'end_lineno', JsonInt(EndLineno))
    else
      EndLineno := Node.Values[K].IntValue;
  end;
  if InList(Attrs, 'col_offset') then
  begin
    K := KeyIndex(Node, '_col');
    if K < 0 then
      AstSetField(Node, 'col_offset', JsonInt(ColOffset))
    else
      ColOffset := Node.Values[K].IntValue;
  end;
  if InList(Attrs, 'end_col_offset') then
  begin
    K := KeyIndex(Node, '_endcol');
    if (K < 0) or (Node.Values[K].Kind = jkNull) then
      AstSetField(Node, 'end_col_offset', JsonInt(EndColOffset))
    else
      EndColOffset := Node.Values[K].IntValue;
  end;
  Fields := NodeFields(T);
  for I := 0 to High(Fields) do
  begin
    K := KeyIndex(Node, Fields[I]);
    if K < 0 then
      Continue;
    if IsAstNode(Node.Values[K]) then
      FixLocations(Node.Values[K], Lineno, ColOffset, EndLineno,
        EndColOffset)
    else if Node.Values[K].Kind = jkArray then
      for J := 0 to High(Node.Values[K].Items) do
        if IsAstNode(Node.Values[K].Items[J]) then
          FixLocations(Node.Values[K].Items[J], Lineno, ColOffset,
            EndLineno, EndColOffset);
  end;
end;

{ give the node and every child list fresh arrays, so the in-place
  helpers change only the tree they were handed }
procedure Unshare(var Node: TJsonValue);
var
  I: Integer;
begin
  if Node.Kind = jkObject then
  begin
    Node.Keys := Copy(Node.Keys, 0, Length(Node.Keys));
    Node.Values := Copy(Node.Values, 0, Length(Node.Values));
    for I := 0 to High(Node.Values) do
      Unshare(Node.Values[I]);
  end
  else if Node.Kind = jkArray then
  begin
    Node.Items := Copy(Node.Items, 0, Length(Node.Items));
    for I := 0 to High(Node.Items) do
      Unshare(Node.Items[I]);
  end;
end;

function AstFixMissingLocations(var Node: TJsonValue): TJsonValue;
begin
  { own copies first, because the helper changes the arrays in place }
  Unshare(Node);
  FixLocations(Node, 1, 0, 1, 0);
  Result := Node;
end;

procedure IncLineno(var Node: TJsonValue; N: Integer);
var
  T: string;
  Attrs, Fields: TStringArray;
  K, I, J: Integer;
begin
  T := NodeTypeOf(Node);
  { every line number grows by N; a missing one counts as 0 }
  if T = 'TypeIgnore' then
  begin
    { lineno is a field of TypeIgnore }
    K := KeyIndex(Node, 'lineno');
    if K >= 0 then
      Node.Values[K] := JsonInt(Node.Values[K].IntValue + N)
    else
      AstSetField(Node, 'lineno', JsonInt(N));
  end
  else
  begin
    Attrs := NodeAttrs(T);
    if InList(Attrs, 'lineno') then
    begin
      K := KeyIndex(Node, '_lineno');
      if K >= 0 then
        Node.Values[K] := JsonInt(Node.Values[K].IntValue + N)
      else
        AstSetField(Node, 'lineno', JsonInt(N));
    end;
    if InList(Attrs, 'end_lineno') then
    begin
      K := KeyIndex(Node, '_endlineno');
      if K < 0 then
        AstSetField(Node, 'end_lineno', JsonInt(N))
      else if Node.Values[K].Kind <> jkNull then
        Node.Values[K] := JsonInt(Node.Values[K].IntValue + N);
    end;
  end;
  Fields := NodeFields(T);
  for I := 0 to High(Fields) do
  begin
    K := KeyIndex(Node, Fields[I]);
    if K < 0 then
      Continue;
    if IsAstNode(Node.Values[K]) then
      IncLineno(Node.Values[K], N)
    else if Node.Values[K].Kind = jkArray then
      for J := 0 to High(Node.Values[K].Items) do
        if IsAstNode(Node.Values[K].Items[J]) then
          IncLineno(Node.Values[K].Items[J], N);
  end;
end;

function AstIncrementLineno(var Node: TJsonValue; N: Integer): TJsonValue;
begin
  Unshare(Node);
  IncLineno(Node, N);
  Result := Node;
end;

{ ---- code points ---- }

{ one code point of a UTF-8 string (encoded surrogates accepted, as the
  parser stores them; an invalid byte stands for itself) }
function CpAt(const S: string; I: Integer; out Cp, L: Integer): Boolean;
var
  B: Integer;
begin
  { B decides the length: one byte below $80, else 2, 3 or 4 }
  B := Byte(S[I]);
  Cp := B;
  L := 1;
  Result := True;
  if B < $80 then
    Exit;
  if (B >= $C2) and (B <= $DF) and (I + 1 <= Length(S)) and
    ((Byte(S[I + 1]) and $C0) = $80) then
  begin
    Cp := ((B and $1F) shl 6) or (Byte(S[I + 1]) and $3F);
    L := 2;
    Exit;
  end;
  if (B >= $E0) and (B <= $EF) and (I + 2 <= Length(S)) and
    ((Byte(S[I + 1]) and $C0) = $80) and
    ((Byte(S[I + 2]) and $C0) = $80) then
  begin
    Cp := ((B and $0F) shl 12) or ((Byte(S[I + 1]) and $3F) shl 6) or
      (Byte(S[I + 2]) and $3F);
    { a shorter form exists for these values, so the bytes are not valid }
    if Cp >= $800 then
    begin
      L := 3;
      Exit;
    end;
    Cp := B;
  end;
  if (B >= $F0) and (B <= $F4) and (I + 3 <= Length(S)) and
    ((Byte(S[I + 1]) and $C0) = $80) and
    ((Byte(S[I + 2]) and $C0) = $80) and
    ((Byte(S[I + 3]) and $C0) = $80) then
  begin
    Cp := ((B and $07) shl 18) or ((Byte(S[I + 1]) and $3F) shl 12) or
      ((Byte(S[I + 2]) and $3F) shl 6) or (Byte(S[I + 3]) and $3F);
    { only values above $FFFF and inside Unicode are valid with four bytes }
    if (Cp >= $10000) and (Cp <= $10FFFF) then
    begin
      L := 4;
      Exit;
    end;
    Cp := B;
  end;
  { not valid UTF-8: one byte that stands for itself }
  Result := False;
end;

{ Py_UNICODE_ISSPACE }
function IsPySpace(Cp: Integer): Boolean;
begin
  case Cp of
    9..13, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029,
    $202F, $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

function CpLen(const S: string): Integer;
var
  I, Cp, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    CpAt(S, I, Cp, L);
    Inc(I, L);
    Inc(Result);
  end;
end;

{ str.lstrip() }
function PyLStrip(const S: string): string;
var
  { skip white space by code points, because some of it takes several bytes }
  I, Cp, L: Integer;
begin
  I := 1;
  while I <= Length(S) do
  begin
    CpAt(S, I, Cp, L);
    if not IsPySpace(Cp) then
      Break;
    Inc(I, L);
  end;
  Result := Copy(S, I, Length(S));
end;

{ s[n:] counted in code points }
function CpSliceFrom(const S: string; N: Integer): string;
var
  I, Cp, L: Integer;
begin
  I := 1;
  while (N > 0) and (I <= Length(S)) do
  begin
    CpAt(S, I, Cp, L);
    Inc(I, L);
    Dec(N);
  end;
  Result := Copy(S, I, Length(S));
end;

{ str.expandtabs(8) }
function PyExpandTabs(const S: string): string;
var
  I, Cp, L, Col, K: Integer;
begin
  Result := '';
  Col := 0;
  I := 1;
  while I <= Length(S) do
  begin
    CpAt(S, I, Cp, L);
    if Cp = 9 then
    { fill up to the next multiple of 8 }
    begin
      K := 8 - (Col mod 8);
      Result := Result + StringOfChar(' ', K);
      Inc(Col, K);
    end
    else
    begin
      Result := Result + Copy(S, I, L);
      if (Cp = 10) or (Cp = 13) then
        Col := 0
      else
        Inc(Col);
    end;
    Inc(I, L);
  end;
end;

function SplitOnLF(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  { a newline at the end gives an empty last line, as split does }
  for I := 1 to Length(S) do
    if S[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S));
end;

function InspectCleandoc(const Doc: string): string;
var
  Lines: TStringArray;
  Margin, I, Content, Indent, First, Last: Integer;
begin
  { Lib/inspect.py cleandoc }
  Lines := SplitOnLF(PyExpandTabs(Doc));
  Margin := High(Integer);
  { the smallest indentation of all lines but the first, not counting empty
    ones }
  for I := 1 to High(Lines) do
  begin
    Content := CpLen(PyLStrip(Lines[I]));
    if Content > 0 then
    begin
      Indent := CpLen(Lines[I]) - Content;
      if Indent < Margin then
        Margin := Indent;
    end;
  end;
  { the first line stands behind the quotes, so its indentation says nothing }
  if Length(Lines) > 0 then
    Lines[0] := PyLStrip(Lines[0]);
  if Margin < High(Integer) then
    for I := 1 to High(Lines) do
      Lines[I] := CpSliceFrom(Lines[I], Margin);
  { drop the empty lines at both ends }
  Last := High(Lines);
  while (Last >= 0) and (Lines[Last] = '') do
    Dec(Last);
  First := 0;
  while (First <= Last) and (Lines[First] = '') do
    Inc(First);
  Result := '';
  for I := First to Last do
  begin
    if I > First then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
end;

function IsStrConstant(const V: TJsonValue): Boolean;
begin
  { bytes, complex numbers and big integers are stored as strings too, so the
    kind must be looked at }
  Result := (NodeTypeOf(V) = 'Constant') and
    (AstGetField(V, 'value').Kind = jkString) and
    (CKindOfNode(V) <> 'bytes') and (CKindOfNode(V) <> 'complex') and
    (CKindOfNode(V) <> 'bigint');
end;

function AstGetDocstring(const Node: TJsonValue; Clean: Boolean;
  out Found: Boolean): string;
var
  T: string;
  Body, First, Value: TJsonValue;
begin
  { only these four node types have a docstring }
  T := NodeTypeOf(Node);
  if (T <> 'AsyncFunctionDef') and (T <> 'FunctionDef') and
    (T <> 'ClassDef') and (T <> 'Module') then
  begin
    if T = '' then
      T := KindClassName(Node);
    raise ETypeError.CreateFmt('''%s'' can''t have docstrings', [T]);
  end;
  Found := False;
  Result := '';
  Body := AstGetField(Node, 'body');
  if (Body.Kind <> jkArray) or (Length(Body.Items) = 0) then
    Exit;
  { it must be a string that stands alone as the first statement }
  First := Body.Items[0];
  if NodeTypeOf(First) <> 'Expr' then
    Exit;
  Value := AstGetField(First, 'value');
  if not IsStrConstant(Value) then
    Exit;
  Found := True;
  Result := AstGetField(Value, 'value').StringValue;
  if Clean then
    Result := InspectCleandoc(Result);
end;

{ _splitlines_no_ff: lines kept with their \r\n, \n or \r ending,
  plus the empty match at the end that finditer yields }
function SplitLinesNoFF(const Source: string; MaxLines: Integer): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(Source) do
  begin
    if (Source[I] = #13) or (Source[I] = #10) then
    begin
      { a carriage return and a newline together are one line end }
      if (Source[I] = #13) and (I < Length(Source)) and
        (Source[I + 1] = #10) then
        Inc(I);
      { enough lines for the caller }
      if (MaxLines >= 0) and (Length(Result) >= MaxLines) then
        Exit;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(Source, Start, I - Start + 1);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if (MaxLines >= 0) and (Length(Result) >= MaxLines) then
    Exit;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(Source, Start, Length(Source));
  if Start <= Length(Source) then
  begin
    if (MaxLines >= 0) and (Length(Result) >= MaxLines) then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := '';
  end;
end;

function PadWhitespace(const S: string): string;
var
  I, Cp, L: Integer;
{ tabs and form feeds stay, all else becomes a space, so the columns still
  line up }
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    CpAt(S, I, Cp, L);
    if (Cp = 12) or (Cp = 9) then
      Result := Result + Chr(Cp)
    else
      Result := Result + ' ';
    Inc(I, L);
  end;
end;

function AstGetSourceSegment(const Source: string;
  const Node: TJsonValue; Padded: Boolean;
  out Found: Boolean): string;
var
  T: string;
  Lineno, EndLineno, ColOffset, EndColOffset, I: Integer;
  Lines: TStringArray;
  First, Last, Padding: string;

  function IntAttr(const Name: string; out V: Integer): Boolean;
  var
    K: Integer;
  begin
    K := KeyIndex(Node, AttrStoreKey(T, Name));
    { False when the position is missing or None }
    Result := (K >= 0) and (Node.Values[K].Kind = jkNumber);
    if Result then
      V := Node.Values[K].IntValue
    else
      V := 0;
  end;

  function LineAt(Idx: Integer): string;
  begin
    { a negative index counts from the end, as in Python }
    if Idx < 0 then
      Idx := Idx + Length(Lines);
    if (Idx < 0) or (Idx > High(Lines)) then
      raise EPyIndexError.Create('list index out of range');
    Result := Lines[Idx];
  end;

begin
  Found := False;
  Result := '';
  T := NodeTypeOf(Node);
  { without a full position there is no text to give }
  if (not IntAttr('end_lineno', EndLineno)) or
    (not IntAttr('end_col_offset', EndColOffset)) then
    Exit;
  if (not IntAttr('lineno', Lineno)) or
    (not IntAttr('col_offset', ColOffset)) then
    Exit;
  { from 1-based lines to indexes }
  Dec(Lineno);
  Dec(EndLineno);
  Lines := SplitLinesNoFF(Source, EndLineno + 1);
  Found := True;
  { on one line: cut out the columns; they count bytes }
  if EndLineno = Lineno then
  begin
    Result := Copy(LineAt(Lineno), ColOffset + 1,
      EndColOffset - ColOffset);
    Exit;
  end;
  { padding keeps the first line at its old column }
  if Padded then
    Padding := PadWhitespace(Copy(LineAt(Lineno), 1, ColOffset))
  else
    Padding := '';
  First := Padding + Copy(LineAt(Lineno), ColOffset + 1,
    Length(LineAt(Lineno)));
  Last := Copy(LineAt(EndLineno), 1, EndColOffset);
  Result := First;
  { the lines between are taken whole }
  for I := Lineno + 1 to EndLineno - 1 do
    Result := Result + LineAt(I);
  Result := Result + Last;
end;

{ ---- literal_eval ---- }

function LitTag(const V: TJsonValue): string;
begin
  { a value that JSON has no kind for is an object with a "_lit" key: int,
    bytes, complex, set, dict or ellipsis }
  Result := '';
  if V.Kind = jkObject then
    Result := JsonGet(V, '_lit').StringValue;
end;

function LitObj(const Tag: string; const Keys: array of string;
  const Vals: array of TJsonValue): TJsonValue;
var
  Ks: TStringArray;
  Vs: TJsonValueArray;
  I: Integer;
begin
  { an object with the tag first and then the given keys }
  Ks := nil;
  Vs := nil;
  SetLength(Ks, Length(Keys) + 1);
  SetLength(Vs, Length(Keys) + 1);
  Ks[0] := '_lit';
  Vs[0] := JsonString(Tag);
  for I := 0 to High(Keys) do
  begin
    Ks[I + 1] := Keys[I];
    Vs[I + 1] := Vals[I];
  end;
  Result := JsonObject(Ks, Vs);
end;

{ Python type name of a literal value }
function LitTypeName(const V: TJsonValue): string;
var
  T: string;
begin
  T := LitTag(V);
  if T = 'int' then
    Exit('int');
  if T <> '' then
  begin
    if T = 'ellipsis' then
      Exit('ellipsis');
    Exit(T);
  end;
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray:
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
  else
    Result := 'dict';
  end;
end;

{ the int value of an int (or bool) literal as decimal text }
function LitIntText(const V: TJsonValue): string;
begin
  { True and False count as 1 and 0 }
  if V.Kind = jkBool then
    Result := IntToStr(Ord(V.BoolValue))
  else if LitTag(V) = 'int' then
    Result := JsonGet(V, 'v').StringValue
  else
    Result := IntToStr(V.IntValue);
end;

{ an int from decimal text: JsonInt when it fits Int64 }
function LitIntFromText(const S: string): TJsonValue;
var
  V: Int64;
begin
  if TryStrToInt64(S, V) then
    Result := JsonInt(V)
  else
    Result := LitObj('int', ['v'], [JsonString(S)]);
end;

{ exact decimal text of an integral double (int(f)) }
function IntegralDoubleText(F: Double): string;
var
  M: Float;
  E, I, Carry, D: Integer;
  Neg: Boolean;
  Mant: Int64;
  Digits: string;
begin
  { below 9e15 the integer part fits an Int64 exactly; above it the digits are
    worked out by hand }
  Neg := F < 0;
  if Neg then
    F := -F;
  if F < 9.0e15 then
  begin
    Result := IntToStr(Trunc(F));
    if Neg and (Result <> '0') then
      Result := '-' + Result;
    Exit;
  end;
  { F = Mant * 2^E with Mant < 2^53 }
  Frexp(F, M, E);
  Mant := Trunc(M * 9007199254740992.0); { 2^53 }
  E := E - 53;
  Digits := IntToStr(Mant);
  { double the decimal digits E times }
  for I := 1 to E do
  begin
    Carry := 0;
    for D := Length(Digits) downto 1 do
    begin
      Carry := (Ord(Digits[D]) - 48) * 2 + Carry;
      Digits[D] := Chr(48 + Carry mod 10);
      Carry := Carry div 10;
    end;
    if Carry > 0 then
      Digits := Chr(48 + Carry) + Digits;
  end;
  Result := Digits;
  if Neg then
    Result := '-' + Result;
end;

function LitIsNumber(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkNumber) or (V.Kind = jkBool) or
    (LitTag(V) = 'int') or (LitTag(V) = 'complex');
end;

{ int(V) -> float for the complex arithmetic (PyLong_AsDouble) }
function LitToDouble(const V: TJsonValue): Double;
begin
  if V.Kind = jkBool then
    Exit(Ord(V.BoolValue));
  if LitTag(V) = 'int' then
  begin
    { too big for an Int64: read the digits as a float }
    Result := PythonFloatParse(JsonGet(V, 'v').StringValue);
    if IsInfinite(Result) then
      raise EOverflowError.Create('int too large to convert to float');
    Exit;
  end;
  if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

{ real numbers compared exactly, as int/float __eq__ do }
function RealEq(const A, B: TJsonValue): Boolean;
var
  AInt, BInt: Boolean;
  F: Double;
  IT: string;
begin
  AInt := (A.Kind = jkBool) or (LitTag(A) = 'int') or
    ((A.Kind = jkNumber) and A.IsInt);
  BInt := (B.Kind = jkBool) or (LitTag(B) = 'int') or
    ((B.Kind = jkNumber) and B.IsInt);
  { two integers: their decimal texts are equal when they are }
  if AInt and BInt then
    Exit(LitIntText(A) = LitIntText(B));
  if (not AInt) and (not BInt) then
    Exit(A.NumberValue = B.NumberValue);
  if AInt then
  begin
    F := B.NumberValue;
    IT := LitIntText(A);
  end
  else
  begin
    F := A.NumberValue;
    IT := LitIntText(B);
  end;
  { a number with a fraction, NaN or infinity never equals an integer }
  if IsNan(F) or IsInfinite(F) or (Frac(F) <> 0) then
    Exit(False);
  { compare the exact digits, because turning the integer into a float could
    round it }
  Result := IntegralDoubleText(F) = IT;
end;

function LitEq(const A, B: TJsonValue): Boolean;
var
  TA, TB: string;
  I: Integer;
begin
  TA := LitTag(A);
  TB := LitTag(B);
  { a complex number equals a real one when its imaginary part is 0 }
  if (TA = 'complex') or (TB = 'complex') then
  begin
    if (TA = 'complex') and (TB = 'complex') then
      Exit((JsonGet(A, 're').NumberValue = JsonGet(B, 're').NumberValue) and
        (JsonGet(A, 'im').NumberValue = JsonGet(B, 'im').NumberValue));
    if TA = 'complex' then
    begin
      if not LitIsNumber(B) then
        Exit(False);
      Exit((JsonGet(A, 'im').NumberValue = 0) and
        RealEq(JsonGet(A, 're'), B));
    end;
    if not LitIsNumber(A) then
      Exit(False);
    Exit((JsonGet(B, 'im').NumberValue = 0) and
      RealEq(A, JsonGet(B, 're')));
  end;
  { a number never equals something that is not a number }
  if LitIsNumber(A) and LitIsNumber(B) then
    Exit(RealEq(A, B));
  if LitIsNumber(A) or LitIsNumber(B) then
    Exit(False);
  { bytes and the ellipsis; sets and dicts are never compared here, because
    they cannot be keys }
  if (TA <> '') or (TB <> '') then
  begin
    if TA <> TB then
      Exit(False);
    if TA = 'bytes' then
      Exit(JsonGet(A, 'v').StringValue = JsonGet(B, 'v').StringValue);
    Exit(TA = 'ellipsis');
  end;
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    jkNull: Result := True;
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        { a tuple never equals a list }
        if IsPyTuple(A) <> IsPyTuple(B) then
          Exit(False);
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not LitEq(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
  else
    Result := False;
  end;
end;

{ hash() succeeds: raise the TypeError for lists, dicts and sets }
procedure LitCheckHashable(const V: TJsonValue);
var
  T: string;
  I: Integer;
begin
  T := LitTag(V);
  { only what Python can hash may be a key or a member of a set }
  if (T = 'set') or (T = 'dict') then
    raise ETypeError.CreateFmt('unhashable type: ''%s''', [T]);
  if V.Kind = jkArray then
  begin
    if not IsPyTuple(V) then
      raise ETypeError.Create('unhashable type: ''list''');
    { a tuple is only hashable when all its items are }
    for I := 0 to High(V.Items) do
      LitCheckHashable(V.Items[I]);
  end;
end;

function NodeRepr(const Node: TJsonValue): string;
begin
  if not IsAstNode(Node) then
  begin
    if Node.Kind = jkNull then
      Exit('None');
    Exit(AstLiteralRepr(Node));
  end;
  { Python prints the address of the object; the address of the values stands
    in for it }
  Result := Format('<ast.%s object at 0x%s>', [NodeTypeOf(Node),
    LowerCase(IntToHex(PtrUInt(Pointer(Node.Values)), 12))]);
end;

procedure RaiseMalformed(const Node: TJsonValue);
var
  Msg: string;
  K: Integer;
begin
  Msg := 'malformed node or string';
  { the line number is added when the node has one }
  K := KeyIndex(Node, AttrStoreKey(NodeTypeOf(Node), 'lineno'));
  if (K >= 0) and (Node.Values[K].Kind = jkNumber) and
    (Node.Values[K].IntValue <> 0) then
    Msg := Msg + ' on line ' + IntToStr(Node.Values[K].IntValue);
  raise EValueError.Create(Msg + ': ' + NodeRepr(Node));
end;

{ the value of a Constant node }
function ConstantValue(const Node: TJsonValue): TJsonValue;
var
  CK, S: string;
  V: TJsonValue;
  F: Double;
begin
  CK := CKindOfNode(Node);
  V := AstGetField(Node, 'value');
  { the kind says how to read the stored text }
  if CK = 'bytes' then
    Exit(LitObj('bytes', ['v'], [JsonString(V.StringValue)]));
  if CK = 'bigint' then
    Exit(LitIntFromText(V.StringValue));
  if CK = 'ellipsis' then
    Exit(LitObj('ellipsis', [], []));
  if CK = 'complex' then
  begin
    S := V.StringValue;
    S := Copy(S, 1, Length(S) - 1); { drop the 'j' }
    if S = 'inf' then
      F := Math.Infinity
    else
      F := Json.PythonFloatParse(S);
    Exit(LitObj('complex', ['re', 'im'], [Json.JsonNumber(0.0),
      Json.JsonNumber(F)]));
  end;
  Result := V;
end;

function AstConstantValue(const Node: TJsonValue): TJsonValue;
begin
  Result := ConstantValue(Node);
end;

function ConvertNum(const Node: TJsonValue): TJsonValue;
var
  V: TJsonValue;
begin
  { only a number literal is allowed; a bool is not one }
  if NodeTypeOf(Node) <> 'Constant' then
    RaiseMalformed(Node);
  V := ConstantValue(Node);
  if not ((V.Kind = jkNumber) or (LitTag(V) = 'int') or
    (LitTag(V) = 'complex')) then
    RaiseMalformed(Node);
  Result := V;
end;

function NegateNum(const V: TJsonValue): TJsonValue;
var
  S: string;
begin
  { both parts change sign }
  if LitTag(V) = 'complex' then
    Exit(LitObj('complex', ['re', 'im'],
      [JsonNumber(-JsonGet(V, 're').NumberValue),
      JsonNumber(-JsonGet(V, 'im').NumberValue)]));
  if (V.Kind = jkNumber) and (not V.IsInt) then
    Exit(JsonNumber(-V.NumberValue));
  S := LitIntText(V);
  { there is no negative integer zero }
  if S = '0' then
    Exit(JsonInt(0));
  { the sign is changed in the text, so the size does not matter }
  if S[1] = '-' then
    S := Copy(S, 2, Length(S))
  else
    S := '-' + S;
  Result := LitIntFromText(S);
end;

function ConvertSignedNum(const Node: TJsonValue): TJsonValue;
var
  Op: string;
  Operand: TJsonValue;
begin
  { a sign may stand in front of a number once }
  if NodeTypeOf(Node) = 'UnaryOp' then
  begin
    Op := NodeTypeOf(AstGetField(Node, 'op'));
    if (Op = 'UAdd') or (Op = 'USub') then
    begin
      Operand := ConvertNum(AstGetField(Node, 'operand'));
      if Op = 'UAdd' then
        Exit(Operand);
      Exit(NegateNum(Operand));
    end;
  end;
  Result := ConvertNum(Node);
end;

function Convert(const Node: TJsonValue): TJsonValue;
var
  T, Op: string;
  Elts, Keys, Vals: TJsonValue;
  Items, SetItems, DKeys, DVals: TJsonValueArray;
  I, J: Integer;
  Left, Right, K, V: TJsonValue;
  Found: Boolean;
  L, Re, Im: Double;
begin
  { the node types that literal_eval allows; anything else is malformed }
  T := NodeTypeOf(Node);
  if T = 'Constant' then
    Exit(ConstantValue(Node));
  if (T = 'Tuple') or (T = 'List') then
  begin
    Elts := AstGetField(Node, 'elts');
    Items := nil;
    for I := 0 to High(Elts.Items) do
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := Convert(Elts.Items[I]);
    end;
    if T = 'Tuple' then
      Exit(PyTuple(Items));
    Exit(JsonArray(Items));
  end;
  if T = 'Set' then
  begin
    Elts := AstGetField(Node, 'elts');
    SetItems := nil;
    for I := 0 to High(Elts.Items) do
    begin
      V := Convert(Elts.Items[I]);
      LitCheckHashable(V);
      Found := False;
      { a member that is already there is not added again }
      for J := 0 to High(SetItems) do
        if LitEq(SetItems[J], V) then
          Found := True;
      if not Found then
      begin
        SetLength(SetItems, Length(SetItems) + 1);
        SetItems[High(SetItems)] := V;
      end;
    end;
    Exit(LitObj('set', ['items'], [JsonArray(SetItems)]));
  end;
  { "set()" is allowed, because an empty set has no literal }
  if (T = 'Call') and (NodeTypeOf(AstGetField(Node, 'func')) = 'Name') and
    (AstGetField(AstGetField(Node, 'func'), 'id').StringValue = 'set') and
    (Length(AstGetField(Node, 'args').Items) = 0) and
    (Length(AstGetField(Node, 'keywords').Items) = 0) then
    Exit(LitObj('set', ['items'], [JsonArray(EmptyJsonArr)]));
  if T = 'Dict' then
  begin
    Keys := AstGetField(Node, 'keys');
    Vals := AstGetField(Node, 'values');
    { unequal lengths can only come from a tree made by hand }
    if Length(Keys.Items) <> Length(Vals.Items) then
      RaiseMalformed(Node);
    DKeys := nil;
    DVals := nil;
    for I := 0 to High(Keys.Items) do
    begin
      K := Convert(Keys.Items[I]);
      V := Convert(Vals.Items[I]);
      LitCheckHashable(K);
      Found := False;
      for J := 0 to High(DKeys) do
        { a repeated key keeps its place and takes the new value, as in a dict
          }
        if LitEq(DKeys[J], K) then
        begin
          DVals[J] := V;
          Found := True;
          Break;
        end;
      if not Found then
      begin
        SetLength(DKeys, Length(DKeys) + 1);
        SetLength(DVals, Length(DVals) + 1);
        DKeys[High(DKeys)] := K;
        DVals[High(DVals)] := V;
      end;
    end;
    Exit(LitObj('dict', ['keys', 'values'],
      [JsonArray(DKeys), JsonArray(DVals)]));
  end;
  { "1+2j" is a sum of a real and an imaginary number }
  if T = 'BinOp' then
  begin
    Op := NodeTypeOf(AstGetField(Node, 'op'));
    if (Op = 'Add') or (Op = 'Sub') then
    begin
      Left := ConvertSignedNum(AstGetField(Node, 'left'));
      Right := ConvertNum(AstGetField(Node, 'right'));
      if (LitTag(Left) <> 'complex') and (LitTag(Right) = 'complex') then
      begin
        L := LitToDouble(Left);
        if Op = 'Add' then
        begin
          Re := L + JsonGet(Right, 're').NumberValue;
          { adding to 0.0 turns -0.0 into 0.0, as Python's sum does }
          Im := 0.0 + JsonGet(Right, 'im').NumberValue;
        end
        else
        begin
          Re := L - JsonGet(Right, 're').NumberValue;
          Im := 0.0 - JsonGet(Right, 'im').NumberValue;
        end;
        Exit(LitObj('complex', ['re', 'im'],
          [JsonNumber(Re), JsonNumber(Im)]));
      end;
    end;
  end;
  if Node.Kind = jkNull then
    RaiseMalformed(Node);
  { a number with or without a sign, or an error }
  Result := ConvertSignedNum(Node);
end;

function LStripSpTab(const S: string): string;
var
  I: Integer;
begin
  { literal_eval drops spaces and tabs in front, which would be an indentation
    error }
  I := 1;
  while (I <= Length(S)) and ((S[I] = ' ') or (S[I] = #9)) do
    Inc(I);
  Result := Copy(S, I, Length(S));
end;

function AstLiteralEval(const Source: string): TJsonValue;
begin
  Result := AstLiteralEvalNode(AstParse(LStripSpTab(Source), 'eval'));
end;

function AstLiteralEvalNode(const Node: TJsonValue): TJsonValue;
begin
  { the tree may be a whole expression or a node inside it }
  if NodeTypeOf(Node) = 'Expression' then
    Result := Convert(AstGetField(Node, 'body'))
  else
    Result := Convert(Node);
end;

function AstLiteralRepr(const V: TJsonValue; SortSets: Boolean): string;
var
  T: string;
  Parts: TStringArray;
  I: Integer;
  Items, Ks, Vs: TJsonValue;

  function Join(const P: TStringArray): string;
  var
    J: Integer;
  begin
    Result := '';
    for J := 0 to High(P) do
    begin
      if J > 0 then
        Result := Result + ', ';
      Result := Result + P[J];
    end;
  end;

  procedure SortParts(var P: TStringArray);
  var
    A, B: Integer;
    Tmp: string;
  begin
    { insertion sort; the lists are short }
    for A := 1 to High(P) do
    begin
      Tmp := P[A];
      B := A - 1;
      while (B >= 0) and (P[B] > Tmp) do
      begin
        P[B + 1] := P[B];
        Dec(B);
      end;
      P[B + 1] := Tmp;
    end;
  end;

begin
  { the tagged values first }
  T := LitTag(V);
  if T = 'int' then
    Exit(JsonGet(V, 'v').StringValue);
  if T = 'bytes' then
    Exit(BytesReprAst(StrBytesAst(JsonGet(V, 'v').StringValue)));
  if T = 'ellipsis' then
    Exit('Ellipsis');
  if T = 'complex' then
    Exit(StringX.PythonComplexRepr(Json.JsonGet(V, 're').NumberValue,
      JsonGet(V, 'im').NumberValue));
  if T = 'set' then
  begin
    Items := JsonGet(V, 'items');
    { braces alone would be a dict }
    if Length(Items.Items) = 0 then
      Exit('set()');
    Parts := nil;
    SetLength(Parts, Length(Items.Items));
    for I := 0 to High(Items.Items) do
      Parts[I] := AstLiteralRepr(Items.Items[I], SortSets);
    { a set has no fixed order, so sorting gives a result that can be compared
      }
    if SortSets then
      SortParts(Parts);
    Exit('{' + Join(Parts) + '}');
  end;
  if T = 'dict' then
  begin
    Ks := JsonGet(V, 'keys');
    Vs := JsonGet(V, 'values');
    Parts := nil;
    SetLength(Parts, Length(Ks.Items));
    for I := 0 to High(Ks.Items) do
      Parts[I] := AstLiteralRepr(Ks.Items[I], SortSets) + ': ' +
        AstLiteralRepr(Vs.Items[I], SortSets);
    Exit('{' + Join(Parts) + '}');
  end;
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
    jkString: Result := PythonReprStr(V.StringValue);
    jkArray:
      begin
        Parts := nil;
        SetLength(Parts, Length(V.Items));
        for I := 0 to High(V.Items) do
          Parts[I] := AstLiteralRepr(V.Items[I], SortSets);
        if IsPyTuple(V) then
        begin
          { a tuple of one keeps its comma }
          if Length(Parts) = 1 then
            Result := '(' + Parts[0] + ',)'
          else
            Result := '(' + Join(Parts) + ')';
        end
        else
          Result := '[' + Join(Parts) + ']';
      end;
  else
    Result := '{}';
  end;
end;

{ ---- NodeVisitor / NodeTransformer ---- }

function TAstNodeVisitor.Visit(const Node: TJsonValue): TJsonValue;
var
  M: TMethod;
begin
  { visitor = getattr(self, 'visit_' + node.__class__.__name__,
    self.generic_visit) }
  { a published method called visit_Type handles that type; this finds it by
    name }
  M.Code := MethodAddress('visit_' + NodeTypeOf(Node));
  if M.Code = nil then
    Exit(GenericVisit(Node));
  M.Data := Self;
  Result := TAstVisitMethod(M)(Node);
end;

function TAstNodeVisitor.GenericVisit(const Node: TJsonValue): TJsonValue;
var
  Names: TStringArray;
  Vals: TAstNodeArray;
  I, J: Integer;
begin
  { visit every child, in a list or alone, in the order of the fields }
  AstIterFields(Node, Names, Vals);
  for I := 0 to High(Vals) do
    if Vals[I].Kind = jkArray then
    begin
      for J := 0 to High(Vals[I].Items) do
        if IsAstNode(Vals[I].Items[J]) then
          Visit(Vals[I].Items[J]);
    end
    else if IsAstNode(Vals[I]) then
      Visit(Vals[I]);
  Result := JsonNull;
end;

function TAstNodeVisitor.visit_Constant(const Node: TJsonValue): TJsonValue;
var
  V: TJsonValue;
  CK, TypeName: string;
  M: TMethod;
begin
  { the 3.12 forwarding to the deprecated visit_Num / visit_Str /
    visit_Bytes / visit_NameConstant / visit_Ellipsis methods, with the
    DeprecationWarning of Lib/ast.py visit_Constant }
  V := AstGetField(Node, 'value');
  CK := CKindOfNode(Node);
  TypeName := '';
  if CK = 'bytes' then
    TypeName := 'Bytes'
  else if CK = 'ellipsis' then
    TypeName := 'Ellipsis'
  else if (CK = 'complex') or (CK = 'bigint') or (V.Kind = jkNumber) then
    TypeName := 'Num'
  else if V.Kind = jkString then
    TypeName := 'Str'
  else if (V.Kind = jkBool) or (V.Kind = jkNull) then
    TypeName := 'NameConstant';
  if TypeName <> '' then
  begin
    M.Code := MethodAddress('visit_' + TypeName);
    if M.Code <> nil then
    begin
      { visit_Constant warns with stacklevel=2, which CPython attributes
        to the 'return visitor(node)' dispatch of visit inside ast.py
        itself (line 407 of Lib/ast.py in 3.12), not to the caller }
      Warnings.WarnExplicit(
        Format('visit_%s is deprecated; add visit_Constant', [TypeName]),
        Warnings.EDeprecationWarning, 'ast.py', 407, 'ast');
      M.Data := Self;
      Exit(TAstVisitMethod(M)(Node));
    end;
  end;
  Result := GenericVisit(Node);
end;

function TAstNodeTransformer.GenericVisit(const Node: TJsonValue): TJsonValue;
var
  Names: TStringArray;
  Vals: TAstNodeArray;
  I, J, K: Integer;
  NewValues: TJsonValueArray;
  V: TJsonValue;
begin
  Result := Node;
  { work on copies, so that the tree passed in stays as it is }
  Result.Keys := Copy(Node.Keys, 0, Length(Node.Keys));
  Result.Values := Copy(Node.Values, 0, Length(Node.Values));
  AstIterFields(Node, Names, Vals);
  for I := 0 to High(Vals) do
    if Vals[I].Kind = jkArray then
    begin
      NewValues := nil;
      for J := 0 to High(Vals[I].Items) do
      begin
        V := Vals[I].Items[J];
        if IsAstNode(V) then
        { what the visit returned decides: None removes the item }
        begin
          V := Visit(V);
          if V.Kind = jkNull then
            Continue;
          if not IsAstNode(V) then
          begin
            { a list puts all its items in the place of the one }
            if V.Kind = jkArray then
              for K := 0 to High(V.Items) do
              begin
                SetLength(NewValues, Length(NewValues) + 1);
                NewValues[High(NewValues)] := V.Items[K];
              end;
            Continue;
          end;
        end;
        { a changed node, or a value that is not a node }
        SetLength(NewValues, Length(NewValues) + 1);
        NewValues[High(NewValues)] := V;
      end;
      AstSetField(Result, Names[I], JsonArray(NewValues));
    end
    else if IsAstNode(Vals[I]) then
    begin
      V := Visit(Vals[I]);
      { a single field is removed or replaced in the same way }
      if V.Kind = jkNull then
        AstDelField(Result, Names[I])
      else
        AstSetField(Result, Names[I], V);
    end;
end;

{ ---- unparse: Lib/ast.py _Unparser ---- }

const
  { how tightly each kind of expression binds; an operand that binds less
    tightly than its place asks for gets brackets }
  PREC_NAMED_EXPR = 1;
  PREC_TUPLE = 2;
  PREC_YIELD = 3;
  PREC_TEST = 4;
  PREC_OR = 5;
  PREC_AND = 6;
  PREC_NOT = 7;
  PREC_CMP = 8;
  PREC_EXPR = 9;
  PREC_BOR = 9;
  PREC_BXOR = 10;
  PREC_BAND = 11;
  PREC_SHIFT = 12;
  PREC_ARITH = 13;
  PREC_TERM = 14;
  PREC_FACTOR = 15;
  PREC_POWER = 16;
  PREC_AWAIT = 17;
  PREC_ATOM = 18;
  INFSTR = '1e309'; { "1e" + repr(sys.float_info.max_10_exp + 1) }

{ _Precedence.next() }
function PrecNext(P: Integer): Integer;
begin
  if P < PREC_ATOM then
    Result := P + 1
  else
    Result := P;
end;

type
  TQuoteList = array of string;

  TUnparser = class
  private
    { the pieces of the output, joined at the end }
    FSource: TStringArray;
    FCount: Integer;
    { a hash table from a node to the precedence that its place asks for;
      without an entry it is PREC_TEST }
    FPrecKeys: array of PtrUInt;
    FPrecVals: array of Integer;
    FPrecUsed: Integer;
    { the lines of the "type: ignore" comments and their texts }
    FIgnoreLines: array of Int64;
    FIgnoreTexts: TStringArray;
    FIndent: Integer;
    { True inside text where a backslash may not be written }
    FAvoidBackslashes: Boolean;
    FInTryStar: Boolean;
    procedure Write(const S: string);
    function Joined: string;
    procedure MaybeNewline;
    procedure Fill(const Text: string = '');
    procedure BlockOpen(const Extra: string = '');
    procedure BlockClose;
    function GetPrec(const N: TJsonValue): Integer;
    procedure SetPrec(P: Integer; const N: TJsonValue);
    procedure SetPrecList(P: Integer; const L: TJsonValue);
    function RequireParens(P: Integer; const N: TJsonValue): Boolean;
    procedure CloseParens(Opened: Boolean);
    function GetRawDocstring(const N: TJsonValue; out Doc: TJsonValue): Boolean;
    function GetTypeComment(const N: TJsonValue): string;
    procedure InterleaveComma(const L: TJsonValue);
    procedure ItemsView(const L: TJsonValue);
    procedure WriteDocstringAndTraverseBody(const N: TJsonValue);
    procedure WriteConstant(const V: TJsonValue; const CK: string);
    procedure WriteDocstring(const N: TJsonValue);
    procedure WriteStrAvoidingBackslashes(const S: string;
      const QuoteTypes: TQuoteList);
    procedure WriteFStringInner(const N: TJsonValue; IsFormatSpec: Boolean);
    procedure TypeParamsHelper(const N: TJsonValue);
    procedure FunctionHelper(const N: TJsonValue; const FillSuffix: string);
    procedure ForHelper(const FillText: string; const N: TJsonValue);
    procedure DoVisitTry(const N: TJsonValue);
    procedure GenericVisit(const N: TJsonValue);
    procedure VisitNode(const N: TJsonValue);
    procedure VisitJoinedStr(const N: TJsonValue);
    procedure VisitFormattedValue(const N: TJsonValue);
    procedure VisitArguments(const N: TJsonValue);
    procedure VisitConstant(const N: TJsonValue);
    procedure VisitDict(const N: TJsonValue);
    procedure VisitMatchMapping(const N: TJsonValue);
    procedure VisitMatchClass(const N: TJsonValue);
  public
    procedure Traverse(const N: TJsonValue);
    function Visit(const N: TJsonValue): string;
  end;

const
  SINGLE_QUOTES: array[0..1] of string = ('''', '"');
  MULTI_QUOTES: array[0..1] of string = ('"""', '''''''');

function AllQuotes: TQuoteList;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := '''';
  Result[1] := '"';
  Result[2] := '"""';
  Result[3] := '''''''';
end;

function MultiQuotes: TQuoteList;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := '"""';
  Result[1] := '''''''';
end;

function IsMultiQuote(const Q: string): Boolean;
begin
  Result := (Q = '"""') or (Q = '''''''');
end;

function QuoteIn(const L: TQuoteList; const Q: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(L) do
    if L[I] = Q then
      Exit(True);
  Result := False;
end;

function NodeKey(const N: TJsonValue): PtrUInt;
begin
  { the address of the values array serves as the identity of the node }
  Result := PtrUInt(Pointer(N.Values));
end;

function F(const N: TJsonValue; const Name: string): TJsonValue;
begin
  Result := AstGetField(N, Name);
end;

{ Python truthiness of a field value: None, [], '', 0 are false }
function Truthy(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := False;
    jkBool: Result := V.BoolValue;
    jkNumber:
      if V.IsInt then
        Result := V.IntValue <> 0
      else
        Result := V.NumberValue <> 0;
    jkString: Result := V.StringValue <> '';
    jkArray: Result := Length(V.Items) > 0;
  { a node is always true }
  else
    Result := True;
  end;
end;

function StrReplace(const S, A, B: string): string;
begin
  Result := StringReplace(S, A, B, [rfReplaceAll]);
end;

{ str.isprintable for one code point, with the encoded surrogates the
  parser keeps }
function CpPrintable(Cp: Integer; Valid: Boolean): Boolean;
begin
  { a byte that is not valid UTF-8 and half a surrogate pair must be escaped }
  if not Valid then
    Exit(False);
  if (Cp >= $D800) and (Cp <= $DFFF) then
    Exit(False);
  Result := FmtIsPrintableCp(Cp);
end;

{ c.encode('unicode_escape').decode('ascii') }
function UnicodeEscapeCp(Cp: Integer): string;
begin
  case Cp of
    9: Result := '\t';
    10: Result := '\n';
    13: Result := '\r';
    92: Result := '\\';
  else
    if Cp < $100 then
      { the shortest escape that can hold the value }
      Result := '\x' + LowerCase(IntToHex(Cp, 2))
    else if Cp < $10000 then
      Result := '\u' + LowerCase(IntToHex(Cp, 4))
    else
      Result := '\U' + LowerCase(IntToHex(Cp, 8));
  end;
end;

{ _str_literal_helper }
function StrLiteralHelper(const S: string; const QuoteTypes: TQuoteList;
  EscapeSpecialWhitespace: Boolean; out Quotes: TQuoteList): string;
var
  I, Cp, L, K: Integer;
  Valid: Boolean;
  Escaped, R, Q: string;
  Possible, Front, Back: TQuoteList;
begin
  { escape what cannot be shown, and find the quotes that can go around the
    result }
  Escaped := '';
  I := 1;
  while I <= Length(S) do
  begin
    Valid := CpAt(S, I, Cp, L);
    { a newline or a tab may stay when the text can have several lines }
    if (not EscapeSpecialWhitespace) and ((Cp = 10) or (Cp = 9)) then
      Escaped := Escaped + Chr(Cp)
    else if (Cp = 92) or not CpPrintable(Cp, Valid) then
      Escaped := Escaped + UnicodeEscapeCp(Cp)
    else
      Escaped := Escaped + Copy(S, I, L);
    Inc(I, L);
  end;
  Possible := Copy(QuoteTypes, 0, Length(QuoteTypes));
  { only triple quotes can hold a newline }
  if Pos(#10, Escaped) > 0 then
  begin
    Front := nil;
    for K := 0 to High(Possible) do
      if IsMultiQuote(Possible[K]) then
      begin
        SetLength(Front, Length(Front) + 1);
        Front[High(Front)] := Possible[K];
      end;
    Possible := Front;
  end;
  { keep the quotes that do not occur in the text }
  Front := nil;
  for K := 0 to High(Possible) do
    if Pos(Possible[K], Escaped) = 0 then
    begin
      SetLength(Front, Length(Front) + 1);
      Front[High(Front)] := Possible[K];
    end;
  Possible := Front;
  if Length(Possible) = 0 then
  begin
    { fall back to repr, preferring a quote from QuoteTypes }
    R := PythonReprStr(S);
    Q := R[1];
    for K := 0 to High(QuoteTypes) do
      if Pos(R[1], QuoteTypes[K]) > 0 then
      begin
        Q := QuoteTypes[K];
        Break;
      end;
    Quotes := nil;
    SetLength(Quotes, 1);
    Quotes[0] := Q;
    { without the quotes that repr put around it }
    Exit(Copy(R, 2, Length(R) - 2));
  end;
  if Escaped <> '' then
  begin
    { stable sort with key q[0] == escaped[-1]: False first }
    Front := nil;
    Back := nil;
    for K := 0 to High(Possible) do
      if Possible[K][1] = Escaped[Length(Escaped)] then
      begin
        SetLength(Back, Length(Back) + 1);
        Back[High(Back)] := Possible[K];
      end
      else
      begin
        SetLength(Front, Length(Front) + 1);
        Front[High(Front)] := Possible[K];
      end;
    Possible := Front;
    for K := 0 to High(Back) do
    begin
      SetLength(Possible, Length(Possible) + 1);
      Possible[High(Possible)] := Back[K];
    end;
    { the text ends in the quote that is left: escape that last one }
    if Possible[0][1] = Escaped[Length(Escaped)] then
      Escaped := Copy(Escaped, 1, Length(Escaped) - 1) + '\' +
        Escaped[Length(Escaped)];
  end;
  Quotes := Possible;
  Result := Escaped;
end;

procedure TUnparser.Write(const S: string);
begin
  { the array doubles, so that adding stays cheap }
  if FCount >= Length(FSource) then
    SetLength(FSource, 2 * FCount + 16);
  FSource[FCount] := S;
  Inc(FCount);
end;

function TUnparser.Joined: string;
var
  I, N, P: Integer;
begin
  { add up the length first, so the result is made only once }
  N := 0;
  for I := 0 to FCount - 1 do
    Inc(N, Length(FSource[I]));
  SetLength(Result, N);
  P := 1;
  for I := 0 to FCount - 1 do
    if FSource[I] <> '' then
    begin
      Move(FSource[I][1], Result[P], Length(FSource[I]));
      Inc(P, Length(FSource[I]));
    end;
end;

procedure TUnparser.MaybeNewline;
begin
  { the output does not start with an empty line }
  if FCount > 0 then
    Write(#10);
end;

procedure TUnparser.Fill(const Text: string);
begin
  MaybeNewline;
  { four spaces for each level }
  Write(StringOfChar(' ', 4 * FIndent) + Text);
end;

procedure TUnparser.BlockOpen(const Extra: string);
begin
  Write(':');
  if Extra <> '' then
    Write(Extra);
  Inc(FIndent);
end;

procedure TUnparser.BlockClose;
begin
  Dec(FIndent);
end;

function TUnparser.GetPrec(const N: TJsonValue): Integer;
var
  K: PtrUInt;
  H, Mask: Integer;
begin
  Result := PREC_TEST;
  K := NodeKey(N);
  if (K = 0) or (Length(FPrecKeys) = 0) then
    Exit;
  { the size is a power of two, so a mask picks the slot }
  Mask := High(FPrecKeys);
  H := Integer((K shr 4) and PtrUInt(Mask));
  { step on until the key or an empty slot is found }
  while FPrecKeys[H] <> 0 do
  begin
    if FPrecKeys[H] = K then
      Exit(FPrecVals[H]);
    H := (H + 1) and Mask;
  end;
end;

procedure TUnparser.SetPrec(P: Integer; const N: TJsonValue);
var
  K: PtrUInt;
  H, Mask, I: Integer;
  OldK: array of PtrUInt;
  OldV: array of Integer;
begin
  K := NodeKey(N);
  if K = 0 then
    Exit;
  { grow when the table is half full, and put all entries in again }
  if 2 * (FPrecUsed + 1) > Length(FPrecKeys) then
  begin
    OldK := FPrecKeys;
    OldV := FPrecVals;
    FPrecKeys := nil;
    FPrecVals := nil;
    { power-of-two sizes: probing masks with High(FPrecKeys) }
    if Length(OldK) = 0 then
      SetLength(FPrecKeys, 64)
    else
      SetLength(FPrecKeys, 2 * Length(OldK));
    SetLength(FPrecVals, Length(FPrecKeys));
    for I := 0 to High(FPrecKeys) do
      FPrecKeys[I] := 0;
    FPrecUsed := 0;
    for I := 0 to High(OldK) do
      if OldK[I] <> 0 then
      begin
        Mask := High(FPrecKeys);
        H := Integer((OldK[I] shr 4) and PtrUInt(Mask));
        while FPrecKeys[H] <> 0 do
          H := (H + 1) and Mask;
        FPrecKeys[H] := OldK[I];
        FPrecVals[H] := OldV[I];
        Inc(FPrecUsed);
      end;
  end;
  Mask := High(FPrecKeys);
  H := Integer((K shr 4) and PtrUInt(Mask));
  while (FPrecKeys[H] <> 0) and (FPrecKeys[H] <> K) do
    H := (H + 1) and Mask;
  if FPrecKeys[H] = 0 then
    Inc(FPrecUsed);
  FPrecKeys[H] := K;
  FPrecVals[H] := P;
end;

procedure TUnparser.SetPrecList(P: Integer; const L: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(L.Items) do
    SetPrec(P, L.Items[I]);
end;

function TUnparser.RequireParens(P: Integer; const N: TJsonValue): Boolean;
begin
  { the caller passes the answer to CloseParens }
  Result := GetPrec(N) > P;
  if Result then
    Write('(');
end;

procedure TUnparser.CloseParens(Opened: Boolean);
begin
  if Opened then
    Write(')');
end;

function TUnparser.GetRawDocstring(const N: TJsonValue;
  out Doc: TJsonValue): Boolean;
var
  T: string;
  Body, First, V: TJsonValue;
begin
  Result := False;
  Doc := JsonNull;
  { like AstGetDocstring, but it gives the node itself }
  T := NodeTypeOf(N);
  if (T <> 'AsyncFunctionDef') and (T <> 'FunctionDef') and
    (T <> 'ClassDef') and (T <> 'Module') then
    Exit;
  Body := F(N, 'body');
  if Length(Body.Items) < 1 then
    Exit;
  First := Body.Items[0];
  if NodeTypeOf(First) <> 'Expr' then
    Exit;
  V := F(First, 'value');
  if IsStrConstant(V) then
  begin
    Doc := V;
    Result := True;
  end;
end;

function TUnparser.GetTypeComment(const N: TJsonValue): string;
var
  Line: Int64;
  I: Integer;
  TC: TJsonValue;
begin
  Result := '';
  { a "type: ignore" on this line goes before the node's own comment }
  Line := F(N, 'lineno').IntValue;
  for I := 0 to High(FIgnoreLines) do
    if (FIgnoreLines[I] = Line) and (FIgnoreTexts[I] <> '') then
      Exit(' # type: ' + FIgnoreTexts[I]);
  TC := F(N, 'type_comment');
  if TC.Kind <> jkNull then
    Result := ' # type: ' + TC.StringValue;
end;

procedure TUnparser.InterleaveComma(const L: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(L.Items) do
  begin
    if I > 0 then
      Write(', ');
    Traverse(L.Items[I]);
  end;
end;

procedure TUnparser.ItemsView(const L: TJsonValue);
begin
  { a tuple of one needs its comma }
  if Length(L.Items) = 1 then
  begin
    Traverse(L.Items[0]);
    Write(',');
  end
  else
    InterleaveComma(L);
end;

procedure TUnparser.WriteDocstringAndTraverseBody(const N: TJsonValue);
var
  Doc, Body: TJsonValue;
  I: Integer;
begin
  Body := F(N, 'body');
  if GetRawDocstring(N, Doc) then
  { the docstring is written with triple quotes, then the rest of the body }
  begin
    WriteDocstring(Doc);
    for I := 1 to High(Body.Items) do
      Traverse(Body.Items[I]);
  end
  else
    Traverse(Body);
end;

procedure TUnparser.WriteConstant(const V: TJsonValue; const CK: string);
var
  R: string;
  I: Integer;
begin
  { infinity has no literal, so it is written as a number too big for a float,
    and NaN as the difference of two of those }
  if CK = 'complex' then
  begin
    Write(StrReplace(StrReplace(V.StringValue, 'inf', INFSTR), 'nan',
      '(' + INFSTR + '-' + INFSTR + ')'));
    Exit;
  end;
  if CK = 'bytes' then
  begin
    Write(BytesReprAst(StrBytesAst(V.StringValue)));
    Exit;
  end;
  if CK = 'bigint' then
  begin
    Write(V.StringValue);
    Exit;
  end;
  if CK = 'ellipsis' then
  begin
    Write('Ellipsis');
    Exit;
  end;
  case V.Kind of
    jkNumber:
      if V.IsInt then
        Write(IntToStr(V.IntValue))
      else
      begin
        R := PythonFloatRepr(V.NumberValue);
        Write(StrReplace(StrReplace(R, 'inf', INFSTR), 'nan',
          '(' + INFSTR + '-' + INFSTR + ')'));
      end;
    jkString:
      if FAvoidBackslashes then
        WriteStrAvoidingBackslashes(V.StringValue, AllQuotes)
      else
        Write(PythonReprStr(V.StringValue));
    jkArray:
      begin
        { a tuple value: repr of each item }
        Write('(');
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Write(', ');
          WriteConstant(V.Items[I], '');
        end;
        if Length(V.Items) = 1 then
          Write(',');
        Write(')');
      end;
  else
    Write(ScalarRepr(V, ''));
  end;
end;

procedure TUnparser.WriteStrAvoidingBackslashes(const S: string;
  const QuoteTypes: TQuoteList);
var
  Quotes: TQuoteList;
  Body: string;
begin
  Body := StrLiteralHelper(S, QuoteTypes, False, Quotes);
  { the first of the possible quotes is the preferred one }
  Write(Quotes[0] + Body + Quotes[0]);
end;

procedure TUnparser.WriteDocstring(const N: TJsonValue);
begin
  Fill;
  if F(N, 'kind').StringValue = 'u' then
    Write('u');
  WriteStrAvoidingBackslashes(F(N, 'value').StringValue, MultiQuotes);
end;

procedure TUnparser.TypeParamsHelper(const N: TJsonValue);
begin
  if (N.Kind = jkArray) and (Length(N.Items) > 0) then
  begin
    Write('[');
    InterleaveComma(N);
    Write(']');
  end;
end;

procedure TUnparser.FunctionHelper(const N: TJsonValue;
  const FillSuffix: string);
var
  Deco: TJsonValue;
  I: Integer;
begin
  { an empty line in front of each function }
  MaybeNewline;
  Deco := F(N, 'decorator_list');
  for I := 0 to High(Deco.Items) do
  begin
    { each decorator on a line of its own }
    Fill('@');
    Traverse(Deco.Items[I]);
  end;
  Fill(FillSuffix + ' ' + F(N, 'name').StringValue);
  { trees from before Python 3.12 have no such field }
  if AstHasField(N, 'type_params') then
    TypeParamsHelper(F(N, 'type_params'));
  Write('(');
  Traverse(F(N, 'args'));
  Write(')');
  { the return annotation }
  if Truthy(F(N, 'returns')) then
  begin
    Write(' -> ');
    Traverse(F(N, 'returns'));
  end;
  BlockOpen(GetTypeComment(N));
  WriteDocstringAndTraverseBody(N);
  BlockClose;
end;

procedure TUnparser.ForHelper(const FillText: string; const N: TJsonValue);
begin
  Fill(FillText);
  { "for a, b in" needs no brackets around the target }
  SetPrec(PREC_TUPLE, F(N, 'target'));
  Traverse(F(N, 'target'));
  Write(' in ');
  Traverse(F(N, 'iter'));
  BlockOpen(GetTypeComment(N));
  Traverse(F(N, 'body'));
  BlockClose;
  { the else of the loop }
  if Truthy(F(N, 'orelse')) then
  begin
    Fill('else');
    BlockOpen;
    Traverse(F(N, 'orelse'));
    BlockClose;
  end;
end;

procedure TUnparser.DoVisitTry(const N: TJsonValue);
var
  H: TJsonValue;
  I: Integer;
begin
  Fill('try');
  BlockOpen;
  Traverse(F(N, 'body'));
  BlockClose;
  { an error in the order of the fields would change the meaning, so handlers
    come before else and finally }
  H := F(N, 'handlers');
  for I := 0 to High(H.Items) do
    Traverse(H.Items[I]);
  if Truthy(F(N, 'orelse')) then
  begin
    Fill('else');
    BlockOpen;
    Traverse(F(N, 'orelse'));
    BlockClose;
  end;
  if Truthy(F(N, 'finalbody')) then
  begin
    Fill('finally');
    BlockOpen;
    Traverse(F(N, 'finalbody'));
    BlockClose;
  end;
end;

procedure TUnparser.VisitJoinedStr(const N: TJsonValue);
var
  Values: TJsonValue;
  Parts: TStringArray;
  IsConst: array of Boolean;
  NewParts: TStringArray;
  QuoteTypes, NewQuoteTypes, Filtered: TQuoteList;
  Saved: TStringArray;
  SavedCount, I, K: Integer;
  Fallback, Disjoint: Boolean;
  V, R: string;
begin
  { each part is written on its own first, and then a kind of quote is found
    that suits them all }
  Write('f');
  Values := F(N, 'values');
  Parts := nil;
  IsConst := nil;
  SetLength(Parts, Length(Values.Items));
  SetLength(IsConst, Length(Values.Items));
  for I := 0 to High(Values.Items) do
  begin
    { with self.buffered() as buffer }
    Saved := FSource;
    SavedCount := FCount;
    FSource := nil;
    FCount := 0;
    WriteFStringInner(Values.Items[I], False);
    Parts[I] := Joined;
    FSource := Saved;
    FCount := SavedCount;
    IsConst[I] := NodeTypeOf(Values.Items[I]) = 'Constant';
  end;
  NewParts := nil;
  { the choice gets smaller with each part }
  QuoteTypes := AllQuotes;
  Fallback := False;
  for I := 0 to High(Parts) do
  begin
    V := Parts[I];
    if IsConst[I] then
    begin
      V := StrLiteralHelper(V, QuoteTypes, True, NewQuoteTypes);
      { no quote is left that suits this part as well }
      Disjoint := True;
      for K := 0 to High(NewQuoteTypes) do
        if QuoteIn(QuoteTypes, NewQuoteTypes[K]) then
          Disjoint := False;
      if Disjoint then
      begin
        Fallback := True;
        Break;
      end;
      QuoteTypes := NewQuoteTypes;
    end
    else
    begin
      { an expression with a newline needs triple quotes }
      if Pos(#10, V) > 0 then
      begin
        Filtered := nil;
        for K := 0 to High(QuoteTypes) do
          if IsMultiQuote(QuoteTypes[K]) then
          begin
            SetLength(Filtered, Length(Filtered) + 1);
            Filtered[High(Filtered)] := QuoteTypes[K];
          end;
        QuoteTypes := Filtered;
      end;
      { before Python 3.12 an expression could not hold the quote of its own
        string }
      Filtered := nil;
      for K := 0 to High(QuoteTypes) do
        if Pos(QuoteTypes[K], V) = 0 then
        begin
          SetLength(Filtered, Length(Filtered) + 1);
          Filtered[High(Filtered)] := QuoteTypes[K];
        end;
      if Length(Filtered) > 0 then
        QuoteTypes := Filtered;
    end;
    SetLength(NewParts, Length(NewParts) + 1);
    NewParts[High(NewParts)] := V;
  end;
  { nothing fits: use triple single quotes and escape the text like repr }
  if Fallback then
  begin
    QuoteTypes := nil;
    SetLength(QuoteTypes, 1);
    QuoteTypes[0] := '''''''';
    NewParts := nil;
    for I := 0 to High(Parts) do
    begin
      V := Parts[I];
      if IsConst[I] then
      begin
        { repr('"' + value) forced to single quotes, minus the '" }
        R := PythonReprStr('"' + V);
        V := Copy(R, 3, Length(R) - 3);
      end;
      SetLength(NewParts, Length(NewParts) + 1);
      NewParts[High(NewParts)] := V;
    end;
  end;
  V := '';
  for I := 0 to High(NewParts) do
    V := V + NewParts[I];
  Write(QuoteTypes[0] + V + QuoteTypes[0]);
end;

procedure TUnparser.WriteFStringInner(const N: TJsonValue;
  IsFormatSpec: Boolean);
var
  T, V: string;
  Values: TJsonValue;
  I: Integer;
begin
  T := NodeTypeOf(N);
  { a format specification can be an f-string itself }
  if T = 'JoinedStr' then
  begin
    Values := F(N, 'values');
    for I := 0 to High(Values.Items) do
      WriteFStringInner(Values.Items[I], IsFormatSpec);
  end
  else if (T = 'Constant') and IsStrConstant(N) then
  begin
    { braces are doubled so that they stay text }
    V := StrReplace(StrReplace(F(N, 'value').StringValue, '{', '{{'),
      '}', '}}');
    { the specification is not escaped later, so do it here }
    if IsFormatSpec then
    begin
      V := StrReplace(V, '\', '\\');
      V := StrReplace(V, '''', '\''');
      V := StrReplace(V, '"', '\"');
      V := StrReplace(V, #10, '\n');
    end;
    Write(V);
  end
  else if T = 'FormattedValue' then
    VisitFormattedValue(N)
  else
    raise EValueError.Create('Unexpected node inside JoinedStr, ' +
      NodeRepr(N));
end;

procedure TUnparser.VisitFormattedValue(const N: TJsonValue);
var
  Inner: TUnparser;
  Expr: string;
  Conv: Int64;
begin
  Write('{');
  { the expression is written by an unparser of its own, so that nothing of
    this one gets mixed in }
  Inner := TUnparser.Create;
  try
    Inner.SetPrec(PrecNext(PREC_TEST), F(N, 'value'));
    Expr := Inner.Visit(F(N, 'value'));
  finally
    Inner.Free;
  end;
  { a space, because two braces would mean a brace as text }
  if Copy(Expr, 1, 1) = '{' then
    Write(' ');
  Write(Expr);
  Conv := F(N, 'conversion').IntValue;
  { the conversion is stored as the code of r, s or a }
  if Conv <> -1 then
    Write('!' + Chr(Conv));
  if Truthy(F(N, 'format_spec')) then
  begin
    Write(':');
    WriteFStringInner(F(N, 'format_spec'), True);
  end;
  Write('}');
end;

procedure TUnparser.VisitConstant(const N: TJsonValue);
var
  V: TJsonValue;
  CK: string;
  I: Integer;
begin
  V := F(N, 'value');
  CK := CKindOfNode(N);
  { a tuple constant comes from an optimised tree, not from the parser }
  if (CK = '') and IsPyTuple(V) then
  begin
    Write('(');
    if Length(V.Items) = 1 then
    begin
      WriteConstant(V.Items[0], '');
      Write(',');
    end
    else
      for I := 0 to High(V.Items) do
      begin
        if I > 0 then
          Write(', ');
        WriteConstant(V.Items[I], '');
      end;
    Write(')');
  end
  else if CK = 'ellipsis' then
    Write('...')
  else
  begin
    if F(N, 'kind').StringValue = 'u' then
      Write('u');
    WriteConstant(V, CK);
  end;
end;

procedure TUnparser.VisitDict(const N: TJsonValue);
var
  Keys, Vals: TJsonValue;
  I, Cnt: Integer;
begin
  Keys := F(N, 'keys');
  Vals := F(N, 'values');
  Write('{');
  Cnt := Length(Keys.Items);
  if Length(Vals.Items) < Cnt then
    Cnt := Length(Vals.Items);
  for I := 0 to Cnt - 1 do
  begin
    if I > 0 then
      Write(', ');
    { no key means "**mapping" }
    if Keys.Items[I].Kind = jkNull then
    begin
      Write('**');
      SetPrec(PREC_EXPR, Vals.Items[I]);
      Traverse(Vals.Items[I]);
    end
    else
    begin
      Traverse(Keys.Items[I]);
      Write(': ');
      Traverse(Vals.Items[I]);
    end;
  end;
  Write('}');
end;

procedure TUnparser.VisitArguments(const N: TJsonValue);
var
  First: Boolean;
  PosOnly, Args, Defaults, KwOnly, KwDefaults, Vararg, Kwarg, D: TJsonValue;
  AllArgs: TJsonValueArray;
  I, NDef, Idx: Integer;
begin
  First := True;
  PosOnly := F(N, 'posonlyargs');
  Args := F(N, 'args');
  Defaults := F(N, 'defaults');
  { positional-only and ordinary parameters share one list of defaults }
  AllArgs := nil;
  for I := 0 to High(PosOnly.Items) do
  begin
    SetLength(AllArgs, Length(AllArgs) + 1);
    AllArgs[High(AllArgs)] := PosOnly.Items[I];
  end;
  for I := 0 to High(Args.Items) do
  begin
    SetLength(AllArgs, Length(AllArgs) + 1);
    AllArgs[High(AllArgs)] := Args.Items[I];
  end;
  NDef := Length(AllArgs) - Length(Defaults.Items);
  { zip(all_args, defaults): defaults is padded with None in front
    (or, with more defaults than arguments, its first entries pair) }
  for I := 0 to High(AllArgs) do
  begin
    Idx := I + 1;
    if First then
      First := False
    else
      Write(', ');
    Traverse(AllArgs[I]);
    if NDef >= 0 then
    begin
      if I >= NDef then
        D := Defaults.Items[I - NDef]
      else
        D := JsonNull;
    end
    else
      D := Defaults.Items[I];
    if Truthy(D) then
    begin
      Write('=');
      Traverse(D);
    end;
    { the slash follows the last positional-only parameter }
    if Idx = Length(PosOnly.Items) then
      Write(', /');
  end;
  Vararg := F(N, 'vararg');
  KwOnly := F(N, 'kwonlyargs');
  { a star alone also starts the keyword-only parameters }
  if Truthy(Vararg) or Truthy(KwOnly) then
  begin
    if First then
      First := False
    else
      Write(', ');
    Write('*');
    if Truthy(Vararg) then
    begin
      Write(F(Vararg, 'arg').StringValue);
      if Truthy(F(Vararg, 'annotation')) then
      begin
        Write(': ');
        Traverse(F(Vararg, 'annotation'));
      end;
    end;
  end;
  { a keyword-only parameter without a default has None in its place }
  if Truthy(KwOnly) then
  begin
    KwDefaults := F(N, 'kw_defaults');
    for I := 0 to High(KwOnly.Items) do
    begin
      if I > High(KwDefaults.Items) then
        Break;
      Write(', ');
      Traverse(KwOnly.Items[I]);
      D := KwDefaults.Items[I];
      if Truthy(D) then
      begin
        Write('=');
        Traverse(D);
      end;
    end;
  end;
  Kwarg := F(N, 'kwarg');
  if Truthy(Kwarg) then
  begin
    if First then
      First := False
    else
      Write(', ');
    Write('**' + F(Kwarg, 'arg').StringValue);
    if Truthy(F(Kwarg, 'annotation')) then
    begin
      Write(': ');
      Traverse(F(Kwarg, 'annotation'));
    end;
  end;
end;

procedure TUnparser.VisitMatchMapping(const N: TJsonValue);
var
  Keys, Pats, Rest: TJsonValue;
  I: Integer;
begin
  { Python's code pairs the two lists strictly, so unequal lengths are an
    error }
  Write('{');
  Keys := F(N, 'keys');
  Pats := F(N, 'patterns');
  for I := 0 to High(Keys.Items) do
  begin
    if I > High(Pats.Items) then
      raise EValueError.Create('zip() argument 2 is shorter than argument 1');
    if I > 0 then
      Write(', ');
    Traverse(Keys.Items[I]);
    Write(': ');
    Traverse(Pats.Items[I]);
  end;
  if Length(Pats.Items) > Length(Keys.Items) then
    raise EValueError.Create('zip() argument 2 is longer than argument 1');
  Rest := F(N, 'rest');
  if Rest.Kind <> jkNull then
  begin
    { no comma when "**rest" stands alone }
    if Truthy(Keys) then
      Write(', ');
    Write('**' + Rest.StringValue);
  end;
  Write('}');
end;

procedure TUnparser.VisitMatchClass(const N: TJsonValue);
var
  Pats, Attrs, KwPats: TJsonValue;
  I: Integer;
begin
  { the class name, the patterns by position and then those by name }
  SetPrec(PREC_ATOM, F(N, 'cls'));
  Traverse(F(N, 'cls'));
  Write('(');
  Pats := F(N, 'patterns');
  InterleaveComma(Pats);
  Attrs := F(N, 'kwd_attrs');
  if Truthy(Attrs) then
  begin
    KwPats := F(N, 'kwd_patterns');
    if Truthy(Pats) then
      Write(', ');
    for I := 0 to High(Attrs.Items) do
    begin
      if I > High(KwPats.Items) then
        raise EValueError.Create(
          'zip() argument 2 is shorter than argument 1');
      if I > 0 then
        Write(', ');
      Write(Attrs.Items[I].StringValue + '=');
      Traverse(KwPats.Items[I]);
    end;
    if Length(KwPats.Items) > Length(Attrs.Items) then
      raise EValueError.Create('zip() argument 2 is longer than argument 1');
  end;
  Write(')');
end;

procedure TUnparser.GenericVisit(const N: TJsonValue);
var
  Kids: TAstNodeArray;
  I: Integer;
begin
  { NodeVisitor.generic_visit calls back into visit(), which resets
    the output for each child }
  Kids := AstIterChildNodes(N);
  for I := 0 to High(Kids) do
    Visit(Kids[I]);
end;

const
  { the operator tables: node name, text and precedence, at the same index in
    each }
  UNOP_NAMES: array[0..3] of string = ('Invert', 'Not', 'UAdd', 'USub');
  UNOP_TEXT: array[0..3] of string = ('~', 'not', '+', '-');
  UNOP_PREC: array[0..3] of Integer = (PREC_FACTOR, PREC_NOT, PREC_FACTOR,
    PREC_FACTOR);
  BINOP_NAMES: array[0..12] of string = ('Add', 'Sub', 'Mult', 'MatMult',
    'Div', 'Mod', 'LShift', 'RShift', 'BitOr', 'BitXor', 'BitAnd',
    'FloorDiv', 'Pow');
  BINOP_TEXT: array[0..12] of string = ('+', '-', '*', '@', '/', '%', '<<',
    '>>', '|', '^', '&', '//', '**');
  BINOP_PREC: array[0..12] of Integer = (PREC_ARITH, PREC_ARITH, PREC_TERM,
    PREC_TERM, PREC_TERM, PREC_TERM, PREC_SHIFT, PREC_SHIFT, PREC_BOR,
    PREC_BXOR, PREC_BAND, PREC_TERM, PREC_POWER);
  CMPOP_NAMES: array[0..9] of string = ('Eq', 'NotEq', 'Lt', 'LtE', 'Gt',
    'GtE', 'Is', 'IsNot', 'In', 'NotIn');
  CMPOP_TEXT: array[0..9] of string = ('==', '!=', '<', '<=', '>', '>=',
    'is', 'is not', 'in', 'not in');

function OpIndex(const Names: array of string; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = S then
      Exit(I);
  raise EPyKeyError.Create('''' + S + '''');
end;

procedure TUnparser.VisitNode(const N: TJsonValue);
var
  T, S, Op: string;
  P, I, LeftP, RightP, Idx: Integer;
  Opened: Boolean;
  L, Targets, Ops, Gens, Bases, Kws, Deco,
    Lower, Upper, Step, Sl, V, Orelse, Cur, Ignores: TJsonValue;
  Comma: Boolean;
  Saved: TStringArray;
  SavedCount: Integer;
  Buf: string;
begin
  { one branch for each node type, in the order of the methods in Lib/ast.py }
  T := NodeTypeOf(N);
  if T = 'Module' then
  begin
    { the comments must be known before the body is written, because they go
      on its lines }
    Ignores := F(N, 'type_ignores');
    FIgnoreLines := nil;
    FIgnoreTexts := nil;
    for I := 0 to High(Ignores.Items) do
    begin
      SetLength(FIgnoreLines, Length(FIgnoreLines) + 1);
      SetLength(FIgnoreTexts, Length(FIgnoreTexts) + 1);
      FIgnoreLines[High(FIgnoreLines)] := F(Ignores.Items[I], 'lineno').IntValue;
      FIgnoreTexts[High(FIgnoreTexts)] := 'ignore' +
        F(Ignores.Items[I], 'tag').StringValue;
    end;
    WriteDocstringAndTraverseBody(N);
    FIgnoreLines := nil;
    FIgnoreTexts := nil;
  end
  else if T = 'Interactive' then
    GenericVisit(N)
  else if T = 'Expression' then
    GenericVisit(N)
  else if T = 'FunctionType' then
  begin
    Write('(');
    InterleaveComma(F(N, 'argtypes'));
    Write(')');
    Write(' -> ');
    Traverse(F(N, 'returns'));
  end
  else if T = 'Expr' then
  begin
    Fill;
    SetPrec(PREC_YIELD, F(N, 'value'));
    Traverse(F(N, 'value'));
  end
  else if T = 'NamedExpr' then
  begin
    { brackets where the place of the node asks for them }
    Opened := RequireParens(PREC_NAMED_EXPR, N);
    SetPrec(PREC_ATOM, F(N, 'target'));
    SetPrec(PREC_ATOM, F(N, 'value'));
    Traverse(F(N, 'target'));
    Write(' := ');
    Traverse(F(N, 'value'));
    CloseParens(Opened);
  end
  else if T = 'Import' then
  begin
    Fill('import ');
    InterleaveComma(F(N, 'names'));
  end
  else if T = 'ImportFrom' then
  begin
    Fill('from ');
    { one dot for each level }
    V := F(N, 'level');
    if V.Kind = jkNumber then
      Write(StringOfChar('.', V.IntValue))
    else
      Write('');
    if Truthy(F(N, 'module')) then
      Write(F(N, 'module').StringValue);
    Write(' import ');
    InterleaveComma(F(N, 'names'));
  end
  else if T = 'Assign' then
  begin
    Fill;
    Targets := F(N, 'targets');
    for I := 0 to High(Targets.Items) do
    begin
      SetPrec(PREC_TUPLE, Targets.Items[I]);
      Traverse(Targets.Items[I]);
      Write(' = ');
    end;
    Traverse(F(N, 'value'));
    S := GetTypeComment(N);
    if S <> '' then
      Write(S);
  end
  else if T = 'AugAssign' then
  begin
    Fill;
    Traverse(F(N, 'target'));
    Write(' ' + BINOP_TEXT[OpIndex(BINOP_NAMES,
      NodeTypeOf(F(N, 'op')))] + '= ');
    Traverse(F(N, 'value'));
  end
  else if T = 'AnnAssign' then
  begin
    Fill;
    { "(x): int" keeps its brackets, as they change the meaning }
    Opened := (not Truthy(F(N, 'simple'))) and
      (NodeTypeOf(F(N, 'target')) = 'Name');
    if Opened then
      Write('(');
    Traverse(F(N, 'target'));
    CloseParens(Opened);
    Write(': ');
    Traverse(F(N, 'annotation'));
    if Truthy(F(N, 'value')) then
    begin
      Write(' = ');
      Traverse(F(N, 'value'));
    end;
  end
  else if T = 'Return' then
  begin
    Fill('return');
    if Truthy(F(N, 'value')) then
    begin
      Write(' ');
      Traverse(F(N, 'value'));
    end;
  end
  else if T = 'Pass' then
    Fill('pass')
  else if T = 'Break' then
    Fill('break')
  else if T = 'Continue' then
    Fill('continue')
  else if T = 'Delete' then
  begin
    Fill('del ');
    InterleaveComma(F(N, 'targets'));
  end
  else if T = 'Assert' then
  begin
    Fill('assert ');
    Traverse(F(N, 'test'));
    if Truthy(F(N, 'msg')) then
    begin
      Write(', ');
      Traverse(F(N, 'msg'));
    end;
  end
  else if (T = 'Global') or (T = 'Nonlocal') then
  begin
    if T = 'Global' then
      Fill('global ')
    else
      Fill('nonlocal ');
    L := F(N, 'names');
    for I := 0 to High(L.Items) do
    begin
      if I > 0 then
        Write(', ');
      Write(L.Items[I].StringValue);
    end;
  end
  else if T = 'Await' then
  begin
    Opened := RequireParens(PREC_AWAIT, N);
    Write('await');
    if Truthy(F(N, 'value')) then
    begin
      Write(' ');
      SetPrec(PREC_ATOM, F(N, 'value'));
      Traverse(F(N, 'value'));
    end;
    CloseParens(Opened);
  end
  else if T = 'Yield' then
  begin
    Opened := RequireParens(PREC_YIELD, N);
    Write('yield');
    if Truthy(F(N, 'value')) then
    begin
      Write(' ');
      SetPrec(PREC_ATOM, F(N, 'value'));
      Traverse(F(N, 'value'));
    end;
    CloseParens(Opened);
  end
  else if T = 'YieldFrom' then
  begin
    Opened := RequireParens(PREC_YIELD, N);
    Write('yield from ');
    if not Truthy(F(N, 'value')) then
      raise EValueError.Create(
        'Node can''t be used without a value attribute.');
    SetPrec(PREC_ATOM, F(N, 'value'));
    Traverse(F(N, 'value'));
    CloseParens(Opened);
  end
  else if T = 'Raise' then
  begin
    Fill('raise');
    { a cause without an exception cannot be written }
    if not Truthy(F(N, 'exc')) then
    begin
      if Truthy(F(N, 'cause')) then
        raise EValueError.Create(
          'Node can''t use cause without an exception.');
      Exit;
    end;
    Write(' ');
    Traverse(F(N, 'exc'));
    if Truthy(F(N, 'cause')) then
    begin
      Write(' from ');
      Traverse(F(N, 'cause'));
    end;
  end
  else if (T = 'Try') or (T = 'TryStar') then
  begin
    { Opened keeps the old value here; it says how the handlers of this try
      are written }
    Opened := FInTryStar;
    try
      FInTryStar := T = 'TryStar';
      DoVisitTry(N);
    finally
      FInTryStar := Opened;
    end;
  end
  else if T = 'ExceptHandler' then
  begin
    if FInTryStar then
      Fill('except*')
    else
      Fill('except');
    if Truthy(F(N, 'type')) then
    begin
      Write(' ');
      Traverse(F(N, 'type'));
    end;
    if Truthy(F(N, 'name')) then
    begin
      Write(' as ');
      Write(F(N, 'name').StringValue);
    end;
    BlockOpen;
    Traverse(F(N, 'body'));
    BlockClose;
  end
  else if T = 'ClassDef' then
  begin
    MaybeNewline;
    Deco := F(N, 'decorator_list');
    for I := 0 to High(Deco.Items) do
    begin
      Fill('@');
      Traverse(Deco.Items[I]);
    end;
    Fill('class ' + F(N, 'name').StringValue);
    if AstHasField(N, 'type_params') then
      TypeParamsHelper(F(N, 'type_params'));
    Bases := F(N, 'bases');
    Kws := F(N, 'keywords');
    { no brackets for a class without bases and keywords }
    Opened := Truthy(Bases) or Truthy(Kws);
    if Opened then
      Write('(');
    Comma := False;
    for I := 0 to High(Bases.Items) do
    begin
      if Comma then
        Write(', ')
      else
        Comma := True;
      Traverse(Bases.Items[I]);
    end;
    for I := 0 to High(Kws.Items) do
    begin
      if Comma then
        Write(', ')
      else
        Comma := True;
      Traverse(Kws.Items[I]);
    end;
    CloseParens(Opened);
    BlockOpen;
    WriteDocstringAndTraverseBody(N);
    BlockClose;
  end
  else if T = 'FunctionDef' then
    FunctionHelper(N, 'def')
  else if T = 'AsyncFunctionDef' then
    FunctionHelper(N, 'async def')
  else if T = 'TypeVar' then
  begin
    Write(F(N, 'name').StringValue);
    if Truthy(F(N, 'bound')) then
    begin
      Write(': ');
      Traverse(F(N, 'bound'));
    end;
  end
  else if T = 'TypeVarTuple' then
    Write('*' + F(N, 'name').StringValue)
  else if T = 'ParamSpec' then
    Write('**' + F(N, 'name').StringValue)
  else if T = 'TypeAlias' then
  begin
    Fill('type ');
    Traverse(F(N, 'name'));
    TypeParamsHelper(F(N, 'type_params'));
    Write(' = ');
    Traverse(F(N, 'value'));
  end
  else if T = 'For' then
    ForHelper('for ', N)
  else if T = 'AsyncFor' then
    ForHelper('async for ', N)
  else if T = 'If' then
  begin
    Fill('if ');
    Traverse(F(N, 'test'));
    BlockOpen;
    Traverse(F(N, 'body'));
    BlockClose;
    { an if alone in the else branch is written as "elif" }
    Cur := N;
    Orelse := F(Cur, 'orelse');
    while (Length(Orelse.Items) = 1) and
      (NodeTypeOf(Orelse.Items[0]) = 'If') do
    begin
      Cur := Orelse.Items[0];
      Fill('elif ');
      Traverse(F(Cur, 'test'));
      BlockOpen;
      Traverse(F(Cur, 'body'));
      BlockClose;
      Orelse := F(Cur, 'orelse');
    end;
    if Truthy(Orelse) then
    begin
      Fill('else');
      BlockOpen;
      Traverse(Orelse);
      BlockClose;
    end;
  end
  else if T = 'While' then
  begin
    Fill('while ');
    Traverse(F(N, 'test'));
    BlockOpen;
    Traverse(F(N, 'body'));
    BlockClose;
    if Truthy(F(N, 'orelse')) then
    begin
      Fill('else');
      BlockOpen;
      Traverse(F(N, 'orelse'));
      BlockClose;
    end;
  end
  else if (T = 'With') or (T = 'AsyncWith') then
  begin
    if T = 'With' then
      Fill('with ')
    else
      Fill('async with ');
    InterleaveComma(F(N, 'items'));
    BlockOpen(GetTypeComment(N));
    Traverse(F(N, 'body'));
    BlockClose;
  end
  else if T = 'JoinedStr' then
    VisitJoinedStr(N)
  else if T = 'FormattedValue' then
    VisitFormattedValue(N)
  else if T = 'Name' then
    Write(F(N, 'id').StringValue)
  else if T = 'Constant' then
    VisitConstant(N)
  else if (T = 'List') then
  begin
    Write('[');
    InterleaveComma(F(N, 'elts'));
    Write(']');
  end
  { the three differ only in their brackets }
  else if (T = 'ListComp') or (T = 'GeneratorExp') or (T = 'SetComp') then
  begin
    if T = 'ListComp' then
      Write('[')
    else if T = 'GeneratorExp' then
      Write('(')
    else
      Write('{');
    Traverse(F(N, 'elt'));
    Gens := F(N, 'generators');
    for I := 0 to High(Gens.Items) do
      Traverse(Gens.Items[I]);
    if T = 'ListComp' then
      Write(']')
    else if T = 'GeneratorExp' then
      Write(')')
    else
      Write('}');
  end
  else if T = 'DictComp' then
  begin
    Write('{');
    Traverse(F(N, 'key'));
    Write(': ');
    Traverse(F(N, 'value'));
    Gens := F(N, 'generators');
    for I := 0 to High(Gens.Items) do
      Traverse(Gens.Items[I]);
    Write('}');
  end
  else if T = 'comprehension' then
  begin
    if Truthy(F(N, 'is_async')) then
      Write(' async for ')
    else
      Write(' for ');
    { the target needs no brackets, but a conditional expression after "in" or
      "if" does }
    SetPrec(PREC_TUPLE, F(N, 'target'));
    Traverse(F(N, 'target'));
    Write(' in ');
    SetPrec(PrecNext(PREC_TEST), F(N, 'iter'));
    SetPrecList(PrecNext(PREC_TEST), F(N, 'ifs'));
    Traverse(F(N, 'iter'));
    L := F(N, 'ifs');
    for I := 0 to High(L.Items) do
    begin
      Write(' if ');
      Traverse(L.Items[I]);
    end;
  end
  else if T = 'IfExp' then
  begin
    Opened := RequireParens(PREC_TEST, N);
    SetPrec(PrecNext(PREC_TEST), F(N, 'body'));
    SetPrec(PrecNext(PREC_TEST), F(N, 'test'));
    Traverse(F(N, 'body'));
    Write(' if ');
    Traverse(F(N, 'test'));
    Write(' else ');
    SetPrec(PREC_TEST, F(N, 'orelse'));
    Traverse(F(N, 'orelse'));
    CloseParens(Opened);
  end
  else if T = 'Set' then
  begin
    if Truthy(F(N, 'elts')) then
    begin
      Write('{');
      InterleaveComma(F(N, 'elts'));
      Write('}');
    end
    else
      { empty braces would be a dict, so an empty set unpacks an empty tuple }
      Write('{*()}');
  end
  else if T = 'Dict' then
    VisitDict(N)
  else if T = 'Tuple' then
  begin
    { an empty tuple always needs its brackets }
    Opened := (Length(F(N, 'elts').Items) = 0) or
      (GetPrec(N) > PREC_TUPLE);
    if Opened then
      Write('(');
    ItemsView(F(N, 'elts'));
    CloseParens(Opened);
  end
  else if T = 'UnaryOp' then
  begin
    Idx := OpIndex(UNOP_NAMES, NodeTypeOf(F(N, 'op')));
    Op := UNOP_TEXT[Idx];
    P := UNOP_PREC[Idx];
    Opened := RequireParens(P, N);
    Write(Op);
    { only "not" is a word and needs a space }
    if P <> PREC_FACTOR then
      Write(' ');
    SetPrec(P, F(N, 'operand'));
    Traverse(F(N, 'operand'));
    CloseParens(Opened);
  end
  else if T = 'BinOp' then
  begin
    Idx := OpIndex(BINOP_NAMES, NodeTypeOf(F(N, 'op')));
    Op := BINOP_TEXT[Idx];
    P := BINOP_PREC[Idx];
    Opened := RequireParens(P, N);
    { "**" groups from the right and the others from the left, so the other
      side needs brackets for an equal operator }
    if Op = '**' then
    begin
      LeftP := PrecNext(P);
      RightP := P;
    end
    else
    begin
      LeftP := P;
      RightP := PrecNext(P);
    end;
    SetPrec(LeftP, F(N, 'left'));
    Traverse(F(N, 'left'));
    Write(' ' + Op + ' ');
    SetPrec(RightP, F(N, 'right'));
    Traverse(F(N, 'right'));
    CloseParens(Opened);
  end
  else if T = 'Compare' then
  begin
    { "a < b < c" is one node, so an inner comparison needs brackets }
    Opened := RequireParens(PREC_CMP, N);
    SetPrec(PrecNext(PREC_CMP), F(N, 'left'));
    SetPrecList(PrecNext(PREC_CMP), F(N, 'comparators'));
    Traverse(F(N, 'left'));
    Ops := F(N, 'ops');
    L := F(N, 'comparators');
    for I := 0 to High(Ops.Items) do
    begin
      if I > High(L.Items) then
        Break;
      Write(' ' + CMPOP_TEXT[OpIndex(CMPOP_NAMES,
        NodeTypeOf(Ops.Items[I]))] + ' ');
      Traverse(L.Items[I]);
    end;
    CloseParens(Opened);
  end
  else if T = 'BoolOp' then
  begin
    if NodeTypeOf(F(N, 'op')) = 'And' then
    begin
      Op := 'and';
      P := PREC_AND;
    end
    else if NodeTypeOf(F(N, 'op')) = 'Or' then
    begin
      Op := 'or';
      P := PREC_OR;
    end
    else
      raise EPyKeyError.Create('''' + NodeTypeOf(F(N, 'op')) + '''');
    Opened := RequireParens(P, N);
    L := F(N, 'values');
    for I := 0 to High(L.Items) do
    begin
      if I > 0 then
        Write(' ' + Op + ' ');
      { each operand asks for more, so a nested one of the same kind keeps its
        brackets }
      P := PrecNext(P);
      SetPrec(P, L.Items[I]);
      Traverse(L.Items[I]);
    end;
    CloseParens(Opened);
  end
  else if T = 'Attribute' then
  begin
    V := F(N, 'value');
    SetPrec(PREC_ATOM, V);
    Traverse(V);
    { "1.real" would read as a float, so a space goes before the dot }
    if (NodeTypeOf(V) = 'Constant') and
      (((F(V, 'value').Kind = jkNumber) and F(V, 'value').IsInt and
      (CKindOfNode(V) = '')) or (CKindOfNode(V) = 'bigint') or
      (F(V, 'value').Kind = jkBool)) then
      Write(' ');
    Write('.');
    Write(F(N, 'attr').StringValue);
  end
  else if T = 'Call' then
  begin
    SetPrec(PREC_ATOM, F(N, 'func'));
    Traverse(F(N, 'func'));
    { positional arguments first, then keywords }
    Write('(');
    Comma := False;
    L := F(N, 'args');
    for I := 0 to High(L.Items) do
    begin
      if Comma then
        Write(', ')
      else
        Comma := True;
      Traverse(L.Items[I]);
    end;
    L := F(N, 'keywords');
    for I := 0 to High(L.Items) do
    begin
      if Comma then
        Write(', ')
      else
        Comma := True;
      Traverse(L.Items[I]);
    end;
    Write(')');
  end
  else if T = 'Subscript' then
  begin
    SetPrec(PREC_ATOM, F(N, 'value'));
    Traverse(F(N, 'value'));
    Write('[');
    Sl := F(N, 'slice');
    { "a[1, 2]" needs no brackets around the tuple }
    if (NodeTypeOf(Sl) = 'Tuple') and Truthy(F(Sl, 'elts')) then
      ItemsView(F(Sl, 'elts'))
    else
      Traverse(Sl);
    Write(']');
  end
  else if T = 'Starred' then
  begin
    Write('*');
    SetPrec(PREC_EXPR, F(N, 'value'));
    Traverse(F(N, 'value'));
  end
  else if T = 'Slice' then
  begin
    Lower := F(N, 'lower');
    Upper := F(N, 'upper');
    Step := F(N, 'step');
    if Truthy(Lower) then
      Traverse(Lower);
    Write(':');
    if Truthy(Upper) then
      Traverse(Upper);
    if Truthy(Step) then
    begin
      Write(':');
      Traverse(Step);
    end;
  end
  else if T = 'Match' then
  begin
    Fill('match ');
    Traverse(F(N, 'subject'));
    BlockOpen;
    L := F(N, 'cases');
    for I := 0 to High(L.Items) do
      Traverse(L.Items[I]);
    BlockClose;
  end
  else if T = 'arg' then
  begin
    Write(F(N, 'arg').StringValue);
    if Truthy(F(N, 'annotation')) then
    begin
      Write(': ');
      Traverse(F(N, 'annotation'));
    end;
  end
  else if T = 'arguments' then
    VisitArguments(N)
  else if T = 'keyword' then
  begin
    { a keyword without a name is "**mapping" }
    if F(N, 'arg').Kind = jkNull then
      Write('**')
    else
    begin
      Write(F(N, 'arg').StringValue);
      Write('=');
    end;
    Traverse(F(N, 'value'));
  end
  else if T = 'Lambda' then
  begin
    Opened := RequireParens(PREC_TEST, N);
    Write('lambda');
    { write the parameters aside, because the space after "lambda" is only
      there when there are some }
    Saved := FSource;
    SavedCount := FCount;
    FSource := nil;
    FCount := 0;
    Traverse(F(N, 'args'));
    Buf := Joined;
    I := FCount;
    FSource := Saved;
    FCount := SavedCount;
    if I > 0 then
      Write(' ' + Buf);
    Write(': ');
    SetPrec(PREC_TEST, F(N, 'body'));
    Traverse(F(N, 'body'));
    CloseParens(Opened);
  end
  else if T = 'alias' then
  begin
    Write(F(N, 'name').StringValue);
    if Truthy(F(N, 'asname')) then
      Write(' as ' + F(N, 'asname').StringValue);
  end
  else if T = 'withitem' then
  begin
    Traverse(F(N, 'context_expr'));
    if Truthy(F(N, 'optional_vars')) then
    begin
      Write(' as ');
      Traverse(F(N, 'optional_vars'));
    end;
  end
  else if T = 'match_case' then
  begin
    Fill('case ');
    Traverse(F(N, 'pattern'));
    if Truthy(F(N, 'guard')) then
    begin
      Write(' if ');
      Traverse(F(N, 'guard'));
    end;
    BlockOpen;
    Traverse(F(N, 'body'));
    BlockClose;
  end
  else if T = 'MatchValue' then
    Traverse(F(N, 'value'))
  else if T = 'MatchSingleton' then
    WriteConstant(F(N, 'value'), '')
  else if T = 'MatchSequence' then
  begin
    Write('[');
    InterleaveComma(F(N, 'patterns'));
    Write(']');
  end
  else if T = 'MatchStar' then
  begin
    if F(N, 'name').Kind = jkNull then
      Write('*_')
    else
      Write('*' + F(N, 'name').StringValue);
  end
  else if T = 'MatchMapping' then
    VisitMatchMapping(N)
  else if T = 'MatchClass' then
    VisitMatchClass(N)
  else if T = 'MatchAs' then
  begin
    if F(N, 'name').Kind = jkNull then
      Write('_')
    else if F(N, 'pattern').Kind = jkNull then
      Write(F(N, 'name').StringValue)
    else
    begin
      Opened := RequireParens(PREC_TEST, N);
      SetPrec(PREC_BOR, F(N, 'pattern'));
      Traverse(F(N, 'pattern'));
      Write(' as ' + F(N, 'name').StringValue);
      CloseParens(Opened);
    end;
  end
  else if T = 'MatchOr' then
  begin
    Opened := RequireParens(PREC_BOR, N);
    SetPrecList(PrecNext(PREC_BOR), F(N, 'patterns'));
    L := F(N, 'patterns');
    for I := 0 to High(L.Items) do
    begin
      if I > 0 then
        Write(' | ');
      Traverse(L.Items[I]);
    end;
    CloseParens(Opened);
  end
  else
    GenericVisit(N);
end;

procedure TUnparser.Traverse(const N: TJsonValue);
var
  I: Integer;
begin
  if (N.Kind = jkArray) and not IsAstNode(N) then
  begin
    for I := 0 to High(N.Items) do
      Traverse(N.Items[I]);
    Exit;
  end;
  if not IsAstNode(N) then
    raise EAttributeError.CreateFmt(
      '''%s'' object has no attribute ''_fields''', [KindClassName(N)]);
  VisitNode(N);
end;

function TUnparser.Visit(const N: TJsonValue): string;
begin
  FSource := nil;
  FCount := 0;
  Traverse(N);
  Result := Joined;
end;

function AstUnparse(const Node: TJsonValue): string;
var
  U: TUnparser;
begin
  U := TUnparser.Create;
  try
    Result := U.Visit(Node);
  finally
    U.Free;
  end;
end;

end.
