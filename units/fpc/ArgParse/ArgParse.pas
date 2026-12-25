unit ArgParse;

{ ArgParse - Free Pascal port of Python's argparse module (FPC core).

  Translated from CPython 3.12.13 Lib/argparse.py: the parser with its
  option matching, groups, sub-parsers, parents, conflict handlers and
  intermixed parsing, and the five help formatters, whose usage and help
  texts are the same byte for byte.

  FPC API:
    TArgumentParser.AddArgument -> TArgument properties (Python passes
      keyword arguments; here the properties are set afterwards)
    ParseArgs / ParseKnownArgs / ParseIntermixedArgs /
      ParseKnownIntermixedArgs -> TParsedArguments (the Namespace)
    GetString/GetInteger/GetFloat/GetBoolean/GetList / Has / IsSet, or
      GetData for the value itself
    ParseArgsOrExit; FormatHelp/FormatUsage/PrintHelp/PrintUsage

  Values are TArgData, the TJsonValue of the unit Json: null is None, and
  StringX.PyTuple makes a tuple. '' stands for None in the texts that
  have no use for an empty string (Metavar, Description, Epilog, Usage,
  HelpText, a group's Title).

  Documented FPC adaptations (see NOTICE.md):
    - ParseArgs does not print and exit: a mistake on the command line
      raises EArgumentError, whose StderrText is what Python prints, and
      the help and version actions raise EArgParseHelp and
      EArgParseVersion with their text. ParseArgsOrExit prints and halts
      as Python does. So there is no exit_on_error.
    - The mistakes of the program itself (ValueError, TypeError, KeyError)
      are plain EArgParseErrors. What Python checks in add_argument from
      its keyword arguments is checked when the parser is first used,
      because the properties come later: nargs, const, the length of
      Metavars and Required in an exclusive group.
    - DefaultValue is the text of a default, which the type converts as
      Python does with a str; for the counting and the boolean actions it
      is the number or the boolean itself, and for the appending ones a
      list of one. DefaultData sets any value.
    - A choice is a text; for the types int and float it is compared as a
      number.
    - A type of one's own is a TypeFunc, or a TArgument descendant that
      overrides ConvertText; an action of one's own is a descendant that
      overrides Call. The registries (register()) are not here.
    - FileType is not here: it opens files that nobody closes, and Python
      3.14 deprecates it. Take the name and use PyIO.
    - int() takes ASCII digits, and its range is that of Int64.
    - AddParser gives the sub-parser the prefix characters and AllowAbbrev
      of its parent, and lists it in the help when it has a HelpText.
    - AddParent borrows the arguments of the parent, as Python shares
      them: keep the parent alive as long as the parser.
    - Nesting groups gives no DeprecationWarning.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  TArgument = class;
  TArgumentParser = class;

  { a Python value }
  TArgData = Json.TJsonValue;

  EArgParseError = class(EArgumentException);
  EArgParseHelp = class(EArgParseError);
  EArgParseVersion = class(EArgParseError);
  { for a TypeFunc to raise, with the message for the user }
  EArgumentTypeError = class(EArgParseError);
  { ArgumentError: a mistake on the command line }
  EArgumentError = class(EArgParseError)
  public
    ArgumentName: string;       { '' = None }
    BareMessage: string;        { the message without the argument }
    Prog, UsageText: string;    { of the parser that found it }
    constructor CreateFor(Arg: TArgument; const AMessage: string);
    { what ArgumentParser.error() prints to standard error }
    function StderrText: string;
  end;

  TStringArray = PyTypes.TStringArray;

  TArgumentAction = (
    aaStore, aaStoreConst, aaStoreTrue, aaStoreFalse,
    aaAppend, aaAppendConst, aaCount, aaHelp, aaVersion,
    aaExtend, aaBooleanOptional, aaParsers
  );

  { atString is type=None; atBoolean is bool(), where only '' is False }
  TArgumentType = (atString, atInteger, atDouble, atBoolean);

  { anOne is nargs=None; anCount is nargs=NargsCount }
  TArgumentNargs = (
    anOne, anOptional, anZeroOrMore, anOneOrMore, anCount, anRemainder,
    anParser, anSuppress
  );

const
  ARG_OPTIONAL = '?';
  ARG_ZERO_OR_MORE = '*';
  ARG_ONE_OR_MORE = '+';
  ARG_PARSER = 'A...';
  ARG_REMAINDER = '...';
  ARG_SUPPRESS = '==SUPPRESS==';
  OPTIONAL = ARG_OPTIONAL;
  ZERO_OR_MORE = ARG_ZERO_OR_MORE;
  ONE_OR_MORE = ARG_ONE_OR_MORE;
  REMAINDER = ARG_REMAINDER;
  SUPPRESS = ARG_SUPPRESS;

type
  TParsedArguments = class;
  TActionsContainer = class;

  { a type of one's own; an EArgumentTypeError carries its message to the
    user, and an EConvertError, an EArgumentException or a ValueError or
    TypeError of PyErrors gives "invalid NAME value" }
  TArgTypeFunc = function(const Text: string): TArgData;

  { Action }
  TArgument = class
  private
    FNames: TStringArray;
    FGivenNames: TStringArray;
    FOptional: Boolean;
    FDest: string;
    FAction: TArgumentAction;
    FArgType: TArgumentType;
    FTypeFunc: TArgTypeFunc;
    FTypeName: string;
    FNargs: TArgumentNargs;
    FNargsCount: Integer;
    FRequired: Boolean;
    FChoices: TStringArray;
    FDefaultValue: string;
    FDefaultValues: TStringArray;
    FDefaultSet: Boolean;
    FDefaultSuppress: Boolean;
    FDefaultData: TArgData;
    FDefaultDataSet: Boolean;
    FConstData: TArgData;
    FConstSet: Boolean;
    FHelp: string;
    FMetavar: string;
    FMetavars: TStringArray;
    FVersion: string;
    FGroupID: Integer;
    FExclusiveGroupID: Integer;
    FContainer: TActionsContainer;
    procedure SetAction(Value: TArgumentAction);
    procedure SetDest(const Value: string);
    procedure SetNargs(Value: TArgumentNargs);
    procedure SetNargsCount(Value: Integer);
    procedure SetDefaultValue(const Value: string);
    procedure SetDefaultValues(const Value: TStringArray);
    procedure SetDefaultSet(Value: Boolean);
    procedure SetDefaultSuppress(Value: Boolean);
    procedure SetDefaultData(const Value: TArgData);
    function GetDefaultData: TArgData;
    function GetConstValue: string;
    procedure SetConstValue(const Value: string);
    procedure SetConstData(const Value: TArgData);
    function GetHelpSuppressed: Boolean;
    procedure SetHelpSuppressed(Value: Boolean);
    procedure TakeContainerDefault;
    procedure RefreshRequired;
    { nargs as Python sees it, with 0 for the actions without a value }
    function NargsOf(out Count: Integer): TArgumentNargs;
    function TakesNothing: Boolean;
    procedure CheckDefinition;
  protected
    { the names of the sub-parsers with their help, for the formatter }
    function SubActionCount: Integer; virtual;
    function SubAction(Index: Integer): TArgument; virtual;
  public
    constructor Create(const Names: array of string; Optional: Boolean);
      reintroduce; virtual;
    { Action.__call__: store Values, the converted value, in Namespace }
    procedure Call(Parser: TArgumentParser; Namespace: TParsedArguments;
      const Values: TArgData; const OptionString: string); virtual;
    { type(Text) }
    function ConvertText(const Text: string): TArgData; virtual;
    { Action.format_usage, for an option without a value }
    function FormatUsage: string; virtual;
    { option_strings, or the name of a positional argument }
    property Names: TStringArray read FNames;
    property Optional: Boolean read FOptional;
    property Dest: string read FDest write SetDest;
    property Action: TArgumentAction read FAction write SetAction;
    property ArgType: TArgumentType read FArgType write FArgType;
    property TypeFunc: TArgTypeFunc read FTypeFunc write FTypeFunc;
    { type.__name__, for messages; '' = by ArgType }
    property TypeName: string read FTypeName write FTypeName;
    property Nargs: TArgumentNargs read FNargs write SetNargs;
    property NargsCount: Integer read FNargsCount write SetNargsCount;
    property Required: Boolean read FRequired write FRequired;
    property Choices: TStringArray read FChoices write FChoices;
    property DefaultValue: string read FDefaultValue write SetDefaultValue;
    property DefaultValues: TStringArray read FDefaultValues
      write SetDefaultValues;
    property DefaultSet: Boolean read FDefaultSet write SetDefaultSet;
    property DefaultSuppress: Boolean read FDefaultSuppress
      write SetDefaultSuppress;
    { the default as a value; writing it sets DefaultSet }
    property DefaultData: TArgData read GetDefaultData write SetDefaultData;
    property ConstValue: string read GetConstValue write SetConstValue;
    property ConstSet: Boolean read FConstSet write FConstSet;
    { const as a value; writing it sets ConstSet }
    property ConstData: TArgData read FConstData write SetConstData;
    property HelpText: string read FHelp write FHelp;
    property HelpSuppressed: Boolean read GetHelpSuppressed
      write SetHelpSuppressed;
    property Metavar: string read FMetavar write FMetavar;
    { a tuple of metavars }
    property Metavars: TStringArray read FMetavars write FMetavars;
    property VersionText: string read FVersion write FVersion;
    property GroupID: Integer read FGroupID;
    property ExclusiveGroupID: Integer read FExclusiveGroupID;
  end;

  TArgumentClass = class of TArgument;
  TArgumentArray = array of TArgument;

  TArgValue = record
    Name: string;
    Data: TArgData;
    IsSet: Boolean;
  end;

  { Namespace }
  TParsedArguments = class
  private
    FItems: array of TArgValue;
    FUnknown: TStringArray;
    FUnrecognized: TStringArray;
    function FindIndex(const Name: string): Integer;
    procedure MarkSet(const Name: string);
  public
    procedure Clear;
    { Present False takes the name away; one value is a str, several are
      a list }
    procedure Put(const Name: string; const Values: array of string;
      Present, IsSet: Boolean);
    { setattr, getattr (None when absent) and delattr }
    procedure SetData(const Name: string; const Data: TArgData);
    function GetData(const Name: string): TArgData;
    procedure Delete(const Name: string);
    procedure MergeFrom(const Other: TParsedArguments);
    { hasattr }
    function Has(const Name: string): Boolean;
    { given on the command line }
    function IsSet(const Name: string): Boolean;
    function Names: TStringArray;
    function ValueCount(const Name: string): Integer;
    { the value as text ('true' and 'false' for a boolean), the first one
      of a list; DefaultValue for None, [] and an absent name }
    function GetRaw(const Name: string; const DefaultValue: string = ''): string;
    function GetString(const Name: string; const DefaultValue: string = ''): string;
    function GetInteger(const Name: string; const DefaultValue: Int64 = 0): Int64;
    function GetFloat(const Name: string; const DefaultValue: Double = 0.0): Double;
    function GetBoolean(const Name: string; const DefaultValue: Boolean = False): Boolean;
    { the texts of all values, of nested lists too }
    function GetList(const Name: string): TStringArray;
    { Namespace.__eq__ and __repr__ }
    function SameAs(Other: TParsedArguments): Boolean;
    function Repr: string;
    property Unknown: TStringArray read FUnknown write FUnknown;
  end;

  TArgumentGroup = class;
  TMutuallyExclusiveGroup = class;

  { _ActionsContainer }
  TActionsContainer = class
  private
    FRoot: TArgumentParser;
    FDescription, FPrefixChars, FConflictHandler: string;
    FArgumentDefault: TArgData;
    FArgumentDefaultSet: Boolean;
    FActionGroups: array of TArgumentGroup;
    procedure SetConflictHandler(const Value: string); virtual;
    procedure CheckConflict(A: TArgument);
    function DoAddArgument(const Names: array of string; const Dest: string;
      AClass: TArgumentClass): TArgument;
  protected
    procedure AddAction(A: TArgument); virtual;
    procedure RemoveAction(A: TArgument); virtual;
  public
    destructor Destroy; override;
    function AddArgument(const Names: array of string): TArgument; overload;
    function AddArgument(const Name: string): TArgument; overload;
    { with an action class of one's own }
    function AddArgument(const Names: array of string;
      AClass: TArgumentClass): TArgument; overload;
    { with dest= }
    function AddArgument(const Names: array of string;
      const Dest: string): TArgument; overload;
    function AddArgumentGroup(const ATitle: string; const ADescription: string = ''): TArgumentGroup;
    function AddMutuallyExclusiveGroup(ARequired: Boolean = False): TMutuallyExclusiveGroup;

    procedure SetDefault(const Name, Value: string);
    procedure SetDefaultData(const Name: string; const Value: TArgData);
    procedure SetDefaults(const Defaults: array of string);  { name,value pairs }
    procedure SetDefaultSuppress(const Name: string);
    procedure ClearDefault(const Name: string);
    function GetDefault(const Name: string): string;
    function GetDefaultData(const Name: string): TArgData;
    procedure SetArgumentDefault(const Value: string);
    procedure SetArgumentDefaultData(const Value: TArgData);
    procedure SetArgumentDefaultSuppress;

    property Description: string read FDescription write FDescription;
    property PrefixChars: string read FPrefixChars write FPrefixChars;
    { 'error' or 'resolve' }
    property ConflictHandler: string read FConflictHandler
      write SetConflictHandler;
  end;

  { _ArgumentGroup }
  TArgumentGroup = class(TActionsContainer)
  private
    FGroupID: Integer;
    FTitle: string;
    FGroupActions: TArgumentArray;
  protected
    procedure AddAction(A: TArgument); override;
    procedure RemoveAction(A: TArgument); override;
  public
    constructor Create(AContainer: TActionsContainer; const ATitle: string;
      const ADescription: string); reintroduce;
    property Title: string read FTitle write FTitle;
    property GroupID: Integer read FGroupID;
  end;

  { _MutuallyExclusiveGroup }
  TMutuallyExclusiveGroup = class(TArgumentGroup)
  private
    FRequired: Boolean;
    FExclusiveGroupID: Integer;
    FOwner: TActionsContainer;
  protected
    procedure AddAction(A: TArgument); override;
    procedure RemoveAction(A: TArgument); override;
  public
    property Required: Boolean read FRequired write FRequired;
    property ExclusiveGroupID: Integer read FExclusiveGroupID;
  end;

  TArgumentParserClass = class of TArgumentParser;

  { _SubParsersAction }
  TSubparsers = class(TArgument)
  private
    FParser: TArgumentParser;
    FProgPrefix: string;
    FParserClass: TArgumentParserClass;
    FMapNames: TStringArray;
    FMapParsers: array of TArgumentParser;
    FParsers: array of TArgumentParser;
    FChoiceActions: TArgumentArray;
  protected
    function SubActionCount: Integer; override;
    function SubAction(Index: Integer): TArgument; override;
  public
    constructor CreateFor(Parent: TArgumentParser; const ADest: string;
      ARequired: Boolean; const AHelpText, AMetavar: string);
    destructor Destroy; override;
    procedure Call(Parser: TArgumentParser; Namespace: TParsedArguments;
      const Values: TArgData; const OptionString: string); override;
    function AddParser(const Name: string; const AHelpText: string = '';
      const ADescription: string = ''): TArgumentParser;
    function AddParserAliases(const Name: string; const Aliases: array of string;
      const AHelpText: string = ''; const ADescription: string = ''): TArgumentParser;
    { the beginning of the sub-parsers' Prog }
    property ProgPrefix: string read FProgPrefix write FProgPrefix;
    property ParserClass: TArgumentParserClass read FParserClass
      write FParserClass;
  end;

  THelpFormatter = class;
  THelpItemKind = (hiText, hiUsage, hiAction, hiSection);

  THelpSection = class
  private
    FFormatter: THelpFormatter;
    FParent: THelpSection;
    FHeading: string;
    FItems: array of record
      Kind: THelpItemKind;
      Text, Prefix: string;
      HasPrefix: Boolean;
      Parser: TArgumentParser;
      Actions: TArgumentArray;
      Section: THelpSection;
    end;
    function FormatHelp: string;
  public
    destructor Destroy; override;
  end;

  { HelpFormatter; the virtual methods are the ones that a formatter of
    one's own usually changes }
  THelpFormatter = class
  private
    FProg: string;
    FIndentIncrement, FMaxHelpPosition, FWidth: Integer;
    FCurrentIndent, FActionMaxLength: Integer;
    FRootSection, FCurrentSection: THelpSection;
    procedure AddItem(Kind: THelpItemKind; const Text: string;
      const Actions: array of TArgument);
    function FormatUsageItem(const Usage: string;
      const Actions: TArgumentArray; Parser: TArgumentParser;
      const Prefix: string): string;
    function FormatActionsUsage(const Actions: TArgumentArray;
      Parser: TArgumentParser): string;
    function FormatText(const Text: string): string;
    function FormatAction(A: TArgument): string;
    function FormatActionInvocation(A: TArgument): string;
    function MetavarOf(A: TArgument; const DefaultMetavar: string;
      TupleSize: Integer): TStringArray;
    function FormatArgs(A: TArgument; const DefaultMetavar: string): string;
    function ExpandHelp(A: TArgument): string;
  protected
    function SplitLines(const Text: string; Width: Integer): TStringArray;
      virtual;
    function FillText(const Text: string; Width: Integer;
      const Indent: string): string; virtual;
    function GetHelpString(A: TArgument): string; virtual;
    function GetDefaultMetavarForOptional(A: TArgument): string; virtual;
    function GetDefaultMetavarForPositional(A: TArgument): string; virtual;
  public
    { Width 0 = the width of the terminal less 2 }
    constructor Create(const AProg: string; IndentIncrement: Integer = 2;
      MaxHelpPosition: Integer = 24; Width: Integer = 0);
      reintroduce; virtual;
    destructor Destroy; override;
    procedure StartSection(const Heading: string);
    procedure EndSection;
    procedure AddText(const Text: string);
    { usage of the arguments of Parser }
    procedure AddUsage(const Usage: string; const Actions: TArgumentArray;
      Parser: TArgumentParser); overload;
    procedure AddUsage(const Usage: string; const Actions: TArgumentArray;
      Parser: TArgumentParser; const Prefix: string); overload;
    procedure AddArgument(A: TArgument);
    procedure AddArguments(const Actions: TArgumentArray);
    function FormatHelp: string;
  end;

  THelpFormatterClass = class of THelpFormatter;

  { keeps the lines of the descriptions }
  TRawDescriptionHelpFormatter = class(THelpFormatter)
  protected
    function FillText(const Text: string; Width: Integer;
      const Indent: string): string; override;
  end;

  { keeps the lines of all help texts }
  TRawTextHelpFormatter = class(TRawDescriptionHelpFormatter)
  protected
    function SplitLines(const Text: string; Width: Integer): TStringArray;
      override;
  end;

  { adds the default values to the help }
  TArgumentDefaultsHelpFormatter = class(THelpFormatter)
  protected
    function GetHelpString(A: TArgument): string; override;
  end;

  { the name of the type is the default metavar }
  TMetavarTypeHelpFormatter = class(THelpFormatter)
  protected
    function GetDefaultMetavarForOptional(A: TArgument): string; override;
    function GetDefaultMetavarForPositional(A: TArgument): string; override;
  end;

  { one reading of an option on the command line }
  TOptionTuple = record
    Action: TArgument;
    OptionString: string;
    HasEquals: Boolean;       { sep = '=' }
    HasArg: Boolean;          { explicit_arg is not None }
    ExplicitArg: string;
  end;
  TOptionTupleArray = array of TOptionTuple;

  TArgumentParser = class(TActionsContainer)
  private
    FProg, FEpilog, FUsage, FFromFilePrefixChars: string;
    FAddHelp, FAllowAbbrev: Boolean;
    FFormatterClass: THelpFormatterClass;
    FHelpWidth, FMaxHelpPosition, FIndentIncrement: Integer;
    FActions: TArgumentArray;           { _actions }
    FOwned: TArgumentArray;
    FOptionStrings: TStringArray;       { _option_string_actions }
    FOptionActions: TArgumentArray;
    FDefaultNames: TStringArray;        { _defaults }
    FDefaultDatas: array of TArgData;
    FHasNegativeNumberOptionals: Boolean;
    FExclusiveGroups: array of TMutuallyExclusiveGroup;
    FPositionals, FOptionals, FSubparsersGroup: TArgumentGroup;
    FNextGroupID: Integer;

    procedure SetConflictHandler(const Value: string); override;
    function FindOptionString(const S: string): Integer;
    procedure IndexOption(const S: string; A: TArgument);
    procedure UnindexOption(const S: string);
    function FindDefault(const Name: string): Integer;
    function NewFormatter: THelpFormatter;
    function PositionalActions: TArgumentArray;
    procedure CheckDefinitions;
    function DoParse(const ArgList: TStringArray;
      Namespace: TParsedArguments; Intermixed: Boolean): TParsedArguments;
    function DoParseAll(const ArgList: TStringArray;
      Namespace: TParsedArguments; Intermixed: Boolean): TParsedArguments;
    function ParseKnown(ArgStrings: TStringArray;
      Namespace: TParsedArguments; Intermixed: Boolean): TStringArray;
    function ReadArgsFromFiles(const ArgStrings: TStringArray): TStringArray;
    function MatchArgument(A: TArgument; const Pattern: string): Integer;
    function MatchArgumentsPartial(const Actions: TArgumentArray;
      const Pattern: string): TIntArray;
    function ParseOptional(const S: string; out Tuples: TOptionTupleArray):
      Boolean;
    function GetOptionTuples(const S: string): TOptionTupleArray;
    function NargsPattern(A: TArgument): string;
    function GetValues(A: TArgument; const ArgStrings: TStringArray;
      out Suppressed: Boolean): TArgData;
    function GetValue(A: TArgument; const S: string): TArgData;
    procedure CheckValue(A: TArgument; const V: TArgData);
  protected
    procedure AddAction(A: TArgument); override;
    { convert_arg_line_to_args: the arguments in a line of an argument
      file }
    function ConvertArgLineToArgs(const Line: string): TStringArray; virtual;
  public
    constructor Create(const AProg: string = ''; const ADescription: string = '';
      const AEpilog: string = ''; const AUsage: string = '';
      const APrefixChars: string = '-'; AAddHelp: Boolean = True;
      AAllowAbbrev: Boolean = True); reintroduce; virtual;
    destructor Destroy; override;

    { parents=[Parent]; call it before anything else is added }
    procedure AddParent(Parent: TArgumentParser);
    function AddSubparsers(const Dest: string = ''; Required: Boolean = False;
      const HelpText: string = ''; const Metavar: string = ''): TSubparsers;
    { with title=, description= and prog=; '' = not given }
    function AddSubparsersGroup(const Title, ADescription: string;
      const Dest: string = ''; Required: Boolean = False;
      const HelpText: string = ''; const Metavar: string = '';
      const AProg: string = ''): TSubparsers;

    { The result is the caller's to free; with a Namespace it is that. }
    function ParseArgs(const ArgList: TStringArray;
      Namespace: TParsedArguments = nil): TParsedArguments;
    function ParseKnownArgs(const ArgList: TStringArray;
      Namespace: TParsedArguments = nil): TParsedArguments;
    function ParseIntermixedArgs(const ArgList: TStringArray;
      Namespace: TParsedArguments = nil): TParsedArguments;
    function ParseKnownIntermixedArgs(const ArgList: TStringArray;
      Namespace: TParsedArguments = nil): TParsedArguments;
    function ParseArgsNoArgs: TParsedArguments;
    function ParseArgsOrExit(const ArgList: TStringArray): TParsedArguments;
    { error(message): raises an EArgumentError of this parser }
    procedure Error(const Message: string);
    function FormatUsage: string;
    function FormatHelp: string;
    procedure PrintUsage;
    procedure PrintHelp;

    property Prog: string read FProg write FProg;
    property Epilog: string read FEpilog write FEpilog;
    property Usage: string read FUsage write FUsage;
    property AllowAbbrev: Boolean read FAllowAbbrev write FAllowAbbrev;
    property AddHelp: Boolean read FAddHelp;
    { the characters that begin the name of an argument file }
    property FromFilePrefixChars: string read FFromFilePrefixChars
      write FFromFilePrefixChars;
    property FormatterClass: THelpFormatterClass read FFormatterClass
      write FFormatterClass;
    { the parameters of the formatter: 0, 24 and 2 }
    property HelpWidth: Integer read FHelpWidth write FHelpWidth;
    property MaxHelpPosition: Integer read FMaxHelpPosition
      write FMaxHelpPosition;
    property IndentIncrement: Integer read FIndentIncrement
      write FIndentIncrement;
  end;

function ArgParse(const Prog: string = ''; const Description: string = ''): TArgumentParser;
function Strings(const Items: array of string): TStringArray;

implementation

uses
  TextWrap, StringX, Csv, Re, ReVM, Logging, PyErrors, PyIO
  {$IFDEF UNIX}, BaseUnix, TermIO{$ENDIF};

{ ---- small helpers ---- }

function CopyStrings(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

function Strings(const Items: array of string): TStringArray;
begin
  Result := CopyStrings(Items);
end;

function ArgParse(const Prog, Description: string): TArgumentParser;
begin
  Result := TArgumentParser.Create(Prog, Description);
end;

procedure Push(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure PushAll(var A: TStringArray; const B: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(B) do
    Push(A, B[I]);
end;

function IndexOfStr(const A: array of string; const S: string): Integer;
begin
  Result := High(A);
  while (Result >= 0) and (A[Result] <> S) do
    Dec(Result);
end;

function JoinStr(const A: array of string; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

{ A[First:Last] }
function Slice(const A: TStringArray; First, Last: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  if Last > Length(A) then
    Last := Length(A);
  if First >= Last then
    Exit;
  SetLength(Result, Last - First);
  for I := First to Last - 1 do
    Result[I - First] := A[I];
end;

procedure PushArg(var A: TArgumentArray; Arg: TArgument);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Arg;
end;

function IndexOfArg(const A: TArgumentArray; Arg: TArgument): Integer;
begin
  Result := High(A);
  while (Result >= 0) and (A[Result] <> Arg) do
    Dec(Result);
end;

procedure DropArg(var A: TArgumentArray; Arg: TArgument);
var
  I, At: Integer;
begin
  At := 0;
  while (At <= High(A)) and (A[At] <> Arg) do
    Inc(At);
  if At > High(A) then
    Exit;
  for I := At to High(A) - 1 do
    A[I] := A[I + 1];
  SetLength(A, Length(A) - 1);
end;

{ the code point of S at byte Index, as text; '' past the end }
function CharAt(const S: string; Index: Integer): string;
var
  N: Integer;
begin
  Result := '';
  if Index > Length(S) then
    Exit;
  N := 1;
  while (Index + N <= Length(S)) and (Ord(S[Index + N]) and $C0 = $80) do
    Inc(N);
  Result := Copy(S, Index, N);
end;

{ len(S) }
function TextLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

{ C in Chars, where C is one character }
function CharIn(const C, Chars: string): Boolean;
begin
  Result := (C <> '') and (Pos(C, Chars) > 0);
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

{ S.partition('=') }
function PartitionEquals(const S: string; out Head, Tail: string): Boolean;
var
  P: Integer;
begin
  P := Pos('=', S);
  Result := P > 0;
  if Result then
  begin
    Head := Copy(S, 1, P - 1);
    Tail := Copy(S, P + 1, MaxInt);
  end
  else
  begin
    Head := S;
    Tail := '';
  end;
end;

function Underscore(const S: string): string;
begin
  Result := StringReplace(S, '-', '_', [rfReplaceAll]);
end;

function Quote(const S: string): string;
begin
  Result := StringX.PythonReprStr(S);
end;

{ str.upper() for the letters whose capital is one character }
function UpperText(const S: string): string;
var
  I, Cp, Len: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if StringX.FmtUtf8Decode(S, I, Cp, Len) then
    begin
      Cp := ReVM.ReUniUpper(Cp);
      if Cp < $80 then
        Result := Result + Chr(Cp)
      else if Cp < $800 then
        Result := Result + Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
      else if Cp < $10000 then
        Result := Result + Chr($E0 or (Cp shr 12)) +
          Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F))
      else
        Result := Result + Chr($F0 or (Cp shr 18)) +
          Chr($80 or ((Cp shr 12) and $3F)) +
          Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
    end
    else
      Result := Result + Copy(S, I, Len);
    Inc(I, Len);
  end;
end;

{ str.strip() }
function StripText(const S: string): string;
begin
  Result := Re.ReSub('^\s+|\s+\Z', '', S);
end;

function StripNewlines(const S: string): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while (First <= Last) and (S[First] = #10) do
    Inc(First);
  while (Last >= First) and (S[Last] = #10) do
    Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

{ _whitespace_matcher.sub(' ', S).strip() }
function CollapseSpace(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if not (S[I] in [#9..#13, ' ']) then
      Result := Result + S[I]
    else if (I = 1) or not (S[I - 1] in [#9..#13, ' ']) then
      Result := Result + ' ';
  Result := StripText(Result);
end;

{ str.splitlines(KeepEnds) }
function SplitTextLines(const S: string; KeepEnds: Boolean): TStringArray;
var
  I, Start, Len: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    Len := 0;
    case S[I] of
      #13:
        if Copy(S, I + 1, 1) = #10 then
          Len := 2
        else
          Len := 1;
      #10..#12, #28..#30: Len := 1;
      #$C2:
        if Copy(S, I, 2) = #$C2#$85 then
          Len := 2;
      #$E2:
        if (Copy(S, I, 3) = #$E2#$80#$A8) or (Copy(S, I, 3) = #$E2#$80#$A9)
        then
          Len := 3;
    end;
    if Len = 0 then
    begin
      Inc(I);
      Continue;
    end;
    if KeepEnds then
      Push(Result, Copy(S, Start, I - Start + Len))
    else
      Push(Result, Copy(S, Start, I - Start));
    Inc(I, Len);
    Start := I;
  end;
  if Start <= Length(S) then
    Push(Result, Copy(S, Start, MaxInt));
end;

{ Format % Params }
function PercentFormat(const Format: string; const Params: TArgData): string;
begin
  Result := '';
  try
    Result := Logging.LogPercentFormat(Format, Params);
  except
    on E: Logging.ELoggingError do
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create(E.Message);
  end;
end;

{ Format % dict(prog=Prog) }
function FormatProg(const Format, Prog: string): string;
begin
  Result := PercentFormat(Format, Json.JsonObject(Strings(['prog']),
    [Json.JsonString(Prog)]));
end;

{ shutil.get_terminal_size().columns }
function TerminalColumns: Integer;
var
  V: Int64;
  {$IFDEF UNIX}
  WS: TWinSize;
  {$ENDIF}
begin
  if StringX.PythonInt(GetEnvironmentVariable('COLUMNS'), V) and (V > 0) and
    (V <= High(Integer)) then
    Exit(Integer(V));
  Result := 80;
  {$IFDEF UNIX}
  WS := Default(TWinSize);
  if (fpIOCtl(1, TIOCGWINSZ, @WS) = 0) and (WS.ws_col > 0) then
    Result := WS.ws_col;
  {$ENDIF}
end;

{ ---- values ---- }

function IsSuppress(const V: TArgData): Boolean;
begin
  Result := (V.Kind = jkString) and (V.StringValue = ARG_SUPPRESS);
end;

function StringList(const Items: TStringArray): TArgData;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Json.JsonString(Items[I]);
end;

procedure PushData(var List: TArgData; const V: TArgData);
begin
  SetLength(List.Items, Length(List.Items) + 1);
  List.Items[High(List.Items)] := V;
end;

{ the text that GetRaw gives }
function DataText(const V: TArgData): string;
begin
  case V.Kind of
    jkNull: Result := '';
    jkBool:
      if V.BoolValue then
        Result := 'true'
      else
        Result := 'false';
  else
    Result := StringX.PythonStrOf(V);
  end;
end;

procedure CollectTexts(const V: TArgData; var Texts: TStringArray);
var
  I: Integer;
begin
  if V.Kind = jkArray then
    for I := 0 to High(V.Items) do
      CollectTexts(V.Items[I], Texts)
  else
    Push(Texts, DataText(V));
end;

{ Python's == }
function SameData(const A, B: TArgData): Boolean;
var
  I, J: Integer;

  function AsNumber(const V: TArgData): Double;
  begin
    if V.Kind = jkBool then
      Result := Ord(V.BoolValue)
    else if V.IsInt then
      Result := V.IntValue
    else
      Result := V.NumberValue;
  end;

begin
  if (A.Kind in [jkBool, jkNumber]) and (B.Kind in [jkBool, jkNumber]) then
  begin
    if (A.Kind = jkNumber) and (B.Kind = jkNumber) and A.IsInt and B.IsInt then
      Result := A.IntValue = B.IntValue
    else
      Result := AsNumber(A) = AsNumber(B);
    Exit;
  end;
  if A.Kind <> B.Kind then
    Exit(False);
  Result := True;
  case A.Kind of
    jkString: Result := A.StringValue = B.StringValue;
    jkArray:
      begin
        if (Length(A.Items) <> Length(B.Items)) or
          (StringX.IsPyTuple(A) <> StringX.IsPyTuple(B)) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not SameData(A.Items[I], B.Items[I]) then
            Exit(False);
      end;
    jkObject:
      begin
        if Length(A.Keys) <> Length(B.Keys) then
          Exit(False);
        for I := 0 to High(A.Keys) do
        begin
          J := IndexOfStr(B.Keys, A.Keys[I]);
          if (J < 0) or not SameData(A.Values[I], B.Values[J]) then
            Exit(False);
        end;
      end;
  end;
end;

{ float(S); False for ValueError }
function ParseFloat(const S: string; out Value: Double): Boolean;
begin
  Value := 0;
  try
    Value := Csv.PyFloatFromStr(S);
    Result := True;
  except
    on Csv.ECsvError do
      Result := False;
  end;
end;

{ int(S); False for ValueError and past the range of Int64 }
function ParseInt(const S: string; out Value: Int64): Boolean;
begin
  try
    Result := StringX.PythonInt(S, Value);
  except
    on EPyOverflowError do
      Result := False;
  end;
end;

function ParseBool(const S: string; out Value: Boolean): Boolean;
var
  L: string;
begin
  L := LowerCase(S);
  Value := IndexOfStr(['1', 'true', 'yes', 'on', 'y', 't'], L) >= 0;
  Result := Value or
    (IndexOfStr(['0', 'false', 'no', 'off', 'n', 'f'], L) >= 0);
end;

{ ---- errors ---- }

{ _get_action_name }
function GetActionName(A: TArgument): string;
begin
  Result := '';
  if A = nil then
    Exit;
  if A.Optional and (Length(A.Names) > 0) then
    Result := JoinStr(A.Names, '/')
  else if Length(A.Metavars) > 0 then
  begin
    if (Length(A.Metavars) = 2) and (A.Nargs in [anZeroOrMore, anOneOrMore])
    then
      Result := A.Metavars[0] + '[, ' + A.Metavars[1] + ']'
    else
      Result := JoinStr(A.Metavars, ', ');
  end
  else if (A.Metavar <> '') and (A.Metavar <> ARG_SUPPRESS) then
    Result := A.Metavar
  else if (A.Dest <> '') and (A.Dest <> ARG_SUPPRESS) then
    Result := A.Dest
  else if Length(A.Choices) > 0 then
    Result := '{' + JoinStr(A.Choices, ',') + '}';
end;

constructor EArgumentError.CreateFor(Arg: TArgument; const AMessage: string);
begin
  ArgumentName := GetActionName(Arg);
  BareMessage := AMessage;
  if ArgumentName = '' then
    inherited Create(AMessage)
  else
    inherited Create('argument ' + ArgumentName + ': ' + AMessage);
end;

function EArgumentError.StderrText: string;
begin
  Result := UsageText + Prog + ': error: ' + Message + #10;
end;

{ ---- TArgument ---- }

constructor TArgument.Create(const Names: array of string; Optional: Boolean);
begin
  inherited Create;
  FNames := CopyStrings(Names);
  FGivenNames := FNames;
  FOptional := Optional;
  FNargs := anOne;
  FNargsCount := 1;
  FDefaultData := Json.JsonNull;
  FConstData := Json.JsonNull;
  FGroupID := -1;
  FExclusiveGroupID := -1;
end;

{ nargs as Python sees it, with 0 for the actions without a value }
function TArgument.NargsOf(out Count: Integer): TArgumentNargs;
begin
  Count := FNargsCount;
  if FAction in [aaStoreConst, aaStoreTrue, aaStoreFalse, aaAppendConst,
    aaCount, aaHelp, aaVersion, aaBooleanOptional] then
  begin
    Count := 0;
    Result := anCount;
  end
  else
    Result := FNargs;
end;

function TArgument.TakesNothing: Boolean;
var
  N: Integer;
begin
  Result := (NargsOf(N) = anCount) and (N = 0);
end;

{ the required= that _get_positional_kwargs gives }
procedure TArgument.RefreshRequired;
begin
  if not FOptional and (FAction <> aaParsers) then
    FRequired := (FNargs in [anOne, anOneOrMore, anCount, anParser]) and
      not ((FNargs = anCount) and (FNargsCount = 0));
end;

procedure TArgument.SetNargs(Value: TArgumentNargs);
begin
  FNargs := Value;
  RefreshRequired;
end;

procedure TArgument.SetNargsCount(Value: Integer);
begin
  FNargsCount := Value;
  RefreshRequired;
end;

{ BooleanOptionalAction has its --no- options beside the given ones }
procedure TArgument.SetAction(Value: TArgumentAction);
var
  I: Integer;
  Full: TStringArray;
  Root: TArgumentParser;
begin
  FAction := Value;
  if (Value = aaVersion) and (FHelp = '') then
    FHelp := 'show program''s version number and exit';
  if not FOptional then
    Exit;
  Full := nil;
  for I := 0 to High(FGivenNames) do
  begin
    Push(Full, FGivenNames[I]);
    if (Value = aaBooleanOptional) and StartsWith(FGivenNames[I], '--') then
      Push(Full, '--no-' + Copy(FGivenNames[I], 3, MaxInt));
  end;
  if (Length(Full) = Length(FNames)) or (FContainer = nil) then
    Exit;
  Root := FContainer.FRoot;
  for I := 0 to High(FNames) do
    Root.UnindexOption(FNames[I]);
  FNames := Full;
  FContainer.CheckConflict(Self);
  for I := 0 to High(FNames) do
    Root.IndexOption(FNames[I], Self);
end;

{ the default that add_argument takes from the container }
procedure TArgument.TakeContainerDefault;
var
  I: Integer;
begin
  if FContainer = nil then
    Exit;
  I := FContainer.FRoot.FindDefault(FDest);
  if I >= 0 then
    SetDefaultData(FContainer.FRoot.FDefaultDatas[I])
  else if FContainer.FArgumentDefaultSet then
    SetDefaultData(FContainer.FArgumentDefault);
end;

procedure TArgument.SetDest(const Value: string);
begin
  FDest := Value;
  if not FDefaultSet and not FDefaultSuppress then
    TakeContainerDefault;
end;

procedure TArgument.SetDefaultValue(const Value: string);
begin
  FDefaultValue := Value;
  FDefaultDataSet := False;
end;

procedure TArgument.SetDefaultValues(const Value: TStringArray);
begin
  FDefaultValues := Value;
  FDefaultDataSet := False;
end;

procedure TArgument.SetDefaultSet(Value: Boolean);
begin
  FDefaultSet := Value;
  if not Value then
    FDefaultDataSet := False;
end;

procedure TArgument.SetDefaultSuppress(Value: Boolean);
begin
  FDefaultSuppress := Value;
end;

procedure TArgument.SetDefaultData(const Value: TArgData);
begin
  FDefaultSuppress := IsSuppress(Value);
  FDefaultSet := not FDefaultSuppress;
  FDefaultDataSet := FDefaultSet;
  FDefaultData := Value;
  FDefaultValue := '';
  FDefaultValues := nil;
  if not FDefaultSet then
    Exit;
  if Value.Kind = jkArray then
    CollectTexts(Value, FDefaultValues)
  else
    FDefaultValue := DataText(Value);
end;

{ action.default }
function TArgument.GetDefaultData: TArgData;
var
  I: Integer;
  B: Boolean;
  V: Int64;
begin
  if FDefaultSuppress then
    Exit(Json.JsonString(ARG_SUPPRESS));
  if FDefaultSet and FDefaultDataSet then
    { a text given to all arguments counts as DefaultValue does }
    if FDefaultData.Kind <> jkString then
      Exit(FDefaultData);
  if FDefaultSet then
  begin
    if Length(FDefaultValues) > 0 then
    begin
      Result := Json.JsonArray([]);
      for I := 0 to High(FDefaultValues) do
        PushData(Result, ConvertText(FDefaultValues[I]));
      Exit;
    end;
    case FAction of
      aaStoreTrue, aaStoreFalse, aaBooleanOptional:
        if ParseBool(FDefaultValue, B) then
          Exit(Json.JsonBool(B));
      aaCount:
        if ParseInt(FDefaultValue, V) then
          Exit(Json.JsonInt(V));
      aaAppend, aaAppendConst, aaExtend:
        begin
          Result := Json.JsonArray([]);
          if FDefaultValue <> '' then
            PushData(Result, ConvertText(FDefaultValue));
          Exit;
        end;
    end;
    Exit(Json.JsonString(FDefaultValue));
  end;
  case FAction of
    aaStoreTrue: Result := Json.JsonBool(False);
    aaStoreFalse: Result := Json.JsonBool(True);
    aaHelp, aaVersion: Result := Json.JsonString(ARG_SUPPRESS);
  else
    Result := Json.JsonNull;
  end;
end;

function TArgument.GetConstValue: string;
begin
  Result := DataText(FConstData);
end;

procedure TArgument.SetConstValue(const Value: string);
begin
  FConstData := Json.JsonString(Value);
end;

procedure TArgument.SetConstData(const Value: TArgData);
begin
  FConstData := Value;
  FConstSet := Value.Kind <> jkNull;
end;

function TArgument.GetHelpSuppressed: Boolean;
begin
  Result := FHelp = ARG_SUPPRESS;
end;

procedure TArgument.SetHelpSuppressed(Value: Boolean);
begin
  if Value then
    FHelp := ARG_SUPPRESS
  else if GetHelpSuppressed then
    FHelp := '';
end;

function TArgument.SubActionCount: Integer;
begin
  Result := 0;
end;

function TArgument.SubAction(Index: Integer): TArgument;
begin
  Result := nil;
end;

{ the checks of the constructors of the actions and of add_argument }
procedure TArgument.CheckDefinition;
var
  N, Count, Want: Integer;
  Kind: TArgumentNargs;

  procedure Fail(const Msg: string);
  begin
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create(Msg);
  end;

begin
  Kind := NargsOf(Count);
  if FAction in [aaAppend, aaExtend] then
  begin
    if TakesNothing then
      Fail('nargs for append actions must be != 0; if arg strings are not ' +
        'supplying the value to append, the append const action may be ' +
        'more appropriate');
    if FConstSet and (Kind <> anOptional) then
      Fail('nargs must be ''?'' to supply const');
  end
  else if (FAction = aaStore) and (ClassType = TArgument) then
  begin
    if TakesNothing then
      Fail('nargs for store actions must be != 0; if you have nothing to ' +
        'store, actions such as store true or store const may be more ' +
        'appropriate');
    if FConstSet and (Kind <> anOptional) then
      Fail('nargs must be ''?'' to supply const');
  end;
  N := Length(FMetavars);
  if N > 0 then
  begin
    case Kind of
      anRemainder, anSuppress: Want := N;
      anZeroOrMore:
        if N = 2 then
          Want := 2
        else
          Want := 1;
      anOneOrMore: Want := 2;
      anCount: Want := Count;
    else
      Want := 1;
    end;
    if N <> Want then
      Fail('length of metavar tuple does not match nargs');
  end;
  if (FExclusiveGroupID >= 0) and FRequired then
    Fail('mutually exclusive arguments must be optional');
end;

function TArgument.FormatUsage: string;
begin
  if FAction = aaBooleanOptional then
    Result := JoinStr(FNames, ' | ')
  else
    Result := FNames[0];
end;

function TArgument.ConvertText(const Text: string): TArgData;
var
  I: Int64;
  D: Double;
begin
  if Assigned(FTypeFunc) then
    Exit(FTypeFunc(Text));
  Result := Json.JsonString(Text);
  case FArgType of
    atInteger:
      begin
        if not ParseInt(Text, I) then
          { DOWNPORT: raise -> error code }
          raise EConvertError.Create('invalid literal for int() with base ' +
            '10: ' + Quote(Text));
        Result := Json.JsonInt(I);
      end;
    atDouble:
      begin
        if not ParseFloat(Text, D) then
          { DOWNPORT: raise -> error code }
          raise EConvertError.Create('could not convert string to float: ' +
            Quote(Text));
        Result := Json.JsonNumber(D);
      end;
    atBoolean: Result := Json.JsonBool(Text <> '');
  end;
end;

{ type.__name__; '' for None }
function TypeNameOf(A: TArgument): string;
begin
  Result := A.TypeName;
  if Result = '' then
    case A.ArgType of
      atInteger: Result := 'int';
      atDouble: Result := 'float';
      atBoolean: Result := 'bool';
    end;
end;

procedure TArgument.Call(Parser: TArgumentParser; Namespace: TParsedArguments;
  const Values: TArgData; const OptionString: string);
var
  Items: TArgData;
  I: Integer;
  C, Version: string;
  F: THelpFormatter;

  { _copy_items(getattr(namespace, self.dest, None)) }
  procedure CopyItems;
  begin
    Items := Namespace.GetData(FDest);
    if Items.Kind = jkNull then
      Items := Json.JsonArray([])
    else if (Items.Kind <> jkArray) or StringX.IsPyTuple(Items) then
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create('the default of ' + FDest +
        ' is not a list to append to');
    { the items of a dynamic array are shared until it is resized }
  end;

begin
  case FAction of
    aaStore: Namespace.SetData(FDest, Values);
    aaStoreConst:
      if FConstSet then
        Namespace.SetData(FDest, FConstData)
      else
        Namespace.SetData(FDest, Json.JsonNull);
    aaStoreTrue: Namespace.SetData(FDest, Json.JsonBool(True));
    aaStoreFalse: Namespace.SetData(FDest, Json.JsonBool(False));
    aaAppend:
      begin
        CopyItems;
        PushData(Items, Values);
        Namespace.SetData(FDest, Items);
      end;
    aaAppendConst:
      begin
        CopyItems;
        if FConstSet then
          PushData(Items, FConstData)
        else
          PushData(Items, Json.JsonNull);
        Namespace.SetData(FDest, Items);
      end;
    aaExtend:
      begin
        CopyItems;
        case Values.Kind of
          jkArray:
            for I := 0 to High(Values.Items) do
              PushData(Items, Values.Items[I]);
          jkString:
            begin
              { a str is a sequence of its characters }
              I := 1;
              while I <= Length(Values.StringValue) do
              begin
                C := CharAt(Values.StringValue, I);
                PushData(Items, Json.JsonString(C));
                Inc(I, Length(C));
              end;
            end;
        else
          { DOWNPORT: raise -> error code }
          raise EArgParseError.Create('the value of ' + FDest +
            ' is not a list to extend with');
        end;
        Namespace.SetData(FDest, Items);
      end;
    aaCount:
      begin
        Items := Namespace.GetData(FDest);
        case Items.Kind of
          jkNull: Items := Json.JsonInt(0);
          jkBool: Items := Json.JsonInt(Ord(Items.BoolValue));
          jkNumber:
        else
          { DOWNPORT: raise -> error code }
          raise EArgParseError.Create('the default of ' + FDest +
            ' is not a number to count from');
        end;
        if Items.IsInt then
          Items := Json.JsonInt(Items.IntValue + 1)
        else
          Items := Json.JsonNumber(Items.NumberValue + 1);
        Namespace.SetData(FDest, Items);
      end;
    aaHelp:
      { DOWNPORT: raise -> error code }
      raise EArgParseHelp.Create(Parser.FormatHelp);
    aaVersion:
      begin
        F := Parser.NewFormatter;
        try
          F.AddText(FVersion);
          Version := F.FormatHelp;
        finally
          F.Free;
        end;
        if (Version <> '') and (Version[Length(Version)] = #10) then
          SetLength(Version, Length(Version) - 1);
        { DOWNPORT: raise -> error code }
        raise EArgParseVersion.Create(Version);
      end;
    aaBooleanOptional:
      Namespace.SetData(FDest,
        Json.JsonBool(not StartsWith(OptionString, '--no-')));
  end;
end;

{ ---- TParsedArguments ---- }

procedure TParsedArguments.Clear;
begin
  FItems := nil;
  FUnknown := nil;
  FUnrecognized := nil;
end;

function TParsedArguments.FindIndex(const Name: string): Integer;
begin
  Result := High(FItems);
  while (Result >= 0) and (FItems[Result].Name <> Name) do
    Dec(Result);
end;

procedure TParsedArguments.SetData(const Name: string; const Data: TArgData);
var
  I: Integer;
begin
  I := FindIndex(Name);
  if I < 0 then
  begin
    SetLength(FItems, Length(FItems) + 1);
    I := High(FItems);
    FItems[I].Name := Name;
    FItems[I].IsSet := False;
  end;
  FItems[I].Data := Data;
end;

procedure TParsedArguments.MarkSet(const Name: string);
var
  I: Integer;
begin
  I := FindIndex(Name);
  if I >= 0 then
    FItems[I].IsSet := True;
end;

function TParsedArguments.GetData(const Name: string): TArgData;
var
  I: Integer;
begin
  I := FindIndex(Name);
  if I < 0 then
    Result := Json.JsonNull
  else
    Result := FItems[I].Data;
end;

procedure TParsedArguments.Delete(const Name: string);
var
  I: Integer;
begin
  I := FindIndex(Name);
  if I < 0 then
    Exit;
  for I := I to High(FItems) - 1 do
    FItems[I] := FItems[I + 1];
  SetLength(FItems, Length(FItems) - 1);
end;

procedure TParsedArguments.Put(const Name: string; const Values: array of string;
  Present, IsSet: Boolean);
begin
  if not Present then
  begin
    Delete(Name);
    Exit;
  end;
  if Length(Values) = 1 then
    SetData(Name, Json.JsonString(Values[0]))
  else
    SetData(Name, StringList(CopyStrings(Values)));
  FItems[FindIndex(Name)].IsSet := IsSet;
end;

procedure TParsedArguments.MergeFrom(const Other: TParsedArguments);
var
  I: Integer;
begin
  if Other = nil then
    Exit;
  for I := 0 to High(Other.FItems) do
  begin
    SetData(Other.FItems[I].Name, Other.FItems[I].Data);
    FItems[FindIndex(Other.FItems[I].Name)].IsSet := Other.FItems[I].IsSet;
  end;
end;

function TParsedArguments.Has(const Name: string): Boolean;
begin
  Result := FindIndex(Name) >= 0;
end;

function TParsedArguments.IsSet(const Name: string): Boolean;
var
  I: Integer;
begin
  I := FindIndex(Name);
  Result := (I >= 0) and FItems[I].IsSet;
end;

function TParsedArguments.Names: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FItems) do
    Push(Result, FItems[I].Name);
end;

function TParsedArguments.GetList(const Name: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  I := FindIndex(Name);
  if (I >= 0) and (FItems[I].Data.Kind <> jkNull) then
    CollectTexts(FItems[I].Data, Result);
end;

function TParsedArguments.ValueCount(const Name: string): Integer;
begin
  Result := Length(GetList(Name));
end;

function TParsedArguments.GetRaw(const Name, DefaultValue: string): string;
var
  L: TStringArray;
begin
  L := GetList(Name);
  if Length(L) = 0 then
    Result := DefaultValue
  else
    Result := L[0];
end;

function TParsedArguments.GetString(const Name, DefaultValue: string): string;
begin
  Result := GetRaw(Name, DefaultValue);
end;

function TParsedArguments.GetInteger(const Name: string; const DefaultValue: Int64): Int64;
var
  Raw: string;
begin
  Raw := GetRaw(Name, '');
  if Raw = '' then
    Result := DefaultValue
  else if not ParseInt(Raw, Result) then
    { DOWNPORT: raise -> error code }
    raise EArgumentTypeError.Create('invalid int value: ' + Quote(Raw));
end;

function TParsedArguments.GetFloat(const Name: string; const DefaultValue: Double): Double;
var
  Raw: string;
begin
  Raw := GetRaw(Name, '');
  if Raw = '' then
    Result := DefaultValue
  else if not ParseFloat(Raw, Result) then
    { DOWNPORT: raise -> error code }
    raise EArgumentTypeError.Create('invalid float value: ' + Quote(Raw));
end;

function TParsedArguments.GetBoolean(const Name: string; const DefaultValue: Boolean): Boolean;
var
  Raw: string;
begin
  Raw := GetRaw(Name, '');
  if Raw = '' then
    Result := DefaultValue
  else if not ParseBool(Raw, Result) then
    { DOWNPORT: raise -> error code }
    raise EArgumentTypeError.Create('invalid bool value: ' + Quote(Raw));
end;

function TParsedArguments.SameAs(Other: TParsedArguments): Boolean;
var
  I, J: Integer;
begin
  Result := (Other <> nil) and (Length(FItems) = Length(Other.FItems));
  if Result then
    for I := 0 to High(FItems) do
    begin
      J := Other.FindIndex(FItems[I].Name);
      if (J < 0) or not SameData(FItems[I].Data, Other.FItems[J].Data) then
        Exit(False);
    end;
end;

function TParsedArguments.Repr: string;
var
  I, J: Integer;
  Name: string;
  Plain: Boolean;
  Parts, StarNames: TStringArray;
  Star: TArgData;
begin
  Parts := nil;
  StarNames := nil;
  Star := Json.JsonObject(nil, []);
  for I := 0 to High(FItems) do
  begin
    Name := FItems[I].Name;
    { str.isidentifier() }
    Plain := (Name <> '') and not (Name[1] in ['0'..'9']);
    for J := 1 to Length(Name) do
      if not (Name[J] in ['A'..'Z', 'a'..'z', '0'..'9', '_', #128..#255]) then
        Plain := False;
    if Plain then
      Push(Parts, Name + '=' + StringX.PythonReprOf(FItems[I].Data))
    else
    begin
      Push(StarNames, Name);
      SetLength(Star.Values, Length(Star.Values) + 1);
      Star.Values[High(Star.Values)] := FItems[I].Data;
    end;
  end;
  if Length(StarNames) > 0 then
  begin
    Star.Keys := StarNames;
    Push(Parts, '**' + StringX.PythonReprOf(Star));
  end;
  Result := 'Namespace(' + JoinStr(Parts, ', ') + ')';
end;

{ ---- TActionsContainer ---- }

destructor TActionsContainer.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FActionGroups) do
    FActionGroups[I].Free;
  inherited Destroy;
end;

procedure TActionsContainer.SetConflictHandler(const Value: string);
begin
  if (Value <> 'error') and (Value <> 'resolve') then
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create('invalid conflict_resolution value: ' +
      Quote(Value));
  FConflictHandler := Value;
end;

procedure TActionsContainer.CheckConflict(A: TArgument);
var
  I, K: Integer;
  Names, Kept: TStringArray;
  Others: TArgumentArray;
  Other: TArgument;
  N: Integer;
begin
  Names := nil;
  Others := nil;
  for I := 0 to High(A.FNames) do
    if A.FOptional then
    begin
      K := FRoot.FindOptionString(A.FNames[I]);
      if K >= 0 then
      begin
        Push(Names, A.FNames[I]);
        PushArg(Others, FRoot.FOptionActions[K]);
      end;
    end;
  if Length(Names) = 0 then
    Exit;
  if FConflictHandler = 'error' then
  begin
    { DOWNPORT: raise -> error code }
    if Length(Names) = 1 then
      raise EArgumentError.CreateFor(A, 'conflicting option string: ' +
        Names[0])
    else
      raise EArgumentError.CreateFor(A, 'conflicting option strings: ' +
        JoinStr(Names, ', '));
  end;
  { _handle_conflict_resolve }
  for I := 0 to High(Names) do
  begin
    Other := Others[I];
    Kept := nil;
    N := IndexOfStr(Other.FNames, Names[I]);
    for K := 0 to High(Other.FNames) do
      if K <> N then
        Push(Kept, Other.FNames[K]);
    Other.FNames := Kept;
    FRoot.UnindexOption(Names[I]);
    if Length(Kept) = 0 then
      Other.FContainer.RemoveAction(Other);
  end;
end;

procedure TActionsContainer.AddAction(A: TArgument);
var
  I: Integer;
  M: Re.TReMatch;
begin
  CheckConflict(A);
  PushArg(FRoot.FActions, A);
  A.FContainer := Self;
  if not A.FOptional then
    Exit;
  for I := 0 to High(A.FNames) do
  begin
    FRoot.IndexOption(A.FNames[I], A);
    M := Re.ReMatch('^-\d+$|^-\d*\.\d+$', A.FNames[I]);
    if M <> nil then
      FRoot.FHasNegativeNumberOptionals := True;
    M.Free;
  end;
end;

procedure TActionsContainer.RemoveAction(A: TArgument);
begin
  DropArg(FRoot.FActions, A);
end;

function TActionsContainer.DoAddArgument(const Names: array of string;
  const Dest: string; AClass: TArgumentClass): TArgument;
var
  I, P: Integer;
  Optional: Boolean;
  First, DestName, LongName, C: string;
begin
  if (Length(Names) = 0) or ((Length(Names) = 1) and (Names[0] = '')) then
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create('add_argument requires a name');
  First := CharAt(Names[0], 1);
  Optional := (Length(Names) > 1) or CharIn(First, FPrefixChars);
  DestName := Dest;
  if not Optional then
  begin
    if Dest <> '' then
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create(
        'dest supplied twice for positional argument');
    DestName := Names[0];
  end
  else
  begin
    LongName := '';
    for I := 0 to High(Names) do
    begin
      C := CharAt(Names[I], 1);
      if not CharIn(C, FPrefixChars) then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('invalid option string ' +
          Quote(Names[I]) + ': must start with a character ' +
          Quote(FPrefixChars));
      if (LongName = '') and CharIn(CharAt(Names[I], Length(C) + 1),
        FPrefixChars) then
        LongName := Names[I];
    end;
    if DestName = '' then
    begin
      if LongName = '' then
        LongName := Names[0];
      { lstrip(prefix_chars) }
      P := 1;
      while CharIn(CharAt(LongName, P), FPrefixChars) do
        Inc(P, Length(CharAt(LongName, P)));
      DestName := Copy(LongName, P, MaxInt);
      if DestName = '' then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('dest= is required for options like ' +
          Quote(Names[High(Names)]));
      DestName := Underscore(DestName);
    end;
  end;
  Result := AClass.Create(Names, Optional);
  try
    Result.FDest := DestName;
    Result.RefreshRequired;
    Result.FContainer := Self;
    Result.TakeContainerDefault;
    AddAction(Result);
  except
    Result.Free;
    raise;
  end;
  PushArg(FRoot.FOwned, Result);
end;

function TActionsContainer.AddArgument(const Names: array of string): TArgument;
begin
  Result := DoAddArgument(Names, '', TArgument);
end;

function TActionsContainer.AddArgument(const Name: string): TArgument;
begin
  Result := DoAddArgument([Name], '', TArgument);
end;

function TActionsContainer.AddArgument(const Names: array of string;
  AClass: TArgumentClass): TArgument;
begin
  Result := DoAddArgument(Names, '', AClass);
end;

function TActionsContainer.AddArgument(const Names: array of string;
  const Dest: string): TArgument;
begin
  Result := DoAddArgument(Names, Dest, TArgument);
end;

function TActionsContainer.AddArgumentGroup(const ATitle, ADescription: string): TArgumentGroup;
begin
  Result := TArgumentGroup.Create(Self, ATitle, ADescription);
  SetLength(FActionGroups, Length(FActionGroups) + 1);
  FActionGroups[High(FActionGroups)] := Result;
end;

function TActionsContainer.AddMutuallyExclusiveGroup(ARequired: Boolean): TMutuallyExclusiveGroup;
begin
  Result := TMutuallyExclusiveGroup.Create(Self, '', '');
  Result.FOwner := Self;
  Result.FRequired := ARequired;
  Result.FExclusiveGroupID := Length(FRoot.FExclusiveGroups);
  SetLength(FRoot.FExclusiveGroups, Length(FRoot.FExclusiveGroups) + 1);
  FRoot.FExclusiveGroups[High(FRoot.FExclusiveGroups)] := Result;
end;

procedure TActionsContainer.SetDefaultData(const Name: string;
  const Value: TArgData);
var
  I: Integer;
  Norm: string;
begin
  Norm := Underscore(Name);
  I := FRoot.FindDefault(Norm);
  if I < 0 then
  begin
    I := Length(FRoot.FDefaultNames);
    Push(FRoot.FDefaultNames, Norm);
    SetLength(FRoot.FDefaultDatas, I + 1);
  end;
  FRoot.FDefaultDatas[I] := Value;
  for I := 0 to High(FRoot.FActions) do
    if FRoot.FActions[I].FDest = Norm then
      FRoot.FActions[I].SetDefaultData(Value);
end;

procedure TActionsContainer.SetDefault(const Name, Value: string);
begin
  SetDefaultData(Name, Json.JsonString(Value));
end;

procedure TActionsContainer.SetDefaults(const Defaults: array of string);
var
  I: Integer;
begin
  I := 0;
  while I + 1 <= High(Defaults) do
  begin
    SetDefault(Defaults[I], Defaults[I + 1]);
    Inc(I, 2);
  end;
end;

procedure TActionsContainer.SetDefaultSuppress(const Name: string);
begin
  SetDefault(Name, ARG_SUPPRESS);
end;

procedure TActionsContainer.ClearDefault(const Name: string);
var
  I: Integer;
  Norm: string;
begin
  Norm := Underscore(Name);
  for I := 0 to High(FRoot.FActions) do
    if FRoot.FActions[I].FDest = Norm then
    begin
      FRoot.FActions[I].SetDefaultData(Json.JsonNull);
      FRoot.FActions[I].FDefaultSet := False;
    end;
  I := FRoot.FindDefault(Norm);
  if I < 0 then
    Exit;
  for I := I to High(FRoot.FDefaultNames) - 1 do
  begin
    FRoot.FDefaultNames[I] := FRoot.FDefaultNames[I + 1];
    FRoot.FDefaultDatas[I] := FRoot.FDefaultDatas[I + 1];
  end;
  SetLength(FRoot.FDefaultNames, Length(FRoot.FDefaultNames) - 1);
  SetLength(FRoot.FDefaultDatas, Length(FRoot.FDefaultDatas) - 1);
end;

function TActionsContainer.GetDefaultData(const Name: string): TArgData;
var
  I: Integer;
  Norm: string;
begin
  Norm := Underscore(Name);
  for I := 0 to High(FRoot.FActions) do
    if FRoot.FActions[I].FDest = Norm then
    begin
      Result := FRoot.FActions[I].GetDefaultData;
      if Result.Kind <> jkNull then
        Exit;
    end;
  I := FRoot.FindDefault(Norm);
  if I >= 0 then
    Result := FRoot.FDefaultDatas[I]
  else
    Result := Json.JsonNull;
end;

function TActionsContainer.GetDefault(const Name: string): string;
begin
  Result := DataText(GetDefaultData(Name));
end;

procedure TActionsContainer.SetArgumentDefaultData(const Value: TArgData);
begin
  FArgumentDefault := Value;
  FArgumentDefaultSet := Value.Kind <> jkNull;
end;

procedure TActionsContainer.SetArgumentDefault(const Value: string);
begin
  SetArgumentDefaultData(Json.JsonString(Value));
end;

procedure TActionsContainer.SetArgumentDefaultSuppress;
begin
  SetArgumentDefault(ARG_SUPPRESS);
end;

{ ---- groups ---- }

constructor TArgumentGroup.Create(AContainer: TActionsContainer;
  const ATitle: string; const ADescription: string);
begin
  inherited Create;
  FRoot := AContainer.FRoot;
  FTitle := ATitle;
  FDescription := ADescription;
  FPrefixChars := AContainer.FPrefixChars;
  FConflictHandler := AContainer.FConflictHandler;
  FArgumentDefault := AContainer.FArgumentDefault;
  FArgumentDefaultSet := AContainer.FArgumentDefaultSet;
  FGroupID := FRoot.FNextGroupID;
  Inc(FRoot.FNextGroupID);
end;

procedure TArgumentGroup.AddAction(A: TArgument);
begin
  inherited AddAction(A);
  A.FGroupID := FGroupID;
  PushArg(FGroupActions, A);
end;

procedure TArgumentGroup.RemoveAction(A: TArgument);
begin
  inherited RemoveAction(A);
  DropArg(FGroupActions, A);
end;

procedure TMutuallyExclusiveGroup.AddAction(A: TArgument);
begin
  FOwner.AddAction(A);
  A.FExclusiveGroupID := FExclusiveGroupID;
  PushArg(FGroupActions, A);
end;

procedure TMutuallyExclusiveGroup.RemoveAction(A: TArgument);
begin
  FOwner.RemoveAction(A);
  DropArg(FGroupActions, A);
end;

{ ---- TSubparsers ---- }

constructor TSubparsers.CreateFor(Parent: TArgumentParser; const ADest: string;
  ARequired: Boolean; const AHelpText, AMetavar: string);
begin
  Create([], False);
  FParser := Parent;
  FParserClass := TArgumentParserClass(Parent.ClassType);
  FAction := aaParsers;
  FNargs := anParser;
  FDest := ADest;
  if FDest = '' then
    FDest := ARG_SUPPRESS;
  FRequired := ARequired;
  FHelp := AHelpText;
  FMetavar := AMetavar;
end;

destructor TSubparsers.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FParsers) do
    FParsers[I].Free;
  for I := 0 to High(FChoiceActions) do
    FChoiceActions[I].Free;
  inherited Destroy;
end;

function TSubparsers.SubActionCount: Integer;
begin
  Result := Length(FChoiceActions);
end;

function TSubparsers.SubAction(Index: Integer): TArgument;
begin
  Result := FChoiceActions[Index];
end;

function TSubparsers.AddParser(const Name, AHelpText, ADescription: string): TArgumentParser;
begin
  Result := AddParserAliases(Name, [], AHelpText, ADescription);
end;

function TSubparsers.AddParserAliases(const Name: string;
  const Aliases: array of string; const AHelpText, ADescription: string): TArgumentParser;
var
  I: Integer;
  Choice: TArgument;

  procedure Map(const S: string; P: TArgumentParser);
  begin
    Push(FMapNames, S);
    SetLength(FMapParsers, Length(FMapParsers) + 1);
    FMapParsers[High(FMapParsers)] := P;
  end;

begin
  { DOWNPORT: raise -> error code }
  if IndexOfStr(FMapNames, Name) >= 0 then
    raise EArgumentError.CreateFor(Self, 'conflicting subparser: ' + Name);
  for I := 0 to High(Aliases) do
    if IndexOfStr(FMapNames, Aliases[I]) >= 0 then
      raise EArgumentError.CreateFor(Self, 'conflicting subparser alias: ' +
        Aliases[I]);
  if AHelpText <> '' then
  begin
    Choice := TArgument.Create([Name], False);
    PushArg(FChoiceActions, Choice);
    Choice.FDest := Name;
    Choice.FHelp := AHelpText;
    Choice.FMetavar := Name;
    if Length(Aliases) > 0 then
      Choice.FMetavar := Name + ' (' + JoinStr(Aliases, ', ') + ')';
  end;
  Result := FParserClass.Create(FProgPrefix + ' ' + Name, ADescription,
    '', '', FParser.FPrefixChars, True, FParser.FAllowAbbrev);
  SetLength(FParsers, Length(FParsers) + 1);
  FParsers[High(FParsers)] := Result;
  Map(Name, Result);
  for I := 0 to High(Aliases) do
    { a repeated alias is one key of the dict }
    if IndexOfStr(FMapNames, Aliases[I]) < 0 then
      Map(Aliases[I], Result);
  FChoices := FMapNames;
end;

procedure TSubparsers.Call(Parser: TArgumentParser;
  Namespace: TParsedArguments; const Values: TArgData;
  const OptionString: string);
var
  I: Integer;
  Name: string;
  Rest: TStringArray;
  Sub: TParsedArguments;
begin
  Name := Values.Items[0].StringValue;
  Rest := nil;
  for I := 1 to High(Values.Items) do
    Push(Rest, Values.Items[I].StringValue);
  if FDest <> ARG_SUPPRESS then
    Namespace.SetData(FDest, Json.JsonString(Name));
  I := IndexOfStr(FMapNames, Name);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EArgumentError.CreateFor(Self, 'unknown parser ' + Quote(Name) +
      ' (choices: ' + JoinStr(FMapNames, ', ') + ')');
  Sub := FMapParsers[I].ParseKnownArgs(Rest);
  try
    Namespace.MergeFrom(Sub);
    PushAll(Namespace.FUnrecognized, Sub.Unknown);
  finally
    Sub.Free;
  end;
end;

{ ---- help formatting ---- }

destructor THelpSection.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    FItems[I].Section.Free;
  inherited Destroy;
end;

function THelpSection.FormatHelp: string;
var
  I: Integer;
  Body: string;
begin
  if FParent <> nil then
    Inc(FFormatter.FCurrentIndent, FFormatter.FIndentIncrement);
  Body := '';
  for I := 0 to High(FItems) do
    with FItems[I] do
      case Kind of
        hiText: Body := Body + FFormatter.FormatText(Text);
        hiUsage:
          if HasPrefix then
            Body := Body + FFormatter.FormatUsageItem(Text, Actions, Parser,
              Prefix)
          else
            Body := Body + FFormatter.FormatUsageItem(Text, Actions, Parser,
              'usage: ');
        hiAction: Body := Body + FFormatter.FormatAction(Actions[0]);
        hiSection: Body := Body + Section.FormatHelp;
      end;
  if FParent <> nil then
    Dec(FFormatter.FCurrentIndent, FFormatter.FIndentIncrement);
  if Body = '' then
    Exit('');
  Result := #10;
  if (FHeading <> '') and (FHeading <> ARG_SUPPRESS) then
    Result := Result + StringOfChar(' ', FFormatter.FCurrentIndent) +
      FHeading + ':'#10;
  Result := Result + Body + #10;
end;

constructor THelpFormatter.Create(const AProg: string;
  IndentIncrement, MaxHelpPosition, Width: Integer);
var
  Room: Integer;
begin
  inherited Create;
  if Width = 0 then
    Width := TerminalColumns - 2;
  FProg := AProg;
  FIndentIncrement := IndentIncrement;
  Room := Width - 20;
  if Room < IndentIncrement * 2 then
    Room := IndentIncrement * 2;
  FMaxHelpPosition := MaxHelpPosition;
  if FMaxHelpPosition > Room then
    FMaxHelpPosition := Room;
  FWidth := Width;
  FRootSection := THelpSection.Create;
  FRootSection.FFormatter := Self;
  FCurrentSection := FRootSection;
end;

destructor THelpFormatter.Destroy;
begin
  FRootSection.Free;
  inherited Destroy;
end;

procedure THelpFormatter.AddItem(Kind: THelpItemKind; const Text: string;
  const Actions: array of TArgument);
var
  I, N: Integer;
begin
  N := Length(FCurrentSection.FItems);
  SetLength(FCurrentSection.FItems, N + 1);
  FCurrentSection.FItems[N].Kind := Kind;
  FCurrentSection.FItems[N].Text := Text;
  for I := 0 to High(Actions) do
    PushArg(FCurrentSection.FItems[N].Actions, Actions[I]);
end;

procedure THelpFormatter.StartSection(const Heading: string);
var
  S: THelpSection;
begin
  Inc(FCurrentIndent, FIndentIncrement);
  S := THelpSection.Create;
  S.FFormatter := Self;
  S.FParent := FCurrentSection;
  S.FHeading := Heading;
  AddItem(hiSection, '', []);
  FCurrentSection.FItems[High(FCurrentSection.FItems)].Section := S;
  FCurrentSection := S;
end;

procedure THelpFormatter.EndSection;
begin
  FCurrentSection := FCurrentSection.FParent;
  Dec(FCurrentIndent, FIndentIncrement);
end;

procedure THelpFormatter.AddText(const Text: string);
begin
  if (Text <> '') and (Text <> ARG_SUPPRESS) then
    AddItem(hiText, Text, []);
end;

procedure THelpFormatter.AddUsage(const Usage: string;
  const Actions: TArgumentArray; Parser: TArgumentParser);
begin
  if Usage = ARG_SUPPRESS then
    Exit;
  AddItem(hiUsage, Usage, Actions);
  FCurrentSection.FItems[High(FCurrentSection.FItems)].Parser := Parser;
end;

procedure THelpFormatter.AddUsage(const Usage: string;
  const Actions: TArgumentArray; Parser: TArgumentParser;
  const Prefix: string);
begin
  if Usage = ARG_SUPPRESS then
    Exit;
  AddUsage(Usage, Actions, Parser);
  FCurrentSection.FItems[High(FCurrentSection.FItems)].HasPrefix := True;
  FCurrentSection.FItems[High(FCurrentSection.FItems)].Prefix := Prefix;
end;

procedure THelpFormatter.AddArgument(A: TArgument);

  procedure Measure(X: TArgument);
  var
    N: Integer;
  begin
    N := TextLen(FormatActionInvocation(X)) + FCurrentIndent;
    if N > FActionMaxLength then
      FActionMaxLength := N;
  end;

var
  I: Integer;
begin
  if A.HelpSuppressed then
    Exit;
  Measure(A);
  Inc(FCurrentIndent, FIndentIncrement);
  for I := 0 to A.SubActionCount - 1 do
    Measure(A.SubAction(I));
  Dec(FCurrentIndent, FIndentIncrement);
  AddItem(hiAction, '', [A]);
end;

procedure THelpFormatter.AddArguments(const Actions: TArgumentArray);
var
  I: Integer;
begin
  for I := 0 to High(Actions) do
    AddArgument(Actions[I]);
end;

function THelpFormatter.FormatHelp: string;
begin
  Result := FRootSection.FormatHelp;
  if Result = '' then
    Exit;
  while Pos(#10#10#10, Result) > 0 do
    Result := StringReplace(Result, #10#10#10, #10#10, [rfReplaceAll]);
  Result := StripNewlines(Result) + #10;
end;

function THelpFormatter.FormatUsageItem(const Usage: string;
  const Actions: TArgumentArray; Parser: TArgumentParser;
  const Prefix: string): string;
const
  PartPattern = '\(.*?\)+(?=\s|$)|\[.*?\]+(?=\s|$)|\S+';
var
  I, TextWidth: Integer;
  Optionals, Positionals, Both: TArgumentArray;
  Text, Indent: string;
  Lines, OptParts, PosParts, Parts: TStringArray;

  { appends the wrapped lines of Items to Lines }
  procedure GetLines(const Items: TStringArray; HasFirst: Boolean);
  var
    K, LineLen, First: Integer;
    Line: string;
    Empty: Boolean;
  begin
    First := Length(Lines);
    Line := '';
    Empty := True;
    if HasFirst then
      LineLen := TextLen(Prefix) - 1
    else
      LineLen := Length(Indent) - 1;
    for K := 0 to High(Items) do
    begin
      if (LineLen + 1 + TextLen(Items[K]) > TextWidth) and not Empty then
      begin
        Push(Lines, Indent + Line);
        Line := '';
        Empty := True;
        LineLen := Length(Indent) - 1;
      end;
      if not Empty then
        Line := Line + ' ';
      Line := Line + Items[K];
      Empty := False;
      Inc(LineLen, TextLen(Items[K]) + 1);
    end;
    if not Empty then
      Push(Lines, Indent + Line);
    if HasFirst then
      Lines[First] := Copy(Lines[First], Length(Indent) + 1, MaxInt);
  end;

  function WithProg(const Items: TStringArray): TStringArray;
  begin
    Result := Strings([FProg]);
    PushAll(Result, Items);
  end;

begin
  if Usage <> '' then
    Text := FormatProg(Usage, FProg)
  else if Length(Actions) = 0 then
    Text := FProg
  else
  begin
    Optionals := nil;
    Positionals := nil;
    for I := 0 to High(Actions) do
      if Actions[I].Optional then
        PushArg(Optionals, Actions[I])
      else
        PushArg(Positionals, Actions[I]);
    Both := Copy(Optionals);
    for I := 0 to High(Positionals) do
      PushArg(Both, Positionals[I]);
    Text := FormatActionsUsage(Both, Parser);
    if FProg = '' then
      { nothing before the arguments }
    else if Text = '' then
      Text := FProg
    else
      Text := FProg + ' ' + Text;
    TextWidth := FWidth - FCurrentIndent;
    if TextLen(Prefix) + TextLen(Text) > TextWidth then
    begin
      OptParts := Re.ReFindAll(PartPattern,
        FormatActionsUsage(Optionals, Parser));
      PosParts := Re.ReFindAll(PartPattern,
        FormatActionsUsage(Positionals, Parser));
      Lines := nil;
      if TextLen(Prefix) + TextLen(FProg) <= 0.75 * TextWidth then
      begin
        Indent := StringOfChar(' ', TextLen(Prefix) + TextLen(FProg) + 1);
        if Length(OptParts) > 0 then
        begin
          GetLines(WithProg(OptParts), True);
          GetLines(PosParts, False);
        end
        else if Length(PosParts) > 0 then
          GetLines(WithProg(PosParts), True)
        else
          Push(Lines, FProg);
      end
      else
      begin
        Indent := StringOfChar(' ', TextLen(Prefix));
        Parts := Copy(OptParts);
        PushAll(Parts, PosParts);
        Push(Lines, FProg);
        GetLines(Parts, False);
        if Length(Lines) > 2 then
        begin
          Lines := Strings([FProg]);
          GetLines(OptParts, False);
          GetLines(PosParts, False);
        end;
      end;
      Text := JoinStr(Lines, #10);
    end;
  end;
  Result := Prefix + Text + #10#10;
end;

function THelpFormatter.FormatActionsUsage(const Actions: TArgumentArray;
  Parser: TArgumentParser): string;
var
  GroupActions: TArgumentArray;
  Inserts: TStringArray;        { '' = no key }
  Parts: TStringArray;
  Present: array of Boolean;
  I, J, First, Last, Shown: Integer;
  G: TMutuallyExclusiveGroup;
  A: TArgument;
  Part: string;
  Same: Boolean;

  procedure Insert(At: Integer; const Text, More: string);
  begin
    if Inserts[At] <> '' then
      Inserts[At] := Inserts[At] + More
    else
      Inserts[At] := Text;
  end;

begin
  GroupActions := nil;
  Inserts := nil;
  SetLength(Inserts, Length(Actions) + 1);
  for I := 0 to High(Parser.FExclusiveGroups) do
  begin
    G := Parser.FExclusiveGroups[I];
    if Length(G.FGroupActions) = 0 then
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create('empty group');
    First := 0;
    while (First <= High(Actions)) and (Actions[First] <> G.FGroupActions[0])
    do
      Inc(First);
    if First > High(Actions) then
      Continue;
    Last := First + Length(G.FGroupActions);
    Same := Last <= Length(Actions);
    if Same then
      for J := First to Last - 1 do
        if Actions[J] <> G.FGroupActions[J - First] then
          Same := False;
    if not Same then
      Continue;
    Shown := 0;
    for J := 0 to High(G.FGroupActions) do
    begin
      PushArg(GroupActions, G.FGroupActions[J]);
      if not G.FGroupActions[J].HelpSuppressed then
        Inc(Shown);
    end;
    if Shown = 0 then
      Continue;
    if not G.FRequired then
    begin
      Insert(First, '[', ' [');
      Insert(Last, ']', ']');
    end
    else if Shown > 1 then
    begin
      Insert(First, '(', ' (');
      Insert(Last, ')', ')');
    end;
    for J := First + 1 to Last - 1 do
      Inserts[J] := '|';
  end;

  Parts := nil;
  SetLength(Parts, Length(Actions));
  Present := nil;
  SetLength(Present, Length(Actions));
  for I := 0 to High(Actions) do
  begin
    A := Actions[I];
    Present[I] := not A.HelpSuppressed;
    if not Present[I] then
    begin
      if Inserts[I] = '|' then
        Inserts[I] := ''
      else if Inserts[I + 1] = '|' then
        Inserts[I + 1] := '';
      Continue;
    end;
    if not A.Optional then
    begin
      Part := FormatArgs(A, GetDefaultMetavarForPositional(A));
      if (IndexOfArg(GroupActions, A) >= 0) and (Part <> '') and
        (Part[1] = '[') and (Part[Length(Part)] = ']') then
        Part := Copy(Part, 2, Length(Part) - 2);
    end
    else
    begin
      if A.TakesNothing then
        Part := A.FormatUsage
      else
        Part := A.Names[0] + ' ' +
          FormatArgs(A, GetDefaultMetavarForOptional(A));
      if not A.Required and (IndexOfArg(GroupActions, A) < 0) then
        Part := '[' + Part + ']';
    end;
    Parts[I] := Part;
  end;

  Result := '';
  First := 0;
  for I := 0 to Length(Actions) do
  begin
    if Inserts[I] <> '' then
    begin
      if First > 0 then
        Result := Result + ' ';
      Result := Result + Inserts[I];
      Inc(First);
    end;
    if (I < Length(Actions)) and Present[I] then
    begin
      if First > 0 then
        Result := Result + ' ';
      Result := Result + Parts[I];
      Inc(First);
    end;
  end;
  Result := Re.ReSub('([\[(]) ', '\1', Result);
  Result := Re.ReSub(' ([\])])', '\1', Result);
  Result := Re.ReSub('[\[(] *[\])]', '', Result);
  Result := StripText(Result);
end;

function THelpFormatter.FormatText(const Text: string): string;
var
  T: string;
  Width: Integer;
begin
  T := Text;
  if Pos('%(prog)', T) > 0 then
    T := FormatProg(T, FProg);
  Width := FWidth - FCurrentIndent;
  if Width < 11 then
    Width := 11;
  Result := FillText(T, Width, StringOfChar(' ', FCurrentIndent)) + #10#10;
end;

function THelpFormatter.FormatAction(A: TArgument): string;
var
  HelpPosition, HelpWidth, ActionWidth, IndentFirst, I: Integer;
  Header, HelpText: string;
  Lines: TStringArray;
begin
  HelpPosition := FActionMaxLength + 2;
  if HelpPosition > FMaxHelpPosition then
    HelpPosition := FMaxHelpPosition;
  HelpWidth := FWidth - HelpPosition;
  if HelpWidth < 11 then
    HelpWidth := 11;
  ActionWidth := HelpPosition - FCurrentIndent - 2;
  Header := FormatActionInvocation(A);
  IndentFirst := 0;
  if A.HelpText = '' then
    Header := StringOfChar(' ', FCurrentIndent) + Header + #10
  else if TextLen(Header) <= ActionWidth then
    Header := StringOfChar(' ', FCurrentIndent) + Header +
      StringOfChar(' ', ActionWidth - TextLen(Header) + 2)
  else
  begin
    Header := StringOfChar(' ', FCurrentIndent) + Header + #10;
    IndentFirst := HelpPosition;
  end;
  Result := Header;
  if (A.HelpText <> '') and (StripText(A.HelpText) <> '') then
  begin
    HelpText := ExpandHelp(A);
    if HelpText <> '' then
    begin
      Lines := SplitLines(HelpText, HelpWidth);
      if Length(Lines) = 0 then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('list index out of range');
      Result := Result + StringOfChar(' ', IndentFirst) + Lines[0] + #10;
      for I := 1 to High(Lines) do
        Result := Result + StringOfChar(' ', HelpPosition) + Lines[I] + #10;
    end;
  end
  else if Header[Length(Header)] <> #10 then
    Result := Result + #10;
  Inc(FCurrentIndent, FIndentIncrement);
  for I := 0 to A.SubActionCount - 1 do
    Result := Result + FormatAction(A.SubAction(I));
  Dec(FCurrentIndent, FIndentIncrement);
end;

function THelpFormatter.MetavarOf(A: TArgument; const DefaultMetavar: string;
  TupleSize: Integer): TStringArray;
var
  I: Integer;
  S: string;
begin
  if Length(A.Metavars) > 0 then
    Exit(A.Metavars);
  if A.Metavar <> '' then
    S := A.Metavar
  else if (Length(A.Choices) > 0) or (A.Action = aaParsers) then
    S := '{' + JoinStr(A.Choices, ',') + '}'
  else
    S := DefaultMetavar;
  Result := nil;
  for I := 1 to TupleSize do
    Push(Result, S);
end;

function THelpFormatter.FormatActionInvocation(A: TArgument): string;
var
  I: Integer;
  Args: string;
begin
  if not A.Optional then
    Exit(JoinStr(MetavarOf(A, GetDefaultMetavarForPositional(A), 1), ' '));
  if A.TakesNothing then
    Exit(JoinStr(A.Names, ', '));
  Args := FormatArgs(A, GetDefaultMetavarForOptional(A));
  Result := '';
  for I := 0 to High(A.Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + A.Names[I] + ' ' + Args;
  end;
end;

function THelpFormatter.FormatArgs(A: TArgument;
  const DefaultMetavar: string): string;
var
  M: TStringArray;
  Count: Integer;
begin
  { the lengths are right after CheckDefinition }
  case A.NargsOf(Count) of
    anOne: Result := MetavarOf(A, DefaultMetavar, 1)[0];
    anOptional: Result := '[' + MetavarOf(A, DefaultMetavar, 1)[0] + ']';
    anZeroOrMore:
      begin
        M := MetavarOf(A, DefaultMetavar, 1);
        if Length(M) = 2 then
          Result := '[' + M[0] + ' [' + M[1] + ' ...]]'
        else
          Result := '[' + M[0] + ' ...]';
      end;
    anOneOrMore:
      begin
        M := MetavarOf(A, DefaultMetavar, 2);
        Result := M[0] + ' [' + M[1] + ' ...]';
      end;
    anRemainder: Result := '...';
    anParser: Result := MetavarOf(A, DefaultMetavar, 1)[0] + ' ...';
    anSuppress: Result := '';
  else
    Result := JoinStr(MetavarOf(A, DefaultMetavar, Count), ' ');
  end;
end;

{ nargs as a value }
function NargsData(A: TArgument): TArgData;
var
  Count: Integer;
begin
  case A.NargsOf(Count) of
    anOne: Result := Json.JsonNull;
    anOptional: Result := Json.JsonString(ARG_OPTIONAL);
    anZeroOrMore: Result := Json.JsonString(ARG_ZERO_OR_MORE);
    anOneOrMore: Result := Json.JsonString(ARG_ONE_OR_MORE);
    anRemainder: Result := Json.JsonString(ARG_REMAINDER);
    anParser: Result := Json.JsonString(ARG_PARSER);
    anSuppress: Result := Json.JsonString(ARG_SUPPRESS);
  else
    Result := Json.JsonInt(Count);
  end;
end;

{ None for '' }
function OrNone(const S: string): TArgData;
begin
  if S = '' then
    Result := Json.JsonNull
  else
    Result := Json.JsonString(S);
end;

function THelpFormatter.ExpandHelp(A: TArgument): string;
var
  Params: TArgData;
  I: Integer;
  Tuple: TArgData;

  procedure Add(const Name: string; const V: TArgData);
  begin
    if IsSuppress(V) then
      Exit;
    Push(Params.Keys, Name);
    SetLength(Params.Values, Length(Params.Values) + 1);
    Params.Values[High(Params.Values)] := V;
  end;

begin
  Params := Json.JsonObject(nil, []);
  if A.Optional then
    Add('option_strings', StringList(A.Names))
  else
    Add('option_strings', Json.JsonArray([]));
  Add('dest', Json.JsonString(A.Dest));
  Add('nargs', NargsData(A));
  if A.Action = aaStoreTrue then
    Add('const', Json.JsonBool(True))
  else if A.Action = aaStoreFalse then
    Add('const', Json.JsonBool(False))
  else if A.ConstSet then
    Add('const', A.ConstData)
  else
    Add('const', Json.JsonNull);
  Add('default', A.DefaultData);
  Add('type', OrNone(TypeNameOf(A)));
  if (Length(A.Choices) > 0) or (A.Action = aaParsers) then
    Add('choices', Json.JsonString(JoinStr(A.Choices, ', ')))
  else
    Add('choices', Json.JsonNull);
  Add('required', Json.JsonBool(A.Required));
  Add('help', Json.JsonString(A.HelpText));
  if Length(A.Metavars) > 0 then
  begin
    Tuple := StringX.PyTuple([]);
    for I := 0 to High(A.Metavars) do
      PushData(Tuple, Json.JsonString(A.Metavars[I]));
    Add('metavar', Tuple);
  end
  else
    Add('metavar', OrNone(A.Metavar));
  if A.Action = aaVersion then
    Add('version', OrNone(A.VersionText));
  Add('prog', Json.JsonString(FProg));
  Result := PercentFormat(GetHelpString(A), Params);
end;

function THelpFormatter.SplitLines(const Text: string; Width: Integer):
  TStringArray;
begin
  Result := TextWrap.Wrap(CollapseSpace(Text), Width);
end;

function THelpFormatter.FillText(const Text: string; Width: Integer;
  const Indent: string): string;
var
  W: TextWrap.TTextWrapper;
begin
  TextWrap.TextWrapperInit(W);
  W.Width := Width;
  W.InitialIndent := Indent;
  W.SubsequentIndent := Indent;
  Result := TextWrap.TextWrapperFill(W, CollapseSpace(Text));
end;

function THelpFormatter.GetHelpString(A: TArgument): string;
begin
  Result := A.HelpText;
end;

function THelpFormatter.GetDefaultMetavarForOptional(A: TArgument): string;
begin
  Result := UpperText(A.Dest);
end;

function THelpFormatter.GetDefaultMetavarForPositional(A: TArgument): string;
begin
  Result := A.Dest;
end;

function TRawDescriptionHelpFormatter.FillText(const Text: string;
  Width: Integer; const Indent: string): string;
var
  I: Integer;
  Lines: TStringArray;
begin
  Result := '';
  if Width < 0 then
    Exit;
  Lines := SplitTextLines(Text, True);
  for I := 0 to High(Lines) do
    Result := Result + Indent + Lines[I];
end;

function TRawTextHelpFormatter.SplitLines(const Text: string;
  Width: Integer): TStringArray;
begin
  Result := nil;
  if Width > 0 then
    Result := SplitTextLines(Text, False);
end;

function TArgumentDefaultsHelpFormatter.GetHelpString(A: TArgument): string;
var
  Count: Integer;
begin
  Result := A.HelpText;
  if (Pos('%(default)', Result) = 0) and not IsSuppress(A.DefaultData) and
    (A.Optional or (A.NargsOf(Count) in [anOptional, anZeroOrMore])) then
    Result := Result + ' (default: %(default)s)';
end;

function RequiredTypeName(A: TArgument): string;
begin
  Result := TypeNameOf(A);
  if Result = '' then
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create(
      '''NoneType'' object has no attribute ''__name__''');
end;

function TMetavarTypeHelpFormatter.GetDefaultMetavarForOptional(
  A: TArgument): string;
begin
  Result := RequiredTypeName(A);
end;

function TMetavarTypeHelpFormatter.GetDefaultMetavarForPositional(
  A: TArgument): string;
begin
  Result := RequiredTypeName(A);
end;

{ ---- TArgumentParser ---- }

constructor TArgumentParser.Create(const AProg, ADescription, AEpilog, AUsage,
  APrefixChars: string; AAddHelp, AAllowAbbrev: Boolean);
var
  A: TArgument;
  C: string;
begin
  inherited Create;
  FRoot := Self;
  FProg := AProg;
  if FProg = '' then
    FProg := ExtractFileName(ParamStr(0));
  FDescription := ADescription;
  FEpilog := AEpilog;
  FUsage := AUsage;
  FPrefixChars := APrefixChars;
  if FPrefixChars = '' then
    FPrefixChars := '-';
  FConflictHandler := 'error';
  FArgumentDefault := Json.JsonNull;
  FAddHelp := AAddHelp;
  FAllowAbbrev := AAllowAbbrev;
  FFormatterClass := THelpFormatter;
  FMaxHelpPosition := 24;
  FIndentIncrement := 2;
  FPositionals := AddArgumentGroup('positional arguments');
  FOptionals := AddArgumentGroup('options');
  if FAddHelp then
  begin
    C := '-';
    if not CharIn(C, FPrefixChars) then
      C := CharAt(FPrefixChars, 1);
    A := AddArgument([C + 'h', C + C + 'help']);
    A.Action := aaHelp;
    A.DefaultSuppress := True;
    A.HelpText := 'show this help message and exit';
  end;
end;

destructor TArgumentParser.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FExclusiveGroups) do
    FExclusiveGroups[I].Free;
  for I := 0 to High(FOwned) do
    FOwned[I].Free;
  inherited Destroy;
end;

{ the groups of the parser itself resolve its conflicts }
procedure TArgumentParser.SetConflictHandler(const Value: string);
begin
  inherited SetConflictHandler(Value);
  FPositionals.SetConflictHandler(Value);
  FOptionals.SetConflictHandler(Value);
end;

function TArgumentParser.FindOptionString(const S: string): Integer;
begin
  Result := IndexOfStr(FOptionStrings, S);
end;

procedure TArgumentParser.IndexOption(const S: string; A: TArgument);
var
  I: Integer;
begin
  I := FindOptionString(S);
  if I >= 0 then
    FOptionActions[I] := A
  else
  begin
    Push(FOptionStrings, S);
    PushArg(FOptionActions, A);
  end;
end;

procedure TArgumentParser.UnindexOption(const S: string);
var
  I: Integer;
begin
  I := FindOptionString(S);
  if I < 0 then
    Exit;
  for I := I to High(FOptionStrings) - 1 do
  begin
    FOptionStrings[I] := FOptionStrings[I + 1];
    FOptionActions[I] := FOptionActions[I + 1];
  end;
  SetLength(FOptionStrings, Length(FOptionStrings) - 1);
  SetLength(FOptionActions, Length(FOptionActions) - 1);
end;

function TArgumentParser.FindDefault(const Name: string): Integer;
begin
  Result := IndexOfStr(FDefaultNames, Name);
end;

procedure TArgumentParser.AddAction(A: TArgument);
begin
  if A.Optional then
    FOptionals.AddAction(A)
  else
    FPositionals.AddAction(A);
end;

{ _add_container_actions, and the defaults }
procedure TArgumentParser.AddParent(Parent: TArgumentParser);
var
  I, J: Integer;
  GroupOf: array of TActionsContainer;
  Group: TArgumentGroup;
  Mutex: TMutuallyExclusiveGroup;
  Into: TActionsContainer;

  function ByTitle(const Title: string): TArgumentGroup;
  var
    K: Integer;
  begin
    for K := 0 to High(FActionGroups) do
      if FActionGroups[K].FTitle = Title then
        Exit(FActionGroups[K]);
    Result := nil;
  end;

  procedure MapActions(const Actions: TArgumentArray; C: TActionsContainer);
  var
    K, At: Integer;
  begin
    for K := 0 to High(Actions) do
    begin
      At := IndexOfArg(Parent.FActions, Actions[K]);
      if At >= 0 then
        GroupOf[At] := C;
    end;
  end;

begin
  for I := 0 to High(FActionGroups) do
    for J := 0 to I - 1 do
      if FActionGroups[I].FTitle = FActionGroups[J].FTitle then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('cannot merge actions - two groups are ' +
          'named ' + StringX.PythonReprOf(OrNone(FActionGroups[I].FTitle)));
  GroupOf := nil;
  SetLength(GroupOf, Length(Parent.FActions));
  for I := 0 to High(Parent.FActionGroups) do
  begin
    Group := ByTitle(Parent.FActionGroups[I].FTitle);
    if Group = nil then
    begin
      Group := AddArgumentGroup(Parent.FActionGroups[I].FTitle,
        Parent.FActionGroups[I].FDescription);
      Group.FConflictHandler := Parent.FActionGroups[I].FConflictHandler;
    end;
    MapActions(Parent.FActionGroups[I].FGroupActions, Group);
  end;
  for I := 0 to High(Parent.FExclusiveGroups) do
  begin
    Into := Self;
    if Parent.FExclusiveGroups[I].FOwner <> Parent then
      Into := ByTitle(TArgumentGroup(Parent.FExclusiveGroups[I].FOwner).FTitle);
    if Into = nil then
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create('a nested group cannot be merged');
    Mutex := Into.AddMutuallyExclusiveGroup(
      Parent.FExclusiveGroups[I].FRequired);
    MapActions(Parent.FExclusiveGroups[I].FGroupActions, Mutex);
  end;
  for I := 0 to High(GroupOf) do
    if GroupOf[I] <> nil then
      GroupOf[I].AddAction(Parent.FActions[I])
    else
      AddAction(Parent.FActions[I]);
  for I := 0 to High(Parent.FDefaultNames) do
  begin
    J := FindDefault(Parent.FDefaultNames[I]);
    if J < 0 then
    begin
      J := Length(FDefaultNames);
      Push(FDefaultNames, Parent.FDefaultNames[I]);
      SetLength(FDefaultDatas, J + 1);
    end;
    FDefaultDatas[J] := Parent.FDefaultDatas[I];
  end;
end;

function TArgumentParser.AddSubparsers(const Dest: string; Required: Boolean;
  const HelpText, Metavar: string): TSubparsers;
begin
  Result := AddSubparsersGroup('', '', Dest, Required, HelpText, Metavar);
end;

function TArgumentParser.AddSubparsersGroup(const Title, ADescription: string;
  const Dest: string; Required: Boolean; const HelpText: string;
  const Metavar: string; const AProg: string): TSubparsers;
var
  F: THelpFormatter;
begin
  if FSubparsersGroup <> nil then
    { DOWNPORT: raise -> error code }
    raise EArgumentError.CreateFor(nil,
      'cannot have multiple subparser arguments');
  if (Title <> '') or (ADescription <> '') then
  begin
    if Title <> '' then
      FSubparsersGroup := AddArgumentGroup(Title, ADescription)
    else
      FSubparsersGroup := AddArgumentGroup('subcommands', ADescription);
  end
  else
    FSubparsersGroup := FPositionals;
  Result := TSubparsers.CreateFor(Self, Dest, Required, HelpText, Metavar);
  PushArg(FOwned, Result);
  Result.FProgPrefix := AProg;
  if AProg = '' then
  begin
    F := NewFormatter;
    try
      F.AddUsage(FUsage, PositionalActions, Self, '');
      Result.FProgPrefix := StripText(F.FormatHelp);
    finally
      F.Free;
    end;
  end;
  FSubparsersGroup.AddAction(Result);
end;

function TArgumentParser.NewFormatter: THelpFormatter;
begin
  Result := FFormatterClass.Create(FProg, FIndentIncrement, FMaxHelpPosition,
    FHelpWidth);
end;

function TArgumentParser.PositionalActions: TArgumentArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FActions) do
    if not FActions[I].Optional then
      PushArg(Result, FActions[I]);
end;

procedure TArgumentParser.CheckDefinitions;
var
  I: Integer;
begin
  for I := 0 to High(FActions) do
    FActions[I].CheckDefinition;
end;

function TArgumentParser.FormatUsage: string;
var
  F: THelpFormatter;
begin
  CheckDefinitions;
  F := NewFormatter;
  try
    F.AddUsage(FUsage, FActions, Self);
    Result := F.FormatHelp;
  finally
    F.Free;
  end;
end;

function TArgumentParser.FormatHelp: string;
var
  F: THelpFormatter;
  I: Integer;
begin
  CheckDefinitions;
  F := NewFormatter;
  try
    F.AddUsage(FUsage, FActions, Self);
    F.AddText(FDescription);
    for I := 0 to High(FActionGroups) do
    begin
      F.StartSection(FActionGroups[I].FTitle);
      F.AddText(FActionGroups[I].FDescription);
      F.AddArguments(FActionGroups[I].FGroupActions);
      F.EndSection;
    end;
    F.AddText(FEpilog);
    Result := F.FormatHelp;
  finally
    F.Free;
  end;
end;

procedure TArgumentParser.PrintUsage;
begin
  Write(FormatUsage);
end;

procedure TArgumentParser.PrintHelp;
begin
  Write(FormatHelp);
end;

{ ---- matching ---- }

function TArgumentParser.ConvertArgLineToArgs(const Line: string):
  TStringArray;
begin
  Result := Strings([Line]);
end;

function TArgumentParser.ReadArgsFromFiles(const ArgStrings: TStringArray):
  TStringArray;
var
  I, J: Integer;
  F: PyIO.TBinaryIOBase;
  Data: TByteArray;
  Text: string;
  Lines, Args: TStringArray;
begin
  Result := nil;
  for I := 0 to High(ArgStrings) do
  begin
    if not CharIn(CharAt(ArgStrings[I], 1), FFromFilePrefixChars) then
    begin
      Push(Result, ArgStrings[I]);
      Continue;
    end;
    Text := '';
    try
      F := PyIO.OpenBinary(Copy(ArgStrings[I],
        Length(CharAt(ArgStrings[I], 1)) + 1, MaxInt));
      try
        Data := F.Read;
        SetString(Text, PChar(Data), Length(Data));
      finally
        F.Free;
      end;
    except
      on E: EPyOSError do
        { DOWNPORT: raise -> error code }
        raise EArgumentError.CreateFor(nil, E.Message);
    end;
    Lines := SplitTextLines(Text, False);
    Args := nil;
    for J := 0 to High(Lines) do
      PushAll(Args, ConvertArgLineToArgs(Lines[J]));
    PushAll(Result, ReadArgsFromFiles(Args));
  end;
end;

function TArgumentParser.NargsPattern(A: TArgument): string;
var
  Count: Integer;
begin
  Result := '';
  case A.NargsOf(Count) of
    anOne: if A.Optional then Result := '([A])' else Result := '(-*A-*)';
    anOptional:
      if A.Optional then Result := '(A?)' else Result := '(-*A?-*)';
    anZeroOrMore:
      if A.Optional then Result := '(A*)' else Result := '(-*[A-]*)';
    anOneOrMore:
      if A.Optional then Result := '(A+)' else Result := '(-*A[A-]*)';
    anRemainder:
      if A.Optional then Result := '([AO]*)' else Result := '(.*)';
    anParser:
      if A.Optional then Result := '(A[AO]*)' else Result := '(-*A[-AO]*)';
    anSuppress: if A.Optional then Result := '()' else Result := '(-*)';
    anCount:
      if A.Optional then
        Result := '([AO]{' + IntToStr(Count) + '})'
      else
        Result := '((?:-*A){' + IntToStr(Count) + '}-*)';
  end;
end;

function TArgumentParser.MatchArgument(A: TArgument; const Pattern: string):
  Integer;
var
  M: Re.TReMatch;
  Msg: string;
  Count: Integer;
begin
  M := Re.ReMatch(NargsPattern(A), Pattern);
  if M <> nil then
  begin
    Result := Length(M.Group(1));
    M.Free;
    Exit;
  end;
  case A.NargsOf(Count) of
    anOne: Msg := 'expected one argument';
    anOptional: Msg := 'expected at most one argument';
    anOneOrMore: Msg := 'expected at least one argument';
    anParser: Msg := 'expected ' + ARG_PARSER + ' arguments';
  else
    if Count = 1 then
      Msg := 'expected 1 argument'
    else
      Msg := 'expected ' + IntToStr(Count) + ' arguments';
  end;
  { DOWNPORT: raise -> error code }
  raise EArgumentError.CreateFor(A, Msg);
end;

function TArgumentParser.MatchArgumentsPartial(const Actions: TArgumentArray;
  const Pattern: string): TIntArray;
var
  I, J, Last: Integer;
  P: string;
  M: Re.TReMatch;
begin
  Result := nil;
  for I := Length(Actions) downto 1 do
  begin
    P := '';
    for J := 0 to I - 1 do
      P := P + NargsPattern(Actions[J]);
    M := Re.ReMatch(P, Pattern);
    if M = nil then
      Continue;
    SetLength(Result, I);
    for J := 0 to I - 1 do
      Result[J] := Length(M.Group(J + 1));
    Last := M.EndOf(0);
    M.Free;
    if (Last < Length(Pattern)) and (Pattern[Last + 1] = 'O') then
      while (Length(Result) > 0) and (Result[High(Result)] = 0) do
        SetLength(Result, Length(Result) - 1);
    Exit;
  end;
end;

procedure PushTuple(var List: TOptionTupleArray; A: TArgument;
  const OptionString: string; HasEquals, HasArg: Boolean;
  const ExplicitArg: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)].Action := A;
  List[High(List)].OptionString := OptionString;
  List[High(List)].HasEquals := HasEquals;
  List[High(List)].HasArg := HasArg;
  List[High(List)].ExplicitArg := ExplicitArg;
end;

function TArgumentParser.GetOptionTuples(const S: string): TOptionTupleArray;
var
  I, N: Integer;
  Prefix, Arg: string;
  HasEquals: Boolean;
begin
  Result := nil;
  HasEquals := PartitionEquals(S, Prefix, Arg);
  N := Length(CharAt(S, 1));
  if CharIn(CharAt(S, N + 1), FPrefixChars) then
  begin
    if FAllowAbbrev then
      for I := 0 to High(FOptionStrings) do
        if StartsWith(FOptionStrings[I], Prefix) then
          PushTuple(Result, FOptionActions[I], FOptionStrings[I], HasEquals,
            HasEquals, Arg);
    Exit;
  end;
  { a single character option may have its argument attached }
  Inc(N, Length(CharAt(S, N + 1)));
  for I := 0 to High(FOptionStrings) do
    if FOptionStrings[I] = Copy(S, 1, N) then
      PushTuple(Result, FOptionActions[I], FOptionStrings[I], False, True,
        Copy(S, N + 1, MaxInt))
    else if FAllowAbbrev and StartsWith(FOptionStrings[I], Prefix) then
      PushTuple(Result, FOptionActions[I], FOptionStrings[I], HasEquals,
        HasEquals, Arg);
end;

function TArgumentParser.ParseOptional(const S: string;
  out Tuples: TOptionTupleArray): Boolean;
var
  First, Head, Arg: string;
  I: Integer;
  M: Re.TReMatch;
begin
  Tuples := nil;
  Result := False;
  First := CharAt(S, 1);
  if not CharIn(First, FPrefixChars) then
    Exit;
  I := FindOptionString(S);
  if I >= 0 then
  begin
    PushTuple(Tuples, FOptionActions[I], S, False, False, '');
    Exit(True);
  end;
  if First = S then
    Exit;
  if PartitionEquals(S, Head, Arg) then
  begin
    I := FindOptionString(Head);
    if I >= 0 then
    begin
      PushTuple(Tuples, FOptionActions[I], Head, True, True, Arg);
      Exit(True);
    end;
  end;
  Tuples := GetOptionTuples(S);
  if Length(Tuples) > 0 then
    Exit(True);
  M := Re.ReMatch('^-\d+$|^-\d*\.\d+$', S);
  if M <> nil then
  begin
    M.Free;
    if not FHasNegativeNumberOptionals then
      Exit;
  end;
  if Pos(' ', S) > 0 then
    Exit;
  PushTuple(Tuples, nil, S, False, False, '');
  Result := True;
end;

{ ---- values ---- }

function TArgumentParser.GetValue(A: TArgument; const S: string): TArgData;
var
  Name: string;

  procedure Invalid;
  begin
    Name := TypeNameOf(A);
    if Name = '' then
      Name := 'str';
    { DOWNPORT: raise -> error code }
    raise EArgumentError.CreateFor(A, 'invalid ' + Name + ' value: ' +
      Quote(S));
  end;

begin
  Result := Json.JsonNull;
  try
    Result := A.ConvertText(S);
  except
    on E: EArgumentTypeError do
      { DOWNPORT: raise -> error code }
      raise EArgumentError.CreateFor(A, E.Message);
    on EArgParseError do
      raise;
    on EConvertError do
      Invalid;
    on EArgumentException do
      Invalid;
    on EPyValueError do
      Invalid;
    on EPyTypeError do
      Invalid;
  end;
end;

procedure TArgumentParser.CheckValue(A: TArgument; const V: TArgData);
var
  I: Integer;
  Choice: TArgData;
  N: Int64;
  D: Double;
begin
  if (Length(A.Choices) = 0) and (A.Action <> aaParsers) then
    Exit;
  for I := 0 to High(A.Choices) do
  begin
    if Assigned(A.TypeFunc) or (A.ClassType <> TArgument) then
    begin
      if StringX.PythonStrOf(V) = A.Choices[I] then
        Exit;
      Continue;
    end;
    Choice := Json.JsonString(A.Choices[I]);
    if (A.ArgType = atInteger) and ParseInt(A.Choices[I], N) then
      Choice := Json.JsonInt(N)
    else if (A.ArgType = atDouble) and ParseFloat(A.Choices[I], D) then
      Choice := Json.JsonNumber(D);
    if SameData(V, Choice) then
      Exit;
  end;
  { DOWNPORT: raise -> error code }
  raise EArgumentError.CreateFor(A, 'invalid choice: ' +
    Quote(StringX.PythonStrOf(V)) + ' (choose from ' +
    JoinStr(A.Choices, ', ') + ')');
end;

function TArgumentParser.GetValues(A: TArgument;
  const ArgStrings: TStringArray; out Suppressed: Boolean): TArgData;
var
  Kind: TArgumentNargs;
  Count, I: Integer;
begin
  Suppressed := False;
  Kind := A.NargsOf(Count);
  if (Length(ArgStrings) = 0) and (Kind = anOptional) then
  begin
    if not A.Optional then
      Result := A.DefaultData
    else if A.ConstSet then
      Result := A.ConstData
    else
      Result := Json.JsonNull;
    Suppressed := IsSuppress(Result);
    if (Result.Kind = jkString) and not Suppressed then
    begin
      Result := GetValue(A, Result.StringValue);
      CheckValue(A, Result);
    end;
  end
  else if (Length(ArgStrings) = 0) and (Kind = anZeroOrMore) and
    not A.Optional then
  begin
    Result := A.DefaultData;
    if Result.Kind <> jkNull then
      CheckValue(A, Result)
    else
      Result := Json.JsonArray([]);
    Suppressed := IsSuppress(Result);
  end
  else if (Length(ArgStrings) = 1) and (Kind in [anOne, anOptional]) then
  begin
    Result := GetValue(A, ArgStrings[0]);
    CheckValue(A, Result);
  end
  else if Kind = anSuppress then
  begin
    Result := Json.JsonNull;
    Suppressed := True;
  end
  else
  begin
    Result := Json.JsonArray([]);
    for I := 0 to High(ArgStrings) do
      PushData(Result, GetValue(A, ArgStrings[I]));
    if Kind = anParser then
      CheckValue(A, Result.Items[0])
    else if Kind <> anRemainder then
      for I := 0 to High(Result.Items) do
        CheckValue(A, Result.Items[I]);
  end;
end;

{ ---- parsing ---- }

{ _parse_known_args; the result is the arguments left over }
function TArgumentParser.ParseKnown(ArgStrings: TStringArray;
  Namespace: TParsedArguments; Intermixed: Boolean): TStringArray;
var
  Pattern, ExtrasPattern: string;
  Options: array of TOptionTupleArray;    { nil = not an option }
  Extras: TStringArray;
  SeenActions, SeenNonDefault, Positionals: TArgumentArray;
  Missing: TStringArray;

  procedure TakeAction(A: TArgument; const Args: TStringArray;
    const OptionString: string);
  var
    Values: TArgData;
    Suppressed, Given: Boolean;
    K, L: Integer;
    G: TMutuallyExclusiveGroup;
  begin
    if IndexOfArg(SeenActions, A) < 0 then
      PushArg(SeenActions, A);
    Values := GetValues(A, Args, Suppressed);
    Given := A.Optional or (Length(Args) > 0);
    if Given then
    begin
      if IndexOfArg(SeenNonDefault, A) < 0 then
        PushArg(SeenNonDefault, A);
      for K := 0 to High(FExclusiveGroups) do
      begin
        G := FExclusiveGroups[K];
        if IndexOfArg(G.FGroupActions, A) < 0 then
          Continue;
        for L := 0 to High(G.FGroupActions) do
          if (G.FGroupActions[L] <> A) and
            (IndexOfArg(SeenNonDefault, G.FGroupActions[L]) >= 0) then
            { DOWNPORT: raise -> error code }
            raise EArgumentError.CreateFor(A, 'not allowed with argument ' +
              GetActionName(G.FGroupActions[L]));
      end;
    end;
    if Suppressed then
      Exit;
    A.Call(Self, Namespace, Values, OptionString);
    if Given then
      Namespace.MarkSet(A.Dest);
  end;

  function ConsumeOptional(StartIndex: Integer): Integer;
  var
    T: TOptionTuple;
    Matches: TStringArray;
    Takes: array of record
      A: TArgument;
      Args: TStringArray;
      OptionString: string;
    end;
    K, N, ArgCount: Integer;
    C: string;

    procedure Add(const Args: TStringArray);
    begin
      SetLength(Takes, Length(Takes) + 1);
      Takes[High(Takes)].A := T.Action;
      Takes[High(Takes)].Args := Args;
      Takes[High(Takes)].OptionString := T.OptionString;
    end;

    procedure Ignored;
    begin
      { DOWNPORT: raise -> error code }
      raise EArgumentError.CreateFor(T.Action, 'ignored explicit argument ' +
        Quote(T.ExplicitArg));
    end;

  begin
    if Length(Options[StartIndex]) > 1 then
    begin
      Matches := nil;
      for K := 0 to High(Options[StartIndex]) do
        Push(Matches, Options[StartIndex][K].OptionString);
      { DOWNPORT: raise -> error code }
      raise EArgumentError.CreateFor(nil, 'ambiguous option: ' +
        ArgStrings[StartIndex] + ' could match ' + JoinStr(Matches, ', '));
    end;
    T := Options[StartIndex][0];
    Takes := nil;
    while True do
    begin
      if T.Action = nil then
      begin
        Push(Extras, ArgStrings[StartIndex]);
        ExtrasPattern := ExtrasPattern + 'O';
        Exit(StartIndex + 1);
      end;
      if T.HasArg then
      begin
        ArgCount := MatchArgument(T.Action, 'A');
        N := Length(CharAt(T.OptionString, 1));
        if (ArgCount = 0) and (T.ExplicitArg <> '') and
          not CharIn(CharAt(T.OptionString, N + 1), FPrefixChars) then
        begin
          { more single-dash options in the same argument }
          if T.HasEquals or CharIn(CharAt(T.ExplicitArg, 1), FPrefixChars) then
            Ignored;
          Add(nil);
          C := CharAt(T.OptionString, 1);
          T.OptionString := C + CharAt(T.ExplicitArg, 1);
          K := FindOptionString(T.OptionString);
          if K >= 0 then
          begin
            T.Action := FOptionActions[K];
            T.ExplicitArg := Copy(T.ExplicitArg,
              Length(CharAt(T.ExplicitArg, 1)) + 1, MaxInt);
            T.HasEquals := False;
            if T.ExplicitArg = '' then
              T.HasArg := False
            else if T.ExplicitArg[1] = '=' then
            begin
              T.HasEquals := True;
              T.ExplicitArg := Copy(T.ExplicitArg, 2, MaxInt);
            end;
          end
          else
          begin
            Push(Extras, C + T.ExplicitArg);
            ExtrasPattern := ExtrasPattern + 'O';
            Result := StartIndex + 1;
            Break;
          end;
        end
        else if ArgCount = 1 then
        begin
          Result := StartIndex + 1;
          Add(Strings([T.ExplicitArg]));
          Break;
        end
        else
          Ignored;
      end
      else
      begin
        ArgCount := MatchArgument(T.Action,
          Copy(Pattern, StartIndex + 2, MaxInt));
        Result := StartIndex + 1 + ArgCount;
        Add(Slice(ArgStrings, StartIndex + 1, Result));
        Break;
      end;
    end;
    for K := 0 to High(Takes) do
      TakeAction(Takes[K].A, Takes[K].Args, Takes[K].OptionString);
  end;

  { args.remove('--') }
  procedure RemoveDashes(var Args: TStringArray);
  var
    K, At: Integer;
  begin
    At := 0;
    while (At <= High(Args)) and (Args[At] <> '--') do
      Inc(At);
    if At > High(Args) then
      Exit;
    for K := At to High(Args) - 1 do
      Args[K] := Args[K + 1];
    SetLength(Args, Length(Args) - 1);
  end;

  function ConsumePositionals(StartIndex: Integer): Integer;
  var
    Counts: TIntArray;
    K, Unused: Integer;
    Args: TStringArray;
    A: TArgument;
  begin
    Counts := MatchArgumentsPartial(Positionals,
      Copy(Pattern, StartIndex + 1, MaxInt));
    Result := StartIndex;
    for K := 0 to High(Counts) do
    begin
      A := Positionals[K];
      Args := Slice(ArgStrings, Result, Result + Counts[K]);
      case A.NargsOf(Unused) of
        anRemainder: ;
        anParser:
          if Pattern[Result + 1] = '-' then
            RemoveDashes(Args);
      else
        if Pos('-', Copy(Pattern, Result + 1, Counts[K])) > 0 then
          RemoveDashes(Args);
      end;
      Inc(Result, Counts[K]);
      TakeAction(A, Args, '');
    end;
    Positionals := Copy(Positionals, Length(Counts), MaxInt);
  end;

var
  I, J, StartIndex, StopIndex, NextOption, MaxOption: Integer;
  A: TArgument;
  V, D: TArgData;
  G: TMutuallyExclusiveGroup;
  Found: Boolean;
  Kept: TStringArray;
begin
  if FFromFilePrefixChars <> '' then
    ArgStrings := ReadArgsFromFiles(ArgStrings);

  { find the options; the pattern has an O for each, an A for an
    argument and a - for the -- }
  Options := nil;
  SetLength(Options, Length(ArgStrings));
  Pattern := '';
  MaxOption := -1;
  Found := False;
  for I := 0 to High(ArgStrings) do
    if Found then
      Pattern := Pattern + 'A'
    else if ArgStrings[I] = '--' then
    begin
      Pattern := Pattern + '-';
      Found := True;
    end
    else if ParseOptional(ArgStrings[I], Options[I]) then
    begin
      Pattern := Pattern + 'O';
      MaxOption := I;
    end
    else
      Pattern := Pattern + 'A';

  SeenActions := nil;
  SeenNonDefault := nil;
  Positionals := PositionalActions;
  Extras := nil;
  ExtrasPattern := '';
  StartIndex := 0;
  while StartIndex <= MaxOption do
  begin
    NextOption := StartIndex;
    while Options[NextOption] = nil do
      Inc(NextOption);
    if not Intermixed and (StartIndex <> NextOption) then
    begin
      StopIndex := ConsumePositionals(StartIndex);
      if StopIndex > StartIndex then
      begin
        StartIndex := StopIndex;
        Continue;
      end;
      StartIndex := StopIndex;
    end;
    if Options[StartIndex] = nil then
    begin
      PushAll(Extras, Slice(ArgStrings, StartIndex, NextOption));
      ExtrasPattern := ExtrasPattern +
        Copy(Pattern, StartIndex + 1, NextOption - StartIndex);
      StartIndex := NextOption;
    end;
    StartIndex := ConsumeOptional(StartIndex);
  end;

  if not Intermixed then
  begin
    StopIndex := ConsumePositionals(StartIndex);
    PushAll(Extras, Slice(ArgStrings, StopIndex, Length(ArgStrings)));
  end
  else
  begin
    PushAll(Extras, Slice(ArgStrings, StartIndex, Length(ArgStrings)));
    ExtrasPattern := ExtrasPattern + Copy(Pattern, StartIndex + 1, MaxInt);
    ArgStrings := nil;
    for I := 0 to High(Extras) do
      if ExtrasPattern[I + 1] <> 'O' then
        Push(ArgStrings, Extras[I]);
    Pattern := StringReplace(ExtrasPattern, 'O', '', [rfReplaceAll]);
    StopIndex := ConsumePositionals(0);
    { what the positionals took is no longer an extra }
    Kept := nil;
    for I := 0 to High(Extras) do
      if (StopIndex > 0) and (ExtrasPattern[I + 1] <> 'O') then
        Dec(StopIndex)
      else
        Push(Kept, Extras[I]);
    Extras := Kept;
  end;

  { required arguments, and the defaults that are still to be converted }
  Missing := nil;
  for I := 0 to High(FActions) do
  begin
    A := FActions[I];
    if IndexOfArg(SeenActions, A) >= 0 then
      Continue;
    if A.Required then
    begin
      Push(Missing, GetActionName(A));
      if Missing[High(Missing)] = '' then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('sequence item ' +
          IntToStr(High(Missing)) + ': expected str instance, NoneType found');
      Continue;
    end;
    D := A.DefaultData;
    if (D.Kind <> jkString) or not Namespace.Has(A.Dest) or
      Namespace.IsSet(A.Dest) then
      Continue;
    V := Namespace.GetData(A.Dest);
    if (V.Kind = jkString) and (V.StringValue = D.StringValue) then
      Namespace.SetData(A.Dest, GetValue(A, D.StringValue));
  end;
  { DOWNPORT: raise -> error code }
  if Length(Missing) > 0 then
    raise EArgumentError.CreateFor(nil,
      'the following arguments are required: ' + JoinStr(Missing, ', '));

  for I := 0 to High(FExclusiveGroups) do
  begin
    G := FExclusiveGroups[I];
    if not G.FRequired then
      Continue;
    Found := False;
    Missing := nil;
    for J := 0 to High(G.FGroupActions) do
    begin
      if IndexOfArg(SeenNonDefault, G.FGroupActions[J]) >= 0 then
        Found := True;
      if not G.FGroupActions[J].HelpSuppressed then
        Push(Missing, GetActionName(G.FGroupActions[J]));
    end;
    if not Found then
      raise EArgumentError.CreateFor(nil, 'one of the arguments ' +
        JoinStr(Missing, ' ') + ' is required');
  end;
  Result := Extras;
end;

{ _parse_known_args2 }
function TArgumentParser.DoParse(const ArgList: TStringArray;
  Namespace: TParsedArguments; Intermixed: Boolean): TParsedArguments;
var
  I, Count: Integer;
  D: TArgData;
begin
  CheckDefinitions;
  if Intermixed then
    for I := 0 to High(FActions) do
      if not FActions[I].Optional and
        (FActions[I].NargsOf(Count) in [anParser, anRemainder]) then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('parse_intermixed_args: positional arg ' +
          'with nargs=' + NargsData(FActions[I]).StringValue);
  Result := Namespace;
  if Result = nil then
    Result := TParsedArguments.Create;
  try
    for I := 0 to High(FActions) do
      if (FActions[I].Dest <> ARG_SUPPRESS) and
        not Result.Has(FActions[I].Dest) then
      begin
        D := FActions[I].DefaultData;
        if not IsSuppress(D) then
          Result.SetData(FActions[I].Dest, D);
      end;
    for I := 0 to High(FDefaultNames) do
      { a suppressed default of the parser is only a mark here }
      if not Result.Has(FDefaultNames[I]) and
        not IsSuppress(FDefaultDatas[I]) then
        Result.SetData(FDefaultNames[I], FDefaultDatas[I]);
    try
      Result.FUnknown := ParseKnown(Copy(ArgList), Result, Intermixed);
    except
      on E: EArgumentError do
      begin
        { error() is that of the parser which met the mistake }
        if E.Prog = '' then
        begin
          E.UsageText := FormatUsage;
          E.Prog := FProg;
        end;
        raise;
      end;
    end;
    PushAll(Result.FUnknown, Result.FUnrecognized);
    Result.FUnrecognized := nil;
  except
    if Namespace = nil then
      Result.Free;
    raise;
  end;
end;

procedure TArgumentParser.Error(const Message: string);
var
  E: EArgumentError;
begin
  E := EArgumentError.CreateFor(nil, Message);
  E.UsageText := FormatUsage;
  E.Prog := FProg;
  { DOWNPORT: raise -> error code }
  raise E;
end;

function TArgumentParser.DoParseAll(const ArgList: TStringArray;
  Namespace: TParsedArguments; Intermixed: Boolean): TParsedArguments;
var
  Rest: string;
begin
  Result := DoParse(ArgList, Namespace, Intermixed);
  if Length(Result.Unknown) = 0 then
    Exit;
  Rest := JoinStr(Result.Unknown, ' ');
  if Namespace = nil then
    FreeAndNil(Result);
  Error('unrecognized arguments: ' + Rest);
end;

function TArgumentParser.ParseArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
begin
  Result := DoParseAll(ArgList, Namespace, False);
end;

function TArgumentParser.ParseKnownArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
begin
  Result := DoParse(ArgList, Namespace, False);
end;

function TArgumentParser.ParseIntermixedArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
begin
  Result := DoParseAll(ArgList, Namespace, True);
end;

function TArgumentParser.ParseKnownIntermixedArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
begin
  Result := DoParse(ArgList, Namespace, True);
end;

function TArgumentParser.ParseArgsNoArgs: TParsedArguments;
var
  A: TStringArray;
  I: Integer;
begin
  A := nil;
  for I := 1 to ParamCount do
    Push(A, ParamStr(I));
  Result := ParseArgs(A);
end;

function TArgumentParser.ParseArgsOrExit(const ArgList: TStringArray): TParsedArguments;
begin
  Result := nil;
  try
    Result := ParseArgs(ArgList);
  except
    on H: EArgParseHelp do
    begin
      Write(H.Message);
      Halt(0);
    end;
    on V: EArgParseVersion do
    begin
      WriteLn(V.Message);
      Halt(0);
    end;
    on E: EArgumentError do
    begin
      Write(ErrOutput, E.StderrText);
      Halt(2);
    end;
  end;
end;

end.
