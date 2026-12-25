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
  { no text of a template begins with a character 0, so a tag cannot be
    mistaken for a value }
  UNDEFINED_TAG = #0'undefined ';
  MACRO_TAG = #0'macro';
  SPACE_TAG = #0'namespace';
  LOOP_TAG = #0'loop';
  { what Python counts as white space, within ASCII }
  WHITE = [' ', #9, #10, #11, #12, #13];

{ ---- Values ---- }

{ Undefined is null with a tag, a macro or namespace null with a tag and a
  number, a loop an object with a tag, safe text a string with IsInt }

function MakeUndefined(const Message: string): TJsonValue;
begin
  Result := Json.JsonNull;
  { the text of the tag also carries the message, for an error that comes
    later }
  Result.StringValue := UNDEFINED_TAG + Message;
end;

function HasTag(const V: TJsonValue; const Tag: string): Boolean;
begin
  { a string is left out, because its StringValue belongs to the user }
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
  { the place in the list of macros, namespaces or loops of the run }
  Result.IntValue := Number;
end;

function SafeText(const Text: string): TJsonValue;
begin
  Result := Json.JsonString(Text);
  { IsInt has no meaning in a string, so it is free to mark safe text }
  Result.IsInt := True;
end;

function IsSafe(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkString) and V.IsInt;
end;

function LikeText(const Text: string; const Model: TJsonValue): TJsonValue;
begin
  Result := Json.JsonString(Text);
  { what a filter makes of safe text is safe again }
  Result.IsInt := IsSafe(Model);
end;

procedure FailUndefined(const V: TJsonValue);
begin
  { the message without the tag }
  raise EUndefined.Create(Copy(V.StringValue, Length(UNDEFINED_TAG) + 1,
    MaxInt));
end;

procedure NeedValue(const V: TJsonValue);
begin
  { an undefined value may be printed or tested, but not worked with }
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
        { as Jinja prints it: nothing at all }
        Result := ''
      else if Value.StringValue <> '' then
        { a macro or namespace: its tag without the character 0 }
        Result := '<' + Copy(Value.StringValue, 2, MaxInt) + '>'
      else
        Result := 'None';
  else
    Result := StringX.PythonStrOf(Value);
  end;
end;

function TypeName(const V: TJsonValue): string;
begin
  { the names of Python's types, for the messages }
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
      { the same five replacements as MarkupSafe }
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
  { safe text is not escaped a second time }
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
  { at most one character for each byte }
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    L := 1;
    { a byte from 192 on begins a character of several bytes; those from 128
      to 191 follow it }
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
    { every byte but the following ones begins a character }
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
          { an object gives its keys, a string its characters }
          Parts := V.Keys
        else
          Parts := CharsOf(V.StringValue);
        SetLength(Result, Length(Parts));
        for I := 0 to High(Parts) do
          Result[I] := Json.JsonString(Parts[I]);
      end;
  else
    { an undefined value counts as empty here }
    if not IsUndefined(V) then
      Fail('''' + TypeName(V) + ''' object is not iterable');
  end;
end;

function Truthy(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    { None is false; a macro and a namespace are true }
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
  { True and False are numbers in Python, 1 and 0 }
  Result := V.Kind in [jkNumber, jkBool];
end;

function IsWhole(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or ((V.Kind = jkNumber) and V.IsInt);
end;

function WholeOf(const V: TJsonValue): Int64;
begin
  { raises the message of the undefined value itself }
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
  { as a Double a whole number is exact up to 2 to the 53rd power }
  if IsWhole(V) then
    Result := WholeOf(V)
  else if V.Kind = jkNumber then
    Result := V.NumberValue
  else
    Fail('a number is required, not ' + TypeName(V));
end;

function FindName(const Names: TStringArray; const Name: string): Integer;
begin
  { from the end, so that the last one of two equal names wins }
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
  { whole numbers are compared as such, without a detour through Double }
  if IsWhole(A) and IsWhole(B) then
    Exit(WholeOf(A) = WholeOf(B));
  if IsNumber(A) and IsNumber(B) then
    Exit(RealOf(A) = RealOf(B));
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    { all undefined values are equal; a macro is only equal to itself }
    jkNull: Result := (IsUndefined(A) and IsUndefined(B)) or
      ((A.StringValue = B.StringValue) and (A.IntValue = B.IntValue));
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        { (1, 2) and [1, 2] are different in Python }
        if (Length(A.Items) <> Length(B.Items)) or (StringX.IsPyTuple(A) <>
          StringX.IsPyTuple(B)) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not Equal(A.Items[I], B.Items[I]) then
            Exit(False);
      end;
  else
    { the order of the keys does not matter }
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
      { 1 for greater and -1 for less, since they are not equal }
      Result := 2 * Ord(WholeOf(A) > WholeOf(B)) - 1
    else
      Result := 2 * Ord(RealOf(A) > RealOf(B)) - 1;
  end
  else if (A.Kind = jkString) and (B.Kind = jkString) then
  begin
    { by bytes, which for UTF-8 is the order of the code points }
    I := CompareStr(A.StringValue, B.StringValue);
    Result := Ord(I > 0) - Ord(I < 0);
  end
  else if (A.Kind = jkArray) and (B.Kind = jkArray) and
    (StringX.IsPyTuple(A) = StringX.IsPyTuple(B)) then
  begin
    { the first items that differ decide }
    for I := 0 to High(A.Items) do
    begin
      if I > High(B.Items) then
        Exit(1);
      if not Equal(A.Items[I], B.Items[I]) then
        Exit(Compare(A.Items[I], B.Items[I]));
    end;
    { all equal so far: the shorter one comes first }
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
        { the only case in which Python refuses to look }
        if Item.Kind <> jkString then
          Fail('''in <string>'' requires string as left operand, not ' +
            TypeName(Item));
        { Pos does not find an empty text, Python does }
        Result := (Item.StringValue = '') or
          (Pos(Item.StringValue, Whole.StringValue) > 0);
      end;
    { a dict is asked for its keys }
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
  { div cuts towards 0, Python rounds down: -7 // 2 is -4 }
  Result := A div B;
  if (A mod B <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

{ a power that must fit an Int64 }
function WholePower(Base, Exponent: Int64): Int64;
var
  I: Int64;
begin
  { -1, 0 and 1 }
  if (Exponent > 0) and (Base >= -1) and (Base <= 1) then
  begin
    { these need no loop, however large the exponent is }
    if Odd(Exponent) then
      Exit(Base);
    { an even exponent makes 1 of -1, and 0 and 1 stay }
    Exit(Base * Base);
  end;
  Result := 1;
  for I := 1 to Exponent do
  begin
    { a little below 2 to the 63rd power; tested before the product is made }
    if Abs(Double(Result)) * Abs(Double(Base)) > 9.2E18 then
      Fail('the number is too large');
    Result := Result * Base;
  end;
end;

function RealPower(Base, Exponent: Double): Double;
var
  I: Integer;
begin
  { also for a base of 0 }
  if Exponent = 0 then
    Exit(1);
  if Base = 0 then
  begin
    if Exponent < 0 then
      Fail('0.0 cannot be raised to a negative power');
    Exit(0);
  end;
  { repeated multiplication, which gives whole results for whole numbers }
  if (Frac(Exponent) = 0) and (Abs(Exponent) < 1024) then
  begin
    Result := 1;
    for I := 1 to Round(Abs(Exponent)) do
      Result := Result * Base;
    if Exponent < 0 then
      { a negative exponent is 1 divided by the power }
      Result := 1 / Result;
    Exit;
  end;
  if Base < 0 then
    Fail('complex numbers are not supported');
  { a square root is exact on every processor, unlike Exp and Ln in Double }
  if (Frac(Exponent * 2) = 0) and (Abs(Exponent) < 512) then
  begin
    { the whole part as above, and one square root for the half }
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
    { True and False go in as texts, as in 'True' }
    if IsWhole(Values[I]) and (Values[I].Kind = jkNumber) then
      Args[I] := FormatX.FmtInt(Values[I].IntValue)
    else if Values[I].Kind = jkNumber then
      Args[I] := FormatX.FmtFloat(Values[I].NumberValue)
    { the format is markup and the value is not }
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
  { R and S are the operands as real numbers, X and Y as whole ones }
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
    { 'ab' * 3; a negative count gives an empty text }
    if What.Kind = jkString then
      Exit(LikeText(FormatX.FormatRepeat(What.StringValue, Count), What));
    if Count < 0 then
      Count := 0;
    { the same for lists and tuples }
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
  { a text on the left of % is a format }
  if (Op = '%') and (A.Kind = jkString) then
  begin
    { a tuple brings several values, anything else is one }
    if StringX.IsPyTuple(B) then
      Values := ItemsOf(B)
    else
      Append(Values, B);
    Exit(Percent(A, Values));
  end;
  NeedValue(B);
  if (Op = '+') and (A.Kind = jkString) and (B.Kind = jkString) then
  begin
    { text that is not safe is escaped when it meets safe text }
    if IsSafe(A) or IsSafe(B) then
      Exit(SafeText(Escaped(A) + Escaped(B)));
    Exit(Json.JsonString(A.StringValue + B.StringValue));
  end;
  if (Op = '+') and (A.Kind = jkArray) and (B.Kind = jkArray) and
    (StringX.IsPyTuple(A) = StringX.IsPyTuple(B)) then
  begin
    { copies the items, so that the lists of the program stay as they are }
    Values := ItemsOf(A);
    for V in B.Items do
      Append(Values, V);
    Exit(Listed(A));
  end;
  { the count may stand on either side }
  if (Op = '*') and (A.Kind in [jkString, jkArray]) and IsWhole(B) then
    Exit(Times(A, WholeOf(B)));
  if (Op = '*') and (B.Kind in [jkString, jkArray]) and IsWhole(A) then
    Exit(Times(B, WholeOf(A)));
  if not (IsNumber(A) and IsNumber(B)) then
    Unsupported;
  R := RealOf(A);
  S := RealOf(B);
  { a name for the case, before the processor stops the program }
  if (S = 0) and ((Op = '/') or (Op = '//') or (Op = '%')) then
    Fail('division by zero');
  { / always gives a real number, and so does a negative exponent }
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
      { the remainder has the sign of the divisor, as in Python }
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
    { rounded down: one less for a negative result with a fraction }
    '//': R := Int(R / S) - Ord(Frac(R / S) < 0);
    '%':
      begin
        R := R - S * Int(R / S);
        { the remainder of Pascal has the sign of R, that of Python the one of
          S }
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
  { a negative Index asks for a name only }
  Result := ((Index >= 0) and (Index <= High(Values))) or
    (FindName(Names, Name) >= 0);
end;

function TTemplateArgs.Value(Index: Integer; const Name: string):
  TJsonValue;
var
  I: Integer;
begin
  { the name first; Python would refuse both at once }
  I := FindName(Names, Name);
  if I >= 0 then
    Exit(Named[I]);
  if (Index >= 0) and (Index <= High(Values)) then
    Exit(Values[Index]);
  Fail('missing argument ''' + Name + '''');
  { never reached, only for the compiler }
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
    { some are nil, such as a missing else }
    Kid.Free;
  inherited Destroy;
end;

function TTemplateNode.Add(Kid: TTemplateNode): TTemplateNode;
begin
  SetLength(Kids, Length(Kids) + 1);
  Kids[High(Kids)] := Kid;
  { so that calls can be chained: Node.Add(A).Add(B) }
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
    { while the tree is not whole it cannot free them }
    FNodes: TFPList;              { all, to free them after an error }
    FTokens: array of TToken;
    FCount, FPos: Integer;
    { ---- tokens ---- }
    FText: string;
    FAt, FLine: Integer;
    { whether the text at FAt begins a line, for LstripBlocks }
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
  { the message has the line as well, because many programs only show the
    message }
  E := ETemplateSyntax.Create(Message + ' (line ' + IntToStr(Line) + ')');
  E.Line := Line;
  E.TemplateName := FTemplate.FName;
  raise E;
end;

procedure TReader.AddToken(Kind: TTokenKind; const Text: string);
begin
  if FCount = Length(FTokens) then
    { doubled each time, so that the many tokens do not copy the list again
      and again }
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
  { every way forward that may pass a line end goes through here }
  for I := FAt to At - 1 do
    if FText[I] = #10 then
      Inc(FLine);
  FAt := At;
end;

{ '-' or '+' of a tag, or a blank }
function TReader.MarkAt(At: Integer): Char;
begin
  Result := ' ';
  { the sign stands right behind the opening or right before the closing of a
    tag }
  if (At <= Length(FText)) and (FText[At] in ['-', '+']) then
    Result := FText[At];
end;

{ what of the white space behind a tag goes with it }
procedure TReader.AfterTag(Dash, Trimmed: Boolean);
var
  Q: Integer;
begin
  Q := FAt;
  { a minus takes all white space, over several lines if there are }
  if Dash then
    while (Q <= Length(FText)) and (FText[Q] in WHITE) do
      Inc(Q)
  { TrimBlocks takes one line end only }
  else if Trimmed and Looking(#10, Q) then
    Inc(Q);
  { the next text begins a line if a line end was taken just now }
  FLineStart := (Q > FAt) and (FText[Q - 1] = #10);
  MoveTo(Q);
end;

{ the text before a tag that begins behind Last }
procedure TReader.AddText(Last: Integer; Mark: Char; MayStrip: Boolean);
var
  T: string;
  L, I: Integer;
begin
  { the text may be empty when two tags touch }
  T := Copy(FText, FAt, Last - FAt + 1);
  { a minus in front takes all white space before the tag }
  if Mark = '-' then
    while (T <> '') and (T[Length(T)] in WHITE) do
      SetLength(T, Length(T) - 1)
  { a plus switches LstripBlocks off for this tag }
  else if (Mark <> '+') and FEnv.FLstrip and MayStrip then
  begin
    { the last line of the text, on which the tag stands }
    L := LastDelimiter(#10, T);
    { without a line end in the text the tag can still be the first on its
      line }
    if (L > 0) or FLineStart then
    begin
      I := Length(T);
      while (I > L) and (T[I] in WHITE) do
        Dec(I);
      { only blanks before the tag: they go, and the line end stays }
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
  { over the opening of the tag and its sign }
  Inc(At, 2 + Ord(MarkAt(At + 2) <> ' '));
  SkipWhite;
  if not Looking(Word, At) then
    Exit(0);
  Inc(At, Length(Word));
  SkipWhite;
  Mark := MarkAt(At);
  Inc(At, Ord(Mark <> ' '));
  { anything else in the tag: it is another one }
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
    { the first byte has the number of bytes in its top bits, and each further
      byte six bits }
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
  { the closing quote is the same as the opening one }
  while (P <= Length(FText)) and (FText[P] <> Quote) do
  begin
    if (FText[P] = '\') and (P < Length(FText)) then
    begin
      Inc(P);
      case FText[P] of
        { the escapes of Python }
        'n': Text := Text + #10;
        't': Text := Text + #9;
        'r': Text := Text + #13;
        'a': Text := Text + #7;
        'b': Text := Text + #8;
        'f': Text := Text + #12;
        'v': Text := Text + #11;
        '0': Text := Text + #0;
        '\', '''', '"': Text := Text + FText[P];
        { a line that ends in a backslash goes on in the next one }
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
        { an unknown escape stays as it is, with its backslash }
        Text := Text + '\' + FText[P];
      end;
    end
    else
      Text := Text + FText[P];
    Inc(P);
  end;
  { the text ended before the closing quote }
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
    { past the end there is a 0, which is in none of the sets }
    Result := #0;
    if P <= Length(FText) then
      Result := FText[P];
  end;

begin
  Q := FAt;
  Kind := tkInt;
  { hexadecimal, octal or binary }
  if (At(Q) = '0') and (At(Q + 1) in ['x', 'X', 'o', 'O', 'b', 'B']) then
  begin
    Inc(Q, 2);
    while At(Q) in DIGITS + ['a'..'f', 'A'..'F'] do
      Inc(Q);
    Text := Copy(FText, FAt + 2, Q - FAt - 2);
    case At(FAt + 1) of
      { the same number as Pascal writes it: $, & or % in front }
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
    { a point without a digit after it is an attribute or a slice, and no
      fraction }
    if (At(Q) = '.') and (At(Q + 1) in ['0'..'9']) then
    begin
      Kind := tkFloat;
      Inc(Q);
      while At(Q) in DIGITS do
        Inc(Q);
    end;
    { the e of 1e5, but not that of a name }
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
  { 1_000_000 is one million }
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
    { the line where the tag begins says more than the end of the file }
    if Q > Length(FText) then
      Error('unexpected end of template', Start);
    { inside of brackets nothing can close the tag, so a dict may end in two
      closing braces }
    if Open = '' then
    begin
      { before the end of an output tag a plus is no sign }
      Mark := MarkAt(Q);
      if (Mark = '+') and (EndKind = tkPrintEnd) then
        Mark := ' ';
      if Looking(Closing, Q + Ord(Mark <> ' ')) then
      begin
        AddToken(EndKind, '');
        Inc(FAt, Length(Closing) + Ord(Mark <> ' '));
        { the output tag leaves the line end behind it alone }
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
          { one character, unless a longer operator fits }
          Op := FText[Q];
          for I := 0 to High(WIDE) do
            if Looking(WIDE[I], Q) then
              Op := WIDE[I];
          case Op of
            '!': Error('unexpected char ''!''', FLine);
            { remember what has to be closed, the innermost at the end }
            '(', '[', '{': Open := Open + Op;
            ')', ']', '}':
              begin
                { the last one opened and this one must be a pair }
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
      { bytes from 128 on are letters, so names in any language work }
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
  { an error names the line of the raw tag, not the end of the file }
  Start := FLine;
  MoveTo(At);
  AfterTag(Mark = '-', False);
  Q := FAt;
  EndAt := 0;
  repeat
    { look at each block tag until one is endraw; everything before it is text
      }
    Q := Pos('{%', FText, Q);
    if Q = 0 then
      Error('Missing end of raw directive', Start);
    EndAt := RawTag(Q, 'endraw', Mark);
    if EndAt = 0 then
      { another tag, which is only text here }
      Inc(Q, 2);
  until EndAt > 0;
  { the text is handled like any other before a block tag }
  AddText(Q - 1, MarkAt(Q + 2), True);
  MoveTo(EndAt);
  { the line end after endraw goes with TrimBlocks as well }
  AfterTag(Mark = '-', (Mark = ' ') and FEnv.FTrim);
end;

procedure TReader.Split(const Source: string);
var
  Q, EndAt: Integer;
  Mark: Char;
begin
  { one kind of line end, so that the rest looks for one character only }
  FText := AdjustLineBreaks(Source, tlbsLF);
  { Jinja drops the last line end of a template too }
  if not FEnv.FKeepNewline and (FText <> '') and
    (FText[Length(FText)] = #10) then
    SetLength(FText, Length(FText) - 1);
  FAt := 1;
  FLine := 1;
  FLineStart := True;
  while FAt <= Length(FText) do
  begin
    Q := FAt;
    { up to the next opening of a tag }
    while (Q < Length(FText)) and not ((FText[Q] = '{') and (FText[Q + 1] in
      ['{', '%', '#'])) do
      Inc(Q);
    { no tag any more: the rest is text }
    if Q >= Length(FText) then
    begin
      AddToken(tkData, Copy(FText, FAt, MaxInt));
      Break;
    end;
    { LstripBlocks is for blocks and comments, not for output }
    AddText(Q - 1, MarkAt(Q + 2), FText[Q + 1] <> '{');
    FLineStart := False;
    case FText[Q + 1] of
      '#':
        begin
          { a comment has no tokens; it only moves the place }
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
          { over the opening and a sign }
          FAt := Q + 2 + Ord(MarkAt(Q + 2) <> ' ');
          ReadTag('}}', tkPrintEnd);
        end;
      '%':
        begin
          { raw is special, because what follows must not be cut into tokens }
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
  { kept in a list too, in case the reading ends in an error }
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
  { the end can be taken again and again }
  if Result.Kind <> tkEof then
    Inc(FPos);
end;

procedure TReader.Unexpected;
begin
  { a message that fits what stands there }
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
  { the condition comes in the middle, after the value that was read already }
  while SkipWord('if') do
  begin
    First := Result;
    Result := NewNode(nkCond, First.Line).Add(OrExpr).Add(First);
    if SkipWord('else') then
      { the part behind else may be a condition again }
      Result.Add(Expression());
  end;
end;

function TReader.OrExpr: TTemplateNode;
begin
  Result := AndExpr;
  { from left to right, so the tree grows on the left }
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
  { not a == b means not (a == b), since comparisons bind stronger }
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
  { a < b < c is one node with all operands in Kids and the operators in Names
    }
  repeat
    Op := '';
    if IsOp('==') or IsOp('!=') or IsOp('<') or IsOp('<=') or IsOp('>') or
      IsOp('>=') then
      Op := Take.Text
    else if SkipWord('in') then
      Op := 'in'
    { not in is two words, so it needs a look at the second }
    else if IsWord('not') and (FTokens[FPos + 1].Kind = tkName) and
      (FTokens[FPos + 1].Text = 'in') then
    begin
      Inc(FPos, 2);
      Op := 'not in';
    end;
    if Op = '' then
      Exit;
    { the node is made at the first operator; a value alone stays as it is }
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
      { ~ binds stronger than + here, as in Jinja }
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
  { from the left: 2 ** 3 ** 2 is 64 in Jinja and not 512 as in Python }
  while SkipOp('**') do
    Result := NewNode(nkBinary, Result.Line, '**').Add(Result).Add(Unary);
end;

function TReader.Unary(WithFilter: Boolean): TTemplateNode;
begin
  if SkipOp('-') then
    { no filter yet: in -1|abs the filter belongs to the whole }
    Result := NewNode(nkNeg, FTokens[FPos].Line).Add(Unary(False))
  else if SkipOp('+') then
    Result := NewNode(nkPos, FTokens[FPos].Line).Add(Unary(False))
  else
    Result := Primary;
  { then what follows a value: a point, an index or a call }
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
      { a comma may stand at the end }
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
    { a value in parentheses, or a tuple if there is a comma }
    Result := TupleExpr(False, True);
    NeedOp(')');
    Exit;
  end;
  Result := NewNode(nkConst, T.Line);
  { a constant until it turns out to be something else }
  case T.Kind of
    tkName:
      { the constants are allowed with a small and a capital letter }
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
        { texts that follow each other are one, as in Python }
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
  { () is the empty tuple }
  if Parens and IsOp(')') then
    Exit(NewNode(nkTuple, FTokens[FPos].Line));
  First := One;
  { without a comma it is no tuple }
  if not IsOp(',') then
    Exit(First);
  Result := NewNode(nkTuple, First.Line).Add(First);
  while SkipOp(',') do
  begin
    { a comma at the end; what stands here belongs to the tag }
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
    { in any order and number: a.b[1](2).c }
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
    { a.b }
    if T.Kind = tkName then
      Exit(NewNode(nkAttr, T.Line, T.Text).Add(Node));
    Result := NewNode(nkConst, T.Line);
    Result.Value := Json.JsonInt(StrToInt64(T.Text));
    { a.0 is a[0] }
    Exit(NewNode(nkItem, T.Line).Add(Node).Add(Result));
  end;
  { the opening bracket }
  T := Take;
  for I := 0 to 2 do
    Parts[I] := nil;
  { nothing between the brackets }
  if IsOp(']') then
    Unexpected;
  N := 0;
  while not SkipOp(']') do
    if SkipOp(':') then
    begin
      { which of the three parts comes next }
      Inc(N);
      if N > 2 then
        Error('unexpected '':''', T.Line);
    end
    else if Parts[N] = nil then
      Parts[N] := Expression
    else
      Unexpected;
  { no colon: an index }
  if N = 0 then
    Exit(NewNode(nkItem, T.Line).Add(Node).Add(Parts[0]));
  Result := NewNode(nkSlice, T.Line).Add(Node);
  for I := 0 to 2 do
    if Parts[I] = nil then
      { an empty constant is None, so a part that was left out counts as such
        }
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
    { a name with = behind it; == is another token }
    else if (FTokens[FPos].Kind = tkName) and (FTokens[FPos + 1].Kind =
      tkOp) and (FTokens[FPos + 1].Text = '=') then
    begin
      Name := Take.Text;
      Take;
    end;
    { an argument by position cannot follow a named one }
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
      { a filter of a package can have points in its name }
      while SkipOp('.') do
        Name := Name + '.' + NeedName;
      { the value becomes the first child, the arguments follow it }
      Result := NewNode(nkFilter, FTokens[FPos].Line, Name).Add(Result);
      if IsOp('(') then
        Arguments(Result);
    end
    { tests and calls can follow a filter }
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
  { with parentheses, any number of arguments }
  if IsOp('(') then
    Arguments(Result)
  else if IsWord('is') then
    Error('You cannot chain multiple tests with is', FTokens[FPos].Line)
  { a value stands right behind the name of the test, such as divisibleby 3 }
  else if (FTokens[FPos].Kind in [tkString, tkInt, tkFloat]) or IsOp('[') or
    IsOp('{') or ((FTokens[FPos].Kind = tkName) and not IsWord('else') and
    not IsWord('or') and not IsWord('and') and not IsWord('if')) then
  begin
    { one argument needs no parentheses }
    AppendName(Result.Names, '');
    Result.Add(Postfix(Primary));
  end;
  if Negated then
    { is not: the opposite of the test }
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
    { Python has these words as constants, so they are no names for variables
      }
    case Result.Text of
      'true', 'false', 'none', 'True', 'False', 'None':
        Error('can''t assign to ''const''', Result.Line);
    end;
    { ns.x = 1 }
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
    { a comma at the end, in front of in or = }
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
      { only the template itself may end here; a block needs its closing tag }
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
      { every other token here begins a block tag }
      if FTokens[FPos].Kind <> tkName then
        Error('tag name expected', T.Line);
      { the caller takes the closing tag; it also asks for the end of it }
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
  { the parameters, some with a default }
  while not IsOp(')') do
  begin
    if Node.Names <> nil then
      NeedOp(',');
    AppendName(Node.Names, NeedName);
    if SkipOp('=') then
      Node.Add(Expression)
    { one child is the body, so more than one means that there was a default }
    else if Length(Node.Kids) > 1 then
      Error('non-default argument follows default argument',
        FTokens[FPos].Line);
  end;
  NeedOp(')');
end;

function TReader.ContextWords(Default: Boolean): Boolean;
begin
  Result := Default;
  { any other word here is an error, which NeedBlockEnd finds }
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
        { only items for which this holds are run over }
        Part := nil;
        if SkipWord('if') then
          Part := Expression;
        Result.Add(Part);
        { the loop may call itself for the items below an item }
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
        { with = a value, without one a whole block of text }
        Part := Target;
        if SkipOp('=') then
          Result := NewNode(nkSet, Line).Add(Part).Add(TupleExpr)
        else
        begin
          { target, filters around a hole, body }
          Result := NewNode(nkSetBlock, Line).Add(Part);
          { the name #0 stands for the text of the block; Eval puts it there }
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
        { the place of the body comes before the defaults, which are read
          first }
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
        { the block is handed over to a call, so there must be one }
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
        { an include sees the variables unless it says otherwise, an import
          does not }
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
          { private names stay in their template }
          if Ended[1] = '_' then
            Error('names starting with an underline can not be imported',
              Line);
          AppendName(Result.Names, Ended);
          if SkipWord('as') then
            Ended := NeedName;
          { the same name twice if there is no as }
          AppendName(Result.Names, Ended);
        until not SkipOp(',');
        Result.Flag := ContextWords(False);
      end;
    'extends': Result := NewNode(nkExtends, Line).Add(Expression);
    'block':
      { the name is known in the whole template, for those that extend it }
      begin
        Result := NewNode(nkBlock, Line, NeedName);
        Result.Flag := SkipWord('scoped');
        Result.Flag2 := SkipWord('required');
        NeedBlockEnd;
        for Part in FTemplate.FBlocks do
          if Part.Text = Result.Text then
            Error('block ''' + Result.Text + ''' defined twice', Line);
        { before the body, because a block may contain others }
        SetLength(FTemplate.FBlocks, Length(FTemplate.FBlocks) + 1);
        FTemplate.FBlocks[High(FTemplate.FBlocks)] := Result;
        Result.Add(Body(['endblock'], Ended));
        { endblock may repeat the name }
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
{ merge sort: two halves that are in order are merged }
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
      { on a tie the item of the left half goes first; that keeps the order of
        equal items }
      Order := 0;
      { the left half is used up }
      if I > Mid then
        Order := -1
      else if J <= Hi then
      begin
        { turned around for the reverse order, so a tie stays a tie }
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
  { one spare list for all steps }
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
{ for sorting and comparing; other kinds stay as they are }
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
    { a tuple of the name and the value, as items() has it }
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
    { without an end the rest is no tag }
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
  { every run of white space becomes one blank }
  Result := string.Join(' ', StringX.PythonSplit(Result, True));
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, '&#34;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&#39;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  { the ampersand last, or it would make new entities out of the text }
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
  { Step is always one power ahead of the unit }
  Step := Base * Base;
  I := 1;
  while (Bytes >= Step) and (I < Length(LETTERS)) do
  begin
    Step := Step * Base;
    Inc(I);
  end;
  { back by one power, with one digit after the point }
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
    { the character decides about the next one }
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
  { the width counts characters, not bytes }
  N := Width - CharCount(S);
  if N <= 0 then
    Exit(S);
  case Side of
    'l': Left := 0;
    'r': Left := N;
  else
    { the odd blank goes to the side that Python chooses }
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
  { a text of nothing but such characters ends up empty }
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
  { without an argument, or with None, white space }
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
    { the search goes on behind the last find, so nothing is replaced twice }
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
  { a text that is only a little too long is left whole }
  Leeway := 5;
  if Args.Given(4, 'leeway') then
    Leeway := Args.Int(4, 'leeway', 5);
  if Limit < CharCount(Ending) then
    Fail(Format('expected length >= %d, got %d', [CharCount(Ending),
      Limit]));
  if Leeway < 0 then
    Fail(Format('expected leeway >= 0, got %d', [Leeway]));
  Chars := CharsOf(S);
  { long enough to be cut only beyond the limit and the leeway }
  if Length(Chars) <= Limit + Leeway then
    Exit(S);
  Result := '';
  { the ending counts towards the length }
  for I := 0 to Limit - CharCount(Ending) - 1 do
    Result := Result + Chars[I];
  if not Args.Bool(2, 'killwords', False) then
  begin
    { back to the last blank, so that no word is cut }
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
    { the width may also be the text to put in front }
    if Args.Value(1, 'width').Kind = jkString then
      Space := Args.Text(1, 'width', '')
    else
      Space := StringOfChar(' ', Args.Int(1, 'width', 4));
  Lines := S.Split([#10]);
  Result := '';
  if Args.Bool(2, 'first', False) then
    { the first line usually stands behind something else, so it is left alone
      }
    Result := Space;
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + #10;
    { an empty line gets no blanks unless asked for }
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
  { the lines of the text stay; only those that are too long are broken }
  W.ExpandTabs := False;
  W.ReplaceWhitespace := False;
  W.BreakLongWords := Args.Bool(2, 'break_long_words', True);
  W.BreakOnHyphens := Args.Bool(4, 'break_on_hyphens', True);
  Result := '';
  Text := S;
  { a line end at the end would make an empty line }
  if (Text <> '') and (Text[Length(Text)] = #10) then
    SetLength(Text, Length(Text) - 1);
  for Line in Text.Split([#10]) do
    Result := Result + Mark + string.Join(Mark,
      TextWrap.TextWrapperWrap(W, Line));
  { the one in front of the first line }
  Delete(Result, 1, Length(Mark));
end;

{ a text, or the fields of a query }
function UrlEncoded(const V: TJsonValue): string;
var
  Pairs: TTemplateValues;
  Pair: TJsonValue;
begin
  { a single text: only quoted, with / left as it is }
  if not (V.Kind in [jkObject, jkArray]) then
    Exit(UrlParser.Quote(TextOf(V)));
  if V.Kind = jkObject then
    Pairs := PairsOf(V)
  else
    Pairs := ItemsOf(V);
  Result := '';
  for Pair in Pairs do
  begin
    { a list must consist of names with values }
    if (Pair.Kind <> jkArray) or (Length(Pair.Items) <> 2) then
      Fail('urlencode needs pairs');
    Result := Result + '&' + UrlParser.QuotePlus(TextOf(Pair.Items[0])) +
      '=' + UrlParser.QuotePlus(TextOf(Pair.Items[1]));
  end;
  { the first & }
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
  { 10 to the power of Digits }
  for I := 1 to Abs(Digits) do
    Scale := Scale * 10;
  if Method = 'common' then
  begin
    { a whole number stays one, and has no digits to lose }
    if IsWhole(V) and (Digits >= 0) then
      Exit(Json.JsonInt(WholeOf(V)));
    { round(1234, -2) is 1200 }
    if IsWhole(V) then
      Exit(Json.JsonInt(Round(X / Scale) * Round(Scale)));
    if Digits < 0 then
      Exit(Json.JsonNumber(Round(X / Scale) * Scale));
    { through the decimal text, which rounds as Python does; X * 100 would
      already be a little off }
    Exit(Json.JsonNumber(Json.PythonFloatParse(
      FormatX.FormatFloatFixed(X, Digits, False))));
  end;
  if (Method <> 'ceil') and (Method <> 'floor') then
    Fail('method must be common, ceil or floor');
  { for negative digits the place is before the point }
  if Digits < 0 then
    Scale := 1 / Scale;
  X := X * Scale;
  { Int cuts towards 0, so one direction needs a step more }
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
  { only to see whether it is a number; the value comes from the exact routine
    }
  Val(S, Value, Code);
  { Val also takes the numbers of Pascal in other bases, float() does not }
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
    { int('0x1f', 16) may have the prefix of its own base, and only that }
    case Base of
      2: Prefix := '0b';
      8: Prefix := '0o';
      16: Prefix := '0x';
    else
      Prefix := #0;
    end;
    if LowerCase(Copy(S, I, 2)) = Prefix then
      Inc(I, 2);
    { a sign alone is no number }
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
      { a digit that the base does not have, or a number too large for Int64 }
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
  { a number is cut towards 0 }
  if V.Kind in [jkNumber, jkBool] then
    Exit(Json.JsonInt(WholeOf(V)));
  if V.Kind = jkString then
  begin
    S := StringReplace(Stripped(V.StringValue, WHITE, True, True), '_', '',
      [rfReplaceAll]);
    Base := Args.Int(2, 'base', 10);
    if Parsed then
      Exit(Json.JsonInt(N));
    { '3.7' is no whole number for int(), but the filter tries float() then }
    if ParsedFloat(S, R) then
      if Abs(R) < 9.2E18 then
        Exit(Json.JsonInt(Trunc(R)));
  end;
  { all else failed }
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
    { full: a new one begins with the next value }
    if Length(Group) = N then
    begin
      Append(Whole, Json.JsonArray(Group));
      Group := nil;
    end;
    Append(Group, Values[I]);
  end;
  { the last one may be short }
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
    { the first lists get one item more when it does not come out even }
    Group := Copy(Values, From, Count + Ord(I < Extra));
    From := From + Length(Group);
    { the filler makes the short lists as long as the others }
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
    { a word begins where a letter follows something else }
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
  { an undefined value has its message here }
  if Args.Values[0].StringValue <> '' then
    if Args.Values[0].Kind = jkNull then
      Fail('Object of type Undefined is not JSON serializable');
  { keys in order, so that the same data always gives the same text }
  Result := Json.JsonDump(Args.Values[0], Indent, False, True, True);
  { these could end the script element or an attribute; as escapes they mean
    the same in a string }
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
    { what a method makes of safe text is safe again, as with Markup }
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
    { one text, or several to choose from }
    if Args.Value(0, 'prefix').Kind = jkArray then
      Choices := ItemsOf(Args.Value(0, 'prefix'))
    else
      Append(Choices, Args.Value(0, 'prefix'));
    Result := False;
    for One in Choices do
    begin
      From := 1;
      if AtEnd then
        { where the ending would begin; 0 or less if it is longer than the
          text }
        From := Length(S) - Length(One.StringValue) + 1;
      Result := Result or ((From > 0) and (Copy(S, From,
        Length(One.StringValue)) = One.StringValue));
    end;
  end;

  function Every(const Allowed: TSysCharSet): Boolean;
  var
    C: Char;
  begin
    { an empty text has none of these properties }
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
      { a negative count is never 0, so it splits all }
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
      { str.format with the fields of Python's format language }
      Text(F.VFormat(S, Args.Values, Args.Names, Args.Named));
    finally
      F.Free;
    end;
  end;

begin
  Result := True;
  { None for the methods that find nothing }
  Value := Json.JsonNull;
  if V.Kind = jkString then
  begin
    S := V.StringValue;
    case Name of
      { letters beyond ASCII stay as they are }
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
      { there must be at least one letter, or both would be equal }
      'isupper': Bool((S = UpperCase(S)) and (S <> LowerCase(S)));
      'islower': Bool((S = LowerCase(S)) and (S <> UpperCase(S)));
      'splitlines':
        begin
          S := AdjustLineBreaks(S, tlbsLF);
          { a line end at the end begins no further line }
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
            { counted in characters, although Pos counts bytes }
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
            { an empty text is found before each character and at the end }
            Value := Json.JsonInt(CharCount(S) + 1)
          else
            { by how much the text shrinks without them }
            Value := Json.JsonInt((Length(S) - Length(Replaced(S, Sep, '',
              -1))) div Length(Sep));
        end;
      'zfill':
        begin
          N := Args.Int(0, 'width', 0) - CharCount(S);
          { zeros go behind the sign }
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
          { the first letter of the name tells the side }
          Text(Padded(S, Args.Int(0, 'width', 0), Name[1], Sep[1]));
        end;
      'join':
        begin
          Sep := S;
          S := '';
          Values := Iterate(Args.Value(0, 'iterable'));
          for I := 0 to High(Values) do
          begin
            { unlike the filter join, the method takes texts only }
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
          { without a separator, runs of white space separate }
          List(StringX.PythonSplit(S, True));
        end;
      'format': Formatted;
    else
      Result := False;
    end;
  end
  { the methods of a dict }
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
  { the two methods of a list that change nothing }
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
        { the first one that is equal }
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
  { an interface, because macros and loops keep frames alive after their block
    has ended; the last user frees them }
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
    { 0 is the block of the youngest template, 1 that of its parent, and so on
      }
    Level: Integer;
    Frame: IFrame;
  end;

  TMacro = record
    Node: TTemplateNode;
    Frame: IFrame;
    { a macro runs in the template that defined it, not in the one that calls
      it }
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
  { the innermost variable of the name hides the others }
  begin
    Value := FValues[I];
    Exit(True);
  end;
  { then the part around it }
  if FParent <> nil then
    Exit(FParent.Find(Name, Value));
  Value := Json.JsonNull;
  Result := False;
end;

{ always in this frame: a set inside of a loop is gone when the loop is over }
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
  { only at the end, because macros still point to them }
  for I := 0 to FContexts.Count - 1 do
    TContext(FContexts[I]).Free;
  FContexts.Free;
  inherited Destroy;
end;

procedure TRun.Put(const Text: string);
begin
  if Text = '' then
    Exit;
  { the text has spare room at its end, so that many small pieces are quick }
  if FUsed + Length(Text) > Length(FOut) then
    SetLength(FOut, 2 * (FUsed + Length(Text)) + 256);
  Move(Text[1], FOut[FUsed + 1], Length(Text));
  Inc(FUsed, Length(Text));
end;

{ the text of a macro or block is escaped already }
function TRun.TakeBack(Start: SizeInt): TJsonValue;
begin
  Result := Json.JsonString(Copy(FOut, Start + 1, FUsed - Start));
  { so that it is not escaped again when it is printed }
  Result.IsInt := FEnv.FEscape;
  FUsed := Start;
end;

function TRun.Capture(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
var
  Start: SizeInt;
begin
  Start := FUsed;
  { written as usual, and then taken out again }
  Exec(Node, Frame);
  Result := TakeBack(Start);
end;

{ before the stack ends }
procedure TRun.Deeper;
begin
  Inc(FDepth);
  { a template that includes or calls itself without end }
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
  { variables first, then the globals of the environment, then undefined }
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
  { a missing variable may be undefined, but not the attribute of one }
  NeedValue(V);
  if HasTag(V, SPACE_TAG) then
  begin
    I := FindName(FSpaces[V.IntValue].Names, Name);
    if I >= 0 then
      Exit(FSpaces[V.IntValue].Values[I]);
  end;
  { Jinja also finds a.b when a is a dict with the key b }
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
  { a['b'] and a.b are the same }
  if Key.Kind = jkString then
    Exit(Member(V, Key.StringValue));
  if (V.Kind in [jkArray, jkString]) and IsWhole(Key) then
  begin
    Items := Iterate(V);
    N := WholeOf(Key);
    { from the end, as in Python }
    if N < 0 then
      N := N + Length(Items);
    if (N >= 0) and (N < Length(Items)) then
    begin
      Result := Items[N];
      { a character of safe text is safe }
      if IsSafe(V) then
        Result.IsInt := True;
      Exit;
    end;
  end
  { a number as the key of an object: look for its text }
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
  { a number is a place in a list }
  if Attribute.Kind <> jkString then
    Exit(Item(V, Attribute));
  Result := V;
  for Part in Attribute.StringValue.Split(['.']) do
    { a part of digits is a place too }
    if TryStrToInt64(Part, N) then
      Result := Item(Result, Json.JsonInt(N))
    else
      Result := Member(Result, Part);
end;

function TRun.KeyOf(const V: TJsonValue; const Args: TTemplateArgs;
  Index: Integer; CaseSensitive: Boolean): TJsonValue;
begin
  Result := V;
  { without an attribute it is the value itself }
  if Args.Given(Index, 'attribute') then
  begin
    Result := Path(V, Args.Value(Index, 'attribute'));
    { only by name, therefore no index }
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
    { one attribute, or none }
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
    { compared one after the other, as lists are }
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
  { the text between the values, nothing by default }
  if Args.Has(1, 'd') then
    Glue := Args.Value(1, 'd');
  AnySafe := IsSafe(Glue);
  { first all values, to know whether one of them is safe }
  for I := 0 to High(Values) do
  begin
    Values[I] := KeyOf(Values[I], Args, 2, True);
    AnySafe := AnySafe or IsSafe(Values[I]);
  end;
  AnySafe := AnySafe and FEnv.FEscape;
  S := '';
  for I := 0 to High(Values) do
    { one safe part makes the whole safe, so the others are escaped }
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
      { only a better one replaces it, so of equal ones the first stays }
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
    { one after the other: fine for the lists that a page shows }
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
  { the default was given by position; KeysOf looks for it by name }
  if Args.Has(2, 'default') and (FindName(Args.Names, 'default') < 0) then
  begin
    By.Names := Copy(Args.Names);
    By.Named := Copy(Args.Named);
    AppendName(By.Names, 'default');
    Append(By.Named, Args.Values[2]);
  end;
  Exact := Args.Bool(3, 'case_sensitive', False);
  Keys := KeysOf(Iterate(Args.Values[0]), By, 1, Exact);
  { equal keys stand next to each other now }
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
    { on behind this group }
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
  { what follows belongs to the filter or test that is called for each value }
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
  { either the name of a filter, or an attribute }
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
  { where the name of the test stands: after the attribute, if there is one }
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
      { without a test the value itself has to be true }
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
  { filters of the program come first, so they can replace those of the unit }
  I := FindName(FEnv.FFilterNames, Name);
  if I >= 0 then
    Exit(FEnv.FFilters[I](Args));
  V := Args.Values[0];
  { before the check below, since this one is made for undefined values }
  if (Name = 'default') or (Name = 'd') then
  begin
    { with boolean set, anything false is replaced as well }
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
    { the values go into the text with % }
    'format':
      begin
        if Args.Names <> nil then
          Fail('format by name is not supported');
        W := LikeText(TextOf(V), V);
        Result := Percent(W, Copy(Args.Values, 1, Length(Args.Values)));
      end;
    'string': Result := LikeText(TextOf(V), V);
    { escape leaves safe text alone, forceescape does not }
    'escape', 'e': Result := SafeText(Escaped(V));
    'forceescape': Result := SafeText(EscapeText(TextOf(V)));
    'safe': Result := SafeText(TextOf(V));
    'striptags': Result := Json.JsonString(WithoutTags(TextOf(V)));
    'urlencode': Result := Json.JsonString(UrlEncoded(V));
    { it is made to be put into a script as it is }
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
        { iterating would raise too, but with another message }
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
    { a text backwards, or a list }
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
        { the sum of nothing is 0 }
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
          { sorted by the key or by the value; the pair is what comes out }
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
  { the two tests that must not raise for an undefined value }
  if Name = 'defined' then
    Exit(not IsUndefined(V));
  if Name = 'undefined' then
    Exit(IsUndefined(V));
  Usable(V);
  Result := False;
  case Name of
    { a macro is null inside, but not None }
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
    { of the values that a template can hold only macros can be called }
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
    { a text without letters is neither }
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
    { left out: the end that the direction calls for }
    if Given.Kind = jkNull then
      Exit(Default);
    Result := WholeOf(Given);
    { counted from the end }
    if Result < 0 then
      Result := Result + Count;
    { still outside: the nearest place where a loop in this direction would
      stop or start }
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
    { a part that was left out is None here }
    Bounds[I] := Eval(Node.Kids[I + 1], Frame);
  Step := 1;
  if Bounds[2].Kind <> jkNull then
    Step := WholeOf(Bounds[2]);
  if Step = 0 then
    Fail('slice step cannot be zero');
  { forwards from the first, or backwards from the last }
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
  { Start has not reached Stop, in either direction }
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
  { each operand is worked out once, and the later ones only if they are
    needed }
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
    { one that fails ends it: a < b < c is a < b and b < c }
    if not Result then
      Exit;
    { the right side is the left one of the next }
    A := B;
  end;
end;

function TRun.Eval(Node: TTemplateNode; const Frame: IFrame): TJsonValue;
var
  A, B: TJsonValue;
  Args: TTemplateArgs;
  I: Integer;
begin
  { what a kind without a case would give }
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
        { name and value in turn }
        for I := 0 to Length(Node.Kids) div 2 - 1 do
        begin
          A := Eval(Node.Kids[2 * I], Frame);
          B := Eval(Node.Kids[2 * I + 1], Frame);
          SetMember(Result, TextOf(A), B);
        end;
      end;
    nkCall:
      begin
        { the arguments first, the name of the function after them }
        Args := ArgsOf(Node, Frame, 0);
        Result := Call(Node.Kids[0], Frame, Args);
      end;
    nkFilter, nkTest:
      begin
        A := Eval(Node.Kids[0], Frame);
        Args := ArgsOf(Node, Frame, 1);
        { the place that ArgsOf left free }
        Args.Values[0] := A;
        if Node.Kind = nkFilter then
          Result := Filter(Node.Text, Args)
        else
          Result := Json.JsonBool(Test(Node.Text, Args));
      end;
    nkNeg, nkPos:
      begin
        A := Eval(Node.Kids[0], Frame);
        { -1 or 1 }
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
        { and goes on after a true value, or after a false one; else the first
          value is the result }
        if Truthy(Result) = (Node.Kind = nkAnd) then
          Result := Eval(Node.Kids[1], Frame);
      end;
    nkBinary:
      begin
        A := Eval(Node.Kids[0], Frame);
        B := Eval(Node.Kids[1], Frame);
        { ~ takes anything and joins it as text }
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
        { no else: undefined, and printed as nothing }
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
  { room in front, for the value of a filter }
  SetLength(Result.Values, First);
  for I := 0 to High(Node.Names) do
  begin
    V := Eval(Node.Kids[I + 1], Frame);
    { *list adds to the values, **dict to the names }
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
  { a copy of the record, because the list of macros can move while it runs }
  M := FMacros[Index];
  { the variables around the definition, not those of the caller }
  Frame := TFrame.Create(M.Frame);
  { Kids[0] is the body, so High is the number of defaults }
  FirstDefault := Length(M.Node.Names) - High(M.Node.Kids);
  for I := 0 to High(M.Node.Names) do
  begin
    { by name, by position, by default, or undefined }
    J := FindName(Args.Names, M.Node.Names[I]);
    if (J >= 0) and (I <= High(Args.Values)) then
      Fail('macro ''' + M.Node.Text + ''' got multiple values for ' +
        'argument ''' + M.Node.Names[I] + '''');
    if J >= 0 then
      V := Args.Named[J]
    else if I <= High(Args.Values) then
      V := Args.Values[I]
    else if I >= FirstDefault then
      { worked out at each call, and it can use the parameters before it }
      V := Eval(M.Node.Kids[I - FirstDefault + 1], Frame)
    else
      V := MakeUndefined('parameter ''' + M.Node.Names[I] +
        ''' was not provided');
    Frame.Store(M.Node.Names[I], V);
  end;
  { more than there are parameters }
  Frame.Store('varargs', StringX.PyTuple(Copy(Args.Values,
    Length(M.Node.Names), Length(Args.Values))));
  Rest := Json.JsonObject(nil, []);
  for J := 0 to High(Args.Names) do
    { the names that no parameter has }
    if FindName(M.Node.Names, Args.Names[J]) < 0 then
      if Args.Names[J] = 'caller' then
        Frame.Store('caller', Args.Named[J])
      else
        SetMember(Rest, Args.Names[J], Args.Named[J]);
  Frame.Store('kwargs', Rest);
  OldContext := FContext;
  OldBlock := FBlock;
  { as if the macro ran where it was defined }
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
        { round and round through the values }
        Value := Args.Values[Loop.Values[0].IntValue mod
          Length(Args.Values)];
      end;
    'changed':
      begin
        { the values of the last time against those of now }
        Old := Json.JsonArray(FLoops[N].Changed);
        New := Json.JsonArray(Args.Values);
        Value := Json.JsonBool(not FLoops[N].HasChanged or not Equal(Old,
          New));
        FLoops[N].Changed := Args.Values;
        FLoops[N].HasChanged := True;
      end;
    '':
      begin
        { loop(items) runs the same body again }
        if not FLoops[N].Node.Flag then
          Fail('The loop must have the ''recursive'' marker to be called ' +
            'recursively.');
        Deeper;
        Start := FUsed;
        ExecFor(FLoops[N].Node, FLoops[N].Frame, Args.Value(0, 'iterable'),
          { one level deeper }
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
    { with two arguments the first is the start }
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
    { rounded up, because the last step may be shorter }
    Count := (Abs(Stop - Start) + Abs(Step) - 1) div Abs(Step);
  { a list is made of it, so a mistyped number could take all the memory }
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
        { from another dict, or from pairs }
        if Args.Values <> nil then
          if Args.Values[0].Kind = jkObject then
            Value := Args.Values[0]
          else
            for Pair in Iterate(Args.Values[0]) do
              if Length(Pair.Items) = 2 then
                SetMember(Value, TextOf(Pair.Items[0]), Pair.Items[1])
              else
                Fail('dict needs pairs');
        { names win over what came before }
        for I := 0 to High(Args.Names) do
          SetMember(Value, Args.Names[I], Args.Named[I]);
        if Name = 'dict' then
          Exit;
        { a namespace lives in the run, so that a set inside of a loop reaches
          it }
        I := Length(FSpaces);
        SetLength(FSpaces, I + 1);
        FSpaces[I].Names := Copy(Value.Keys);
        FSpaces[I].Values := Iterate(Json.JsonArray(Value.Values));
        Value := Tagged(SPACE_TAG, I);
      end;
    { the same block of the parent }
    'super':
      begin
        { outside of a block there is no super }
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
    { self.name() gives the text of a block, unless there is a variable of
      that name }
    if (Callee.Kids[0].Kind = nkName) and (Callee.Kids[0].Text = 'self') and
      not Frame.Find('self', V) then
    begin
      Start := FUsed;
      RunBlock(Callee.Text, 0, FContext.Root);
      Exit(TakeBack(Start));
    end;
    V := Eval(Callee.Kids[0], Frame);
    NeedValue(V);
    { loop.cycle and loop.changed }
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
    { a variable of the same name hides the function }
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
    { a, b = pair }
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
    { a plain name }
    Frame.Store(Target.Text, Value);
  end;
end;

procedure TRun.NewMacro(Node: TTemplateNode; const Frame: IFrame);
var
  N: Integer;
begin
  N := Length(FMacros);
  SetLength(FMacros, N + 1);
  { a definition is made anew each time it is passed, because the variables
    around it may differ }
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
  { with StrictUndefined a missing list is an error, otherwise it is empty }
  Usable(Source);
  Values := Iterate(Source);
  { for item in list if condition: filtered first, so that loop.index and
    loop.last are right }
  if Node.Kids[2] <> nil then
  begin
    Kept := nil;
    for V in Values do
    begin
      { the condition sees the item in a frame of its own }
      Inner := TFrame.Create(Frame);
      Assign(Node.Kids[0], Inner, V);
      Loop := Eval(Node.Kids[2], Inner);
      if Truthy(Loop) then
        Append(Kept, V);
    end;
    Values := Kept;
  end;
  { nothing to run over: the body of else }
  if Values = nil then
  begin
    if Node.Kids[4] <> nil then
    begin
      Inner := TFrame.Create(Frame);
      Exec(Node.Kids[4], Inner);
    end;
    Exit;
  end;
  { kept for loop.changed and for a recursive call }
  N := Length(FLoops);
  SetLength(FLoops, N + 1);
  FLoops[N].Node := Node;
  FLoops[N].Frame := Frame;
  FLoops[N].Depth := Depth;
  for I := 0 to High(Values) do
  { the object loop is made anew for each item }
  begin
    Loop := Json.JsonObject(nil, []);
    Loop.StringValue := LOOP_TAG;
    { finds the record of this loop again }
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
    { undefined at the ends }
    AddItem('previtem', I - 1);
    AddItem('nextitem', I + 1);
    { a new frame for each item, so nothing is carried over }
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
  { the first one that exists }
  for V in Choices do
    try
      Exit(FEnv.GetTemplate(TextOf(V)));
    except
      { only a missing template is passed over; one with an error in it raises
        }
      on ETemplateNotFound do
        { a single name keeps its own message, which has the name in it }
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
  { only the names count, the text is dropped }
  FUsed := Start;
  { what was set or defined at the top, without the variables around it }
  Root.Own(Names, Values);
  Result := Json.JsonObject(nil, []);
  for I := 0 to High(Names) do
    { a name with an underline in front is private }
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
  { the blocks of the youngest template come first in the list }
  for Block in FContext.Blocks do
    if Block.Text = Name then
    begin
      Inc(Seen);
      { super() goes as many levels up }
      if Seen <= Level then
        Continue;
      if Block.Flag2 then
        Fail('Required block ''' + Name + ''' not found');
      Deeper;
      Old := FBlock;
      FBlock.Name := Name;
      FBlock.Level := Level;
      { super() runs with the same variables }
      FBlock.Frame := Frame;
      Inner := TFrame.Create(Frame);
      Exec(Block.Kids[0], Inner);
      FBlock := Old;
      Dec(FDepth);
      Exit;
    end;
  { no block of this name at all, or none above this one }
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
  { super() does not reach out of the template }
  FBlock.Name := '';
  FContext := TContext.Create;
  FContexts.Add(FContext);
  FContext.Root := Root;
  repeat
    FContext.Parent := nil;
    { those of the parent go behind those of the child }
    FContext.Blocks := Concat(FContext.Blocks, T.FBlocks);
    for Node in T.FRoot.Kids do
      if FContext.Parent = nil then
        Exec(Node, Root)
      { the blocks run where the parent has them }
      else if Node.Kind <> nkBlock then
      begin
        { outside of its blocks a child says nothing, but it may set }
        Start := FUsed;
        Exec(Node, Root);
        FUsed := Start;
      end;
    { extends has set it; without one this was the last }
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
  { what the block sets is gone afterwards }
  Inner := TFrame.Create(Frame);
  Text := Capture(Node, Inner);
  { one place is enough: the filters read it before they do anything else }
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
        { worked out before anything is written }
        V := Eval(Node.Kids[0], Frame);
        Usable(V);
        if FEnv.FEscape then
          Put(Escaped(V))
        else
          Put(TextOf(V));
      end;
    nkBody:
      { a body has no frame of its own, so that a set in an if is seen after
        it }
      for Kid in Node.Kids do
        Exec(Kid, Frame);
    nkIf:
      begin
        I := 0;
        { pairs of a condition and a body }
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
        { one more child without a condition: the body of else }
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
        { the values see the variables outside, not each other }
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
        { a macro is a variable like any other }
        NewMacro(Node, Frame);
        Frame.Store(Node.Text, Tagged(MACRO_TAG, High(FMacros)));
      end;
    nkCallBlock:
      begin
        { the block becomes a macro with the name caller, which the called
          macro can use }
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
        { ignore missing }
        if T = nil then
          Exit;
        { without context: only the globals are left }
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
        { nil: an imported template does not see the variables }
        if Node.Flag then
          Inner := Frame;
        V := Module(T, Inner);
        if Node.Kind = nkImport then
          Frame.Store(Node.Text, V)
        else
          { name and new name in turn }
          for I := 0 to High(Node.Names) div 2 do
          begin
            J := FindName(V.Keys, Node.Names[2 * I]);
            if J >= 0 then
              Frame.Store(Node.Names[2 * I + 1], V.Values[J])
            else
              { undefined, so the error comes only if it is used }
              Frame.Store(Node.Names[2 * I + 1], MakeUndefined('the ' +
                'template does not export the requested name ''' +
                Node.Names[2 * I] + ''''));
          end;
      end;
    nkExtends:
      begin
        { the parent runs when this template is through, see RunTemplate }
        if FContext.Parent <> nil then
          Fail('extended multiple times');
        V := Eval(Node.Kids[0], Frame);
        FContext.Parent := Pick(V, False);
      end;
    nkBlock:
      { a scoped block sees the variables of the loop around it, another one
        only those of the template }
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
    { an error: the tree was never finished }
    if FRoot = nil then
      { the tree has holes: free the nodes one by one }
      for I := 0 to Reader.FNodes.Count - 1 do
      begin
        Node := TTemplateNode(Reader.FNodes[I]);
        { its children are in the list themselves }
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
    { the members of the data are the variables }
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
    { no template can have this name; the old one is freed with the
      environment }
    FNames[I] := #0;
end;

function TTemplateEnv.GetTemplate(const Name: string): TTemplate;
var
  I: Integer;
  Source, FileName, Part: string;
  Stream: TFileStream;
begin
  { read once and kept }
  I := FindName(FNames, Name);
  if I >= 0 then
    Exit(FTemplates[I]);
  I := FindName(FSourceNames, Name);
  if I >= 0 then
    Source := FSources[I]
  else
  begin
    { nothing outside of the directory }
    { a part that could lead out of the directory is refused, on Windows a
      drive and a backslash too }
    FileName := ExcludeTrailingPathDelimiter(FDirectory);
    for Part in Name.Split(['/']) do
      if (FDirectory = '') or (Part = '..') or (Pos('\', Part) > 0) or
        (Pos(':', Part) > 0) then
        raise ETemplateNotFound.Create(Name)
      else if (Part <> '') and (Part <> '.') then
        FileName := FileName + PathDelim + Part;
    { a directory that is not there gives the same error }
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
  { only after the parsing, so a template with an error is not kept }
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
  { used once, and so not kept in the environment }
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
