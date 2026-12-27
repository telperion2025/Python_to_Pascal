unit ConfigParserX;

{ ConfigParserX - Free Pascal port of Python's configparser module.

  Translated from CPython 3.12.13 Lib/configparser.py: the INI parser
  (comments, inline comments, continuation lines, empty lines in values,
  strict duplicate detection, options without a value, any delimiters and
  prefixes), the DEFAULT section, basic, extended and legacy
  interpolation, vars, read_dict, converters, section proxies and the
  mapping protocol, and the writer. Messages are CPython's.

  Adaptations:
    - A dict is a TConfigSection, a list of keys and values: ConfigDict
      makes one. None, the value of an option without one, is the flag
      IsNone beside the value; Get gives '' for it, and GetValue the
      TConfigValue itself.
    - ConfigParser is TConfigParser, and RawConfigParser TRawConfigParser.
      The interpolation is chosen at construction (0 none, 1 basic, 2
      extended, 3 legacy), or is an object of one's own.
    - The other parameters of the constructor are properties: set them
      before anything is read. ReadDefaults is defaults=.
    - ValueError, KeyError and the other errors that are not
      configparser's own are the classes of PyErrors.
    - A converter gives a TJsonValue. The unit's name for getX() of a
      converter X is GetConverted('X', ...).
    - optionxform is the virtual OptionXform or the function
      OptionXformFunc.
    - An integer beyond Int64 is an EPyOverflowError in GetInt; GetBigInt
      reads numbers of any size.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, BigNum, Json, PyIO;

const
  DEFAULTSECT = 'DEFAULT';
  MAX_INTERPOLATION_DEPTH = 10;

type
  { configparser.Error }
  EConfigParserError = class(EPyError)
  public
    function PyName: string; override;
  end;
  ENoSectionError = class(EConfigParserError)
  public
    Section: string;
  end;
  ENoOptionError = class(EConfigParserError)
  public
    Section, Option: string;
  end;
  { Source '' and Lineno 0 are None }
  EDuplicateSectionError = class(EConfigParserError)
  public
    Section, Source: string;
    Lineno: Integer;
  end;
  EDuplicateOptionError = class(EConfigParserError)
  public
    Section, Option, Source: string;
    Lineno: Integer;
  end;
  EParsingError = class(EConfigParserError)
  public
    Source: string;
    { errors: the numbers of the lines, and their reprs }
    Linenos: TIntArray;
    Lines: TStringArray;
  end;
  EMissingSectionHeaderError = class(EParsingError)
  public
    Lineno: Integer;
    Line: string;
  end;
  EInterpolationError = class(EConfigParserError)
  public
    Section, Option: string;
  end;
  EInterpolationSyntaxError = class(EInterpolationError);
  EInterpolationMissingOptionError = class(EInterpolationError)
  public
    Reference: string;
  end;
  EInterpolationDepthError = class(EInterpolationError);

  { a str or None }
  TConfigValue = record
    IsNone: Boolean;
    Text: string;
  end;

  { a dict of options, with the name of a section }
  TConfigSection = record
    Name: string;
    Keys: TStringArray;
    Values: TStringArray;
    Nones: array of Boolean;    { the value is None; may be shorter }
  end;

  { the lookups of an option: vars, the section and the defaults }
  TConfigMap = array[0..2] of TConfigSection;

const
  ciNone = 0;
  ciBasic = 1;
  ciExtended = 2;
  ciLegacy = 3;

type
  TConfigParser = class;

  { Interpolation, which changes nothing; override what is to be changed }
  TConfigInterpolation = class
  public
    function BeforeGet(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue; const Map: TConfigMap): TConfigValue; virtual;
    function BeforeSet(Parser: TConfigParser; const Section, Option,
      Value: string): string; virtual;
    function BeforeRead(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue): TConfigValue; virtual;
    function BeforeWrite(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue): TConfigValue; virtual;
  end;

  TBasicInterpolation = class(TConfigInterpolation)
  private
    procedure InterpolateSome(Parser: TConfigParser; const Option: string;
      var Accum: string; Rest: string; const Section: string;
      const Map: TConfigMap; Depth: Integer);
  public
    function BeforeGet(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue; const Map: TConfigMap): TConfigValue; override;
    function BeforeSet(Parser: TConfigParser; const Section, Option,
      Value: string): string; override;
  end;

  TExtendedInterpolation = class(TConfigInterpolation)
  private
    procedure InterpolateSome(Parser: TConfigParser; const Option: string;
      var Accum: string; Rest: string; const Section: string;
      const Map: TConfigMap; Depth: Integer);
  public
    function BeforeGet(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue; const Map: TConfigMap): TConfigValue; override;
    function BeforeSet(Parser: TConfigParser; const Section, Option,
      Value: string): string; override;
  end;

  TLegacyInterpolation = class(TConfigInterpolation)
  public
    constructor Create;
    function BeforeGet(Parser: TConfigParser; const Section, Option: string;
      const Value: TConfigValue; const Map: TConfigMap): TConfigValue; override;
  end;

  { a converter; an EConvertError or EArgumentException of it goes on to
    the caller }
  TConfigConverter = function(const Value: string): TJsonValue;
  TOptionXformFunc = function(const Option: string): string;

  { SectionProxy; the parser owns it }
  TSectionProxy = class
  private
    FParser: TConfigParser;
    FName: string;
    function GetItem(const Option: string): string;
    procedure SetItem(const Option, Value: string);
  public
    function Contains(const Option: string): Boolean;
    procedure Delete(const Option: string);
    function Count: Integer;
    { the options, those of the default section too }
    function Keys: TStringArray;
    { a missing option gives the fallback, by default '' for None }
    function Get(const Option: string; const Fallback: string = ''): string;
      overload;
    function Get(const Option, Fallback: string; Raw: Boolean;
      const Vars: TConfigSection): string; overload;
    function GetInt(const Option: string; Fallback: Int64 = 0): Int64;
    function GetFloat(const Option: string; Fallback: Double = 0): Double;
    function GetBoolean(const Option: string; Fallback: Boolean = False):
      Boolean;
    { null, for None, is the fallback }
    function GetConverted(const Converter, Option: string): TJsonValue;
    function Repr: string;
    property Parser: TConfigParser read FParser;
    property Name: string read FName;
    { EPyKeyError for a missing option }
    property Item[const Option: string]: string read GetItem write SetItem;
      default;
  end;

  TConfigParser = class
  private
    FSections: array of TConfigSection;
    FProxies: array of TSectionProxy;
    FDefaultProxy: TSectionProxy;
    FDefaults: TConfigSection;
    FStrict: Boolean;
    FInterpKind: Integer;
    FInterpolation: TConfigInterpolation;
    FInlinePrefixes: TStringArray;
    FCommentPrefixes: TStringArray;
    FDelimiters: TStringArray;
    FAllowNoValue: Boolean;
    FEmptyLinesInValues: Boolean;
    FXform: TOptionXformFunc;
    FTrueStates, FFalseStates: TStringArray;
    FConverterNames: TStringArray;
    FConverters: array of TConfigConverter;
    function FindSectionIdx(const Name: string): Integer;
    procedure NewSection(const Name: string);
    function UnifyValues(const Section: string; const Vars: TConfigSection;
      out Map: TConfigMap): Boolean;
    function Lookup(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection; out Value: TConfigValue): Boolean;
    procedure RaiseMissing(const Section, Option: string);
    procedure ParseLines(const Lines: TStringArray; const Source: string);
    function MatchOption(const S: string; out Option: string;
      out Value: TConfigValue): Boolean;
    function ToInt(const V: TConfigValue): Int64;
    function ToBigInt(const V: TConfigValue): TBigNum;
    function ToFloat(const V: TConfigValue): Double;
    function ToBoolean(const V: TConfigValue): Boolean;
    function ObjectName: string;
    function GetInlineText: string;
    procedure SetInlineText(const Value: string);
    procedure SetInterpolation(Value: TConfigInterpolation);
    function GetDefaultSection: string;
    procedure SetDefaultSection(const Value: string);
    function GetSection(const Name: string): TSectionProxy;
    procedure StoreValue(const Section, Option: string;
      const Value: TConfigValue);
  public
    constructor Create(InterpKind: Integer = 1); overload;
    { with an interpolation of one's own, which the parser then owns }
    constructor Create(AInterpolation: TConfigInterpolation); overload;
    destructor Destroy; override;
    { optionxform: lower case, or OptionXformFunc }
    function OptionXform(const S: string): string; virtual;

    function ReadString(const S: string;
      const Source: string = '<string>'): Boolean;
    { The files that could be opened. Encoding '' is that of the system. }
    function ReadFiles(const Names: TStringArray;
      const Encoding: string = ''): TStringArray;
    { read_file(f, source) }
    procedure ReadFile(F: TTextIOBase; const Source: string = '<???>');
    { read_dict }
    procedure ReadDict(const Dictionary: array of TConfigSection;
      const Source: string = '<dict>');
    procedure ReadDictSection(const Section: string;
      const Keys, Values: TStringArray);
    { the parameter defaults= of the constructor }
    procedure ReadDefaults(const Dict: TConfigSection);

    procedure Sections(out Names: TStringArray);
    function HasSection(const Name: string): Boolean;
    procedure AddSection(const Name: string);
    function RemoveSection(const Name: string): Boolean;
    procedure Options(const Section: string;
      out Names: TStringArray);
    function HasOption(const Section, Option: string): Boolean;

    function Get(const Section, Option: string): string; overload;
    function Get(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): string; overload;
    function GetRaw(const Section, Option: string): string;
    function GetFallback(const Section, Option: string;
      const Fallback: string): string; overload;
    function GetFallback(const Section, Option, Fallback: string;
      Raw: Boolean; const Vars: TConfigSection): string; overload;
    { the value with its None }
    function GetValue(const Section, Option: string; Raw: Boolean = False):
      TConfigValue; overload;
    function GetValue(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): TConfigValue; overload;
    function GetInt(const Section, Option: string): Int64; overload;
    function GetInt(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): Int64; overload;
    function GetIntFallback(const Section, Option: string;
      Fallback: Int64): Int64;
    function GetFloat(const Section, Option: string): Double; overload;
    function GetFloat(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): Double; overload;
    function GetFloatFallback(const Section, Option: string;
      Fallback: Double): Double;
    function GetBoolean(const Section, Option: string): Boolean; overload;
    function GetBoolean(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): Boolean; overload;
    function GetBooleanFallback(const Section, Option: string;
      Fallback: Boolean): Boolean;

    { getint() for a number of any size }
    function GetBigInt(const Section, Option: string): TBigNum; overload;
    function GetBigInt(const Section, Option: string; Raw: Boolean;
      const Vars: TConfigSection): TBigNum; overload;
    function GetBigIntFallback(const Section, Option: string;
      const Fallback: TBigNum): TBigNum;

    { converters[Name] := Func, after which GetConverted(Name, ...) is
      getName(...); 'int', 'float' and 'boolean' are there already }
    procedure AddConverter(const Name: string; Func: TConfigConverter);
    procedure RemoveConverter(const Name: string);
    function ConverterNames: TStringArray;
    function GetConverted(const Name, Section, Option: string): TJsonValue;
      overload;
    function GetConverted(const Name, Section, Option: string;
      const Fallback: TJsonValue): TJsonValue; overload;
    { BOOLEAN_STATES, in lower case }
    procedure SetBooleanStates(const TrueStates, FalseStates: array of string);

    procedure SetValue(const Section, Option, Value: string);
    { set(section, option, None), which needs AllowNoValue }
    procedure SetNone(const Section, Option: string);
    function RemoveOption(const Section, Option: string): Boolean;
    procedure ItemsSection(const Section: string;
      out Keys, Values: TStringArray); overload;
    { items(section, raw, vars) }
    function ItemsSection(const Section: string; Raw: Boolean;
      const Vars: TConfigSection): TConfigSection; overload;
    procedure Defaults(out Keys, Values: TStringArray);
    { the options of the section itself, without the defaults }
    function OwnOptions(const Section: string): TConfigSection;
    function WriteToString(SpaceAroundDelimiters: Boolean = True): string;
    procedure WriteTo(F: TTextIOBase; SpaceAroundDelimiters: Boolean = True);

    { the mapping protocol: the default section is one of the sections }
    function Contains(const Name: string): Boolean;
    function Count: Integer;
    function SectionNames: TStringArray;
    { parser[name] = a dict, and del parser[name] }
    procedure ReplaceSection(const Name: string; const Dict: TConfigSection);
    procedure DeleteSection(const Name: string);
    { popitem(): removes the first section and gives its name }
    function PopItem: string;
    { parser[name]; EPyKeyError when there is none }
    property Proxy[const Name: string]: TSectionProxy read GetSection;
      default;

    property StrictMode: Boolean read FStrict write FStrict;
    property EmptyLinesInValues: Boolean read FEmptyLinesInValues
      write FEmptyLinesInValues;
    property AllowNoValue: Boolean read FAllowNoValue write FAllowNoValue;
    { each character is a prefix }
    property InlineCommentPrefixes: string read GetInlineText
      write SetInlineText;
    property InlineCommentPrefixList: TStringArray read FInlinePrefixes
      write FInlinePrefixes;
    property CommentPrefixes: TStringArray read FCommentPrefixes
      write FCommentPrefixes;
    property Delimiters: TStringArray read FDelimiters write FDelimiters;
    property DefaultSection: string read GetDefaultSection
      write SetDefaultSection;
    property OptionXformFunc: TOptionXformFunc read FXform write FXform;
    property InterpolationKind: Integer read FInterpKind;
    { the parser owns it }
    property Interpolation: TConfigInterpolation read FInterpolation
      write SetInterpolation;
  end;

  { RawConfigParser: no interpolation unless one is given, and the value
    None is always allowed }
  TRawConfigParser = class(TConfigParser)
  public
    constructor Create(InterpKind: Integer = ciNone); overload;
  end;

{ a dict of options }
function ConfigDict(const Keys, Values: array of string): TConfigSection;
{ the same with the name of a section, for ReadDict }
function ConfigDict(const Name: string; const Keys, Values: array of string):
  TConfigSection;
{ options[Key] = Value, or None }
procedure ConfigDictSet(var Options: TConfigSection; const Key: string;
  const Value: TConfigValue);
function ConfigText(const Text: string): TConfigValue;
function ConfigNone: TConfigValue;

implementation

uses
  StringX, HtmlParser, Csv, Warnings;

function EConfigParserError.PyName: string;
begin
  { the classes have the names of Python after the E }
  if ClassType = EConfigParserError then
    Result := 'Error'
  else
    Result := Copy(ClassName, 2, MaxInt);
end;

{ ---- values and dicts ---- }

function ConfigText(const Text: string): TConfigValue;
begin
  Result.IsNone := False;
  Result.Text := Text;
end;

function ConfigNone: TConfigValue;
begin
  Result.IsNone := True;
  Result.Text := '';
end;

function FindKey(const Options: TConfigSection; const Key: string): Integer;
begin
  { from the back; -1 when the key is not there }
  Result := High(Options.Keys);
  while (Result >= 0) and (Options.Keys[Result] <> Key) do
    Dec(Result);
end;

function ValueAt(const Options: TConfigSection; Index: Integer): TConfigValue;
begin
  { the list of None marks may be shorter than the keys: the rest are strings
    }
  Result.IsNone := (Index <= High(Options.Nones)) and Options.Nones[Index];
  Result.Text := Options.Values[Index];
  if Result.IsNone then
    Result.Text := '';
end;

procedure ConfigDictSet(var Options: TConfigSection; const Key: string;
  const Value: TConfigValue);
var
  I: Integer;
begin
  I := FindKey(Options, Key);
  if I < 0 then
  begin
    I := Length(Options.Keys);
    SetLength(Options.Keys, I + 1);
    SetLength(Options.Values, I + 1);
    Options.Keys[I] := Key;
  end;
  { a dictionary made elsewhere may lack the marks }
  if Length(Options.Nones) < Length(Options.Keys) then
    SetLength(Options.Nones, Length(Options.Keys));
  Options.Values[I] := Value.Text;
  Options.Nones[I] := Value.IsNone;
end;

procedure DeleteKey(var Options: TConfigSection; Index: Integer);
var
  I, N: Integer;
begin
  N := Length(Options.Keys) - 1;
  { make the list of marks complete before moving }
  SetLength(Options.Nones, N + 1);
  { close the gap }
  for I := Index to N - 1 do
  begin
    Options.Keys[I] := Options.Keys[I + 1];
    Options.Values[I] := Options.Values[I + 1];
    Options.Nones[I] := Options.Nones[I + 1];
  end;
  SetLength(Options.Keys, N);
  SetLength(Options.Values, N);
  SetLength(Options.Nones, N);
end;

procedure ClearDict(var Options: TConfigSection);
begin
  Options.Keys := nil;
  Options.Values := nil;
  Options.Nones := nil;
end;

function ConfigDict(const Name: string; const Keys, Values: array of string):
  TConfigSection;
var
  I: Integer;
begin
  if Length(Keys) <> Length(Values) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('ConfigDict keys/values length mismatch');
  Result := Default(TConfigSection);
  Result.Name := Name;
  SetLength(Result.Keys, Length(Keys));
  SetLength(Result.Values, Length(Keys));
  for I := 0 to High(Keys) do
  begin
    Result.Keys[I] := Keys[I];
    Result.Values[I] := Values[I];
  end;
end;

function ConfigDict(const Keys, Values: array of string): TConfigSection;
begin
  Result := ConfigDict('', Keys, Values);
end;

function MapFind(const Map: TConfigMap; const Key: string;
  out Value: TConfigValue): Boolean;
var
  I, K: Integer;
begin
  { the first dictionary that has the key wins }
  for I := 0 to High(Map) do
  begin
    K := FindKey(Map[I], Key);
    if K >= 0 then
    begin
      Value := ValueAt(Map[I], K);
      Exit(True);
    end;
  end;
  Value := ConfigNone;
  Result := False;
end;

{ ---- text ---- }

function Quote(const S: string): string;
begin
  Result := StringX.PythonReprStr(S);
end;

function QuoteValue(const V: TConfigValue): string;
begin
  if V.IsNone then
    Result := 'None'
  else
    Result := Quote(V.Text);
end;

{ the length of the white space character at S[I], or 0 }
function SpaceLen(const S: string; I: Integer): Integer;
begin
  Result := 0;
  case S[I] of
    #9..#13, #28..#32: Result := 1;
    #$C2:
      { U+0085 and U+00A0 }
      if (I < Length(S)) and (S[I + 1] in [#$85, #$A0]) then
        Result := 2;
    #$E1:
      { U+1680 }
      if Copy(S, I, 3) = #$E1#$9A#$80 then
        Result := 3;
    #$E2:
      if I + 2 <= Length(S) then
        { U+2000 to U+200A, U+2028, U+2029, U+202F and U+205F }
        if ((S[I + 1] = #$80) and (S[I + 2] in [#$80..#$8A, #$A8, #$A9,
          #$AF])) or ((S[I + 1] = #$81) and (S[I + 2] = #$9F)) then
          Result := 3;
    #$E3:
      { U+3000 }
      if Copy(S, I, 3) = #$E3#$80#$80 then
        Result := 3;
  end;
end;

function RStrip(const S: string): string;
var
  Last, At: Integer;
begin
  Last := Length(S);
  while Last > 0 do
  begin
    At := Last;
    { go back to the first byte of the last character }
    while (At > 1) and (Ord(S[At]) and $C0 = $80) do
      Dec(At);
    { the whole character has to be one of white space }
    if SpaceLen(S, At) <> Last - At + 1 then
      Break;
    Last := At - 1;
  end;
  Result := Copy(S, 1, Last);
end;

{ the first byte that is not white space, and the number of white space
  characters before it }
function SkipSpace(const S: string; I: Integer; out Skipped: Integer): Integer;
var
  N: Integer;
begin
  Skipped := 0;
  Result := I;
  while Result <= Length(S) do
  begin
    N := SpaceLen(S, Result);
    if N = 0 then
      Break;
    Inc(Result, N);
    Inc(Skipped);
  end;
end;

function Strip(const S: string): string;
var
  Skipped: Integer;
begin
  Result := RStrip(S);
  Result := Copy(Result, SkipSpace(Result, 1, Skipped), MaxInt);
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := CompareByte(PChar(S)^, PChar(Prefix)^, Length(Prefix)) = 0;
end;

function FindFrom(const S, Part: string; From: Integer): Integer;
begin
  { an empty text is found at once, up to the place behind the end }
  if Part = '' then
  begin
    Result := From;
    if From > Length(S) + 1 then
      Result := 0;
  end
  else
    Result := Pos(Part, S, From);
end;

function HasText(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

procedure Push(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ ---- errors ---- }

{ DOWNPORT: raise -> error code, for all of these }

procedure RaiseNoSection(const Section: string);
var
  E: ENoSectionError;
begin
  E := ENoSectionError.Create('No section: ' + Quote(Section));
  E.Section := Section;
  raise E;
end;

procedure RaiseNoOption(const Option, Section: string);
var
  E: ENoOptionError;
begin
  E := ENoOptionError.Create('No option ' + Quote(Option) + ' in section: ' +
    Quote(Section));
  E.Option := Option;
  E.Section := Section;
  raise E;
end;

procedure RaiseDuplicateSection(const Section: string;
  const Source: string = ''; Lineno: Integer = 0);
var
  E: EDuplicateSectionError;
begin
  { without a line number the message does not name a source }
  if Lineno = 0 then
    E := EDuplicateSectionError.Create('Section ' + Quote(Section) +
      ' already exists')
  else
    E := EDuplicateSectionError.Create('While reading from ' + Quote(Source) +
      Format(' [line %2d]', [Lineno]) + ': section ' + Quote(Section) +
      ' already exists');
  E.Section := Section;
  E.Source := Source;
  E.Lineno := Lineno;
  raise E;
end;

procedure RaiseDuplicateOption(const Section, Option, Source: string;
  Lineno: Integer);
var
  E: EDuplicateOptionError;
  Where: string;
begin
  Where := '';
  { a dictionary has no lines, so the number is left out }
  if Lineno > 0 then
    Where := Format(' [line %2d]', [Lineno]);
  E := EDuplicateOptionError.Create('While reading from ' + Quote(Source) +
    Where + ': option ' + Quote(Option) + ' in section ' + Quote(Section) +
    ' already exists');
  E.Section := Section;
  E.Option := Option;
  E.Source := Source;
  E.Lineno := Lineno;
  raise E;
end;

procedure RaiseMissingReference(const Option, Section: string;
  const RawVal: TConfigValue; const Reference: string);
var
  E: EInterpolationMissingOptionError;
begin
  E := EInterpolationMissingOptionError.Create(
    'Bad value substitution: option ' + Quote(Option) + ' in section ' +
    Quote(Section) + ' contains an interpolation key ' + Quote(Reference) +
    ' which is not a valid option name. Raw value: ' + QuoteValue(RawVal));
  E.Option := Option;
  E.Section := Section;
  E.Reference := Reference;
  raise E;
end;

procedure RaiseSyntax(const Option, Section, Msg: string);
var
  E: EInterpolationSyntaxError;
begin
  E := EInterpolationSyntaxError.Create(Msg);
  E.Option := Option;
  E.Section := Section;
  raise E;
end;

procedure RaiseDepth(const Option, Section: string;
  const RawVal: TConfigValue);
var
  E: EInterpolationDepthError;
begin
  E := EInterpolationDepthError.Create('Recursion limit exceeded in value ' +
    'substitution: option ' + Quote(Option) + ' in section ' +
    Quote(Section) + ' contains an interpolation key which cannot be ' +
    'substituted in ' + IntToStr(MAX_INTERPOLATION_DEPTH) +
    ' steps. Raw value: ' + QuoteValue(RawVal));
  E.Option := Option;
  E.Section := Section;
  raise E;
end;

{ ---- interpolation ---- }

function TConfigInterpolation.BeforeGet(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue;
  const Map: TConfigMap): TConfigValue;
begin
  Result := Value;
end;

function TConfigInterpolation.BeforeSet(Parser: TConfigParser;
  const Section, Option, Value: string): string;
begin
  Result := Value;
end;

function TConfigInterpolation.BeforeRead(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue): TConfigValue;
begin
  Result := Value;
end;

function TConfigInterpolation.BeforeWrite(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue): TConfigValue;
begin
  Result := Value;
end;

{ The end of the reference at the beginning of S: Open, one or more
  characters other than Close[1], and Close; 0 when there is none. }
function MatchReference(const S, Open, Close: string; out Name: string):
  Integer;
var
  P: Integer;
begin
  Result := 0;
  Name := '';
  if not StartsWith(S, Open) then
    Exit;
  { the name ends at the first Close[1], whatever stands around it }
  P := Pos(Close[1], S, Length(Open) + 1);
  { an empty name is no reference }
  if (P <= Length(Open) + 1) or (Copy(S, P, Length(Close)) <> Close) then
    Exit;
  Name := Copy(S, Length(Open) + 1, P - Length(Open) - 1);
  Result := P + Length(Close) - 1;
end;

{ before_set of both interpolations: only valid syntax may be set }
procedure CheckSyntax(const Value, Mark, Open, Close: string);
var
  Tmp, Rest, Name: string;
  I, N: Integer;
begin
  { a doubled mark stands for the mark itself and is always fine }
  Tmp := StringReplace(Value, Mark + Mark, '', [rfReplaceAll]);
  Rest := '';
  I := 1;
  while I <= Length(Tmp) do
  begin
    N := 0;
    { leave out all valid references; a mark that is left is an error }
    if Tmp[I] = Mark[1] then
      N := MatchReference(Copy(Tmp, I, MaxInt), Open, Close, Name);
    if N = 0 then
    begin
      Rest := Rest + Tmp[I];
      N := 1;
    end;
    Inc(I, N);
  end;
  I := Pos(Mark, Rest);
  if I = 0 then
    Exit;
  { the position counts characters }
  N := 0;
  while I > 1 do
  begin
    Dec(I);
    { bytes 80 to BF go on with a character that was counted }
    if Ord(Rest[I]) and $C0 <> $80 then
      Inc(N);
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('invalid interpolation syntax in ' +
    Quote(Value) + ' at position ' + IntToStr(N));
end;

procedure RaiseNotIterable;
begin
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create(
    'argument of type ''NoneType'' is not iterable');
end;

{ parser.get(section, option, raw=True, fallback=rest) }
function RawValue(Parser: TConfigParser; const Section, Option,
  Rest: string): TConfigValue;
begin
  { without the option, the text still to be read stands in for it }
  if not Parser.Lookup(Section, Option, True, Default(TConfigSection),
    Result) then
    Result := ConfigText(Rest);
end;

procedure TBasicInterpolation.InterpolateSome(Parser: TConfigParser;
  const Option: string; var Accum: string; Rest: string;
  const Section: string; const Map: TConfigMap; Depth: Integer);
var
  RawVal, V: TConfigValue;
  P: Integer;
  Name: string;
begin
  { the value as written, for the messages }
  RawVal := RawValue(Parser, Section, Option, Rest);
  { a value that refers to itself would never end }
  if Depth > MAX_INTERPOLATION_DEPTH then
    RaiseDepth(Option, Section, RawVal);
  while Rest <> '' do
  begin
    { text up to the next percent sign is taken as it is }
    P := Pos('%', Rest);
    if P = 0 then
    begin
      Accum := Accum + Rest;
      Exit;
    end;
    Accum := Accum + Copy(Rest, 1, P - 1);
    Rest := Copy(Rest, P, MaxInt);
    { "%%" is one percent sign }
    if Copy(Rest, 2, 1) = '%' then
    begin
      Accum := Accum + '%';
      Rest := Copy(Rest, 3, MaxInt);
    end
    else if Copy(Rest, 2, 1) = '(' then
    begin
      { "%(name)s" }
      P := MatchReference(Rest, '%(', ')s', Name);
      if P = 0 then
        RaiseSyntax(Option, Section,
          'bad interpolation variable reference ' + Quote(Rest));
      { names are compared in the form in which they were stored }
      Name := Parser.OptionXform(Name);
      Rest := Copy(Rest, P + 1, MaxInt);
      if not MapFind(Map, Name, V) then
        RaiseMissingReference(Option, Section, RawVal, Name);
      if V.IsNone then
        RaiseNotIterable;
      { the value may contain references of its own }
      if Pos('%', V.Text) > 0 then
        InterpolateSome(Parser, Option, Accum, V.Text, Section, Map,
          Depth + 1)
      else
        Accum := Accum + V.Text;
    end
    else
      RaiseSyntax(Option, Section,
        '''%'' must be followed by ''%'' or ''('', found: ' + Quote(Rest));
  end;
end;

function TBasicInterpolation.BeforeGet(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue;
  const Map: TConfigMap): TConfigValue;
begin
  Result := ConfigText('');
  InterpolateSome(Parser, Option, Result.Text, Value.Text, Section, Map, 1);
end;

function TBasicInterpolation.BeforeSet(Parser: TConfigParser;
  const Section, Option, Value: string): string;
begin
  CheckSyntax(Value, '%', '%(', ')s');
  Result := Value;
end;

procedure TExtendedInterpolation.InterpolateSome(Parser: TConfigParser;
  const Option: string; var Accum: string; Rest: string;
  const Section: string; const Map: TConfigMap; Depth: Integer);
var
  RawVal, V: TConfigValue;
  P: Integer;
  Name, Sect, Opt: string;
  Path: TStringArray;
  Found: Boolean;
  Inner: TConfigMap;
begin
  { the value as written, for the messages }
  RawVal := RawValue(Parser, Section, Option, Rest);
  if Depth > MAX_INTERPOLATION_DEPTH then
    RaiseDepth(Option, Section, RawVal);
  while Rest <> '' do
  begin
    { text up to the next dollar sign is taken as it is }
    P := Pos('$', Rest);
    if P = 0 then
    begin
      Accum := Accum + Rest;
      Exit;
    end;
    Accum := Accum + Copy(Rest, 1, P - 1);
    Rest := Copy(Rest, P, MaxInt);
    { "$$" is one dollar sign }
    if Copy(Rest, 2, 1) = '$' then
    begin
      Accum := Accum + '$';
      Rest := Copy(Rest, 3, MaxInt);
    end
    else if Copy(Rest, 2, 1) = '{' then
    begin
      P := MatchReference(Rest, '${', '}', Name);
      if P = 0 then
        RaiseSyntax(Option, Section,
          'bad interpolation variable reference ' + Quote(Rest));
      Rest := Copy(Rest, P + 1, MaxInt);
      { split the name at the colons }
      Path := nil;
      Opt := Name;
      repeat
        P := Pos(':', Opt);
        if P = 0 then
          Break;
        Push(Path, Copy(Opt, 1, P - 1));
        Opt := Copy(Opt, P + 1, MaxInt);
      until False;
      Push(Path, Opt);
      Sect := Section;
      Opt := Option;
      Found := False;
      { one part: an option of this section; two: a section and its option }
      case Length(Path) of
        1:
          begin
            Opt := Parser.OptionXform(Path[0]);
            Found := MapFind(Map, Opt, V);
          end;
        2:
          begin
            Sect := Path[0];
            Opt := Parser.OptionXform(Path[1]);
            { raw, as references in the value are followed below }
            Found := Parser.Lookup(Sect, Opt, True, Default(TConfigSection),
              V);
          end;
      else
        RaiseSyntax(Option, Section, 'More than one '':'' found: ' +
          Quote(Rest));
      end;
      if not Found then
        RaiseMissingReference(Option, Section, RawVal, Name);
      if V.IsNone then
        RaiseNotIterable;
      { the value may contain references of its own, seen from its own section
        }
      if Pos('$', V.Text) > 0 then
      begin
        Parser.UnifyValues(Sect, Default(TConfigSection), Inner);
        InterpolateSome(Parser, Opt, Accum, V.Text, Sect, Inner, Depth + 1);
      end
      else
        Accum := Accum + V.Text;
    end
    else
      RaiseSyntax(Option, Section,
        '''$'' must be followed by ''$'' or ''{'', found: ' + Quote(Rest));
  end;
end;

function TExtendedInterpolation.BeforeGet(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue;
  const Map: TConfigMap): TConfigValue;
begin
  Result := ConfigText('');
  InterpolateSome(Parser, Option, Result.Text, Value.Text, Section, Map, 1);
end;

function TExtendedInterpolation.BeforeSet(Parser: TConfigParser;
  const Section, Option, Value: string): string;
begin
  CheckSyntax(Value, '$', '${', '}');
  Result := Value;
end;

constructor TLegacyInterpolation.Create;
begin
  inherited Create;
  Warnings.Warn('LegacyInterpolation has been deprecated since Python 3.2 ' +
    'and will be removed from the configparser module in Python 3.13. ' +
    'Use BasicInterpolation or ExtendedInterpolation instead.',
    EDeprecationWarning, 'configparser.py');
end;

function TLegacyInterpolation.BeforeGet(Parser: TConfigParser;
  const Section, Option: string; const Value: TConfigValue;
  const Map: TConfigMap): TConfigValue;
var
  Depth, I, K: Integer;
  Text: string;
  Vars: TJsonValue;
  V: TConfigValue;

  { _KEYCRE.sub(_interpolation_replace, value): the names go through
    optionxform }
  function TransformNames(const S: string): string;
  var
    At, P: Integer;
  begin
    Result := '';
    At := 1;
    while At <= Length(S) do
    begin
      { 0: no reference at this place }
      P := 0;
      if Copy(S, At, 2) = '%(' then
      begin
        P := Pos(')', S, At + 2);
        { the "s" has to follow right away }
        if (P > 0) and (Copy(S, P + 1, 1) <> 's') then
          P := 0;
      end;
      if P > 0 then
      begin
        Result := Result + '%(' +
          Parser.OptionXform(Copy(S, At + 2, P - At - 2)) + ')s';
        At := P + 2;
      end
      else
      begin
        Result := Result + S[At];
        Inc(At);
      end;
    end;
  end;

begin
  Result := Value;
  Text := Value.Text;
  if Value.IsNone or (Pos('%(', Text) = 0) then
    Exit;
  { all options as one JSON object, for the "%" formatting }
  Vars := Json.JsonObject(nil, []);
  for I := 0 to High(Map) do
    for K := 0 to High(Map[I].Keys) do
      { the first dictionary that has the key wins }
      if not HasText(Vars.Keys, Map[I].Keys[K]) then
      begin
        Push(Vars.Keys, Map[I].Keys[K]);
        SetLength(Vars.Values, Length(Vars.Values) + 1);
        V := ValueAt(Map[I], K);
        if V.IsNone then
          Vars.Values[High(Vars.Values)] := Json.JsonNull
        else
          Vars.Values[High(Vars.Values)] := Json.JsonString(V.Text);
      end;
  { format again and again, since a value may bring new references }
  Depth := MAX_INTERPOLATION_DEPTH;
  while (Depth > 0) and (Pos('%(', Text) > 0) do
  begin
    Dec(Depth);
    Text := TransformNames(Text);
    { a missing name comes back as a KeyError }
    try
      Text := StringX.PercentFormat(Text, Vars);
    except
      on E: StringX.EFormatterKeyError do
        RaiseMissingReference(Option, Section, Value, E.KeyName);
      { DOWNPORT: raise -> error code }
      on E: StringX.EFormatterTypeError do
        raise EPyTypeError.Create(E.Message);
      on E: StringX.EFormatterOverflowError do
        raise EPyOverflowError.Create(E.Message);
      on E: StringX.EStringFormatterError do
        raise EPyValueError.Create(E.Message);
    end;
  end;
  { still references after the last round }
  if Pos('%(', Text) > 0 then
    RaiseDepth(Option, Section, Value);
  Result := ConfigText(Text);
end;

{ ---- TSectionProxy ---- }

function TSectionProxy.Repr: string;
begin
  Result := '<Section: ' + FName + '>';
end;

function TSectionProxy.Contains(const Option: string): Boolean;
begin
  Result := FParser.HasOption(FName, Option);
end;

procedure RaiseKey(const Key: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(Quote(Key));
end;

function TSectionProxy.GetItem(const Option: string): string;
begin
  if not Contains(Option) then
    RaiseKey(Option);
  Result := FParser.Get(FName, Option);
end;

procedure TSectionProxy.SetItem(const Option, Value: string);
begin
  FParser.SetValue(FName, Option, Value);
end;

procedure TSectionProxy.Delete(const Option: string);
begin
  { an option of the defaults is seen here but can not be deleted here }
  if not Contains(Option) or not FParser.RemoveOption(FName, Option) then
    RaiseKey(Option);
end;

function TSectionProxy.Keys: TStringArray;
begin
  { the options of a section include the defaults }
  if FName = FParser.DefaultSection then
    Result := Copy(FParser.FDefaults.Keys)
  else
    FParser.Options(FName, Result);
end;

function TSectionProxy.Count: Integer;
begin
  Result := Length(Keys);
end;

function TSectionProxy.Get(const Option, Fallback: string; Raw: Boolean;
  const Vars: TConfigSection): string;
begin
  Result := FParser.GetFallback(FName, Option, Fallback, Raw, Vars);
end;

function TSectionProxy.Get(const Option: string; const Fallback: string):
  string;
begin
  Result := FParser.GetFallback(FName, Option, Fallback);
end;

function TSectionProxy.GetInt(const Option: string; Fallback: Int64): Int64;
begin
  Result := FParser.GetIntFallback(FName, Option, Fallback);
end;

function TSectionProxy.GetFloat(const Option: string; Fallback: Double):
  Double;
begin
  Result := FParser.GetFloatFallback(FName, Option, Fallback);
end;

function TSectionProxy.GetBoolean(const Option: string; Fallback: Boolean):
  Boolean;
begin
  Result := FParser.GetBooleanFallback(FName, Option, Fallback);
end;

function TSectionProxy.GetConverted(const Converter, Option: string):
  TJsonValue;
begin
  Result := FParser.GetConverted(Converter, FName, Option, Json.JsonNull);
end;

{ ---- construction ---- }

constructor TConfigParser.Create(InterpKind: Integer);
begin
  case InterpKind of
    ciNone: Create(TConfigInterpolation.Create);
    ciBasic: Create(TBasicInterpolation.Create);
    ciExtended: Create(TExtendedInterpolation.Create);
    ciLegacy: Create(TLegacyInterpolation.Create);
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unknown kind of interpolation');
  end;
end;

constructor TConfigParser.Create(AInterpolation: TConfigInterpolation);
begin
  inherited Create;
  SetInterpolation(AInterpolation);
  FDefaultProxy := TSectionProxy.Create;
  FDefaultProxy.FParser := Self;
  SetDefaultSection(DEFAULTSECT);
  FStrict := True;
  FEmptyLinesInValues := True;
  Push(FCommentPrefixes, '#');
  Push(FCommentPrefixes, ';');
  Push(FDelimiters, '=');
  Push(FDelimiters, ':');
  SetBooleanStates(['1', 'yes', 'true', 'on'], ['0', 'no', 'false', 'off']);
end;

destructor TConfigParser.Destroy;
var
  I: Integer;
begin
  { the proxies belong to the parser }
  for I := 0 to High(FProxies) do
    FProxies[I].Free;
  FDefaultProxy.Free;
  { the interpolation belongs to the parser as well }
  FInterpolation.Free;
  inherited Destroy;
end;

procedure TConfigParser.SetInterpolation(Value: TConfigInterpolation);
begin
  { nil means none, and the base class does nothing }
  if Value = nil then
    Value := TConfigInterpolation.Create;
  if Value = FInterpolation then
    Exit;
  FInterpolation.Free;
  FInterpolation := Value;
  { remember the kind, so that it can be read back }
  if Value is TBasicInterpolation then
    FInterpKind := ciBasic
  else if Value is TExtendedInterpolation then
    FInterpKind := ciExtended
  else if Value is TLegacyInterpolation then
    FInterpKind := ciLegacy
  else
    FInterpKind := ciNone;
end;

function TConfigParser.GetDefaultSection: string;
begin
  Result := FDefaults.Name;
end;

procedure TConfigParser.SetDefaultSection(const Value: string);
begin
  FDefaults.Name := Value;
  FDefaultProxy.FName := Value;
end;

function TConfigParser.GetInlineText: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FInlinePrefixes) do
    Result := Result + FInlinePrefixes[I];
end;

procedure TConfigParser.SetInlineText(const Value: string);
var
  I: Integer;
begin
  FInlinePrefixes := nil;
  for I := 1 to Length(Value) do
    Push(FInlinePrefixes, Value[I]);
end;

procedure TConfigParser.SetBooleanStates(const TrueStates,
  FalseStates: array of string);
var
  I: Integer;
begin
  FTrueStates := nil;
  FFalseStates := nil;
  for I := 0 to High(TrueStates) do
    Push(FTrueStates, TrueStates[I]);
  for I := 0 to High(FalseStates) do
    Push(FFalseStates, FalseStates[I]);
end;

function TConfigParser.OptionXform(const S: string): string;
begin
  { without a function of the caller, options are lower case }
  if Assigned(FXform) then
    Result := FXform(S)
  else
    Result := HtmlParser.PyStrLower(S);
end;

function TConfigParser.FindSectionIdx(const Name: string): Integer;
begin
  { from the back; -1 when there is no such section }
  Result := High(FSections);
  while (Result >= 0) and (FSections[Result].Name <> Name) do
    Dec(Result);
end;

procedure TConfigParser.NewSection(const Name: string);
var
  N: Integer;
begin
  { each section has its proxy at the same place }
  N := Length(FSections);
  SetLength(FSections, N + 1);
  FSections[N].Name := Name;
  SetLength(FProxies, N + 1);
  FProxies[N] := TSectionProxy.Create;
  FProxies[N].FParser := Self;
  FProxies[N].FName := Name;
end;

{ ---- lookups ---- }

{ _unify_values; False for NoSectionError }
function TConfigParser.UnifyValues(const Section: string;
  const Vars: TConfigSection; out Map: TConfigMap): Boolean;
var
  I: Integer;
begin
  { the order of search: vars, the section, the defaults }
  Map := Default(TConfigMap);
  I := FindSectionIdx(Section);
  if I >= 0 then
    Map[1] := FSections[I]
  { the defaults are a section without a place in the list }
  else if Section <> FDefaults.Name then
    Exit(False);
  for I := 0 to High(Vars.Keys) do
    { names in vars go through the same change as others }
    ConfigDictSet(Map[0], OptionXform(Vars.Keys[I]), ValueAt(Vars, I));
  Map[2] := FDefaults;
  Result := True;
end;

{ get(); False when there is no such section or option }
function TConfigParser.Lookup(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection; out Value: TConfigValue): Boolean;
var
  Map: TConfigMap;
  Key: string;
begin
  Value := ConfigNone;
  if not UnifyValues(Section, Vars, Map) then
    Exit(False);
  Key := OptionXform(Option);
  Result := MapFind(Map, Key, Value);
  { None has no text that could hold references }
  if Result and not Raw and not Value.IsNone then
    Value := FInterpolation.BeforeGet(Self, Section, Key, Value, Map);
end;

procedure TConfigParser.RaiseMissing(const Section, Option: string);
begin
  { a missing section is reported before a missing option }
  if (Section <> FDefaults.Name) and (FindSectionIdx(Section) < 0) then
    RaiseNoSection(Section);
  RaiseNoOption(OptionXform(Option), Section);
end;

function TConfigParser.GetValue(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): TConfigValue;
begin
  if not Lookup(Section, Option, Raw, Vars, Result) then
    RaiseMissing(Section, Option);
end;

function TConfigParser.GetValue(const Section, Option: string; Raw: Boolean):
  TConfigValue;
begin
  Result := GetValue(Section, Option, Raw, Default(TConfigSection));
end;

function TConfigParser.Get(const Section, Option: string): string;
begin
  Result := GetValue(Section, Option).Text;
end;

function TConfigParser.Get(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): string;
begin
  Result := GetValue(Section, Option, Raw, Vars).Text;
end;

function TConfigParser.GetRaw(const Section, Option: string): string;
begin
  Result := GetValue(Section, Option, True).Text;
end;

function TConfigParser.GetFallback(const Section, Option,
  Fallback: string; Raw: Boolean; const Vars: TConfigSection): string;
var
  V: TConfigValue;
begin
  if Lookup(Section, Option, Raw, Vars, V) then
    Result := V.Text
  else
    Result := Fallback;
end;

function TConfigParser.GetFallback(const Section, Option: string;
  const Fallback: string): string;
begin
  Result := GetFallback(Section, Option, Fallback, False,
    Default(TConfigSection));
end;

{ the errors of int() }
procedure CheckIntText(const V: TConfigValue);
begin
  if V.IsNone then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('int() argument must be a string, a ' +
      'bytes-like object or a real number, not ''NoneType''');
end;

procedure RaiseBadInt(const V: TConfigValue);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(
    'invalid literal for int() with base 10: ' + Quote(V.Text));
end;

function TConfigParser.ToInt(const V: TConfigValue): Int64;
begin
  CheckIntText(V);
  { white space and underscores are allowed }
  if not StringX.PythonIntOfStr(V.Text, Result) then
    RaiseBadInt(V);
end;

function TConfigParser.ToBigInt(const V: TConfigValue): TBigNum;
begin
  CheckIntText(V);
  if not StringX.PythonBigOfStr(V.Text, Result) then
    RaiseBadInt(V);
end;

function TConfigParser.ToFloat(const V: TConfigValue): Double;
begin
  Result := 0;
  { DOWNPORT: raise -> error code }
  if V.IsNone then
    raise EPyTypeError.Create('float() argument must be a string or a ' +
      'real number, not ''NoneType''');
  { the Csv unit has the port of float() }
  try
    Result := Csv.PyFloatFromStr(V.Text);
  except
    on E: Csv.ECsvError do
      raise EPyValueError.Create(E.Message);
  end;
end;

function TConfigParser.ToBoolean(const V: TConfigValue): Boolean;
var
  Lower: string;
begin
  { DOWNPORT: raise -> error code }
  if V.IsNone then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''lower''');
  Lower := HtmlParser.PyStrLower(V.Text);
  Result := HasText(FTrueStates, Lower);
  { a word of neither list is an error, not False }
  if not Result and not HasText(FFalseStates, Lower) then
    raise EPyValueError.Create('Not a boolean: ' + V.Text);
end;

function TConfigParser.GetInt(const Section, Option: string): Int64;
begin
  Result := ToInt(GetValue(Section, Option));
end;

function TConfigParser.GetInt(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): Int64;
begin
  Result := ToInt(GetValue(Section, Option, Raw, Vars));
end;

function TConfigParser.GetIntFallback(const Section, Option: string;
  Fallback: Int64): Int64;
var
  V: TConfigValue;
begin
  { only a missing option gives the fallback; a wrong value still raises }
  if Lookup(Section, Option, False, Default(TConfigSection), V) then
    Result := ToInt(V)
  else
    Result := Fallback;
end;

function TConfigParser.GetFloat(const Section, Option: string): Double;
begin
  Result := ToFloat(GetValue(Section, Option));
end;

function TConfigParser.GetFloat(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): Double;
begin
  Result := ToFloat(GetValue(Section, Option, Raw, Vars));
end;

function TConfigParser.GetFloatFallback(const Section, Option: string;
  Fallback: Double): Double;
var
  V: TConfigValue;
begin
  { only a missing option gives the fallback; a wrong value still raises }
  if Lookup(Section, Option, False, Default(TConfigSection), V) then
    Result := ToFloat(V)
  else
    Result := Fallback;
end;

function TConfigParser.GetBoolean(const Section, Option: string): Boolean;
begin
  Result := ToBoolean(GetValue(Section, Option));
end;

function TConfigParser.GetBoolean(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): Boolean;
begin
  Result := ToBoolean(GetValue(Section, Option, Raw, Vars));
end;

function TConfigParser.GetBooleanFallback(const Section,
  Option: string; Fallback: Boolean): Boolean;
var
  V: TConfigValue;
begin
  { only a missing option gives the fallback; a wrong value still raises }
  if Lookup(Section, Option, False, Default(TConfigSection), V) then
    Result := ToBoolean(V)
  else
    Result := Fallback;
end;

function TConfigParser.GetBigInt(const Section, Option: string): TBigNum;
begin
  Result := ToBigInt(GetValue(Section, Option));
end;

function TConfigParser.GetBigInt(const Section, Option: string; Raw: Boolean;
  const Vars: TConfigSection): TBigNum;
begin
  Result := ToBigInt(GetValue(Section, Option, Raw, Vars));
end;

function TConfigParser.GetBigIntFallback(const Section, Option: string;
  const Fallback: TBigNum): TBigNum;
var
  V: TConfigValue;
begin
  if Lookup(Section, Option, False, Default(TConfigSection), V) then
    Result := ToBigInt(V)
  else
    Result := Fallback;
end;

{ the class in the messages of errors }
function TConfigParser.ObjectName: string;
begin
  if Self is TRawConfigParser then
    Result := '''RawConfigParser'''
  else
    Result := '''ConfigParser''';
end;

constructor TRawConfigParser.Create(InterpKind: Integer);
begin
  inherited Create(InterpKind);
end;

{ ---- converters ---- }

procedure TConfigParser.AddConverter(const Name: string;
  Func: TConfigConverter);
var
  I: Integer;
begin
  if Name = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'Incompatible key: cannot use "" as a name');
  I := 0;
  { a converter with the same name is replaced }
  while (I <= High(FConverterNames)) and (FConverterNames[I] <> Name) do
    Inc(I);
  if I > High(FConverterNames) then
  begin
    Push(FConverterNames, Name);
    SetLength(FConverters, I + 1);
  end;
  FConverters[I] := Func;
end;

procedure TConfigParser.RemoveConverter(const Name: string);
var
  I, At: Integer;
begin
  At := High(FConverterNames);
  while (At >= 0) and (FConverterNames[At] <> Name) do
    Dec(At);
  if At < 0 then
    RaiseKey(Name);
  { close the gap }
  for I := At to High(FConverterNames) - 1 do
  begin
    FConverterNames[I] := FConverterNames[I + 1];
    FConverters[I] := FConverters[I + 1];
  end;
  SetLength(FConverterNames, Length(FConverterNames) - 1);
  SetLength(FConverters, Length(FConverterNames));
end;

function TConfigParser.ConverterNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  { those that every parser has }
  Push(Result, 'boolean');
  Push(Result, 'float');
  Push(Result, 'int');
  for I := 0 to High(FConverterNames) do
    if not HasText(Result, FConverterNames[I]) then
      Push(Result, FConverterNames[I]);
end;

function TConfigParser.GetConverted(const Name, Section, Option: string;
  const Fallback: TJsonValue): TJsonValue;
var
  V: TConfigValue;
  I: Integer;
begin
  if not HasText(ConverterNames, Name) then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(ObjectName + ' object has no ' +
      'attribute ''get' + Name + '''');
  if not Lookup(Section, Option, False, Default(TConfigSection), V) then
    Exit(Fallback);
  { a converter of the caller goes before the built-in one }
  for I := 0 to High(FConverterNames) do
    if FConverterNames[I] = Name then
      Exit(FConverters[I](V.Text));
  if Name = 'int' then
    Result := Json.JsonInt(ToInt(V))
  else if Name = 'float' then
    Result := Json.JsonNumber(ToFloat(V))
  else
    Result := Json.JsonBool(ToBoolean(V));
end;

function TConfigParser.GetConverted(const Name, Section, Option: string):
  TJsonValue;
var
  V: TConfigValue;
begin
  { an option that is not there is no fallback here }
  { raw, as only the presence matters here }
  if HasText(ConverterNames, Name) and not Lookup(Section, Option, True,
    Default(TConfigSection), V) then
    RaiseMissing(Section, Option);
  Result := GetConverted(Name, Section, Option, Json.JsonNull);
end;

{ ---- reading ---- }

{ The option line S: _OPT_TMPL, or _OPT_NV_TMPL with AllowNoValue. The
  option ends at the first white space or delimiter that a delimiter
  follows. }
function TConfigParser.MatchOption(const S: string; out Option: string;
  out Value: TConfigValue): Boolean;
var
  I, K, D, Skipped: Integer;
  Ends: TIntArray;
begin
  Option := '';
  Value := ConfigNone;
  { try each place as the end of the option, the shortest first }
  for I := 1 to Length(S) + 1 do
  begin
    { a character is not cut in two }
    if (I <= Length(S)) and (Ord(S[I]) and $C0 = $80) then
      Continue;
    { the ends of the white space from I on, the longest one last }
    Ends := nil;
    K := I;
    repeat
      SetLength(Ends, Length(Ends) + 1);
      Ends[High(Ends)] := K;
      if K > Length(S) then
        Break;
      D := SpaceLen(S, K);
      Inc(K, D);
    until D = 0;
    { as in a regular expression: the longest white space first }
    for K := High(Ends) downto 0 do
    begin
      for D := 0 to High(FDelimiters) do
        if Copy(S, Ends[K], Length(FDelimiters[D])) = FDelimiters[D] then
        begin
          Option := Copy(S, 1, I - 1);
          { white space behind the delimiter is no part of the value }
          Value := ConfigText(Copy(S, SkipSpace(S,
            Ends[K] + Length(FDelimiters[D]), Skipped), MaxInt));
          Exit(True);
        end;
      { the option alone, up to the end of the line }
      if FAllowNoValue and (Ends[K] > Length(S)) then
      begin
        Option := Copy(S, 1, I - 1);
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

{ _read }
procedure TConfigParser.ParseLines(const Lines: TStringArray;
  const Source: string);
var
  { one of the parsed values, whose lines are still to be joined }
  Fresh: array of record
    Sect, Item: Integer;
  end;
  AddedSections, AddedOptions: TStringArray;
  Bogus: EParsingError;
  NoHeader: EMissingSectionHeaderError;
  CurSect, CurItem: Integer;      { -2 = none, -1 = the defaults }
  Lineno, I, P, CommentStart, IndentLevel, CurIndent: Integer;
  Line, Value, SectName, OptName, NewName: string;
  OptVal: TConfigValue;
  Matched: Boolean;

  { one more line for the value that is being read }
  procedure AppendLine(const Text: string);
  begin
    if CurSect < 0 then
      FDefaults.Values[CurItem] := FDefaults.Values[CurItem] + #10 + Text
    else
      FSections[CurSect].Values[CurItem] :=
        FSections[CurSect].Values[CurItem] + #10 + Text;
  end;

  function CurrentIsNone: Boolean;
  begin
    if CurSect < 0 then
      Result := FDefaults.Nones[CurItem]
    else
      Result := FSections[CurSect].Nones[CurItem];
  end;

  { _handle_error }
  procedure HandleError;
  begin
    { all faulty lines are collected into one error }
    if Bogus = nil then
    begin
      Bogus := EParsingError.Create('Source contains parsing errors: ' +
        Quote(Source));
      Bogus.Source := Source;
    end;
    SetLength(Bogus.Linenos, Length(Bogus.Linenos) + 1);
    Bogus.Linenos[High(Bogus.Linenos)] := Lineno;
    Push(Bogus.Lines, Quote(Line));
    Bogus.Message := Bogus.Message + Format(#10#9'[line %2d]: ', [Lineno]) +
      Quote(Line);
  end;

  { the end of the inline comment of the line, if there is one: the
    first prefix at the beginning or after white space, found as CPython
    finds it }
  procedure FindInlineComment;
  var
    Found: TIntArray;
    K, At, Before: Integer;
    Any: Boolean;
  begin
    Found := nil;
    SetLength(Found, Length(FInlinePrefixes));
    repeat
      Any := False;
      for K := 0 to High(FInlinePrefixes) do
      begin
        { this prefix does not come up again }
        if Found[K] < 0 then
          Continue;
        At := FindFrom(Line, FInlinePrefixes[K], Found[K] + 1);
        if At = 0 then
        begin
          Found[K] := -1;
          Continue;
        end;
        Found[K] := At;
        Any := True;
        Before := At - 1;
        while (Before > 1) and (Ord(Line[Before]) and $C0 = $80) do
          Dec(Before);
        { a prefix within a word is part of the value }
        if (At = 1) or (SpaceLen(Line, Before) > 0) then
          if At < CommentStart then
            CommentStart := At;
      end;
    { one round after another, until a comment is found or none is left }
    until not Any or (CommentStart < MaxInt);
  end;

  procedure SetOption;
  var
    K: Integer;
  begin
    if CurSect < 0 then
    begin
      ConfigDictSet(FDefaults, OptName, OptVal);
      CurItem := FindKey(FDefaults, OptName);
    end
    else
    begin
      ConfigDictSet(FSections[CurSect], OptName, OptVal);
      CurItem := FindKey(FSections[CurSect], OptName);
    end;
    { there is nothing to join for None }
    if OptVal.IsNone then
      Exit;
    { a value that may still get more lines }
    K := Length(Fresh);
    SetLength(Fresh, K + 1);
    Fresh[K].Sect := CurSect;
    Fresh[K].Item := CurItem;
  end;

  { _join_multiline_values }
  procedure JoinValues;
  var
    K, L: Integer;

    { before_read for all values, those from earlier files included }
    procedure ReadAll(var S: TConfigSection);
    var
      M: Integer;
      V: TConfigValue;
    begin
      SetLength(S.Nones, Length(S.Keys));
      for M := 0 to High(S.Keys) do
      begin
        V := FInterpolation.BeforeRead(Self, S.Name, S.Keys[M],
          ValueAt(S, M));
        S.Values[M] := V.Text;
        S.Nones[M] := V.IsNone;
      end;
    end;

  begin
    for K := 0 to High(Fresh) do
      with Fresh[K] do
        { empty lines at the end of a value go away }
        if Sect < 0 then
          FDefaults.Values[Item] := RStrip(FDefaults.Values[Item])
        else
          FSections[Sect].Values[Item] := RStrip(FSections[Sect].Values[Item]);
    ReadAll(FDefaults);
    for L := 0 to High(FSections) do
      ReadAll(FSections[L]);
  end;

begin
  Fresh := nil;
  AddedSections := nil;
  AddedOptions := nil;
  Bogus := nil;
  CurSect := -2;
  CurItem := 0;
  SectName := '';
  OptName := '';
  IndentLevel := 0;
  try
    try
      { the loop variable is also used by the routines above }
      for Lineno := 1 to Length(Lines) do
      begin
        Line := Lines[Lineno - 1];
        CommentStart := MaxInt;
        FindInlineComment;
        Value := Strip(Line);
        for I := 0 to High(FCommentPrefixes) do
          if StartsWith(Value, FCommentPrefixes[I]) then
          begin
            CommentStart := 1;
            Break;
          end;
        { a comment hides the rest of the line }
        if CommentStart < MaxInt then
          Value := Strip(Copy(Line, 1, CommentStart - 1));
        if Value = '' then
        begin
          { the next line can not continue anything }
          if not FEmptyLinesInValues then
            IndentLevel := MaxInt
          { an empty line may belong to the value; RStrip drops it at the end
            }
          else if (CommentStart = MaxInt) and (CurSect > -2) and
            (OptName <> '') then
            if not CurrentIsNone then
              AppendLine('');
          Continue;
        end;
        { a continuation line? }
        I := SkipSpace(Line, 1, CurIndent);
        { the line is all white space up to a comment }
        if I > Length(Line) then
          CurIndent := 0;
        { indented more than its option: the value goes on }
        if (CurSect > -2) and (OptName <> '') and (CurIndent > IndentLevel)
        then
        begin
          if CurrentIsNone then
            { DOWNPORT: raise -> error code }
            raise EPyAttributeError.Create(
              '''NoneType'' object has no attribute ''append''');
          AppendLine(Value);
          Continue;
        end;
        IndentLevel := CurIndent;
        { a section header? }
        P := 0;
        { a header reaches up to the last "]", so a name may contain one }
        if Value[1] = '[' then
        begin
          P := Length(Value);
          while (P > 0) and (Value[P] <> ']') do
            Dec(P);
        end;
        { "[]" has no name and is no header }
        if P > 2 then
        begin
          SectName := Copy(Value, 2, P - 2);
          CurSect := FindSectionIdx(SectName);
          { a section that exists goes on, unless this source has it twice }
          if CurSect >= 0 then
          begin
            if FStrict and HasText(AddedSections, SectName) then
              RaiseDuplicateSection(SectName, Source, Lineno);
            Push(AddedSections, SectName);
          end
          else if SectName = FDefaults.Name then
            CurSect := -1
          else
          { a new section }
          begin
            NewSection(SectName);
            CurSect := High(FSections);
            Push(AddedSections, SectName);
          end;
          { no option yet that a line could continue }
          OptName := '';
          Continue;
        end;
        if CurSect = -2 then
        begin
          NoHeader := EMissingSectionHeaderError.Create(
            'File contains no section headers.'#10'file: ' + Quote(Source) +
            ', line: ' + IntToStr(Lineno) + #10 + Quote(Line));
          NoHeader.Source := Source;
          NoHeader.Lineno := Lineno;
          NoHeader.Line := Line;
          { DOWNPORT: raise -> error code }
          raise NoHeader;
        end;
        { an option line? }
        Matched := MatchOption(Value, NewName, OptVal);
        if not Matched then
        begin
          HandleError;
          Continue;
        end;
        { an error, but the reading goes on }
        if NewName = '' then
          HandleError;
        OptName := OptionXform(RStrip(NewName));
        { #31 can not be mistaken for a part of a name }
        if FStrict and HasText(AddedOptions, SectName + #31 + OptName) then
          RaiseDuplicateOption(SectName, OptName, Source, Lineno);
        Push(AddedOptions, SectName + #31 + OptName);
        OptVal.Text := Strip(OptVal.Text);
        SetOption;
      end;
    finally
      { also after an error, so that what was read is complete }
      JoinValues;
    end;
  except
    Bogus.Free;
    raise;
  end;
  { only now, as all other lines have been read }
  if Bogus <> nil then
    { DOWNPORT: raise -> error code }
    raise Bogus;
end;

{ the lines of a text with their line feeds }
function SplitLines(const Text: string): TStringArray;
var
  Start, P, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  while Start <= Length(Text) do
  begin
    P := Pos(#10, Text, Start);
    if P = 0 then
      P := Length(Text);
    { grow in steps, as a file may have many lines }
    if N = Length(Result) then
      SetLength(Result, 2 * N + 16);
    Result[N] := Copy(Text, Start, P - Start + 1);
    Inc(N);
    Start := P + 1;
  end;
  SetLength(Result, N);
end;

function TConfigParser.ReadString(const S: string;
  const Source: string): Boolean;
begin
  ParseLines(SplitLines(S), Source);
  Result := True;
end;

procedure TConfigParser.ReadFile(F: TTextIOBase; const Source: string);
begin
  ParseLines(SplitLines(F.Read), Source);
end;

function TConfigParser.ReadFiles(const Names: TStringArray;
  const Encoding: string): TStringArray;
var
  I: Integer;
  Text: string;

  function ReadText(const FileName: string): Boolean;
  var
    T: TTextIOWrapper;
  begin
    Result := False;
    Text := '';
    try
      { PyIO turns line ends into #10 }
      T := PyIO.OpenText(FileName, 'r', Encoding);
      try
        Text := T.Read;
      finally
        T.Free;
      end;
      Result := True;
    except
      { as in Python, a file that can not be opened is skipped }
      on EPyOSError do
        ;
    end;
  end;

begin
  Result := nil;
  for I := 0 to High(Names) do
    if ReadText(Names[I]) then
    begin
      ParseLines(SplitLines(Text), Names[I]);
      Push(Result, Names[I]);
    end;
end;

procedure TConfigParser.ReadDict(const Dictionary: array of TConfigSection;
  const Source: string);
var
  AddedSections, AddedOptions: TStringArray;
  I, K: Integer;
  Name, Key: string;
begin
  AddedSections := nil;
  AddedOptions := nil;
  for I := 0 to High(Dictionary) do
  begin
    Name := Dictionary[I].Name;
    if Contains(Name) then
    begin
      { only the names that this dictionary has twice are a mistake }
      { AddSection raises the error for the second one }
      if FStrict and HasText(AddedSections, Name) then
        AddSection(Name);
    end
    else
      AddSection(Name);
    Push(AddedSections, Name);
    for K := 0 to High(Dictionary[I].Keys) do
    begin
      Key := OptionXform(Dictionary[I].Keys[K]);
      { 0: a dictionary has no lines }
      if FStrict and HasText(AddedOptions, Name + #31 + Key) then
        RaiseDuplicateOption(Name, Key, Source, 0);
      Push(AddedOptions, Name + #31 + Key);
      StoreValue(Name, Key, ValueAt(Dictionary[I], K));
    end;
  end;
end;

procedure TConfigParser.ReadDictSection(const Section: string;
  const Keys, Values: TStringArray);
begin
  if Length(Keys) <> Length(Values) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'ReadDictSection keys/values length mismatch');
  ReadDict([ConfigDict(Section, Keys, Values)]);
end;

procedure TConfigParser.ReadDefaults(const Dict: TConfigSection);
var
  Hold: TConfigInterpolation;
  Section: TConfigSection;
begin
  Section := Dict;
  Section.Name := FDefaults.Name;
  { no interpolation, for backwards compatibility }
  Hold := FInterpolation;
  FInterpolation := TConfigInterpolation.Create;
  try
    ReadDict([Section]);
  finally
    FInterpolation.Free;
    FInterpolation := Hold;
  end;
end;

{ ---- sections and options ---- }

procedure TConfigParser.Sections(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  for I := 0 to High(FSections) do
    Push(Names, FSections[I].Name);
end;

function TConfigParser.HasSection(const Name: string): Boolean;
begin
  Result := FindSectionIdx(Name) >= 0;
end;

procedure TConfigParser.AddSection(const Name: string);
begin
  { the defaults always exist }
  if Name = FDefaults.Name then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid section name: ' + Quote(Name));
  if FindSectionIdx(Name) >= 0 then
    RaiseDuplicateSection(Name);
  NewSection(Name);
end;

function TConfigParser.RemoveSection(const Name: string): Boolean;
var
  Idx, I: Integer;
begin
  Idx := FindSectionIdx(Name);
  Result := Idx >= 0;
  if not Result then
    Exit;
  { the proxy goes together with its section }
  FProxies[Idx].Free;
  { close the gap in both lists }
  for I := Idx to High(FSections) - 1 do
  begin
    FSections[I] := FSections[I + 1];
    FProxies[I] := FProxies[I + 1];
  end;
  SetLength(FSections, Length(FSections) - 1);
  SetLength(FProxies, Length(FSections));
end;

procedure TConfigParser.Options(const Section: string;
  out Names: TStringArray);
var
  Idx, I: Integer;
begin
  Names := nil;
  Idx := FindSectionIdx(Section);
  if Idx < 0 then
    RaiseNoSection(Section);
  { the options of the section first, then the defaults it does not have }
  Names := Copy(FSections[Idx].Keys);
  for I := 0 to High(FDefaults.Keys) do
    if FindKey(FSections[Idx], FDefaults.Keys[I]) < 0 then
      Push(Names, FDefaults.Keys[I]);
end;

function TConfigParser.HasOption(const Section,
  Option: string): Boolean;
var
  Idx: Integer;
  Key: string;
begin
  Key := OptionXform(Option);
  { as in Python, an empty name also means the defaults }
  if (Section = '') or (Section = FDefaults.Name) then
    Exit(FindKey(FDefaults, Key) >= 0);
  Idx := FindSectionIdx(Section);
  Result := (Idx >= 0) and ((FindKey(FSections[Idx], Key) >= 0) or
    (FindKey(FDefaults, Key) >= 0));
end;

{ set() }
procedure TConfigParser.StoreValue(const Section, Option: string;
  const Value: TConfigValue);
var
  Idx: Integer;
  V: TConfigValue;
begin
  { None has to be allowed }
  if Value.IsNone and not FAllowNoValue and
    not (Self is TRawConfigParser) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('option values must be strings');
  V := Value;
  { an empty value needs no check }
  if V.Text <> '' then
    V.Text := FInterpolation.BeforeSet(Self, Section, Option, V.Text);
  { as in Python, an empty name also means the defaults }
  if (Section = '') or (Section = FDefaults.Name) then
  begin
    ConfigDictSet(FDefaults, OptionXform(Option), V);
    Exit;
  end;
  Idx := FindSectionIdx(Section);
  if Idx < 0 then
    RaiseNoSection(Section);
  ConfigDictSet(FSections[Idx], OptionXform(Option), V);
end;

procedure TConfigParser.SetValue(const Section, Option,
  Value: string);
begin
  StoreValue(Section, Option, ConfigText(Value));
end;

procedure TConfigParser.SetNone(const Section, Option: string);
begin
  StoreValue(Section, Option, ConfigNone);
end;

function TConfigParser.RemoveOption(const Section,
  Option: string): Boolean;
var
  Idx, K: Integer;
  Key: string;
begin
  Key := OptionXform(Option);
  { as in Python, an empty name also means the defaults }
  if (Section = '') or (Section = FDefaults.Name) then
  begin
    K := FindKey(FDefaults, Key);
    if K >= 0 then
      DeleteKey(FDefaults, K);
    Exit(K >= 0);
  end;
  Idx := FindSectionIdx(Section);
  if Idx < 0 then
    RaiseNoSection(Section);
  K := FindKey(FSections[Idx], Key);
  { an option of the defaults stays, and the answer is False }
  if K >= 0 then
    DeleteKey(FSections[Idx], K);
  Result := K >= 0;
end;

function TConfigParser.ItemsSection(const Section: string; Raw: Boolean;
  const Vars: TConfigSection): TConfigSection;
var
  Map: TConfigMap;
  I: Integer;
  V: TConfigValue;
begin
  if not UnifyValues(Section, Vars, Map) then
    RaiseNoSection(Section);
  Result := Default(TConfigSection);
  Result.Name := Section;
  { the defaults come first; vars only change values }
  for I := 0 to High(FDefaults.Keys) do
    { set all keys first, which fixes their order }
    ConfigDictSet(Result, FDefaults.Keys[I], ConfigNone);
  for I := 0 to High(Map[1].Keys) do
    ConfigDictSet(Result, Map[1].Keys[I], ConfigNone);
  { then fill in the values }
  for I := 0 to High(Result.Keys) do
  begin
    MapFind(Map, Result.Keys[I], V);
    if not Raw then
      V := FInterpolation.BeforeGet(Self, Section, Result.Keys[I], V, Map);
    ConfigDictSet(Result, Result.Keys[I], V);
  end;
end;

procedure TConfigParser.ItemsSection(const Section: string;
  out Keys, Values: TStringArray);
var
  Items: TConfigSection;
begin
  Items := ItemsSection(Section, False, Default(TConfigSection));
  Keys := Items.Keys;
  Values := Items.Values;
end;

procedure TConfigParser.Defaults(out Keys, Values: TStringArray);
begin
  Keys := Copy(FDefaults.Keys);
  Values := Copy(FDefaults.Values);
end;

function TConfigParser.OwnOptions(const Section: string): TConfigSection;
var
  Map: TConfigMap;
begin
  if not UnifyValues(Section, Default(TConfigSection), Map) then
    RaiseNoSection(Section);
  Result := Map[1];
  { for the defaults the list of the section itself is empty }
  if Section = FDefaults.Name then
    Result := Map[2];
  Result.Name := Section;
end;

{ ---- writing ---- }

function TConfigParser.WriteToString(SpaceAroundDelimiters: Boolean): string;
var
  Text, Delimiter: string;
  I: Integer;

  procedure WriteSection(const S: TConfigSection);
  var
    K: Integer;
    V: TConfigValue;
  begin
    Text := Text + '[' + S.Name + ']'#10;
    for K := 0 to High(S.Keys) do
    begin
      V := FInterpolation.BeforeWrite(Self, S.Name, S.Keys[K], ValueAt(S, K));
      { a None that is allowed is written without a delimiter }
      if V.IsNone and FAllowNoValue then
        Text := Text + S.Keys[K] + #10
      { as Python has it: str(None) }
      else if V.IsNone then
        Text := Text + S.Keys[K] + Delimiter + 'None'#10
      else
        Text := Text + S.Keys[K] + Delimiter +
          { the tab makes the next lines a continuation when read again }
          StringReplace(V.Text, #10, #10#9, [rfReplaceAll]) + #10;
    end;
    Text := Text + #10;
  end;

begin
  Text := '';
  { the first delimiter is the one for writing }
  Delimiter := FDelimiters[0];
  if SpaceAroundDelimiters then
    Delimiter := ' ' + Delimiter + ' ';
  { the defaults only if there are any }
  if Length(FDefaults.Keys) > 0 then
    WriteSection(FDefaults);
  for I := 0 to High(FSections) do
    WriteSection(FSections[I]);
  Result := Text;
end;

procedure TConfigParser.WriteTo(F: TTextIOBase;
  SpaceAroundDelimiters: Boolean);
begin
  F.Write(WriteToString(SpaceAroundDelimiters));
end;

{ ---- the mapping protocol ---- }

function TConfigParser.GetSection(const Name: string): TSectionProxy;
var
  Idx: Integer;
begin
  { the defaults have a proxy of their own }
  if Name = FDefaults.Name then
    Exit(FDefaultProxy);
  Idx := FindSectionIdx(Name);
  if Idx < 0 then
    RaiseKey(Name);
  Result := FProxies[Idx];
end;

function TConfigParser.Contains(const Name: string): Boolean;
begin
  Result := (Name = FDefaults.Name) or HasSection(Name);
end;

function TConfigParser.Count: Integer;
begin
  { the defaults count, as in Python }
  Result := Length(FSections) + 1;
end;

function TConfigParser.SectionNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  Push(Result, FDefaults.Name);
  for I := 0 to High(FSections) do
    Push(Result, FSections[I].Name);
end;

procedure TConfigParser.ReplaceSection(const Name: string;
  const Dict: TConfigSection);
var
  Idx: Integer;
  S: TConfigSection;
begin
  S := Dict;
  S.Name := Name;
  Idx := FindSectionIdx(Name);
  { the section keeps its place and loses its options }
  if Name = FDefaults.Name then
    ClearDict(FDefaults)
  else if Idx >= 0 then
    ClearDict(FSections[Idx]);
  ReadDict([S]);
end;

procedure TConfigParser.DeleteSection(const Name: string);
begin
  if Name = FDefaults.Name then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Cannot remove the default section.');
  if not RemoveSection(Name) then
    RaiseKey(Name);
end;

function TConfigParser.PopItem: string;
begin
  { the defaults are never taken out }
  if Length(FSections) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('');
  Result := FSections[0].Name;
  RemoveSection(Result);
end;

end.
