unit Templates;

{ Templates in the language of Jinja: text with variables, conditions, loops,
  filters, macros and inheritance, filled in from a TJsonValue.

    Env := TTemplateEnv.Create;
    WriteLn(Env.RenderText('hostname (( name|upper ))', Data));

  with braces in place of the round brackets. The grammar, the rules for
  white space and the filters follow jinja2 3.1.6 (BSD-3-Clause,
  LICENSE-jinja2.txt), whose results the tests compare. It compiles
  templates to Python; here a tree of nodes is walked instead.

  There are: print, if/elif/else, for with else, a condition, loop and
  recursion, set (also as a block), with, macro, call, filter blocks, raw,
  include, import, from, extends, block with super() and scoped, comments;
  all operators; the tests; range, dict and namespace; the usual methods of
  str, dict and list; the filters that are listed at TRun.Filter.

  Adaptations:
    - Values are TJsonValue, so integers have 64 bits and dictionaries have
      strings as keys. Tuples are those of StringX.
    - AutoEscape is for all templates of an environment, as autoescape=True.
    - upper, lower, title and capitalize change ASCII letters only.
    - What items() and keys() give is a list.
    - The error classes are ETemplateSyntax, ETemplateNotFound, EUndefined
      and, for everything else that Python raises, ETemplateError. A filter
      or test that does not exist is an error when it is used, and a macro
      ignores arguments that it has no use for.
    - A filter or test of one's own gets its arguments in a TTemplateArgs.

  Not ported: autoescape blocks, trans, do, break and continue (extensions
  of Jinja), line statements, other delimiters, the sandbox, bytecode
  caches, async, the filters pprint, random, urlize and xmlattr, lipsum,
  cycler and joiner. A template can call no method that is not listed here,
  but it can use much time and memory: do not run templates of strangers. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, StringX, FormatX, UrlParser, TextWrap;

type
  ETemplateError = class(Exception);
  ETemplateSyntax = class(ETemplateError)
  public
    Line: Integer;
    TemplateName: string;
  end;
  ETemplateNotFound = class(ETemplateError);
  EUndefined = class(ETemplateError);

  TTemplateValues = array of TJsonValue;

  { the arguments of a call }
  TTemplateArgs = record
    { by position; of a filter or test, the value itself comes first }
    Values: TTemplateValues;
    { by name }
    Names: TStringArray;
    Named: TTemplateValues;
    function Has(Index: Integer; const Name: string): Boolean;
    { given, and not None }
    function Given(Index: Integer; const Name: string): Boolean;
    function Value(Index: Integer; const Name: string): TJsonValue;
    function Text(Index: Integer; const Name, Default: string): string;
    function Int(Index: Integer; const Name: string; Default: Int64): Int64;
    function Bool(Index: Integer; const Name: string; Default: Boolean):
      Boolean;
  end;

  TTemplateFilter = function(const Args: TTemplateArgs): TJsonValue;
  TTemplateTest = function(const Args: TTemplateArgs): Boolean;

  TTemplateNode = class;
  TTemplateNodes = array of TTemplateNode;

  TNodeKind = (
    { expressions }
    nkConst, nkName, nkAttr, nkItem, nkSlice, nkList, nkTuple, nkDict,
    nkCall, nkFilter, nkTest, nkNeg, nkPos, nkNot, nkAnd, nkOr, nkBinary,
    nkCompare, nkCond,
    { statements }
    nkText, nkPrint, nkBody, nkIf, nkFor, nkSet, nkSetBlock, nkWith,
    nkMacro, nkCallBlock, nkFilterBlock, nkInclude, nkImport, nkFrom,
    nkExtends, nkBlock);

  { one node of a parsed template }
  TTemplateNode = class
  public
    Kind: TNodeKind;
    Line: Integer;
    Text: string;
    Value: TJsonValue;
    Kids: TTemplateNodes;
    { of a call: Kids[I + 1] belongs to Names[I], see Arguments }
    Names: TStringArray;
    { recursive, ignore missing, with context, scoped }
    Flag: Boolean;
    { without context, required }
    Flag2: Boolean;
    destructor Destroy; override;
    function Add(Kid: TTemplateNode): TTemplateNode;
  end;

  TTemplateEnv = class;

  TTemplate = class
  private
    FEnv: TTemplateEnv;
    FName: string;
    FRoot: TTemplateNode;
    FBlocks: TTemplateNodes;      { belong to the tree }
  public
    constructor Create(Env: TTemplateEnv; const Source: string;
      const Name: string = '');
    destructor Destroy; override;
    { Data is an object, whose members are the variables }
    function Render(const Data: TJsonValue): string;
    property Name: string read FName;
  end;

  { Environment, with its loader }
  TTemplateEnv = class
  private
    FNames, FSourceNames, FSources: TStringArray;
    FTemplates: array of TTemplate;
    FDirectory: string;
    FTrim, FLstrip, FKeepNewline, FStrict, FEscape: Boolean;
    FFilterNames, FTestNames, FGlobalNames: TStringArray;
    FFilters: array of TTemplateFilter;
    FTests: array of TTemplateTest;
    FGlobals: TTemplateValues;
  public
    destructor Destroy; override;
    { DictLoader }
    procedure AddTemplate(const Name, Source: string);
    { FileSystemLoader: templates that were not added are files below it }
    property Directory: string read FDirectory write FDirectory;
    { of the environment, which keeps and frees it }
    function GetTemplate(const Name: string): TTemplate;
    { a new object }
    function FromText(const Source: string): TTemplate;
    { get_template(name).render(data) }
    function Render(const Name: string; const Data: TJsonValue): string;
    function RenderText(const Source: string; const Data: TJsonValue):
      string;
    { these replace one of the same name }
    procedure AddFilter(const Name: string; Filter: TTemplateFilter);
    procedure AddTest(const Name: string; Test: TTemplateTest);
    procedure SetGlobal(const Name: string; const Value: TJsonValue);
    { change these before the first template is parsed }
    { no line is left by a tag that ends it }
    property TrimBlocks: Boolean read FTrim write FTrim;
    { no blanks are left before a tag that begins a line }
    property LstripBlocks: Boolean read FLstrip write FLstrip;
    property KeepTrailingNewline: Boolean read FKeepNewline
      write FKeepNewline;
    { StrictUndefined: any use of a missing variable is an error }
    property StrictUndefined: Boolean read FStrict write FStrict;
    { for HTML: < > & and quotes in values are escaped unless marked safe }
    property AutoEscape: Boolean read FEscape write FEscape;
  end;

{ one template and one set of values }
function RenderTemplate(const Source: string; const Data: TJsonValue):
  string;
{ text that AutoEscape leaves as it is (Markup) }
function SafeText(const Text: string): TJsonValue;
function IsUndefined(const Value: TJsonValue): Boolean;
{ as Python prints it }
function TextOf(const Value: TJsonValue): string;

implementation

const
  UNDEFINED_TAG = #0'undefined ';
  MACRO_TAG = #0'macro';
  SPACE_TAG = #0'namespace';
  LOOP_TAG = #0'loop';
  WHITE = [' ', #9, #10, #11, #12, #13];

{ ---- Values ---- }

{ Undefined is null with a tag, a macro or namespace null with a tag and a
  number, a loop an object with a tag, safe text a string with IsInt }

function MakeUndefined(const Message: string): TJsonValue;
begin
  Result := Json.JsonNull;
  Result.StringValue := UNDEFINED_TAG + Message;
end;

function HasTag(const V: TJsonValue; const Tag: string): Boolean;
begin
  Result := (V.Kind in [jkNull, jkObject]) and (Copy(V.StringValue, 1,
    Length(Tag)) = Tag);
end;

function IsUndefined(const Value: TJsonValue): Boolean;
begin
  Result := (Value.Kind = jkNull) and HasTag(Value, UNDEFINED_TAG);
end;

function Tagged(const Tag: string; Number: Integer): TJsonValue;
begin
  Result := Json.JsonNull;
  Result.StringValue := Tag;
  Result.IntValue := Number;
end;

function SafeText(const Text: string): TJsonValue;
begin
  Result := Json.JsonString(Text);
  Result.IsInt := True;
end;

function IsSafe(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkString) and V.IsInt;
end;

function LikeText(const Text: string; const Model: TJsonValue): TJsonValue;
begin
  Result := Json.JsonString(Text);
  Result.IsInt := IsSafe(Model);
end;

procedure FailUndefined(const V: TJsonValue);
begin
  raise EUndefined.Create(Copy(V.StringValue, Length(UNDEFINED_TAG) + 1,
    MaxInt));
end;

procedure NeedValue(const V: TJsonValue);
begin
  if IsUndefined(V) then
    FailUndefined(V);
end;

procedure Fail(const Message: string);
begin
  raise ETemplateError.Create(Message);
end;

function TextOf(const Value: TJsonValue): string;
begin
  case Value.Kind of
    jkString: Result := Value.StringValue;
    jkNull:
      if IsUndefined(Value) then
        Result := ''
      else if Value.StringValue <> '' then
        Result := '<' + Copy(Value.StringValue, 2, MaxInt) + '>'
      else
        Result := 'None';
  else
    Result := StringX.PythonStrOf(Value);
  end;
end;

function TypeName(const V: TJsonValue): string;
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
    jkArray:
      if StringX.IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
  else
    Result := 'dict';
  end;
end;

function EscapeText(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    case C of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      '"': Result := Result + '&#34;';
      '''': Result := Result + '&#39;';
    else
      Result := Result + C;
    end;
end;

function Escaped(const V: TJsonValue): string;
begin
  Result := TextOf(V);
  if not IsSafe(V) then
    Result := EscapeText(Result);
end;

{ to go into a text that is like Model }
function TextFor(const V, Model: TJsonValue): string;
begin
  if IsSafe(Model) then
    Result := Escaped(V)
  else
    Result := TextOf(V);
end;

procedure Append(var List: TTemplateValues; const Value: TJsonValue);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Value;
end;

procedure AppendName(var List: TStringArray; const Name: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Name;
end;

function ItemsOf(const V: TJsonValue): TTemplateValues;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I];
end;

{ the characters of UTF-8 }
function CharsOf(const S: string): TStringArray;
var
  I, N, L: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    L := 1;
    if Ord(S[I]) >= $C0 then
      while (L < 4) and (I + L <= Length(S)) and
        (Ord(S[I + L]) and $C0 = $80) do
        Inc(L);
    Result[N] := Copy(S, I, L);
    Inc(N);
    Inc(I, L);
  end;
  SetLength(Result, N);
end;

function CharCount(const S: string): Integer;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    if Ord(C) and $C0 <> $80 then
      Inc(Result);
end;

{ what a for loop runs over }
function Iterate(const V: TJsonValue): TTemplateValues;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  case V.Kind of
    jkArray: Result := ItemsOf(V);
    jkObject, jkString:
      begin
        if V.Kind = jkObject then
          Parts := V.Keys
        else
          Parts := CharsOf(V.StringValue);
        SetLength(Result, Length(Parts));
        for I := 0 to High(Parts) do
          Result[I] := Json.JsonString(Parts[I]);
      end;
  else
    if not IsUndefined(V) then
      Fail('''' + TypeName(V) + ''' object is not iterable');
  end;
end;

function Truthy(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := (V.StringValue <> '') and not IsUndefined(V);
    jkBool: Result := V.BoolValue;
    jkNumber:
      if V.IsInt then
        Result := V.IntValue <> 0
      else
        Result := V.NumberValue <> 0;
    jkString: Result := V.StringValue <> '';
    jkArray: Result := Length(V.Items) > 0;
  else
    Result := Length(V.Keys) > 0;
  end;
end;

function IsNumber(const V: TJsonValue): Boolean;
begin
  Result := V.Kind in [jkNumber, jkBool];
end;

function IsWhole(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or ((V.Kind = jkNumber) and V.IsInt);
end;

function WholeOf(const V: TJsonValue): Int64;
begin
  NeedValue(V);
  Result := 0;
  case V.Kind of
    jkBool: Result := Ord(V.BoolValue);
    jkNumber:
      if V.IsInt then
        Result := V.IntValue
      else
        Result := Trunc(V.NumberValue);
  else
    Fail('an integer is required, not ' + TypeName(V));
  end;
end;

function RealOf(const V: TJsonValue): Double;
begin
  NeedValue(V);
  Result := 0;
  if IsWhole(V) then
    Result := WholeOf(V)
  else if V.Kind = jkNumber then
    Result := V.NumberValue
  else
    Fail('a number is required, not ' + TypeName(V));
end;

function FindName(const Names: TStringArray; const Name: string): Integer;
begin
  Result := High(Names);
  while (Result >= 0) and (Names[Result] <> Name) do
    Dec(Result);
end;

procedure SetMember(var V: TJsonValue; const Key: string;
  const Value: TJsonValue);
var
  I: Integer;
begin
  I := FindName(V.Keys, Key);
  if I < 0 then
  begin
    I := Length(V.Keys);
    AppendName(V.Keys, Key);
  end;
  { this also parts V from other records with the same array }
  SetLength(V.Values, Length(V.Keys));
  V.Values[I] := Value;
end;

function Equal(const A, B: TJsonValue): Boolean;
var
  I, J: Integer;
begin
  if IsWhole(A) and IsWhole(B) then
    Exit(WholeOf(A) = WholeOf(B));
  if IsNumber(A) and IsNumber(B) then
    Exit(RealOf(A) = RealOf(B));
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    jkNull: Result := (IsUndefined(A) and IsUndefined(B)) or
      ((A.StringValue = B.StringValue) and (A.IntValue = B.IntValue));
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        if (Length(A.Items) <> Length(B.Items)) or (StringX.IsPyTuple(A) <>
          StringX.IsPyTuple(B)) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not Equal(A.Items[I], B.Items[I]) then
            Exit(False);
      end;
  else
    if Length(A.Keys) <> Length(B.Keys) then
      Exit(False);
    for I := 0 to High(A.Keys) do
    begin
      J := FindName(B.Keys, A.Keys[I]);
      if (J < 0) or not Equal(A.Values[I], B.Values[J]) then
        Exit(False);
    end;
  end;
end;

{ -1, 0 or 1 }
function Compare(const A, B: TJsonValue): Integer;
var
  I: Integer;
begin
  NeedValue(A);
  NeedValue(B);
  Result := 0;
  if IsNumber(A) and IsNumber(B) then
  begin
    if Equal(A, B) then
      Result := 0
    else if IsWhole(A) and IsWhole(B) then
      Result := 2 * Ord(WholeOf(A) > WholeOf(B)) - 1
    else
      Result := 2 * Ord(RealOf(A) > RealOf(B)) - 1;
  end
  else if (A.Kind = jkString) and (B.Kind = jkString) then
  begin
    I := CompareStr(A.StringValue, B.StringValue);
    Result := Ord(I > 0) - Ord(I < 0);
  end
  else if (A.Kind = jkArray) and (B.Kind = jkArray) and
    (StringX.IsPyTuple(A) = StringX.IsPyTuple(B)) then
  begin
    for I := 0 to High(A.Items) do
    begin
      if I > High(B.Items) then
        Exit(1);
      if not Equal(A.Items[I], B.Items[I]) then
        Exit(Compare(A.Items[I], B.Items[I]));
    end;
    Result := -Ord(Length(B.Items) > Length(A.Items));
  end
  else
    Fail('''<'' not supported between instances of ''' + TypeName(A) +
      ''' and ''' + TypeName(B) + '''');
end;

function Contains(const Item, Whole: TJsonValue): Boolean;
var
  V: TJsonValue;
begin
  Result := False;
  case Whole.Kind of
    jkString:
      begin
        if Item.Kind <> jkString then
          Fail('''in <string>'' requires string as left operand, not ' +
            TypeName(Item));
        Result := (Item.StringValue = '') or
          (Pos(Item.StringValue, Whole.StringValue) > 0);
      end;
    jkObject: Result := (Item.Kind = jkString) and
      (FindName(Whole.Keys, Item.StringValue) >= 0);
  else
    for V in Iterate(Whole) do
      if Equal(V, Item) then
        Exit(True);
  end;
end;

function FloorDiv(A, B: Int64): Int64;
begin
  Result := A div B;
  if (A mod B <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

{ a power that must fit an Int64 }
function WholePower(Base, Exponent: Int64): Int64;
var
  I: Int64;
begin
  if (Exponent > 0) and (Base >= -1) and (Base <= 1) then
  begin
    { these need no loop, however large the exponent is }
    if Odd(Exponent) then
      Exit(Base);
    Exit(Base * Base);
  end;
  Result := 1;
  for I := 1 to Exponent do
  begin
    if Abs(Double(Result)) * Abs(Double(Base)) > 9.2E18 then
      Fail('the number is too large');
    Result := Result * Base;
  end;
end;

function RealPower(Base, Exponent: Double): Double;
var
  I: Integer;
begin
  if Exponent = 0 then
    Exit(1);
  if Base = 0 then
  begin
    if Exponent < 0 then
      Fail('0.0 cannot be raised to a negative power');
    Exit(0);
  end;
  if (Frac(Exponent) = 0) and (Abs(Exponent) < 1024) then
  begin
    Result := 1;
    for I := 1 to Round(Abs(Exponent)) do
      Result := Result * Base;
    if Exponent < 0 then
      Result := 1 / Result;
    Exit;
  end;
  if Base < 0 then
    Fail('complex numbers are not supported');
  { a square root is exact on every processor, unlike Exp and Ln in Double }
  if (Frac(Exponent * 2) = 0) and (Abs(Exponent) < 512) then
  begin
    Result := RealPower(Base, Int(Exponent)) * Sqrt(Base);
    if Exponent < 0 then
      Result := RealPower(Base, Int(Exponent)) / Sqrt(Base);
    Exit;
  end;
  Result := Exp(Exponent * Ln(Base));
end;

{ Format % Values; safe text escapes what goes into it }
function Percent(const Format: TJsonValue; const Values: TTemplateValues):
  TJsonValue;
var
  Args: array of TFormatArg;
  I: Integer;
begin
  Args := nil;
  Result := Format;
  SetLength(Args, Length(Values));
  for I := 0 to High(Values) do
    if IsWhole(Values[I]) and (Values[I].Kind = jkNumber) then
      Args[I] := FormatX.FmtInt(Values[I].IntValue)
    else if Values[I].Kind = jkNumber then
      Args[I] := FormatX.FmtFloat(Values[I].NumberValue)
    else if IsSafe(Format) then
      Args[I] := FormatX.FmtStr(Escaped(Values[I]))
    else
      Args[I] := FormatX.FmtStr(TextOf(Values[I]));
  try
    Result.StringValue := FormatX.FormatPercent(Format.StringValue, Args);
  except
    on E: Exception do
      Fail(E.Message);
  end;
end;

{ + - * / // % ** }
function Arithmetic(const Op: string; const A, B: TJsonValue): TJsonValue;
var
  R, S: Double;
  X, Y: Int64;
  Values: TTemplateValues;
  V: TJsonValue;

  procedure Unsupported;
  begin
    Fail('unsupported operand type(s) for ' + Op + ': ''' + TypeName(A) +
      ''' and ''' + TypeName(B) + '''');
  end;

  function Listed(const Model: TJsonValue): TJsonValue;
  begin
    if StringX.IsPyTuple(Model) then
      Result := StringX.PyTuple(Values)
    else
      Result := Json.JsonArray(Values);
  end;

  function Times(const What: TJsonValue; Count: Int64): TJsonValue;
  var
    I, J, N: Integer;
  begin
    if What.Kind = jkString then
      Exit(LikeText(FormatX.FormatRepeat(What.StringValue, Count), What));
    if Count < 0 then
      Count := 0;
    N := Length(What.Items);
    SetLength(Values, N * Count);
    for I := 0 to Count - 1 do
      for J := 0 to N - 1 do
        Values[I * N + J] := What.Items[J];
    Result := Listed(What);
  end;

begin
  NeedValue(A);
  Values := nil;
  if (Op = '%') and (A.Kind = jkString) then
  begin
    if StringX.IsPyTuple(B) then
      Values := ItemsOf(B)
    else
      Append(Values, B);
    Exit(Percent(A, Values));
  end;
  NeedValue(B);
  if (Op = '+') and (A.Kind = jkString) and (B.Kind = jkString) then
  begin
    if IsSafe(A) or IsSafe(B) then
      Exit(SafeText(Escaped(A) + Escaped(B)));
    Exit(Json.JsonString(A.StringValue + B.StringValue));
  end;
  if (Op = '+') and (A.Kind = jkArray) and (B.Kind = jkArray) and
    (StringX.IsPyTuple(A) = StringX.IsPyTuple(B)) then
  begin
    Values := ItemsOf(A);
    for V in B.Items do
      Append(Values, V);
    Exit(Listed(A));
  end;
  if (Op = '*') and (A.Kind in [jkString, jkArray]) and IsWhole(B) then
    Exit(Times(A, WholeOf(B)));
  if (Op = '*') and (B.Kind in [jkString, jkArray]) and IsWhole(A) then
    Exit(Times(B, WholeOf(A)));
  if not (IsNumber(A) and IsNumber(B)) then
    Unsupported;
  R := RealOf(A);
  S := RealOf(B);
  if (S = 0) and ((Op = '/') or (Op = '//') or (Op = '%')) then
    Fail('division by zero');
  if IsWhole(A) and IsWhole(B) and (Op <> '/') and ((Op <> '**') or
    (S >= 0)) then
  begin
    X := WholeOf(A);
    Y := WholeOf(B);
    case Op of
      '+': X := X + Y;
      '-': X := X - Y;
      '*': X := X * Y;
      '//': X := FloorDiv(X, Y);
      '%': X := X - Y * FloorDiv(X, Y);
    else
      X := WholePower(X, Y);
    end;
    Exit(Json.JsonInt(X));
  end;
  case Op of
    '+': R := R + S;
    '-': R := R - S;
    '*': R := R * S;
    '/': R := R / S;
    '//': R := Int(R / S) - Ord(Frac(R / S) < 0);
    '%':
      begin
        R := R - S * Int(R / S);
        if (R <> 0) and ((R < 0) <> (S < 0)) then
          R := R + S;
      end;
  else
    R := RealPower(R, S);
  end;
  Result := Json.JsonNumber(R);
end;

{ ---- Arguments ---- }

function TTemplateArgs.Has(Index: Integer; const Name: string): Boolean;
begin
  Result := ((Index >= 0) and (Index <= High(Values))) or
    (FindName(Names, Name) >= 0);
end;

function TTemplateArgs.Value(Index: Integer; const Name: string):
  TJsonValue;
var
  I: Integer;
begin
  I := FindName(Names, Name);
  if I >= 0 then
    Exit(Named[I]);
  if (Index >= 0) and (Index <= High(Values)) then
    Exit(Values[Index]);
  Fail('missing argument ''' + Name + '''');
  Result := Json.JsonNull;
end;

function TTemplateArgs.Given(Index: Integer; const Name: string): Boolean;
begin
  Result := Has(Index, Name) and (Value(Index, Name).Kind <> jkNull);
end;

function TTemplateArgs.Text(Index: Integer; const Name, Default: string):
  string;
begin
  Result := Default;
  if Has(Index, Name) then
    Result := TextOf(Value(Index, Name));
end;

function TTemplateArgs.Int(Index: Integer; const Name: string;
  Default: Int64): Int64;
begin
  Result := Default;
  if Has(Index, Name) then
    Result := WholeOf(Value(Index, Name));
end;

function TTemplateArgs.Bool(Index: Integer; const Name: string;
  Default: Boolean): Boolean;
begin
  Result := Default;
  if Has(Index, Name) then
    Result := Truthy(Value(Index, Name));
end;

{ ---- Nodes ---- }

destructor TTemplateNode.Destroy;
var
  Kid: TTemplateNode;
begin
  for Kid in Kids do
    Kid.Free;
  inherited Destroy;
end;

function TTemplateNode.Add(Kid: TTemplateNode): TTemplateNode;
begin
  SetLength(Kids, Length(Kids) + 1);
  Kids[High(Kids)] := Kid;
  Result := Self;
end;

{ ---- Reading ---- }

type
  TTokenKind = (tkEof, tkData, tkPrintBegin, tkPrintEnd, tkBlockBegin,
    tkBlockEnd, tkName, tkString, tkInt, tkFloat, tkOp);
  TToken = record
    Kind: TTokenKind;
    Text: string;
    Line: Integer;
  end;

  { cuts a template into tokens and makes the tree of them }
  TReader = class
  private
    FEnv: TTemplateEnv;
    FTemplate: TTemplate;
    FNodes: TFPList;              { all, to free them after an error }
    FTokens: array of TToken;
    FCount, FPos: Integer;
    { ---- tokens ---- }
    FText: string;
    FAt, FLine: Integer;
    FLineStart: Boolean;
    procedure Error(const Message: string; Line: Integer);
    procedure AddToken(Kind: TTokenKind; const Text: string);
    function Looking(const Text: string; At: Integer): Boolean;
    procedure MoveTo(At: Integer);
    procedure AfterTag(Dash, Trimmed: Boolean);
    procedure AddText(Last: Integer; Mark: Char; MayStrip: Boolean);
    function RawTag(At: Integer; const Word: string; out Mark: Char):
      Integer;
    function MarkAt(At: Integer): Char;
    procedure ReadString;
    procedure ReadNumber;
    procedure ReadTag(const Closing: string; EndKind: TTokenKind);
    procedure ReadRaw(At: Integer; Mark: Char);
    procedure Split(const Source: string);
    { ---- the grammar ---- }
    function NewNode(Kind: TNodeKind; Line: Integer;
      const Text: string = ''): TTemplateNode;
    function Peek: TToken;
    function Take: TToken;
    function IsOp(const Op: string): Boolean;
    function IsWord(const Word: string): Boolean;
    function SkipOp(const Op: string): Boolean;
    function SkipWord(const Word: string): Boolean;
    procedure NeedOp(const Op: string);
    procedure NeedWord(const Word: string);
    function NeedName: string;
    procedure NeedBlockEnd;
    procedure Unexpected;
    function Expression: TTemplateNode;
    function OrExpr: TTemplateNode;
    function AndExpr: TTemplateNode;
    function NotExpr: TTemplateNode;
    function CompareExpr: TTemplateNode;
    function SumExpr: TTemplateNode;
    function ConcatExpr: TTemplateNode;
    function ProductExpr: TTemplateNode;
    function PowerExpr: TTemplateNode;
    function Unary(WithFilter: Boolean = True): TTemplateNode;
    function Primary: TTemplateNode;
    function Postfix(Node: TTemplateNode): TTemplateNode;
    { AtOnce: the first name comes without its bar }
    function Filters(Node: TTemplateNode; AtOnce: Boolean = False):
      TTemplateNode;
    function TestExpr(Node: TTemplateNode): TTemplateNode;
    function Subscript(Node: TTemplateNode): TTemplateNode;
    procedure Arguments(Node: TTemplateNode);
    { with commas; NoCondition for the list of a for loop }
    function TupleExpr(NoCondition: Boolean = False;
      Parens: Boolean = False): TTemplateNode;
    function Target: TTemplateNode;
    { until one of these tags, whose name is then taken }
    function Body(const EndTags: array of string; out Ended: string):
      TTemplateNode;
    function Statement: TTemplateNode;
    procedure MacroHead(Node: TTemplateNode);
    { with context, without context }
    function ContextWords(Default: Boolean): Boolean;
  end;

procedure TReader.Error(const Message: string; Line: Integer);
var
  E: ETemplateSyntax;
begin
  E := ETemplateSyntax.Create(Message + ' (line ' + IntToStr(Line) + ')');
  E.Line := Line;
  E.TemplateName := FTemplate.FName;
  raise E;
end;

procedure TReader.AddToken(Kind: TTokenKind; const Text: string);
begin
  if FCount = Length(FTokens) then
    SetLength(FTokens, 2 * FCount + 32);
  FTokens[FCount].Kind := Kind;
  FTokens[FCount].Text := Text;
  FTokens[FCount].Line := FLine;
  Inc(FCount);
end;

function TReader.Looking(const Text: string; At: Integer): Boolean;
begin
  Result := Copy(FText, At, Length(Text)) = Text;
end;

procedure TReader.MoveTo(At: Integer);
var
  I: Integer;
begin
  for I := FAt to At - 1 do
    if FText[I] = #10 then
      Inc(FLine);
  FAt := At;
end;

{ '-' or '+' of a tag, or a blank }
function TReader.MarkAt(At: Integer): Char;
begin
  Result := ' ';
  if (At <= Length(FText)) and (FText[At] in ['-', '+']) then
    Result := FText[At];
end;

{ what of the white space behind a tag goes with it }
procedure TReader.AfterTag(Dash, Trimmed: Boolean);
var
  Q: Integer;
begin
  Q := FAt;
  if Dash then
    while (Q <= Length(FText)) and (FText[Q] in WHITE) do
      Inc(Q)
  else if Trimmed and Looking(#10, Q) then
    Inc(Q);
  FLineStart := (Q > FAt) and (FText[Q - 1] = #10);
  MoveTo(Q);
end;

{ the text before a tag that begins behind Last }
procedure TReader.AddText(Last: Integer; Mark: Char; MayStrip: Boolean);
var
  T: string;
  L, I: Integer;
begin
  T := Copy(FText, FAt, Last - FAt + 1);
  if Mark = '-' then
    while (T <> '') and (T[Length(T)] in WHITE) do
      SetLength(T, Length(T) - 1)
  else if (Mark <> '+') and FEnv.FLstrip and MayStrip then
  begin
    L := LastDelimiter(#10, T);
    if (L > 0) or FLineStart then
    begin
      I := Length(T);
      while (I > L) and (T[I] in WHITE) do
        Dec(I);
      if I = L then
        SetLength(T, L);
    end;
  end;
  if T <> '' then
    AddToken(tkData, T);
  MoveTo(Last + 1);
end;

{ where a tag that has only this word ends, or 0; Mark is that at its end }
function TReader.RawTag(At: Integer; const Word: string; out Mark: Char):
  Integer;

  procedure SkipWhite;
  begin
    while (At <= Length(FText)) and (FText[At] in WHITE) do
      Inc(At);
  end;

begin
  Mark := ' ';
  Inc(At, 2 + Ord(MarkAt(At + 2) <> ' '));
  SkipWhite;
  if not Looking(Word, At) then
    Exit(0);
  Inc(At, Length(Word));
  SkipWhite;
  Mark := MarkAt(At);
  Inc(At, Ord(Mark <> ' '));
  if not Looking('%}', At) then
    Exit(0);
  Result := At + 2;
end;

{ UTF8Encode gives a text of another code page on Windows }
function Utf8Of(Code: Integer): string;
begin
  if Code < $80 then
    Result := Chr(Code)
  else if Code < $800 then
    Result := Chr($C0 or Code shr 6) + Chr($80 or Code and $3F)
  else
    Result := Chr($E0 or Code shr 12) + Chr($80 or Code shr 6 and $3F) +
      Chr($80 or Code and $3F);
end;

procedure TReader.ReadString;
var
  Quote: Char;
  Start, P, Code, Digits: Integer;
  Text: string;
begin
  Start := FAt;
  P := Start + 1;
  Quote := FText[Start];
  Text := '';
  while (P <= Length(FText)) and (FText[P] <> Quote) do
  begin
    if (FText[P] = '\') and (P < Length(FText)) then
    begin
      Inc(P);
      case FText[P] of
        'n': Text := Text + #10;
        't': Text := Text + #9;
        'r': Text := Text + #13;
        'a': Text := Text + #7;
        'b': Text := Text + #8;
        'f': Text := Text + #12;
        'v': Text := Text + #11;
        '0': Text := Text + #0;
        '\', '''', '"': Text := Text + FText[P];
        #10: ;
        'x', 'u':
          begin
            Digits := 2;
            if FText[P] = 'u' then
              Digits := 4;
            if not TryStrToInt('$' + Copy(FText, P + 1, Digits), Code) then
              Error('bad escape in a string', FLine);
            Text := Text + Utf8Of(Code);
            Inc(P, Digits);
          end;
      else
        Text := Text + '\' + FText[P];
      end;
    end
    else
      Text := Text + FText[P];
    Inc(P);
  end;
  if P > Length(FText) then
    Error('unexpected char ' + StringX.PythonReprStr(Quote), FLine);
  AddToken(tkString, Text);
  MoveTo(P + 1);
end;

procedure TReader.ReadNumber;
const
  DIGITS = ['0'..'9', '_'];
var
  Q: Integer;
  Text: string;
  Kind: TTokenKind;

  function At(P: Integer): Char;
  begin
    Result := #0;
    if P <= Length(FText) then
      Result := FText[P];
  end;

begin
  Q := FAt;
  Kind := tkInt;
  if (At(Q) = '0') and (At(Q + 1) in ['x', 'X', 'o', 'O', 'b', 'B']) then
  begin
    Inc(Q, 2);
    while At(Q) in DIGITS + ['a'..'f', 'A'..'F'] do
      Inc(Q);
    Text := Copy(FText, FAt + 2, Q - FAt - 2);
    case At(FAt + 1) of
      'x', 'X': Text := '$' + Text;
      'o', 'O': Text := '&' + Text;
    else
      Text := '%' + Text;
    end;
  end
  else
  begin
    while At(Q) in DIGITS do
      Inc(Q);
    if (At(Q) = '.') and (At(Q + 1) in ['0'..'9']) then
    begin
      Kind := tkFloat;
      Inc(Q);
      while At(Q) in DIGITS do
        Inc(Q);
    end;
    if (At(Q) in ['e', 'E']) and ((At(Q + 1) in ['0'..'9']) or
      ((At(Q + 1) in ['+', '-']) and (At(Q + 2) in ['0'..'9']))) then
    begin
      Kind := tkFloat;
      Inc(Q, 2);
      while At(Q) in DIGITS do
        Inc(Q);
    end;
    Text := Copy(FText, FAt, Q - FAt);
  end;
  AddToken(Kind, StringReplace(Text, '_', '', [rfReplaceAll]));
  FAt := Q;
end;

{ the inside of a tag, and its end }
procedure TReader.ReadTag(const Closing: string; EndKind: TTokenKind);
const
  WIDE: array[0..5] of string = ('//', '**', '==', '!=', '>=', '<=');
  LETTERS = ['a'..'z', 'A'..'Z', '_', #128..#255];
var
  Open, Op: string;
  Q, I, Start: Integer;
  Mark: Char;
begin
  Open := '';
  Start := FLine;
  repeat
    Q := FAt;
    while (Q <= Length(FText)) and (FText[Q] in WHITE) do
      Inc(Q);
    MoveTo(Q);
    if Q > Length(FText) then
      Error('unexpected end of template', Start);
    if Open = '' then
    begin
      Mark := MarkAt(Q);
      if (Mark = '+') and (EndKind = tkPrintEnd) then
        Mark := ' ';
      if Looking(Closing, Q + Ord(Mark <> ' ')) then
      begin
        AddToken(EndKind, '');
        Inc(FAt, Length(Closing) + Ord(Mark <> ' '));
        AfterTag(Mark = '-', (Mark = ' ') and FEnv.FTrim and
          (EndKind = tkBlockEnd));
        Exit;
      end;
    end;
    case FText[Q] of
      '0'..'9': ReadNumber;
      '"', '''': ReadString;
      '+', '-', '/', '*', '%', '~', '(', ')', '[', ']', '{', '}', '=', '!',
        '<', '>', '.', ':', '|', ',', ';':
        begin
          Op := FText[Q];
          for I := 0 to High(WIDE) do
            if Looking(WIDE[I], Q) then
              Op := WIDE[I];
          case Op of
            '!': Error('unexpected char ''!''', FLine);
            '(', '[', '{': Open := Open + Op;
            ')', ']', '}':
              begin
                if (Open = '') or (Pos(Open[Length(Open)] + Op, '()[]{}') =
                  0) then
                  Error('unexpected ''' + Op + '''', FLine);
                SetLength(Open, Length(Open) - 1);
              end;
          end;
          AddToken(tkOp, Op);
          Inc(FAt, Length(Op));
        end;
    else
      if not (FText[Q] in LETTERS) then
        Error('unexpected char ' + StringX.PythonReprStr(FText[Q]), FLine);
      while (Q <= Length(FText)) and (FText[Q] in LETTERS + ['0'..'9']) do
        Inc(Q);
      AddToken(tkName, Copy(FText, FAt, Q - FAt));
      FAt := Q;
    end;
  until False;
end;

{ from the end of the raw tag to that of its endraw }
procedure TReader.ReadRaw(At: Integer; Mark: Char);
var
  Q, EndAt, Start: Integer;
begin
  Start := FLine;
  MoveTo(At);
  AfterTag(Mark = '-', False);
  Q := FAt;
  EndAt := 0;
  repeat
    Q := Pos('{%', FText, Q);
    if Q = 0 then
      Error('Missing end of raw directive', Start);
    EndAt := RawTag(Q, 'endraw', Mark);
    if EndAt = 0 then
      Inc(Q, 2);
  until EndAt > 0;
  AddText(Q - 1, MarkAt(Q + 2), True);
  MoveTo(EndAt);
  AfterTag(Mark = '-', (Mark = ' ') and FEnv.FTrim);
end;

procedure TReader.Split(const Source: string);
var
  Q, EndAt: Integer;
  Mark: Char;
begin
  FText := AdjustLineBreaks(Source, tlbsLF);
  if not FEnv.FKeepNewline and (FText <> '') and
    (FText[Length(FText)] = #10) then
    SetLength(FText, Length(FText) - 1);
  FAt := 1;
  FLine := 1;
  FLineStart := True;
  while FAt <= Length(FText) do
  begin
    Q := FAt;
    while (Q < Length(FText)) and not ((FText[Q] = '{') and (FText[Q + 1] in
      ['{', '%', '#'])) do
      Inc(Q);
    if Q >= Length(FText) then
    begin
      AddToken(tkData, Copy(FText, FAt, MaxInt));
      Break;
    end;
    AddText(Q - 1, MarkAt(Q + 2), FText[Q + 1] <> '{');
    FLineStart := False;
    case FText[Q + 1] of
      '#':
        begin
          EndAt := Pos('#}', FText, Q + 2);
          if EndAt = 0 then
            Error('Missing end of comment tag', FLine);
          Mark := MarkAt(EndAt - 1);
          MoveTo(EndAt + 2);
          AfterTag(Mark = '-', (Mark = ' ') and FEnv.FTrim);
        end;
      '{':
        begin
          AddToken(tkPrintBegin, '');
          FAt := Q + 2 + Ord(MarkAt(Q + 2) <> ' ');
          ReadTag('}}', tkPrintEnd);
        end;
      '%':
        begin
          EndAt := RawTag(Q, 'raw', Mark);
          if EndAt > 0 then
            ReadRaw(EndAt, Mark)
          else
          begin
            AddToken(tkBlockBegin, '');
            FAt := Q + 2 + Ord(MarkAt(Q + 2) <> ' ');
            ReadTag('%}', tkBlockEnd);
          end;
        end;
    end;
  end;
  { two, so that one may look one further }
  AddToken(tkEof, '');
  AddToken(tkEof, '');
end;

{ ---- Expressions ---- }

function TReader.NewNode(Kind: TNodeKind; Line: Integer;
  const Text: string): TTemplateNode;
begin
  Result := TTemplateNode.Create;
  FNodes.Add(Result);
  Result.Kind := Kind;
  Result.Line := Line;
  Result.Text := Text;
end;

function TReader.Peek: TToken;
begin
  Result := FTokens[FPos];
end;

function TReader.Take: TToken;
begin
  Result := FTokens[FPos];
  if Result.Kind <> tkEof then
    Inc(FPos);
end;

procedure TReader.Unexpected;
begin
  case FTokens[FPos].Kind of
    tkEof: Error('unexpected end of template', FTokens[FPos].Line);
    tkPrintEnd, tkBlockEnd:
      Error('Expected an expression, got the end of the tag',
        FTokens[FPos].Line);
  else
    Error('unexpected ''' + FTokens[FPos].Text + '''', FTokens[FPos].Line);
  end;
end;

function TReader.IsOp(const Op: string): Boolean;
begin
  Result := (FTokens[FPos].Kind = tkOp) and (FTokens[FPos].Text = Op);
end;

function TReader.IsWord(const Word: string): Boolean;
begin
  Result := (FTokens[FPos].Kind = tkName) and (FTokens[FPos].Text = Word);
end;

function TReader.SkipOp(const Op: string): Boolean;
begin
  Result := IsOp(Op);
  if Result then
    Inc(FPos);
end;

function TReader.SkipWord(const Word: string): Boolean;
begin
  Result := IsWord(Word);
  if Result then
    Inc(FPos);
end;

procedure TReader.NeedOp(const Op: string);
begin
  if not SkipOp(Op) then
    Unexpected;
end;

procedure TReader.NeedWord(const Word: string);
begin
  if not SkipWord(Word) then
    Unexpected;
end;

function TReader.NeedName: string;
begin
  if FTokens[FPos].Kind <> tkName then
    Unexpected;
  Result := Take.Text;
end;

procedure TReader.NeedBlockEnd;
begin
  if FTokens[FPos].Kind <> tkBlockEnd then
    Unexpected;
  Take;
end;

{ a if b else c: the condition is the first of the three }
function TReader.Expression: TTemplateNode;
var
  First: TTemplateNode;
begin
  Result := OrExpr;
  while SkipWord('if') do
  begin
    First := Result;
    Result := NewNode(nkCond, First.Line).Add(OrExpr).Add(First);
    if SkipWord('else') then
      Result.Add(Expression());
  end;
end;

function TReader.OrExpr: TTemplateNode;
begin
  Result := AndExpr;
  while SkipWord('or') do
    Result := NewNode(nkOr, Result.Line).Add(Result).Add(AndExpr);
end;

function TReader.AndExpr: TTemplateNode;
begin
  Result := NotExpr;
  while SkipWord('and') do
    Result := NewNode(nkAnd, Result.Line).Add(Result).Add(NotExpr);
end;

function TReader.NotExpr: TTemplateNode;
begin
  if SkipWord('not') then
    Result := NewNode(nkNot, FTokens[FPos].Line).Add(NotExpr())
  else
    Result := CompareExpr;
end;

function TReader.CompareExpr: TTemplateNode;
var
  First: TTemplateNode;
  Op: string;
begin
  First := SumExpr;
  Result := First;
  repeat
    Op := '';
    if IsOp('==') or IsOp('!=') or IsOp('<') or IsOp('<=') or IsOp('>') or
      IsOp('>=') then
      Op := Take.Text
    else if SkipWord('in') then
      Op := 'in'
    else if IsWord('not') and (FTokens[FPos + 1].Kind = tkName) and
      (FTokens[FPos + 1].Text = 'in') then
    begin
      Inc(FPos, 2);
      Op := 'not in';
    end;
    if Op = '' then
      Exit;
    if Result = First then
      Result := NewNode(nkCompare, First.Line).Add(First);
    AppendName(Result.Names, Op);
    Result.Add(SumExpr);
  until False;
end;

function TReader.SumExpr: TTemplateNode;
begin
  Result := ConcatExpr;
  while IsOp('+') or IsOp('-') do
    Result := NewNode(nkBinary, Result.Line, Take.Text).Add(Result)
      .Add(ConcatExpr);
end;

function TReader.ConcatExpr: TTemplateNode;
begin
  Result := ProductExpr;
  while SkipOp('~') do
    Result := NewNode(nkBinary, Result.Line, '~').Add(Result)
      .Add(ProductExpr);
end;

function TReader.ProductExpr: TTemplateNode;
begin
  Result := PowerExpr;
  while IsOp('*') or IsOp('/') or IsOp('//') or IsOp('%') do
    Result := NewNode(nkBinary, Result.Line, Take.Text).Add(Result)
      .Add(PowerExpr);
end;

function TReader.PowerExpr: TTemplateNode;
begin
  Result := Unary;
  while SkipOp('**') do
    Result := NewNode(nkBinary, Result.Line, '**').Add(Result).Add(Unary);
end;

function TReader.Unary(WithFilter: Boolean): TTemplateNode;
begin
  if SkipOp('-') then
    Result := NewNode(nkNeg, FTokens[FPos].Line).Add(Unary(False))
  else if SkipOp('+') then
    Result := NewNode(nkPos, FTokens[FPos].Line).Add(Unary(False))
  else
    Result := Primary;
  Result := Postfix(Result);
  if WithFilter then
    Result := Filters(Result);
end;

function TReader.Primary: TTemplateNode;
var
  T: TToken;

  { a, b, c up to Closing, or a: b, c: d }
  procedure List(Node: TTemplateNode; const Closing: string; Pairs: Boolean);
  begin
    while not IsOp(Closing) do
    begin
      if Node.Kids <> nil then
        NeedOp(',');
      if IsOp(Closing) then
        Break;
      Node.Add(Expression);
      if not Pairs then
        Continue;
      NeedOp(':');
      Node.Add(Expression);
    end;
    NeedOp(Closing);
  end;

begin
  T := Peek;
  if not (T.Kind in [tkName, tkString, tkInt, tkFloat]) and not IsOp('(') and
    not IsOp('[') and not IsOp('{') then
    Unexpected;
  Take;
  if (T.Kind = tkOp) and (T.Text = '(') then
  begin
    Result := TupleExpr(False, True);
    NeedOp(')');
    Exit;
  end;
  Result := NewNode(nkConst, T.Line);
  case T.Kind of
    tkName:
      case T.Text of
        'true', 'True': Result.Value := Json.JsonBool(True);
        'false', 'False': Result.Value := Json.JsonBool(False);
        'none', 'None': Result.Value := Json.JsonNull;
      else
        Result.Kind := nkName;
        Result.Text := T.Text;
      end;
    tkString:
      begin
        Result.Text := T.Text;
        while FTokens[FPos].Kind = tkString do
          Result.Text := Result.Text + Take.Text;
        Result.Value := Json.JsonString(Result.Text);
      end;
    tkInt: Result.Value := Json.JsonInt(StrToInt64(T.Text));
    tkFloat: Result.Value := Json.JsonNumber(Json.PythonFloatParse(T.Text));
  else
    if T.Text = '[' then
    begin
      Result.Kind := nkList;
      List(Result, ']', False);
    end
    else
    begin
      Result.Kind := nkDict;
      List(Result, '}', True);
    end;
  end;
end;

function TReader.TupleExpr(NoCondition, Parens: Boolean): TTemplateNode;
var
  First: TTemplateNode;

  function One: TTemplateNode;
  begin
    if NoCondition then
      Result := OrExpr
    else
      Result := Expression;
  end;

begin
  if Parens and IsOp(')') then
    Exit(NewNode(nkTuple, FTokens[FPos].Line));
  First := One;
  if not IsOp(',') then
    Exit(First);
  Result := NewNode(nkTuple, First.Line).Add(First);
  while SkipOp(',') do
  begin
    if (FTokens[FPos].Kind in [tkPrintEnd, tkBlockEnd]) or IsOp(')') or
      IsWord('recursive') or (NoCondition and IsWord('if')) then
      Break;
    Result.Add(One);
  end;
end;

function TReader.Postfix(Node: TTemplateNode): TTemplateNode;
begin
  Result := Node;
  repeat
    if IsOp('.') or IsOp('[') then
      Result := Subscript(Result)
    else if IsOp('(') then
    begin
      Result := NewNode(nkCall, Result.Line).Add(Result);
      Arguments(Result);
    end
    else
      Exit;
  until False;
end;

function TReader.Subscript(Node: TTemplateNode): TTemplateNode;
var
  T: TToken;
  Parts: array[0..2] of TTemplateNode;
  I, N: Integer;
begin
  if SkipOp('.') then
  begin
    T := Peek;
    if not (T.Kind in [tkName, tkInt]) then
      Unexpected;
    Take;
    if T.Kind = tkName then
      Exit(NewNode(nkAttr, T.Line, T.Text).Add(Node));
    Result := NewNode(nkConst, T.Line);
    Result.Value := Json.JsonInt(StrToInt64(T.Text));
    Exit(NewNode(nkItem, T.Line).Add(Node).Add(Result));
  end;
  T := Take;
  for I := 0 to 2 do
    Parts[I] := nil;
  if IsOp(']') then
    Unexpected;
  N := 0;
  while not SkipOp(']') do
    if SkipOp(':') then
    begin
      Inc(N);
      if N > 2 then
        Error('unexpected '':''', T.Line);
    end
    else if Parts[N] = nil then
      Parts[N] := Expression
    else
      Unexpected;
  if N = 0 then
    Exit(NewNode(nkItem, T.Line).Add(Node).Add(Parts[0]));
  Result := NewNode(nkSlice, T.Line).Add(Node);
  for I := 0 to 2 do
    if Parts[I] = nil then
      Result.Add(NewNode(nkConst, T.Line))
    else
      Result.Add(Parts[I]);
end;

{ (a, b, name=c, *list, **dict): Names has '' for those by position, '*' and
  '**' for the last two }
procedure TReader.Arguments(Node: TTemplateNode);
var
  Name: string;
  Named: Boolean;
begin
  NeedOp('(');
  Named := False;
  while not IsOp(')') do
  begin
    if Node.Names <> nil then
    begin
      NeedOp(',');
      if IsOp(')') then
        Break;
    end;
    Name := '';
    if SkipOp('*') then
      Name := '*'
    else if SkipOp('**') then
      Name := '**'
    else if (FTokens[FPos].Kind = tkName) and (FTokens[FPos + 1].Kind =
      tkOp) and (FTokens[FPos + 1].Text = '=') then
    begin
      Name := Take.Text;
      Take;
    end;
    if (Name = '') and Named then
      Error('invalid syntax for function call expression',
        FTokens[FPos].Line);
    Named := Named or (Name <> '');
    AppendName(Node.Names, Name);
    Node.Add(Expression);
  end;
  NeedOp(')');
end;

function TReader.Filters(Node: TTemplateNode; AtOnce: Boolean):
  TTemplateNode;
var
  Name: string;
begin
  Result := Node;
  repeat
    if AtOnce or SkipOp('|') then
    begin
      AtOnce := False;
      Name := NeedName;
      while SkipOp('.') do
        Name := Name + '.' + NeedName;
      Result := NewNode(nkFilter, FTokens[FPos].Line, Name).Add(Result);
      if IsOp('(') then
        Arguments(Result);
    end
    else if IsWord('is') then
      Result := TestExpr(Result)
    else if IsOp('(') then
    begin
      Result := NewNode(nkCall, Result.Line).Add(Result);
      Arguments(Result);
    end
    else
      Exit;
  until False;
end;

function TReader.TestExpr(Node: TTemplateNode): TTemplateNode;
var
  Negated: Boolean;
  Name: string;
begin
  NeedWord('is');
  Negated := SkipWord('not');
  Name := NeedName;
  while SkipOp('.') do
    Name := Name + '.' + NeedName;
  Result := NewNode(nkTest, FTokens[FPos].Line, Name).Add(Node);
  if IsOp('(') then
    Arguments(Result)
  else if IsWord('is') then
    Error('You cannot chain multiple tests with is', FTokens[FPos].Line)
  else if (FTokens[FPos].Kind in [tkString, tkInt, tkFloat]) or IsOp('[') or
    IsOp('{') or ((FTokens[FPos].Kind = tkName) and not IsWord('else') and
    not IsWord('or') and not IsWord('and') and not IsWord('if')) then
  begin
    { one argument needs no parentheses }
    AppendName(Result.Names, '');
    Result.Add(Postfix(Primary));
  end;
  if Negated then
    Result := NewNode(nkNot, Result.Line).Add(Result);
end;

{ ---- Statements ---- }

{ a name, names, or an attribute of a namespace, which is in Names }
function TReader.Target: TTemplateNode;

  function One: TTemplateNode;
  begin
    if SkipOp('(') then
    begin
      Result := Target();
      NeedOp(')');
      Exit;
    end;
    Result := NewNode(nkName, FTokens[FPos].Line, NeedName);
    case Result.Text of
      'true', 'false', 'none', 'True', 'False', 'None':
        Error('can''t assign to ''const''', Result.Line);
    end;
    if SkipOp('.') then
    begin
      Result.Kind := nkAttr;
      AppendName(Result.Names, NeedName);
    end;
  end;

begin
  Result := One;
  if not IsOp(',') then
    Exit;
  Result := NewNode(nkTuple, Result.Line).Add(Result);
  while SkipOp(',') do
  begin
    if IsWord('in') or ((FTokens[FPos].Kind <> tkName) and not IsOp('('))
    then
      Break;
    Result.Add(One);
  end;
end;

function TReader.Body(const EndTags: array of string; out Ended: string):
  TTemplateNode;
var
  T: TToken;
  I: Integer;
begin
  Result := NewNode(nkBody, FTokens[FPos].Line);
  Ended := '';
  repeat
    T := Take;
    case T.Kind of
      tkEof:
        begin
          if Length(EndTags) > 0 then
            Error('Unexpected end of template. Jinja was looking for the ' +
              'tag ''' + EndTags[High(EndTags)] + '''', T.Line);
          Exit;
        end;
      tkData: Result.Add(NewNode(nkText, T.Line, T.Text));
      tkPrintBegin:
        begin
          Result.Add(NewNode(nkPrint, T.Line).Add(TupleExpr));
          if FTokens[FPos].Kind <> tkPrintEnd then
            Unexpected;
          Take;
        end;
    else
      if FTokens[FPos].Kind <> tkName then
        Error('tag name expected', T.Line);
      for I := 0 to High(EndTags) do
        if IsWord(EndTags[I]) then
        begin
          Ended := Take.Text;
          Exit;
        end;
      Result.Add(Statement);
    end;
  until False;
end;

{ (a, b=1): Names are the parameters, Kids[1..] the defaults of the last }
procedure TReader.MacroHead(Node: TTemplateNode);
begin
  NeedOp('(');
  while not IsOp(')') do
  begin
    if Node.Names <> nil then
      NeedOp(',');
    AppendName(Node.Names, NeedName);
    if SkipOp('=') then
      Node.Add(Expression)
    else if Length(Node.Kids) > 1 then
      Error('non-default argument follows default argument',
        FTokens[FPos].Line);
  end;
  NeedOp(')');
end;

function TReader.ContextWords(Default: Boolean): Boolean;
begin
  Result := Default;
  if (IsWord('with') or IsWord('without')) and
    (FTokens[FPos + 1].Text = 'context') then
  begin
    Result := Take.Text = 'with';
    Take;
  end;
end;

function TReader.Statement: TTemplateNode;
var
  Tag, Ended: string;
  Line: Integer;
  Part: TTemplateNode;
begin
  Line := FTokens[FPos].Line;
  Tag := Take.Text;
  Result := nil;
  Ended := '';
  case Tag of
    'if':
      begin
        { condition, body, condition, body, ..., body of else }
        Result := NewNode(nkIf, Line);
        repeat
          Result.Add(TupleExpr);
          NeedBlockEnd;
          Result.Add(Body(['elif', 'else', 'endif'], Ended));
        until Ended <> 'elif';
        if Ended = 'else' then
        begin
          NeedBlockEnd;
          Result.Add(Body(['endif'], Ended));
        end;
      end;
    'for':
      begin
        { target, list, condition or nil, body, body of else or nil }
        Result := NewNode(nkFor, Line).Add(Target);
        NeedWord('in');
        Result.Add(TupleExpr(True));
        Part := nil;
        if SkipWord('if') then
          Part := Expression;
        Result.Add(Part);
        Result.Flag := SkipWord('recursive');
        NeedBlockEnd;
        Result.Add(Body(['else', 'endfor'], Ended));
        Part := nil;
        if Ended = 'else' then
        begin
          NeedBlockEnd;
          Part := Body(['endfor'], Ended);
        end;
        Result.Add(Part);
      end;
    'set':
      begin
        Part := Target;
        if SkipOp('=') then
          Result := NewNode(nkSet, Line).Add(Part).Add(TupleExpr)
        else
        begin
          { target, filters around a hole, body }
          Result := NewNode(nkSetBlock, Line).Add(Part);
          Result.Add(Filters(NewNode(nkName, Line, #0)));
          NeedBlockEnd;
          Result.Add(Body(['endset'], Ended));
        end;
      end;
    'with':
      begin
        { target, value, ..., body }
        Result := NewNode(nkWith, Line);
        while FTokens[FPos].Kind <> tkBlockEnd do
        begin
          if Result.Kids <> nil then
            NeedOp(',');
          Result.Add(Target);
          NeedOp('=');
          Result.Add(Expression);
        end;
        NeedBlockEnd;
        Result.Add(Body(['endwith'], Ended));
      end;
    'macro':
      begin
        { body, defaults }
        Result := NewNode(nkMacro, Line, NeedName).Add(nil);
        MacroHead(Result);
        NeedBlockEnd;
        Result.Kids[0] := Body(['endmacro'], Ended);
      end;
    'call':
      begin
        { the macro of the body, the call }
        Part := NewNode(nkMacro, Line, 'caller').Add(nil);
        if IsOp('(') then
          MacroHead(Part);
        Result := NewNode(nkCallBlock, Line).Add(Part).Add(Expression);
        if Result.Kids[1].Kind <> nkCall then
          Error('expected call', Line);
        NeedBlockEnd;
        Part.Kids[0] := Body(['endcall'], Ended);
      end;
    'filter':
      begin
        Result := NewNode(nkFilterBlock, Line);
        Result.Add(Filters(NewNode(nkName, Line, #0), True));
        NeedBlockEnd;
        Result.Add(Body(['endfilter'], Ended));
      end;
    'include':
      begin
        Result := NewNode(nkInclude, Line).Add(Expression);
        if SkipWord('ignore') then
        begin
          NeedWord('missing');
          Result.Flag := True;
        end;
        Result.Flag2 := not ContextWords(True);
      end;
    'import':
      begin
        Result := NewNode(nkImport, Line).Add(Expression);
        NeedWord('as');
        Result.Text := NeedName;
        Result.Flag := ContextWords(False);
      end;
    'from':
      begin
        { Names: name, new name, name, new name }
        Result := NewNode(nkFrom, Line).Add(Expression);
        NeedWord('import');
        repeat
          Ended := NeedName;
          if Ended[1] = '_' then
            Error('names starting with an underline can not be imported',
              Line);
          AppendName(Result.Names, Ended);
          if SkipWord('as') then
            Ended := NeedName;
          AppendName(Result.Names, Ended);
        until not SkipOp(',');
        Result.Flag := ContextWords(False);
      end;
    'extends': Result := NewNode(nkExtends, Line).Add(Expression);
    'block':
      begin
        Result := NewNode(nkBlock, Line, NeedName);
        Result.Flag := SkipWord('scoped');
        Result.Flag2 := SkipWord('required');
        NeedBlockEnd;
        for Part in FTemplate.FBlocks do
          if Part.Text = Result.Text then
            Error('block ''' + Result.Text + ''' defined twice', Line);
        SetLength(FTemplate.FBlocks, Length(FTemplate.FBlocks) + 1);
        FTemplate.FBlocks[High(FTemplate.FBlocks)] := Result;
        Result.Add(Body(['endblock'], Ended));
        SkipWord(Result.Text);
      end;
  else
    Error('Encountered unknown tag ''' + Tag + '''.', Line);
  end;
  NeedBlockEnd;
end;

{ ---- What filters need ---- }

type
  TSortKey = record
    Key, Value: TJsonValue;
  end;
  TSortKeys = array of TSortKey;

{ stable, and so it is in reverse, as sorted() }
procedure SortKeys(var Keys: TSortKeys; Reverse: Boolean);
var
  Spare: TSortKeys;

  procedure Sort(Lo, Hi: Integer);
  var
    Mid, I, J, K, Order: Integer;
  begin
    if Hi <= Lo then
      Exit;
    Mid := (Lo + Hi) div 2;
    Sort(Lo, Mid);
    Sort(Mid + 1, Hi);
    I := Lo;
    J := Mid + 1;
    for K := Lo to Hi do
    begin
      Order := 0;
      if I > Mid then
        Order := -1
      else if J <= Hi then
      begin
        Order := Compare(Keys[J].Key, Keys[I].Key);
        if Reverse then
          Order := -Order;
      end;
      if Order < 0 then
      begin
        Spare[K] := Keys[J];
        Inc(J);
      end
      else
      begin
        Spare[K] := Keys[I];
        Inc(I);
      end;
    end;
    for K := Lo to Hi do
      Keys[K] := Spare[K];
  end;

begin
  Spare := nil;
  SetLength(Spare, Length(Keys));
  Sort(0, High(Keys));
end;

function ValuesOf(const Keys: TSortKeys): TJsonValue;
var
  I: Integer;
  Values: TTemplateValues;
begin
  Values := nil;
  SetLength(Values, Length(Keys));
  for I := 0 to High(Keys) do
    Values[I] := Keys[I].Value;
  Result := Json.JsonArray(Values);
end;

function IgnoringCase(const V: TJsonValue): TJsonValue;
begin
  Result := V;
  if V.Kind = jkString then
    Result.StringValue := LowerCase(V.StringValue);
end;

function PairsOf(const V: TJsonValue): TTemplateValues;
var
  I: Integer;
  Pair: array[0..1] of TJsonValue;
begin
  Result := nil;
  SetLength(Result, Length(V.Keys));
  for I := 0 to High(Result) do
  begin
    Pair[0] := Json.JsonString(V.Keys[I]);
    Pair[1] := V.Values[I];
    Result[I] := StringX.PyTuple(Pair);
  end;
end;

procedure Cut(var S: string; const Opening, Closing: string);
var
  I, J: Integer;
begin
  repeat
    I := Pos(Opening, S);
    if I = 0 then
      Exit;
    J := Pos(Closing, S, I);
    if J = 0 then
      Exit;
    Delete(S, I, J + Length(Closing) - I);
  until False;
end;

function WithoutTags(const S: string): string;
begin
  Result := S;
  Cut(Result, '<!--', '-->');
  Cut(Result, '<', '>');
  Result := string.Join(' ', StringX.PythonSplit(Result, True));
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, '&#34;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&#39;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
end;

function FileSize(Bytes: Double; Binary: Boolean): string;
const
  LETTERS = 'kMGTPEZY';
var
  Base, Step: Double;
  I: Integer;
begin
  Base := 1000;
  if Binary then
    Base := 1024;
  if Bytes = 1 then
    Exit('1 Byte');
  if Bytes < Base then
    Exit(IntToStr(Trunc(Bytes)) + ' Bytes');
  Step := Base * Base;
  I := 1;
  while (Bytes >= Step) and (I < Length(LETTERS)) do
  begin
    Step := Step * Base;
    Inc(I);
  end;
  Result := FormatX.FormatFloatFixed(Base * Bytes / Step, 1, False) + ' ';
  if Binary then
    Result := Result + UpCase(LETTERS[I]) + 'iB'
  else
    Result := Result + LETTERS[I] + 'B';
end;

{ the filter: a word begins after a blank or an opening bracket }
function TitleCase(const S: string): string;
var
  I: Integer;
  Start: Boolean;
begin
  Result := LowerCase(S);
  Start := True;
  for I := 1 to Length(Result) do
  begin
    if Start then
      Result[I] := UpCase(Result[I]);
    Start := Result[I] in WHITE + ['-', '(', '{', '[', '<'];
  end;
end;

{ str.title: a word begins after all that is no letter }
function PyTitle(const S: string): string;
var
  I: Integer;
  Start: Boolean;
begin
  Result := LowerCase(S);
  Start := True;
  for I := 1 to Length(Result) do
  begin
    if Start then
      Result[I] := UpCase(Result[I]);
    Start := not (Result[I] in ['a'..'z', 'A'..'Z', #128..#255]);
  end;
end;

function Capitalized(const S: string): string;
begin
  Result := LowerCase(S);
  if Result <> '' then
    Result[1] := UpCase(Result[1]);
end;

{ str.ljust, rjust and center }
function Padded(const S: string; Width: Integer; Side, Fill: Char): string;
var
  N, Left: Integer;
begin
  N := Width - CharCount(S);
  if N <= 0 then
    Exit(S);
  case Side of
    'l': Left := 0;
    'r': Left := N;
  else
    Left := N div 2 + (N and Width and 1);
  end;
  Result := StringOfChar(Fill, Left) + S + StringOfChar(Fill, N - Left);
end;

function Stripped(const S: string; const Chars: TSysCharSet; Left, Right:
  Boolean): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while Left and (First <= Last) and (S[First] in Chars) do
    Inc(First);
  while Right and (Last >= First) and (S[Last] in Chars) do
    Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

{ the characters of an argument, or white space }
function CharsGiven(const Args: TTemplateArgs; Index: Integer): TSysCharSet;
var
  C: Char;
begin
  if not Args.Given(Index, 'chars') then
    Exit(WHITE);
  Result := [];
  for C in Args.Text(Index, 'chars', '') do
    Include(Result, C);
end;

{ str.replace; Count < 0 means all }
function Replaced(const S, Old, New: string; Count: Integer): string;
var
  I, From: Integer;
begin
  if Old = '' then
    Fail('replace needs a text to look for');
  Result := '';
  From := 1;
  while Count <> 0 do
  begin
    I := Pos(Old, S, From);
    if I = 0 then
      Break;
    Result := Result + Copy(S, From, I - From) + New;
    From := I + Length(Old);
    Dec(Count);
  end;
  Result := Result + Copy(S, From, MaxInt);
end;

function Truncated(const S: string; const Args: TTemplateArgs): string;
var
  Chars: TStringArray;
  Limit, Leeway: Int64;
  Ending: string;
  I: Integer;
begin
  Limit := Args.Int(1, 'length', 255);
  Ending := Args.Text(3, 'end', '...');
  Leeway := 5;
  if Args.Given(4, 'leeway') then
    Leeway := Args.Int(4, 'leeway', 5);
  if Limit < CharCount(Ending) then
    Fail(Format('expected length >= %d, got %d', [CharCount(Ending),
      Limit]));
  if Leeway < 0 then
    Fail(Format('expected leeway >= 0, got %d', [Leeway]));
  Chars := CharsOf(S);
  if Length(Chars) <= Limit + Leeway then
    Exit(S);
  Result := '';
  for I := 0 to Limit - CharCount(Ending) - 1 do
    Result := Result + Chars[I];
  if not Args.Bool(2, 'killwords', False) then
  begin
    I := LastDelimiter(' ', Result);
    if I > 0 then
      SetLength(Result, I - 1);
  end;
  Result := Result + Ending;
end;

function Indented(const S: string; const Args: TTemplateArgs): string;
var
  Lines: TStringArray;
  Space: string;
  I: Integer;
begin
  Space := '    ';
  if Args.Has(1, 'width') then
    if Args.Value(1, 'width').Kind = jkString then
      Space := Args.Text(1, 'width', '')
    else
      Space := StringOfChar(' ', Args.Int(1, 'width', 4));
  Lines := S.Split([#10]);
  Result := '';
  if Args.Bool(2, 'first', False) then
    Result := Space;
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + #10;
    if (I > 0) and ((Lines[I] <> '') or Args.Bool(3, 'blank', False)) then
      Result := Result + Space;
    Result := Result + Lines[I];
  end;
end;

function Wrapped(const S: string; const Args: TTemplateArgs): string;
var
  W: TTextWrapper;
  Mark, Line, Text: string;
begin
  Mark := #10;
  if Args.Given(3, 'wrapstring') then
    Mark := Args.Text(3, 'wrapstring', #10);
  TextWrap.TextWrapperInit(W);
  W.Width := Args.Int(1, 'width', 79);
  W.ExpandTabs := False;
  W.ReplaceWhitespace := False;
  W.BreakLongWords := Args.Bool(2, 'break_long_words', True);
  W.BreakOnHyphens := Args.Bool(4, 'break_on_hyphens', True);
  Result := '';
  Text := S;
  if (Text <> '') and (Text[Length(Text)] = #10) then
    SetLength(Text, Length(Text) - 1);
  for Line in Text.Split([#10]) do
    Result := Result + Mark + string.Join(Mark,
      TextWrap.TextWrapperWrap(W, Line));
  Delete(Result, 1, Length(Mark));
end;

{ a text, or the fields of a query }
function UrlEncoded(const V: TJsonValue): string;
var
  Pairs: TTemplateValues;
  Pair: TJsonValue;
begin
  if not (V.Kind in [jkObject, jkArray]) then
    Exit(UrlParser.Quote(TextOf(V)));
  if V.Kind = jkObject then
    Pairs := PairsOf(V)
  else
    Pairs := ItemsOf(V);
  Result := '';
  for Pair in Pairs do
  begin
    if (Pair.Kind <> jkArray) or (Length(Pair.Items) <> 2) then
      Fail('urlencode needs pairs');
    Result := Result + '&' + UrlParser.QuotePlus(TextOf(Pair.Items[0])) +
      '=' + UrlParser.QuotePlus(TextOf(Pair.Items[1]));
  end;
  Delete(Result, 1, 1);
end;

function Rounded(const Args: TTemplateArgs): TJsonValue;
var
  V: TJsonValue;
  Digits, I: Integer;
  X, Scale: Double;
  Method: string;
begin
  V := Args.Values[0];
  Digits := Args.Int(1, 'precision', 0);
  Method := Args.Text(2, 'method', 'common');
  X := RealOf(V);
  Scale := 1;
  for I := 1 to Abs(Digits) do
    Scale := Scale * 10;
  if Method = 'common' then
  begin
    if IsWhole(V) and (Digits >= 0) then
      Exit(Json.JsonInt(WholeOf(V)));
    if IsWhole(V) then
      Exit(Json.JsonInt(Round(X / Scale) * Round(Scale)));
    if Digits < 0 then
      Exit(Json.JsonNumber(Round(X / Scale) * Scale));
    Exit(Json.JsonNumber(Json.PythonFloatParse(
      FormatX.FormatFloatFixed(X, Digits, False))));
  end;
  if (Method <> 'ceil') and (Method <> 'floor') then
    Fail('method must be common, ceil or floor');
  if Digits < 0 then
    Scale := 1 / Scale;
  X := X * Scale;
  if (Method = 'ceil') and (Frac(X) > 0) then
    X := X + 1
  else if (Method = 'floor') and (Frac(X) < 0) then
    X := X - 1;
  Result := Json.JsonNumber(Int(X) / Scale);
end;

{ float(), False for a ValueError }
function ParsedFloat(const Text: string; out Value: Double): Boolean;
var
  S: string;
  Code: Integer;
begin
  S := StringReplace(Stripped(Text, WHITE, True, True), '_', '',
    [rfReplaceAll]);
  Val(S, Value, Code);
  Result := (S <> '') and (Code = 0) and not (S[1] in ['$', '%', '&']);
  if Result then
    Value := Json.PythonFloatParse(S);
end;

{ int(value, base), or the default }
function ToInt(const Args: TTemplateArgs): TJsonValue;
var
  V: TJsonValue;
  S, Prefix: string;
  Base: Integer;
  N: Int64;
  R: Double;

  { digits of a base with an optional sign }
  function Parsed: Boolean;
  var
    I, D: Integer;
    Negative: Boolean;
  begin
    N := 0;
    I := 1;
    Negative := Copy(S, 1, 1) = '-';
    if (Copy(S, 1, 1) = '-') or (Copy(S, 1, 1) = '+') then
      I := 2;
    case Base of
      2: Prefix := '0b';
      8: Prefix := '0o';
      16: Prefix := '0x';
    else
      Prefix := #0;
    end;
    if LowerCase(Copy(S, I, 2)) = Prefix then
      Inc(I, 2);
    Result := I <= Length(S);
    while I <= Length(S) do
    begin
      case S[I] of
        '0'..'9': D := Ord(S[I]) - Ord('0');
        'a'..'z': D := Ord(S[I]) - Ord('a') + 10;
        'A'..'Z': D := Ord(S[I]) - Ord('A') + 10;
      else
        D := 99;
      end;
      if (D >= Base) or (N > (High(Int64) - D) div Base) then
        Exit(False);
      N := N * Base + D;
      Inc(I);
    end;
    if Negative then
      N := -N;
  end;

begin
  V := Args.Values[0];
  if V.Kind in [jkNumber, jkBool] then
    Exit(Json.JsonInt(WholeOf(V)));
  if V.Kind = jkString then
  begin
    S := StringReplace(Stripped(V.StringValue, WHITE, True, True), '_', '',
      [rfReplaceAll]);
    Base := Args.Int(2, 'base', 10);
    if Parsed then
      Exit(Json.JsonInt(N));
    if ParsedFloat(S, R) then
      if Abs(R) < 9.2E18 then
        Exit(Json.JsonInt(Trunc(R)));
  end;
  if Args.Has(1, 'default') then
    Exit(Args.Value(1, 'default'));
  Result := Json.JsonInt(0);
end;

function ToFloat(const Args: TTemplateArgs): TJsonValue;
var
  V: TJsonValue;
  R: Double;
begin
  V := Args.Values[0];
  if V.Kind in [jkNumber, jkBool] then
    Exit(Json.JsonNumber(RealOf(V)));
  if V.Kind = jkString then
    if ParsedFloat(V.StringValue, R) then
      Exit(Json.JsonNumber(R));
  if Args.Has(1, 'default') then
    Exit(Args.Value(1, 'default'));
  Result := Json.JsonNumber(0);
end;

{ lists of N, or N lists }
function Batches(const Args: TTemplateArgs; const Values: TTemplateValues):
  TJsonValue;
var
  N, I: Integer;
  Group, Whole: TTemplateValues;
begin
  N := Args.Int(1, 'linecount', 1);
  Whole := nil;
  Group := nil;
  for I := 0 to High(Values) do
  begin
    if Length(Group) = N then
    begin
      Append(Whole, Json.JsonArray(Group));
      Group := nil;
    end;
    Append(Group, Values[I]);
  end;
  if Group <> nil then
  begin
    if Args.Given(2, 'fill_with') then
      while Length(Group) < N do
        Append(Group, Args.Value(2, 'fill_with'));
    Append(Whole, Json.JsonArray(Group));
  end;
  Result := Json.JsonArray(Whole);
end;

function Slices(const Args: TTemplateArgs; const Values: TTemplateValues):
  TJsonValue;
var
  N, I, From, Count, Extra: Integer;
  Group, Whole: TTemplateValues;
begin
  N := Args.Int(1, 'slices', 1);
  if N < 1 then
    Fail('slice needs a number of lists');
  Count := Length(Values) div N;
  Extra := Length(Values) mod N;
  From := 0;
  Whole := nil;
  for I := 0 to N - 1 do
  begin
    Group := Copy(Values, From, Count + Ord(I < Extra));
    From := From + Length(Group);
    if (I >= Extra) and Args.Given(2, 'fill_with') then
      Append(Group, Args.Value(2, 'fill_with'));
    Append(Whole, Json.JsonArray(Group));
  end;
  Result := Json.JsonArray(Whole);
end;

function WordCount(const S: string): Integer;
var
  C: Char;
  Inside: Boolean;
begin
  Result := 0;
  Inside := False;
  for C in S do
  begin
    if not Inside and (C in ['a'..'z', 'A'..'Z', '0'..'9', '_',
      #128..#255]) then
      Inc(Result);
    Inside := C in ['a'..'z', 'A'..'Z', '0'..'9', '_', #128..#255];
  end;
end;

{ for the inside of a script element }
function ScriptJson(const Args: TTemplateArgs): string;
var
  Indent: Integer;
begin
  Indent := -1;
  if Args.Given(1, 'indent') then
    Indent := Args.Int(1, 'indent', 0);
  if Args.Values[0].StringValue <> '' then
    if Args.Values[0].Kind = jkNull then
      Fail('Object of type Undefined is not JSON serializable');
  Result := Json.JsonDump(Args.Values[0], Indent, False, True, True);
  Result := StringReplace(Result, '<', '\u003c', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '\u003e', [rfReplaceAll]);
  Result := StringReplace(Result, '&', '\u0026', [rfReplaceAll]);
  Result := StringReplace(Result, '''', '\u0027', [rfReplaceAll]);
end;

{ ---- Methods ---- }

{ those of str, dict and list that a template may call }
function CallMethod(const V: TJsonValue; const Name: string;
  const Args: TTemplateArgs; out Value: TJsonValue): Boolean;
var
  S, Sep: string;
  I, N: Integer;
  Values: TTemplateValues;
  Item: TJsonValue;

  procedure Text(const NewText: string);
  begin
    Value := LikeText(NewText, V);
  end;

  procedure Bool(B: Boolean);
  begin
    Value := Json.JsonBool(B);
  end;

  procedure List(const Parts: TStringArray);
  var
    K: Integer;
  begin
    Values := nil;
    SetLength(Values, Length(Parts));
    for K := 0 to High(Parts) do
      Values[K] := LikeText(Parts[K], V);
    Value := Json.JsonArray(Values);
  end;

  { startswith and endswith take a tuple too }
  function AnyOf(AtEnd: Boolean): Boolean;
  var
    One: TJsonValue;
    Choices: TTemplateValues;
    From: Integer;
  begin
    Choices := nil;
    if Args.Value(0, 'prefix').Kind = jkArray then
      Choices := ItemsOf(Args.Value(0, 'prefix'))
    else
      Append(Choices, Args.Value(0, 'prefix'));
    Result := False;
    for One in Choices do
    begin
      From := 1;
      if AtEnd then
        From := Length(S) - Length(One.StringValue) + 1;
      Result := Result or ((From > 0) and (Copy(S, From,
        Length(One.StringValue)) = One.StringValue));
    end;
  end;

  function Every(const Allowed: TSysCharSet): Boolean;
  var
    C: Char;
  begin
    Result := S <> '';
    for C in S do
      Result := Result and (C in Allowed);
  end;

  procedure SplitAt(Count: Integer);
  var
    Parts: TStringArray;
    P: Integer;
  begin
    Parts := nil;
    if Sep = '' then
      Fail('empty separator');
    repeat
      P := Pos(Sep, S);
      if (P = 0) or (Count = 0) then
        Break;
      AppendName(Parts, Copy(S, 1, P - 1));
      Delete(S, 1, P + Length(Sep) - 1);
      Dec(Count);
    until False;
    AppendName(Parts, S);
    List(Parts);
  end;

  procedure Formatted;
  var
    F: TStringFormatter;
  begin
    F := TStringFormatter.Create;
    try
      Text(F.VFormat(S, Args.Values, Args.Names, Args.Named));
    finally
      F.Free;
    end;
  end;

begin
  Result := True;
  Value := Json.JsonNull;
  if V.Kind = jkString then
  begin
    S := V.StringValue;
    case Name of
      'upper': Text(UpperCase(S));
      'lower': Text(LowerCase(S));
      'title': Text(PyTitle(S));
      'capitalize': Text(Capitalized(S));
      'strip': Text(Stripped(S, CharsGiven(Args, 0), True, True));
      'lstrip': Text(Stripped(S, CharsGiven(Args, 0), True, False));
      'rstrip': Text(Stripped(S, CharsGiven(Args, 0), False, True));
      'startswith': Bool(AnyOf(False));
      'endswith': Bool(AnyOf(True));
      'isdigit', 'isnumeric', 'isdecimal': Bool(Every(['0'..'9']));
      'isalpha': Bool(Every(['a'..'z', 'A'..'Z']));
      'isalnum': Bool(Every(['a'..'z', 'A'..'Z', '0'..'9']));
      'isspace': Bool(Every(WHITE));
      'isupper': Bool((S = UpperCase(S)) and (S <> LowerCase(S)));
      'islower': Bool((S = LowerCase(S)) and (S <> UpperCase(S)));
      'splitlines':
        begin
          S := AdjustLineBreaks(S, tlbsLF);
          if (S <> '') and (S[Length(S)] = #10) then
            SetLength(S, Length(S) - 1);
          Sep := #10;
          if V.StringValue = '' then
            List(nil)
          else
            SplitAt(-1);
        end;
      'replace':
        Text(Replaced(S, TextOf(Args.Value(0, 'old')), TextFor(
          Args.Value(1, 'new'), V), Args.Int(2, 'count', -1)));
      'find', 'index':
        begin
          I := Pos(TextOf(Args.Value(0, 'sub')), S);
          if I > 0 then
            I := CharCount(Copy(S, 1, I - 1))
          else
            I := -1;
          if (I < 0) and (Name = 'index') then
            Fail('substring not found');
          Value := Json.JsonInt(I);
        end;
      'count':
        begin
          Sep := TextOf(Args.Value(0, 'sub'));
          if Sep = '' then
            Value := Json.JsonInt(CharCount(S) + 1)
          else
            Value := Json.JsonInt((Length(S) - Length(Replaced(S, Sep, '',
              -1))) div Length(Sep));
        end;
      'zfill':
        begin
          N := Args.Int(0, 'width', 0) - CharCount(S);
          I := Ord((S <> '') and (S[1] in ['-', '+']));
          if N > 0 then
            Insert(StringOfChar('0', N), S, I + 1);
          Text(S);
        end;
      'ljust', 'rjust', 'center':
        begin
          Sep := Args.Text(1, 'fillchar', ' ');
          if Length(Sep) <> 1 then
            Fail('The fill character must be exactly one character long');
          Text(Padded(S, Args.Int(0, 'width', 0), Name[1], Sep[1]));
        end;
      'join':
        begin
          Sep := S;
          S := '';
          Values := Iterate(Args.Value(0, 'iterable'));
          for I := 0 to High(Values) do
          begin
            if Values[I].Kind <> jkString then
              Fail(Format('sequence item %d: expected str instance, %s ' +
                'found', [I, TypeName(Values[I])]));
            if I > 0 then
              S := S + Sep;
            S := S + TextFor(Values[I], V);
          end;
          Text(S);
        end;
      'split':
        if Args.Given(0, 'sep') then
        begin
          Sep := Args.Text(0, 'sep', '');
          SplitAt(Args.Int(1, 'maxsplit', -1));
        end
        else
        begin
          if Args.Int(1, 'maxsplit', -1) >= 0 then
            Fail('maxsplit is supported with a separator only');
          List(StringX.PythonSplit(S, True));
        end;
      'format': Formatted;
    else
      Result := False;
    end;
  end
  else if V.Kind = jkObject then
    case Name of
      'items': Value := Json.JsonArray(PairsOf(V));
      'keys': Value := Json.JsonArray(Iterate(V));
      'values': Value := Json.JsonArray(V.Values);
      'get':
        begin
          I := FindName(V.Keys, TextOf(Args.Value(0, 'key')));
          if I >= 0 then
            Value := V.Values[I]
          else if Args.Has(1, 'default') then
            Value := Args.Value(1, 'default');
        end;
    else
      Result := False;
    end
  else if (V.Kind = jkArray) and ((Name = 'index') or (Name = 'count')) then
  begin
    N := 0;
    for I := 0 to High(V.Items) do
    begin
      Item := V.Items[I];
      if not Equal(Item, Args.Value(0, 'value')) then
        Continue;
      if Name = 'index' then
      begin
        Value := Json.JsonInt(I);
        Exit;
      end;
      Inc(N);
    end;
    if Name = 'index' then
      Fail(StringX.PythonReprOf(Args.Value(0, 'value')) +
        ' is not in list');
    Value := Json.JsonInt(N);
  end
  else
    Result := False;
end;

{ ---- Running ---- }

type
  { the variables of a part of a template }
  IFrame = interface
    function Find(const Name: string; out Value: TJsonValue): Boolean;
    procedure Store(const Name: string; const Value: TJsonValue);
    { those of this part alone }
    procedure Own(out Names: TStringArray; out Values: TTemplateValues);
  end;

  TFrame = class(TInterfacedObject, IFrame)
  private
    FParent: IFrame;
    FNames: TStringArray;
    FValues: TTemplateValues;
  public
    constructor Create(const Parent: IFrame);
    function Find(const Name: string; out Value: TJsonValue): Boolean;
    procedure Store(const Name: string; const Value: TJsonValue);
    procedure Own(out Names: TStringArray; out Values: TTemplateValues);
  end;

  { a template and those it extends: the blocks of the youngest are first }
  TContext = class
    Root: IFrame;
    Blocks: TTemplateNodes;
    Parent: TTemplate;
  end;

  { the block that is running, for super() }
  TBlockPlace = record
    Name: string;
    Level: Integer;
    Frame: IFrame;
  end;

  TMacro = record
    Node: TTemplateNode;
    Frame: IFrame;
    Context: TContext;
    Block: TBlockPlace;
  end;

  TLoop = record
    Node: TTemplateNode;
    Frame: IFrame;
    Depth: Integer;
    Changed: TTemplateValues;
    HasChanged: Boolean;
  end;

  TNamespace = record
    Names: TStringArray;
    Values: TTemplateValues;
  end;

  { one Render }
  TRun = class
  private
    FEnv: TTemplateEnv;
    FOut: string;
    FUsed: SizeInt;
    FMacros: array of TMacro;
    FLoops: array of TLoop;
    FSpaces: array of TNamespace;
    FContexts: TFPList;           { all, to free them }
    FContext: TContext;
    FBlock: TBlockPlace;
    FDepth: Integer;
    FHole: TJsonValue;            { what a filter block filters }
    procedure Put(const Text: string);
    { the text since Start, which is taken back }
    function TakeBack(Start: SizeInt): TJsonValue;
    function Capture(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
    procedure Deeper;
    procedure Usable(const V: TJsonValue);
    { values }
    function Lookup(const Name: string; const Frame: IFrame): TJsonValue;
    function Member(const V: TJsonValue; const Name: string): TJsonValue;
    function Item(const V, Key: TJsonValue): TJsonValue;
    { an attribute as filters name it: a.b.0 }
    function Path(const V, Attribute: TJsonValue): TJsonValue;
    { the value to sort or compare by }
    function KeyOf(const V: TJsonValue; const Args: TTemplateArgs;
      Index: Integer; CaseSensitive: Boolean): TJsonValue;
    function KeysOf(const Values: TTemplateValues;
      const Args: TTemplateArgs; Index: Integer; CaseSensitive: Boolean):
      TSortKeys;
    function Joined(const Args: TTemplateArgs): TJsonValue;
    function Best(const Args: TTemplateArgs; Sign: Integer): TJsonValue;
    function Unique(const Args: TTemplateArgs): TJsonValue;
    function Grouped(const Args: TTemplateArgs): TJsonValue;
    function Mapped(const Args: TTemplateArgs): TJsonValue;
    function Selected(const Args: TTemplateArgs; Wanted, ByAttribute:
      Boolean): TJsonValue;
    function Filter(const Name: string; const Args: TTemplateArgs):
      TJsonValue;
    function Test(const Name: string; const Args: TTemplateArgs): Boolean;
    { expressions }
    function EvalAll(Node: TTemplateNode; const Frame: IFrame):
      TTemplateValues;
    function EvalSlice(Node: TTemplateNode; const Frame: IFrame):
      TJsonValue;
    function EvalCompare(Node: TTemplateNode; const Frame: IFrame): Boolean;
    function Eval(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
    { the arguments of a node; First are left free before them }
    function ArgsOf(Node: TTemplateNode; const Frame: IFrame;
      First: Integer): TTemplateArgs;
    function CallMacro(Index: Integer; const Args: TTemplateArgs):
      TJsonValue;
    function CallLoop(const Loop: TJsonValue; const Name: string;
      const Args: TTemplateArgs; out Value: TJsonValue): Boolean;
    function CallGlobal(const Name: string; const Args: TTemplateArgs;
      out Value: TJsonValue): Boolean;
    function Call(Callee: TTemplateNode; const Frame: IFrame;
      const Args: TTemplateArgs): TJsonValue;
    { statements }
    procedure Assign(Target: TTemplateNode; const Frame: IFrame;
      const Value: TJsonValue);
    procedure NewMacro(Node: TTemplateNode; const Frame: IFrame);
    function Pick(const Names: TJsonValue; MayMiss: Boolean): TTemplate;
    function Module(T: TTemplate; const Frame: IFrame): TJsonValue;
    procedure RunTemplate(T: TTemplate; const Root: IFrame);
    procedure RunBlock(const Name: string; Level: Integer;
      const Frame: IFrame);
    procedure ExecFor(Node: TTemplateNode; const Frame: IFrame;
      const Source: TJsonValue; Depth: Integer);
    function Filtered(Filters, Node: TTemplateNode; const Frame: IFrame):
      TJsonValue;
    procedure Exec(Node: TTemplateNode; const Frame: IFrame);
  public
    constructor Create(Env: TTemplateEnv);
    destructor Destroy; override;
  end;

constructor TFrame.Create(const Parent: IFrame);
begin
  inherited Create;
  FParent := Parent;
end;

function TFrame.Find(const Name: string; out Value: TJsonValue): Boolean;
var
  I: Integer;
begin
  I := FindName(FNames, Name);
  if I >= 0 then
  begin
    Value := FValues[I];
    Exit(True);
  end;
  if FParent <> nil then
    Exit(FParent.Find(Name, Value));
  Value := Json.JsonNull;
  Result := False;
end;

procedure TFrame.Store(const Name: string; const Value: TJsonValue);
var
  I: Integer;
begin
  I := FindName(FNames, Name);
  if I >= 0 then
  begin
    FValues[I] := Value;
    Exit;
  end;
  AppendName(FNames, Name);
  Append(FValues, Value);
end;

procedure TFrame.Own(out Names: TStringArray; out Values: TTemplateValues);
begin
  Names := FNames;
  Values := FValues;
end;

constructor TRun.Create(Env: TTemplateEnv);
begin
  inherited Create;
  FEnv := Env;
  FContexts := TFPList.Create;
end;

destructor TRun.Destroy;
var
  I: Integer;
begin
  for I := 0 to FContexts.Count - 1 do
    TContext(FContexts[I]).Free;
  FContexts.Free;
  inherited Destroy;
end;

procedure TRun.Put(const Text: string);
begin
  if Text = '' then
    Exit;
  if FUsed + Length(Text) > Length(FOut) then
    SetLength(FOut, 2 * (FUsed + Length(Text)) + 256);
  Move(Text[1], FOut[FUsed + 1], Length(Text));
  Inc(FUsed, Length(Text));
end;

{ the text of a macro or block is escaped already }
function TRun.TakeBack(Start: SizeInt): TJsonValue;
begin
  Result := Json.JsonString(Copy(FOut, Start + 1, FUsed - Start));
  Result.IsInt := FEnv.FEscape;
  FUsed := Start;
end;

function TRun.Capture(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
var
  Start: SizeInt;
begin
  Start := FUsed;
  Exec(Node, Frame);
  Result := TakeBack(Start);
end;

{ before the stack ends }
procedure TRun.Deeper;
begin
  Inc(FDepth);
  if FDepth > 200 then
    Fail('maximum recursion depth exceeded');
end;

const
  { of an undefined value that is one with StrictUndefined too }
  LENIENT = 1;

{ StrictUndefined }
procedure TRun.Usable(const V: TJsonValue);
begin
  if FEnv.FStrict and IsUndefined(V) and
    (V.IntValue <> LENIENT) then
    NeedValue(V);
end;

function TRun.Lookup(const Name: string; const Frame: IFrame): TJsonValue;
var
  I: Integer;
begin
  if Frame.Find(Name, Result) then
    Exit;
  I := FindName(FEnv.FGlobalNames, Name);
  if I >= 0 then
    Exit(FEnv.FGlobals[I]);
  Result := MakeUndefined('''' + Name + ''' is undefined');
end;

function Described(const V: TJsonValue): string;
begin
  if V.Kind = jkNull then
    Result := 'None'
  else
    Result := TypeName(V) + ' object';
end;

function TRun.Member(const V: TJsonValue; const Name: string): TJsonValue;
var
  I: Integer;
begin
  NeedValue(V);
  if HasTag(V, SPACE_TAG) then
  begin
    I := FindName(FSpaces[V.IntValue].Names, Name);
    if I >= 0 then
      Exit(FSpaces[V.IntValue].Values[I]);
  end;
  I := FindName(V.Keys, Name);
  if I >= 0 then
    Exit(V.Values[I]);
  { of groupby }
  if StringX.IsPyTuple(V) and (Length(V.Items) = 2) then
    if Name = 'grouper' then
      Exit(V.Items[0])
    else if Name = 'list' then
      Exit(V.Items[1]);
  Result := MakeUndefined('''' + Described(V) + ''' has no attribute ''' +
    Name + '''');
end;

function TRun.Item(const V, Key: TJsonValue): TJsonValue;
var
  Items: TTemplateValues;
  N: Int64;
begin
  NeedValue(V);
  if Key.Kind = jkString then
    Exit(Member(V, Key.StringValue));
  if (V.Kind in [jkArray, jkString]) and IsWhole(Key) then
  begin
    Items := Iterate(V);
    N := WholeOf(Key);
    if N < 0 then
      N := N + Length(Items);
    if (N >= 0) and (N < Length(Items)) then
    begin
      Result := Items[N];
      if IsSafe(V) then
        Result.IsInt := True;
      Exit;
    end;
  end
  else if V.Kind = jkObject then
    { keys are strings here }
    Exit(Member(V, TextOf(Key)));
  Result := MakeUndefined(Described(V) + ' has no element ' +
    StringX.PythonReprOf(Key));
end;

function TRun.Path(const V, Attribute: TJsonValue): TJsonValue;
var
  Part: string;
  N: Int64;
begin
  if Attribute.Kind <> jkString then
    Exit(Item(V, Attribute));
  Result := V;
  for Part in Attribute.StringValue.Split(['.']) do
    if TryStrToInt64(Part, N) then
      Result := Item(Result, Json.JsonInt(N))
    else
      Result := Member(Result, Part);
end;

function TRun.KeyOf(const V: TJsonValue; const Args: TTemplateArgs;
  Index: Integer; CaseSensitive: Boolean): TJsonValue;
begin
  Result := V;
  if Args.Given(Index, 'attribute') then
  begin
    Result := Path(V, Args.Value(Index, 'attribute'));
    if IsUndefined(Result) and Args.Has(-1, 'default') then
      Result := Args.Value(-1, 'default');
  end;
  if not CaseSensitive then
    Result := IgnoringCase(Result);
end;

{ of sort and groupby; sort takes several attributes, 'a,b' }
function TRun.KeysOf(const Values: TTemplateValues;
  const Args: TTemplateArgs; Index: Integer; CaseSensitive: Boolean):
  TSortKeys;
var
  I: Integer;
  By, Part: string;
  Parts: TTemplateValues;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  By := '';
  if Args.Given(Index, 'attribute') then
    By := Args.Text(Index, 'attribute', '');
  for I := 0 to High(Values) do
  begin
    Result[I].Value := Values[I];
    if Pos(',', By) = 0 then
    begin
      Result[I].Key := KeyOf(Values[I], Args, Index, CaseSensitive);
      Continue;
    end;
    Parts := nil;
    for Part in By.Split([',']) do
    begin
      Append(Parts, Path(Values[I], Json.JsonString(Part)));
      if not CaseSensitive then
        Parts[High(Parts)] := IgnoringCase(Parts[High(Parts)]);
    end;
    Result[I].Key := Json.JsonArray(Parts);
  end;
end;

function TRun.Joined(const Args: TTemplateArgs): TJsonValue;
var
  Values: TTemplateValues;
  Glue: TJsonValue;
  I: Integer;
  AnySafe: Boolean;
  S: string;
begin
  Values := Iterate(Args.Values[0]);
  Glue := Json.JsonString('');
  if Args.Has(1, 'd') then
    Glue := Args.Value(1, 'd');
  AnySafe := IsSafe(Glue);
  for I := 0 to High(Values) do
  begin
    Values[I] := KeyOf(Values[I], Args, 2, True);
    AnySafe := AnySafe or IsSafe(Values[I]);
  end;
  AnySafe := AnySafe and FEnv.FEscape;
  S := '';
  for I := 0 to High(Values) do
    if AnySafe then
    begin
      if I > 0 then
        S := S + Escaped(Glue);
      S := S + Escaped(Values[I]);
    end
    else
    begin
      if I > 0 then
        S := S + TextOf(Glue);
      S := S + TextOf(Values[I]);
    end;
  Result := Json.JsonString(S);
  Result.IsInt := AnySafe;
end;

{ min and max: the first of the best }
function TRun.Best(const Args: TTemplateArgs; Sign: Integer): TJsonValue;
var
  Values: TTemplateValues;
  Key, BestKey: TJsonValue;
  I: Integer;
begin
  Values := Iterate(Args.Values[0]);
  Result := MakeUndefined('No aggregated item, sequence was empty.');
  BestKey := Json.JsonNull;
  for I := 0 to High(Values) do
  begin
    Key := KeyOf(Values[I], Args, 2, Args.Bool(1, 'case_sensitive', False));
    if I > 0 then
      if Compare(Key, BestKey) * Sign <= 0 then
        Continue;
    BestKey := Key;
    Result := Values[I];
  end;
end;

function TRun.Unique(const Args: TTemplateArgs): TJsonValue;
var
  V, Key: TJsonValue;
  Seen, Kept: TTemplateValues;
begin
  Seen := nil;
  Kept := nil;
  for V in Iterate(Args.Values[0]) do
  begin
    Key := KeyOf(V, Args, 2, Args.Bool(1, 'case_sensitive', False));
    if Contains(Key, Json.JsonArray(Seen)) then
      Continue;
    Append(Seen, Key);
    Append(Kept, V);
  end;
  Result := Json.JsonArray(Kept);
end;

function TRun.Grouped(const Args: TTemplateArgs): TJsonValue;
var
  Keys: TSortKeys;
  By: TTemplateArgs;
  Groups, Group: TTemplateValues;
  Pair: array[0..1] of TJsonValue;
  I, J: Integer;
  Exact: Boolean;
begin
  By := Args;
  if Args.Has(2, 'default') and (FindName(Args.Names, 'default') < 0) then
  begin
    By.Names := Copy(Args.Names);
    By.Named := Copy(Args.Named);
    AppendName(By.Names, 'default');
    Append(By.Named, Args.Values[2]);
  end;
  Exact := Args.Bool(3, 'case_sensitive', False);
  Keys := KeysOf(Iterate(Args.Values[0]), By, 1, Exact);
  SortKeys(Keys, False);
  Groups := nil;
  I := 0;
  while I <= High(Keys) do
  begin
    Group := nil;
    J := I;
    while J <= High(Keys) do
    begin
      if not Equal(Keys[J].Key, Keys[I].Key) then
        Break;
      Append(Group, Keys[J].Value);
      Inc(J);
    end;
    { the name as the first of the group writes it }
    Pair[0] := KeyOf(Keys[I].Value, By, 1, True);
    Pair[1] := Json.JsonArray(Group);
    Append(Groups, StringX.PyTuple(Pair));
    I := J;
  end;
  Result := Json.JsonArray(Groups);
end;

{ the arguments without the first Count, before them V }
function ArgsWith(const V: TJsonValue; const Args: TTemplateArgs;
  Count: Integer): TTemplateArgs;
var
  I: Integer;
begin
  Result.Names := Args.Names;
  Result.Named := Args.Named;
  Result.Values := nil;
  Append(Result.Values, V);
  for I := Count to High(Args.Values) do
    Append(Result.Values, Args.Values[I]);
end;

function TRun.Mapped(const Args: TTemplateArgs): TJsonValue;
var
  Values: TTemplateValues;
  Inner: TTemplateArgs;
  I: Integer;
begin
  Values := Iterate(Args.Values[0]);
  if (Length(Args.Values) < 2) and not Args.Has(-1, 'attribute') then
    Fail('map requires a filter argument');
  for I := 0 to High(Values) do
    if Length(Args.Values) < 2 then
      Values[I] := KeyOf(Values[I], Args, -1, True)
    else
    begin
      Inner := ArgsWith(Values[I], Args, 2);
      Values[I] := Filter(TextOf(Args.Values[1]), Inner);
    end;
  Result := Json.JsonArray(Values);
end;

function TRun.Selected(const Args: TTemplateArgs; Wanted, ByAttribute:
  Boolean): TJsonValue;
var
  V, By: TJsonValue;
  Kept: TTemplateValues;
  Inner: TTemplateArgs;
  Name: Integer;
  Yes: Boolean;
begin
  Name := 1 + Ord(ByAttribute);
  if Length(Args.Values) < Name then
    Fail('Missing parameter for attribute name');
  Kept := nil;
  for V in Iterate(Args.Values[0]) do
  begin
    By := V;
    if ByAttribute then
      By := Path(V, Args.Values[1]);
    if Length(Args.Values) > Name then
    begin
      Inner := ArgsWith(By, Args, Name + 1);
      Yes := Test(TextOf(Args.Values[Name]), Inner);
    end
    else
      Yes := Truthy(By);
    if Yes = Wanted then
      Append(Kept, V);
  end;
  Result := Json.JsonArray(Kept);
end;

const
  FILTER_NAMES = ' abs attr batch capitalize center count d default ' +
    'dictsort e escape filesizeformat first float forceescape format ' +
    'groupby indent int items join last length list lower map max min ' +
    'reject rejectattr replace reverse round safe select selectattr slice ' +
    'sort string striptags sum title tojson trim truncate unique upper ' +
    'urlencode wordcount wordwrap ';

{ the filters, which are those of FILTER_NAMES }
function TRun.Filter(const Name: string; const Args: TTemplateArgs):
  TJsonValue;
var
  V, W: TJsonValue;
  Values: TTemplateValues;
  Keys: TSortKeys;
  I: Integer;
  S: string;
begin
  I := FindName(FEnv.FFilterNames, Name);
  if I >= 0 then
    Exit(FEnv.FFilters[I](Args));
  V := Args.Values[0];
  if (Name = 'default') or (Name = 'd') then
  begin
    if not IsUndefined(V) and (Truthy(V) or not Args.Bool(2, 'boolean',
      False)) then
      Exit(V);
    if Args.Has(1, 'default_value') then
      Exit(Args.Value(1, 'default_value'));
    Exit(Json.JsonString(''));
  end;
  Usable(V);
  Values := nil;
  Result := Json.JsonNull;
  case Name of
    { text }
    'upper': Result := LikeText(UpperCase(TextOf(V)), V);
    'lower': Result := LikeText(LowerCase(TextOf(V)), V);
    'title': Result := LikeText(TitleCase(TextOf(V)), V);
    'capitalize': Result := LikeText(Capitalized(TextOf(V)), V);
    'trim': Result := LikeText(Stripped(TextOf(V), CharsGiven(Args, 1),
      True, True), V);
    'center': Result := LikeText(Padded(TextOf(V), Args.Int(1, 'width', 80),
      'c', ' '), V);
    'indent': Result := LikeText(Indented(TextOf(V), Args), V);
    'truncate': Result := LikeText(Truncated(TextOf(V), Args), V);
    'wordwrap': Result := LikeText(Wrapped(TextOf(V), Args), V);
    'wordcount': Result := Json.JsonInt(WordCount(TextOf(V)));
    'replace': Result := LikeText(Replaced(TextOf(V), TextOf(Args.Value(1,
      'old')), TextFor(Args.Value(2, 'new'), V), Args.Int(3, 'count', -1)),
      V);
    'format':
      begin
        if Args.Names <> nil then
          Fail('format by name is not supported');
        W := LikeText(TextOf(V), V);
        Result := Percent(W, Copy(Args.Values, 1, Length(Args.Values)));
      end;
    'string': Result := LikeText(TextOf(V), V);
    'escape', 'e': Result := SafeText(Escaped(V));
    'forceescape': Result := SafeText(EscapeText(TextOf(V)));
    'safe': Result := SafeText(TextOf(V));
    'striptags': Result := Json.JsonString(WithoutTags(TextOf(V)));
    'urlencode': Result := Json.JsonString(UrlEncoded(V));
    'tojson': Result := SafeText(ScriptJson(Args));
    { numbers }
    'int': Result := ToInt(Args);
    'float': Result := ToFloat(Args);
    'round': Result := Rounded(Args);
    'abs':
      if IsWhole(V) then
        Result := Json.JsonInt(Abs(WholeOf(V)))
      else
        Result := Json.JsonNumber(Abs(RealOf(V)));
    'filesizeformat':
      Result := Json.JsonString(FileSize(RealOf(ToFloat(Args)),
        Args.Bool(1, 'binary', False)));
    { lists }
    'length', 'count':
      begin
        if V.Kind in [jkBool, jkNumber] then
          Fail('object of type ''' + TypeName(V) + ''' has no len()');
        Result := Json.JsonInt(Length(Iterate(V)));
      end;
    'list': Result := Json.JsonArray(Iterate(V));
    'first', 'last':
      begin
        Values := Iterate(V);
        if Values = nil then
          Result := MakeUndefined('No ' + Name + ' item, sequence was ' +
            'empty.')
        else if Name = 'first' then
          Result := Values[0]
        else
          Result := Values[High(Values)];
      end;
    'join': Result := Joined(Args);
    'reverse':
      begin
        S := '';
        for W in Iterate(V) do
        begin
          Insert(W, Values, 0);
          S := W.StringValue + S;
        end;
        if V.Kind = jkString then
          Result := LikeText(S, V)
        else
          Result := Json.JsonArray(Values);
      end;
    'sum':
      begin
        Result := Json.JsonInt(0);
        if Args.Has(2, 'start') then
          Result := Args.Value(2, 'start');
        for W in Iterate(V) do
          Result := Arithmetic('+', Result, KeyOf(W, Args, 1, True));
      end;
    'max': Result := Best(Args, 1);
    'min': Result := Best(Args, -1);
    'sort':
      begin
        Keys := KeysOf(Iterate(V), Args, 3, Args.Bool(2, 'case_sensitive',
          False));
        SortKeys(Keys, Args.Bool(1, 'reverse', False));
        Result := ValuesOf(Keys);
      end;
    'dictsort', 'items':
      begin
        if (Name = 'items') and IsUndefined(V) then
          Exit(Json.JsonArray([]));
        if V.Kind <> jkObject then
          Fail('Can only get item pairs from a mapping.');
        Values := PairsOf(V);
        if Name = 'items' then
          Exit(Json.JsonArray(Values));
        Keys := nil;
        SetLength(Keys, Length(Values));
        for I := 0 to High(Keys) do
        begin
          Keys[I].Value := Values[I];
          Keys[I].Key := Values[I].Items[Ord(Args.Text(2, 'by', 'key') =
            'value')];
          if not Args.Bool(1, 'case_sensitive', False) then
            Keys[I].Key := IgnoringCase(Keys[I].Key);
        end;
        SortKeys(Keys, Args.Bool(3, 'reverse', False));
        Result := ValuesOf(Keys);
      end;
    'unique': Result := Unique(Args);
    'groupby': Result := Grouped(Args);
    'map': Result := Mapped(Args);
    'select': Result := Selected(Args, True, False);
    'reject': Result := Selected(Args, False, False);
    'selectattr': Result := Selected(Args, True, True);
    'rejectattr': Result := Selected(Args, False, True);
    'batch': Result := Batches(Args, Iterate(V));
    'slice': Result := Slices(Args, Iterate(V));
    'attr':
      if (V.Kind = jkObject) and not HasTag(V, LOOP_TAG) then
        { a key is no attribute }
        Result := MakeUndefined('''dict object'' has no attribute ''' +
          TextOf(Args.Value(1, 'name')) + '''')
      else
        Result := Member(V, TextOf(Args.Value(1, 'name')));
  else
    Fail('No filter named ''' + Name + '''.');
  end;
end;

function TRun.Test(const Name: string; const Args: TTemplateArgs): Boolean;
var
  I: Integer;
  V: TJsonValue;
  S: string;

  function Other: TJsonValue;
  begin
    if Length(Args.Values) < 2 then
      Fail('the test ' + Name + ' needs an argument');
    Result := Args.Values[1];
  end;

begin
  I := FindName(FEnv.FTestNames, Name);
  if I >= 0 then
    Exit(FEnv.FTests[I](Args));
  V := Args.Values[0];
  if Name = 'defined' then
    Exit(not IsUndefined(V));
  if Name = 'undefined' then
    Exit(IsUndefined(V));
  Usable(V);
  Result := False;
  case Name of
    'none': Result := (V.Kind = jkNull) and (V.StringValue = '');
    'boolean': Result := V.Kind = jkBool;
    'true': Result := (V.Kind = jkBool) and V.BoolValue;
    'false': Result := (V.Kind = jkBool) and not V.BoolValue;
    'integer': Result := (V.Kind = jkNumber) and V.IsInt;
    'float': Result := (V.Kind = jkNumber) and not V.IsInt;
    'number': Result := IsNumber(V);
    'string': Result := V.Kind = jkString;
    'mapping': Result := (V.Kind = jkObject) and not HasTag(V, LOOP_TAG);
    'sequence', 'iterable': Result := (V.Kind in [jkArray, jkString,
      jkObject]) or IsUndefined(V);
    'callable': Result := HasTag(V, MACRO_TAG);
    'escaped': Result := IsSafe(V);
    'odd': Result := Odd(WholeOf(V));
    'even': Result := not Odd(WholeOf(V));
    'divisibleby':
      begin
        if WholeOf(Other) = 0 then
          Fail('division by zero');
        Result := WholeOf(V) mod WholeOf(Other) = 0;
      end;
    'eq', 'equalto': Result := Equal(V, Other);
    'ne': Result := not Equal(V, Other);
    'lt', 'lessthan': Result := Compare(V, Other) < 0;
    'le': Result := Compare(V, Other) <= 0;
    'gt', 'greaterthan': Result := Compare(V, Other) > 0;
    'ge': Result := Compare(V, Other) >= 0;
    '==': Result := Equal(V, Other);
    '!=': Result := not Equal(V, Other);
    '<': Result := Compare(V, Other) < 0;
    '<=': Result := Compare(V, Other) <= 0;
    '>': Result := Compare(V, Other) > 0;
    '>=': Result := Compare(V, Other) >= 0;
    'in': Result := Contains(V, Other);
    { objects have no identity here, only None, True and False are sure }
    'sameas': Result := (V.IsInt = Other.IsInt) and (V.Kind = Other.Kind)
      and Equal(V, Other);
    'lower', 'upper':
      begin
        S := TextOf(V);
        if UpperCase(S) <> LowerCase(S) then
          if Name = 'lower' then
            Result := S = LowerCase(S)
          else
            Result := S = UpperCase(S);
      end;
    'filter': Result := (Pos(' ' + TextOf(V) + ' ', FILTER_NAMES) > 0) or
      (FindName(FEnv.FFilterNames, TextOf(V)) >= 0);
  else
    Fail('No test named ''' + Name + '''.');
  end;
end;

{ ---- Expressions ---- }

function TRun.EvalAll(Node: TTemplateNode; const Frame: IFrame):
  TTemplateValues;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Node.Kids));
  for I := 0 to High(Node.Kids) do
    Result[I] := Eval(Node.Kids[I], Frame);
end;

function TRun.EvalSlice(Node: TTemplateNode; const Frame: IFrame):
  TJsonValue;
var
  V: TJsonValue;
  Values, Taken: TTemplateValues;
  Bounds: array[0..2] of TJsonValue;
  I: Integer;
  Start, Stop, Step, Count: Int64;
  S: string;

  function Bound(const Given: TJsonValue; Default: Int64): Int64;
  begin
    if Given.Kind = jkNull then
      Exit(Default);
    Result := WholeOf(Given);
    if Result < 0 then
      Result := Result + Count;
    if Result < 0 then
      Result := -Ord(Step < 0)
    else if Result >= Count then
      Result := Count - Ord(Step < 0);
  end;

begin
  V := Eval(Node.Kids[0], Frame);
  NeedValue(V);
  if not (V.Kind in [jkString, jkArray]) then
    Fail('this cannot be sliced: ' + TypeName(V));
  Values := Iterate(V);
  Count := Length(Values);
  for I := 0 to 2 do
    Bounds[I] := Eval(Node.Kids[I + 1], Frame);
  Step := 1;
  if Bounds[2].Kind <> jkNull then
    Step := WholeOf(Bounds[2]);
  if Step = 0 then
    Fail('slice step cannot be zero');
  if Step > 0 then
  begin
    Start := Bound(Bounds[0], 0);
    Stop := Bound(Bounds[1], Count);
  end
  else
  begin
    Start := Bound(Bounds[0], Count - 1);
    Stop := Bound(Bounds[1], -1);
  end;
  Taken := nil;
  S := '';
  while (Start - Stop) * Step < 0 do
  begin
    if V.Kind = jkString then
      S := S + Values[Start].StringValue
    else
      Append(Taken, Values[Start]);
    Start := Start + Step;
  end;
  if V.Kind = jkString then
    Result := LikeText(S, V)
  else if StringX.IsPyTuple(V) then
    Result := StringX.PyTuple(Taken)
  else
    Result := Json.JsonArray(Taken);
end;

function TRun.EvalCompare(Node: TTemplateNode; const Frame: IFrame):
  Boolean;
var
  A, B: TJsonValue;
  I: Integer;
begin
  Result := True;
  A := Eval(Node.Kids[0], Frame);
  for I := 0 to High(Node.Names) do
  begin
    B := Eval(Node.Kids[I + 1], Frame);
    Usable(A);
    Usable(B);
    case Node.Names[I] of
      '==': Result := Equal(A, B);
      '!=': Result := not Equal(A, B);
      '<': Result := Compare(A, B) < 0;
      '<=': Result := Compare(A, B) <= 0;
      '>': Result := Compare(A, B) > 0;
      '>=': Result := Compare(A, B) >= 0;
      'in': Result := Contains(A, B);
    else
      Result := not Contains(A, B);
    end;
    if not Result then
      Exit;
    A := B;
  end;
end;

function TRun.Eval(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
var
  A, B: TJsonValue;
  Args: TTemplateArgs;
  I: Integer;
begin
  Result := Json.JsonNull;
  case Node.Kind of
    nkConst: Result := Node.Value;
    nkName:
      if Node.Text = #0 then
        Result := FHole
      else
        Result := Lookup(Node.Text, Frame);
    nkAttr:
      begin
        A := Eval(Node.Kids[0], Frame);
        Result := Member(A, Node.Text);
      end;
    nkItem:
      begin
        A := Eval(Node.Kids[0], Frame);
        B := Eval(Node.Kids[1], Frame);
        Result := Item(A, B);
      end;
    nkSlice: Result := EvalSlice(Node, Frame);
    nkList: Result := Json.JsonArray(EvalAll(Node, Frame));
    nkTuple: Result := StringX.PyTuple(EvalAll(Node, Frame));
    nkDict:
      begin
        Result := Json.JsonObject(nil, []);
        for I := 0 to Length(Node.Kids) div 2 - 1 do
        begin
          A := Eval(Node.Kids[2 * I], Frame);
          B := Eval(Node.Kids[2 * I + 1], Frame);
          SetMember(Result, TextOf(A), B);
        end;
      end;
    nkCall:
      begin
        Args := ArgsOf(Node, Frame, 0);
        Result := Call(Node.Kids[0], Frame, Args);
      end;
    nkFilter, nkTest:
      begin
        A := Eval(Node.Kids[0], Frame);
        Args := ArgsOf(Node, Frame, 1);
        Args.Values[0] := A;
        if Node.Kind = nkFilter then
          Result := Filter(Node.Text, Args)
        else
          Result := Json.JsonBool(Test(Node.Text, Args));
      end;
    nkNeg, nkPos:
      begin
        A := Eval(Node.Kids[0], Frame);
        I := 2 * Ord(Node.Kind = nkPos) - 1;
        if IsWhole(A) then
          Result := Json.JsonInt(I * WholeOf(A))
        else
          Result := Json.JsonNumber(I * RealOf(A));
      end;
    nkNot:
      begin
        A := Eval(Node.Kids[0], Frame);
        Usable(A);
        Result := Json.JsonBool(not Truthy(A));
      end;
    nkAnd, nkOr:
      begin
        Result := Eval(Node.Kids[0], Frame);
        Usable(Result);
        if Truthy(Result) = (Node.Kind = nkAnd) then
          Result := Eval(Node.Kids[1], Frame);
      end;
    nkBinary:
      begin
        A := Eval(Node.Kids[0], Frame);
        B := Eval(Node.Kids[1], Frame);
        if Node.Text <> '~' then
          Exit(Arithmetic(Node.Text, A, B));
        Usable(A);
        Usable(B);
        if FEnv.FEscape and (IsSafe(A) or IsSafe(B)) then
          Result := SafeText(Escaped(A) + Escaped(B))
        else
          Result := Json.JsonString(TextOf(A) + TextOf(B));
      end;
    nkCompare: Result := Json.JsonBool(EvalCompare(Node, Frame));
    nkCond:
      begin
        A := Eval(Node.Kids[0], Frame);
        Usable(A);
        if Truthy(A) then
          Result := Eval(Node.Kids[1], Frame)
        else if Length(Node.Kids) > 2 then
          Result := Eval(Node.Kids[2], Frame)
        else
        begin
          Result := MakeUndefined('the inline if-expression on line ' +
            IntToStr(Node.Line) + ' evaluated to false and no else ' +
            'section was defined.');
          Result.IntValue := LENIENT;
        end;
      end;
  end;
end;

{ ---- Calls ---- }

function TRun.ArgsOf(Node: TTemplateNode; const Frame: IFrame;
  First: Integer): TTemplateArgs;
var
  I, J: Integer;
  V: TJsonValue;
begin
  Result.Values := nil;
  Result.Names := nil;
  Result.Named := nil;
  SetLength(Result.Values, First);
  for I := 0 to High(Node.Names) do
  begin
    V := Eval(Node.Kids[I + 1], Frame);
    case Node.Names[I] of
      '': Append(Result.Values, V);
      '*': Result.Values := Concat(Result.Values, Iterate(V));
      '**':
        for J := 0 to High(V.Keys) do
        begin
          AppendName(Result.Names, V.Keys[J]);
          Append(Result.Named, V.Values[J]);
        end;
    else
      AppendName(Result.Names, Node.Names[I]);
      Append(Result.Named, V);
    end;
  end;
end;

function TRun.CallMacro(Index: Integer; const Args: TTemplateArgs):
  TJsonValue;
var
  M: TMacro;
  Frame: IFrame;
  I, J, FirstDefault: Integer;
  V, Rest: TJsonValue;
  OldContext: TContext;
  OldBlock: TBlockPlace;
begin
  Deeper;
  M := FMacros[Index];
  Frame := TFrame.Create(M.Frame);
  FirstDefault := Length(M.Node.Names) - High(M.Node.Kids);
  for I := 0 to High(M.Node.Names) do
  begin
    J := FindName(Args.Names, M.Node.Names[I]);
    if (J >= 0) and (I <= High(Args.Values)) then
      Fail('macro ''' + M.Node.Text + ''' got multiple values for ' +
        'argument ''' + M.Node.Names[I] + '''');
    if J >= 0 then
      V := Args.Named[J]
    else if I <= High(Args.Values) then
      V := Args.Values[I]
    else if I >= FirstDefault then
      V := Eval(M.Node.Kids[I - FirstDefault + 1], Frame)
    else
      V := MakeUndefined('parameter ''' + M.Node.Names[I] +
        ''' was not provided');
    Frame.Store(M.Node.Names[I], V);
  end;
  Frame.Store('varargs', StringX.PyTuple(Copy(Args.Values,
    Length(M.Node.Names), Length(Args.Values))));
  Rest := Json.JsonObject(nil, []);
  for J := 0 to High(Args.Names) do
    if FindName(M.Node.Names, Args.Names[J]) < 0 then
      if Args.Names[J] = 'caller' then
        Frame.Store('caller', Args.Named[J])
      else
        SetMember(Rest, Args.Names[J], Args.Named[J]);
  Frame.Store('kwargs', Rest);
  OldContext := FContext;
  OldBlock := FBlock;
  FContext := M.Context;
  FBlock := M.Block;
  Result := Capture(M.Node.Kids[0], Frame);
  FContext := OldContext;
  FBlock := OldBlock;
  Dec(FDepth);
end;

{ loop(items), loop.cycle and loop.changed }
function TRun.CallLoop(const Loop: TJsonValue; const Name: string;
  const Args: TTemplateArgs; out Value: TJsonValue): Boolean;
var
  N: Integer;
  Start: SizeInt;
  Old, New: TJsonValue;
begin
  N := Loop.IntValue;
  Result := True;
  Value := Json.JsonNull;
  case Name of
    'cycle':
      begin
        if Args.Values = nil then
          Fail('no items for cycling given');
        { index0 is the first member }
        Value := Args.Values[Loop.Values[0].IntValue mod
          Length(Args.Values)];
      end;
    'changed':
      begin
        Old := Json.JsonArray(FLoops[N].Changed);
        New := Json.JsonArray(Args.Values);
        Value := Json.JsonBool(not FLoops[N].HasChanged or not Equal(Old,
          New));
        FLoops[N].Changed := Args.Values;
        FLoops[N].HasChanged := True;
      end;
    '':
      begin
        if not FLoops[N].Node.Flag then
          Fail('The loop must have the ''recursive'' marker to be called ' +
            'recursively.');
        Deeper;
        Start := FUsed;
        ExecFor(FLoops[N].Node, FLoops[N].Frame, Args.Value(0, 'iterable'),
          FLoops[N].Depth + 1);
        Value := TakeBack(Start);
        Dec(FDepth);
      end;
  else
    Result := False;
  end;
end;

function RangeOf(const Args: TTemplateArgs): TJsonValue;
var
  Start, Stop, Step, Count, I: Int64;
  Values: TTemplateValues;
begin
  Start := 0;
  Step := 1;
  Stop := Args.Int(0, 'stop', 0);
  if Length(Args.Values) > 1 then
  begin
    Start := Stop;
    Stop := Args.Int(1, 'stop', 0);
  end;
  if Length(Args.Values) > 2 then
    Step := Args.Int(2, 'step', 1);
  if (Args.Values = nil) or (Length(Args.Values) > 3) then
    Fail('range expected 1 to 3 arguments');
  if Step = 0 then
    Fail('range() arg 3 must not be zero');
  Count := 0;
  if (Stop - Start) * Step > 0 then
    Count := (Abs(Stop - Start) + Abs(Step) - 1) div Abs(Step);
  if Count > 10000000 then
    Fail('the range is too large');
  Values := nil;
  SetLength(Values, Count);
  for I := 0 to Count - 1 do
    Values[I] := Json.JsonInt(Start + I * Step);
  Result := Json.JsonArray(Values);
end;

{ what every template can call }
function TRun.CallGlobal(const Name: string; const Args: TTemplateArgs;
  out Value: TJsonValue): Boolean;
var
  I: Integer;
  Pair: TJsonValue;
  Start: SizeInt;
begin
  Result := True;
  Value := Json.JsonNull;
  case Name of
    'range': Value := RangeOf(Args);
    'dict', 'namespace':
      begin
        Value := Json.JsonObject(nil, []);
        if Args.Values <> nil then
          if Args.Values[0].Kind = jkObject then
            Value := Args.Values[0]
          else
            for Pair in Iterate(Args.Values[0]) do
              if Length(Pair.Items) = 2 then
                SetMember(Value, TextOf(Pair.Items[0]), Pair.Items[1])
              else
                Fail('dict needs pairs');
        for I := 0 to High(Args.Names) do
          SetMember(Value, Args.Names[I], Args.Named[I]);
        if Name = 'dict' then
          Exit;
        I := Length(FSpaces);
        SetLength(FSpaces, I + 1);
        FSpaces[I].Names := Copy(Value.Keys);
        FSpaces[I].Values := Iterate(Json.JsonArray(Value.Values));
        Value := Tagged(SPACE_TAG, I);
      end;
    'super':
      begin
        if FBlock.Name = '' then
          Exit(False);
        Start := FUsed;
        RunBlock(FBlock.Name, FBlock.Level + 1, FBlock.Frame);
        Value := TakeBack(Start);
      end;
  else
    Result := False;
  end;
end;

function TRun.Call(Callee: TTemplateNode; const Frame: IFrame;
  const Args: TTemplateArgs): TJsonValue;
var
  F, V: TJsonValue;
  Start: SizeInt;
begin
  if Callee.Kind = nkAttr then
  begin
    if (Callee.Kids[0].Kind = nkName) and (Callee.Kids[0].Text = 'self') and
      not Frame.Find('self', V) then
    begin
      Start := FUsed;
      RunBlock(Callee.Text, 0, FContext.Root);
      Exit(TakeBack(Start));
    end;
    V := Eval(Callee.Kids[0], Frame);
    NeedValue(V);
    if HasTag(V, LOOP_TAG) then
      if CallLoop(V, Callee.Text, Args, Result) then
        Exit;
    F := Member(V, Callee.Text);
    { the macros of an imported template are members }
    if not HasTag(F, MACRO_TAG) then
      if CallMethod(V, Callee.Text, Args, Result) then
        Exit;
  end
  else
  begin
    F := Eval(Callee, Frame);
    if (Callee.Kind = nkName) and IsUndefined(F) then
      if CallGlobal(Callee.Text, Args, Result) then
        Exit;
  end;
  NeedValue(F);
  if HasTag(F, MACRO_TAG) then
    Exit(CallMacro(F.IntValue, Args));
  if HasTag(F, LOOP_TAG) then
    if CallLoop(F, '', Args, Result) then
      Exit;
  Fail('''' + TypeName(F) + ''' object is not callable');
end;

{ ---- Statements ---- }

procedure TRun.Assign(Target: TTemplateNode; const Frame: IFrame;
  const Value: TJsonValue);
var
  Values: TTemplateValues;
  Space: TJsonValue;
  I, N: Integer;
begin
  case Target.Kind of
    nkTuple:
      begin
        NeedValue(Value);
        Values := Iterate(Value);
        N := Length(Target.Kids);
        if Length(Values) < N then
          Fail(Format('not enough values to unpack (expected %d, got %d)',
            [N, Length(Values)]));
        if Length(Values) > N then
          Fail(Format('too many values to unpack (expected %d)', [N]));
        for I := 0 to High(Values) do
          Assign(Target.Kids[I], Frame, Values[I]);
      end;
    nkAttr:
      begin
        Space := Lookup(Target.Text, Frame);
        if not HasTag(Space, SPACE_TAG) then
          Fail('cannot assign attribute on non-namespace object');
        N := Space.IntValue;
        I := FindName(FSpaces[N].Names, Target.Names[0]);
        if I >= 0 then
          FSpaces[N].Values[I] := Value
        else
        begin
          AppendName(FSpaces[N].Names, Target.Names[0]);
          Append(FSpaces[N].Values, Value);
        end;
      end;
  else
    Frame.Store(Target.Text, Value);
  end;
end;

procedure TRun.NewMacro(Node: TTemplateNode; const Frame: IFrame);
var
  N: Integer;
begin
  N := Length(FMacros);
  SetLength(FMacros, N + 1);
  FMacros[N].Node := Node;
  FMacros[N].Frame := Frame;
  FMacros[N].Context := FContext;
  FMacros[N].Block := FBlock;
end;

procedure TRun.ExecFor(Node: TTemplateNode; const Frame: IFrame;
  const Source: TJsonValue; Depth: Integer);
var
  Values, Kept: TTemplateValues;
  Inner: IFrame;
  V, Loop: TJsonValue;
  I, N: Integer;

  procedure Add(const Name: string; const Value: TJsonValue);
  begin
    AppendName(Loop.Keys, Name);
    SetLength(Loop.Values, Length(Loop.Keys));
    Loop.Values[High(Loop.Values)] := Value;
  end;

  procedure AddItem(const Name: string; Index: Integer);
  begin
    if (Index >= 0) and (Index <= High(Values)) then
      Add(Name, Values[Index])
    else
      Add(Name, MakeUndefined('there is no ' + Copy(Name, 1, 4) + ' item'));
  end;

begin
  Usable(Source);
  Values := Iterate(Source);
  if Node.Kids[2] <> nil then
  begin
    Kept := nil;
    for V in Values do
    begin
      Inner := TFrame.Create(Frame);
      Assign(Node.Kids[0], Inner, V);
      Loop := Eval(Node.Kids[2], Inner);
      if Truthy(Loop) then
        Append(Kept, V);
    end;
    Values := Kept;
  end;
  if Values = nil then
  begin
    if Node.Kids[4] <> nil then
    begin
      Inner := TFrame.Create(Frame);
      Exec(Node.Kids[4], Inner);
    end;
    Exit;
  end;
  N := Length(FLoops);
  SetLength(FLoops, N + 1);
  FLoops[N].Node := Node;
  FLoops[N].Frame := Frame;
  FLoops[N].Depth := Depth;
  for I := 0 to High(Values) do
  begin
    Loop := Json.JsonObject(nil, []);
    Loop.StringValue := LOOP_TAG;
    Loop.IntValue := N;
    { the first, see CallLoop }
    Add('index0', Json.JsonInt(I));
    Add('index', Json.JsonInt(I + 1));
    Add('revindex', Json.JsonInt(Length(Values) - I));
    Add('revindex0', Json.JsonInt(High(Values) - I));
    Add('first', Json.JsonBool(I = 0));
    Add('last', Json.JsonBool(I = High(Values)));
    Add('length', Json.JsonInt(Length(Values)));
    Add('depth', Json.JsonInt(Depth));
    Add('depth0', Json.JsonInt(Depth - 1));
    AddItem('previtem', I - 1);
    AddItem('nextitem', I + 1);
    Inner := TFrame.Create(Frame);
    Inner.Store('loop', Loop);
    Assign(Node.Kids[0], Inner, Values[I]);
    Exec(Node.Kids[3], Inner);
  end;
end;

{ the template of a name, or the first of several that there is }
function TRun.Pick(const Names: TJsonValue; MayMiss: Boolean): TTemplate;
var
  V: TJsonValue;
  Choices: TTemplateValues;
begin
  NeedValue(Names);
  Choices := nil;
  if Names.Kind = jkArray then
    Choices := ItemsOf(Names)
  else
    Append(Choices, Names);
  for V in Choices do
    try
      Exit(FEnv.GetTemplate(TextOf(V)));
    except
      on ETemplateNotFound do
        if (Names.Kind <> jkArray) and not MayMiss then
          raise;
    end;
  if not MayMiss then
    raise ETemplateNotFound.Create('none of the templates given were found');
  Result := nil;
end;

{ what a template defines, as an object }
function TRun.Module(T: TTemplate; const Frame: IFrame): TJsonValue;
var
  Root: IFrame;
  Start: SizeInt;
  Names: TStringArray;
  Values: TTemplateValues;
  I: Integer;
begin
  Root := TFrame.Create(Frame);
  Start := FUsed;
  RunTemplate(T, Root);
  FUsed := Start;
  Root.Own(Names, Values);
  Result := Json.JsonObject(nil, []);
  for I := 0 to High(Names) do
    if Names[I][1] <> '_' then
      SetMember(Result, Names[I], Values[I]);
end;

procedure TRun.RunBlock(const Name: string; Level: Integer;
  const Frame: IFrame);
var
  Block: TTemplateNode;
  Seen: Integer;
  Old: TBlockPlace;
  Inner: IFrame;
begin
  Seen := 0;
  for Block in FContext.Blocks do
    if Block.Text = Name then
    begin
      Inc(Seen);
      if Seen <= Level then
        Continue;
      if Block.Flag2 then
        Fail('Required block ''' + Name + ''' not found');
      Deeper;
      Old := FBlock;
      FBlock.Name := Name;
      FBlock.Level := Level;
      FBlock.Frame := Frame;
      Inner := TFrame.Create(Frame);
      Exec(Block.Kids[0], Inner);
      FBlock := Old;
      Dec(FDepth);
      Exit;
    end;
  if Level = 0 then
    raise EUndefined.Create('there is no block called ''' + Name + '''');
  raise EUndefined.Create('there is no parent block called ''' + Name +
    '''.');
end;

procedure TRun.RunTemplate(T: TTemplate; const Root: IFrame);
var
  OldContext: TContext;
  OldBlock: TBlockPlace;
  Node: TTemplateNode;
  Start: SizeInt;
begin
  Deeper;
  OldContext := FContext;
  OldBlock := FBlock;
  FBlock.Name := '';
  FContext := TContext.Create;
  FContexts.Add(FContext);
  FContext.Root := Root;
  repeat
    FContext.Parent := nil;
    FContext.Blocks := Concat(FContext.Blocks, T.FBlocks);
    for Node in T.FRoot.Kids do
      if FContext.Parent = nil then
        Exec(Node, Root)
      else if Node.Kind <> nkBlock then
      begin
        { outside of its blocks a child says nothing, but it may set }
        Start := FUsed;
        Exec(Node, Root);
        FUsed := Start;
      end;
    T := FContext.Parent;
  until T = nil;
  FContext := OldContext;
  FBlock := OldBlock;
  Dec(FDepth);
end;

{ what a node says, through filters around a hole }
function TRun.Filtered(Filters, Node: TTemplateNode; const Frame: IFrame):
  TJsonValue;
var
  Inner: IFrame;
  Text: TJsonValue;
begin
  Inner := TFrame.Create(Frame);
  Text := Capture(Node, Inner);
  FHole := Text;
  Result := Eval(Filters, Frame);
end;

procedure TRun.Exec(Node: TTemplateNode; const Frame: IFrame);
var
  Kid: TTemplateNode;
  V: TJsonValue;
  I, J: Integer;
  Inner: IFrame;
  T: TTemplate;
  Args: TTemplateArgs;
begin
  case Node.Kind of
    nkText: Put(Node.Text);
    nkPrint:
      begin
        V := Eval(Node.Kids[0], Frame);
        Usable(V);
        if FEnv.FEscape then
          Put(Escaped(V))
        else
          Put(TextOf(V));
      end;
    nkBody:
      for Kid in Node.Kids do
        Exec(Kid, Frame);
    nkIf:
      begin
        I := 0;
        while I < High(Node.Kids) do
        begin
          V := Eval(Node.Kids[I], Frame);
          Usable(V);
          if Truthy(V) then
          begin
            Exec(Node.Kids[I + 1], Frame);
            Exit;
          end;
          Inc(I, 2);
        end;
        if I = High(Node.Kids) then
          Exec(Node.Kids[I], Frame);
      end;
    nkFor:
      begin
        V := Eval(Node.Kids[1], Frame);
        ExecFor(Node, Frame, V, 1);
      end;
    nkSet:
      begin
        V := Eval(Node.Kids[1], Frame);
        Assign(Node.Kids[0], Frame, V);
      end;
    nkSetBlock:
      begin
        V := Filtered(Node.Kids[1], Node.Kids[2], Frame);
        Assign(Node.Kids[0], Frame, V);
      end;
    nkFilterBlock:
      begin
        V := Filtered(Node.Kids[0], Node.Kids[1], Frame);
        Put(TextOf(V));
      end;
    nkWith:
      begin
        Inner := TFrame.Create(Frame);
        for I := 0 to High(Node.Kids) div 2 - 1 do
        begin
          V := Eval(Node.Kids[2 * I + 1], Frame);
          Assign(Node.Kids[2 * I], Inner, V);
        end;
        Exec(Node.Kids[High(Node.Kids)], Inner);
      end;
    nkMacro:
      begin
        NewMacro(Node, Frame);
        Frame.Store(Node.Text, Tagged(MACRO_TAG, High(FMacros)));
      end;
    nkCallBlock:
      begin
        NewMacro(Node.Kids[0], Frame);
        V := Tagged(MACRO_TAG, High(FMacros));
        Args := ArgsOf(Node.Kids[1], Frame, 0);
        AppendName(Args.Names, 'caller');
        Append(Args.Named, V);
        V := Call(Node.Kids[1].Kids[0], Frame, Args);
        Put(TextOf(V));
      end;
    nkInclude:
      begin
        V := Eval(Node.Kids[0], Frame);
        T := Pick(V, Node.Flag);
        if T = nil then
          Exit;
        if Node.Flag2 then
          Inner := TFrame.Create(nil)
        else
          Inner := TFrame.Create(Frame);
        RunTemplate(T, Inner);
      end;
    nkImport, nkFrom:
      begin
        V := Eval(Node.Kids[0], Frame);
        T := Pick(V, False);
        Inner := nil;
        if Node.Flag then
          Inner := Frame;
        V := Module(T, Inner);
        if Node.Kind = nkImport then
          Frame.Store(Node.Text, V)
        else
          for I := 0 to High(Node.Names) div 2 do
          begin
            J := FindName(V.Keys, Node.Names[2 * I]);
            if J >= 0 then
              Frame.Store(Node.Names[2 * I + 1], V.Values[J])
            else
              Frame.Store(Node.Names[2 * I + 1], MakeUndefined('the ' +
                'template does not export the requested name ''' +
                Node.Names[2 * I] + ''''));
          end;
      end;
    nkExtends:
      begin
        if FContext.Parent <> nil then
          Fail('extended multiple times');
        V := Eval(Node.Kids[0], Frame);
        FContext.Parent := Pick(V, False);
      end;
    nkBlock:
      if Node.Flag then
        RunBlock(Node.Text, 0, Frame)
      else
        RunBlock(Node.Text, 0, FContext.Root);
  end;
end;

{ ---- Templates ---- }

constructor TTemplate.Create(Env: TTemplateEnv; const Source, Name: string);
var
  Reader: TReader;
  Ended: string;
  I: Integer;
  Node: TTemplateNode;
begin
  inherited Create;
  FEnv := Env;
  FName := Name;
  Reader := TReader.Create;
  Reader.FNodes := TFPList.Create;
  try
    Reader.FEnv := Env;
    Reader.FTemplate := Self;
    Reader.Split(Source);
    FRoot := Reader.Body([], Ended);
  finally
    if FRoot = nil then
      { the tree has holes: free the nodes one by one }
      for I := 0 to Reader.FNodes.Count - 1 do
      begin
        Node := TTemplateNode(Reader.FNodes[I]);
        Node.Kids := nil;
        Node.Free;
      end;
    Reader.FNodes.Free;
    Reader.Free;
  end;
end;

destructor TTemplate.Destroy;
begin
  FRoot.Free;
  inherited Destroy;
end;

function TTemplate.Render(const Data: TJsonValue): string;
var
  Run: TRun;
  Root, Own: IFrame;
  I: Integer;
begin
  Run := TRun.Create(FEnv);
  try
    Root := TFrame.Create(nil);
    for I := 0 to High(Data.Keys) do
      Root.Store(Data.Keys[I], Data.Values[I]);
    { what the template sets is its own }
    Own := TFrame.Create(Root);
    Run.RunTemplate(Self, Own);
    Result := Copy(Run.FOut, 1, Run.FUsed);
  finally
    Run.Free;
  end;
end;

destructor TTemplateEnv.Destroy;
var
  T: TTemplate;
begin
  for T in FTemplates do
    T.Free;
  inherited Destroy;
end;

{ the place of a name, a new one if there is none }
function PlaceOf(var Names: TStringArray; const Name: string): Integer;
begin
  Result := FindName(Names, Name);
  if Result >= 0 then
    Exit;
  AppendName(Names, Name);
  Result := High(Names);
end;

procedure TTemplateEnv.AddTemplate(const Name, Source: string);
var
  I: Integer;
begin
  I := PlaceOf(FSourceNames, Name);
  SetLength(FSources, Length(FSourceNames));
  FSources[I] := Source;
  { one of this name that was read before is out of date, but may be in use }
  I := FindName(FNames, Name);
  if I >= 0 then
    FNames[I] := #0;
end;

function TTemplateEnv.GetTemplate(const Name: string): TTemplate;
var
  I: Integer;
  Source, FileName, Part: string;
  Stream: TFileStream;
begin
  I := FindName(FNames, Name);
  if I >= 0 then
    Exit(FTemplates[I]);
  I := FindName(FSourceNames, Name);
  if I >= 0 then
    Source := FSources[I]
  else
  begin
    { nothing outside of the directory }
    FileName := ExcludeTrailingPathDelimiter(FDirectory);
    for Part in Name.Split(['/']) do
      if (FDirectory = '') or (Part = '..') or (Pos('\', Part) > 0) or
        (Pos(':', Part) > 0) then
        raise ETemplateNotFound.Create(Name)
      else if (Part <> '') and (Part <> '.') then
        FileName := FileName + PathDelim + Part;
    if not FileExists(FileName) then
      raise ETemplateNotFound.Create(Name);
    Source := '';
    Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Source, Stream.Size);
      if Source <> '' then
        Stream.ReadBuffer(Source[1], Length(Source));
    finally
      Stream.Free;
    end;
  end;
  Result := TTemplate.Create(Self, Source, Name);
  AppendName(FNames, Name);
  SetLength(FTemplates, Length(FNames));
  FTemplates[High(FTemplates)] := Result;
end;

function TTemplateEnv.FromText(const Source: string): TTemplate;
begin
  Result := TTemplate.Create(Self, Source);
end;

function TTemplateEnv.Render(const Name: string; const Data: TJsonValue):
  string;
begin
  Result := GetTemplate(Name).Render(Data);
end;

function TTemplateEnv.RenderText(const Source: string;
  const Data: TJsonValue): string;
var
  T: TTemplate;
begin
  T := FromText(Source);
  try
    Result := T.Render(Data);
  finally
    T.Free;
  end;
end;

procedure TTemplateEnv.AddFilter(const Name: string;
  Filter: TTemplateFilter);
var
  I: Integer;
begin
  I := PlaceOf(FFilterNames, Name);
  SetLength(FFilters, Length(FFilterNames));
  FFilters[I] := Filter;
end;

procedure TTemplateEnv.AddTest(const Name: string; Test: TTemplateTest);
var
  I: Integer;
begin
  I := PlaceOf(FTestNames, Name);
  SetLength(FTests, Length(FTestNames));
  FTests[I] := Test;
end;

procedure TTemplateEnv.SetGlobal(const Name: string;
  const Value: TJsonValue);
var
  I: Integer;
begin
  I := PlaceOf(FGlobalNames, Name);
  SetLength(FGlobals, Length(FGlobalNames));
  FGlobals[I] := Value;
end;

function RenderTemplate(const Source: string; const Data: TJsonValue):
  string;
var
  Env: TTemplateEnv;
begin
  Env := TTemplateEnv.Create;
  try
    Result := Env.RenderText(Source, Data);
  finally
    Env.Free;
  end;
end;

end.
