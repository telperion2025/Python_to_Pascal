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
      as Python does. With ExitOnError False the EArgumentError is the bare
      ArgumentError: Exits is False, and it has no usage.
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
      overrides Call. register('type', ...) is RegisterType, and the
      argument names the type in RegisteredType; register('action', ...) is
      RegisterAction, and AddArgumentAction adds an argument with an action
      by its name.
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
    { Python prints StderrText and exits; False from a parser whose
      ExitOnError is False, where Python raises the ArgumentError }
    Exits: Boolean;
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
    FRegisteredType: string;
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
    procedure SetRegisteredType(const Value: string);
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
    { type= the name of a type of RegisterType; '' = none }
    property RegisteredType: string read FRegisteredType
      write SetRegisteredType;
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
    { with action=ActionName: one of RegisterAction, or one of Python's own,
      such as 'store_true' }
    function AddArgumentAction(const Names: array of string;
      const ActionName: string; const Dest: string = ''): TArgument;
    { register('type', Name, Func) and register('action', Name, AClass); the
      groups of a parser share its registries }
    procedure RegisterType(const Name: string; Func: TArgTypeFunc);
    procedure RegisterAction(const Name: string; AClass: TArgumentClass);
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
    FAddHelp, FAllowAbbrev, FExitOnError: Boolean;
    FTypeNames, FActionNames: TStringArray;   { _registries }
    FTypeFuncs: array of TArgTypeFunc;
    FActionClasses: array of TArgumentClass;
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
    { False: a mistake on the command line is the bare ArgumentError }
    property ExitOnError: Boolean read FExitOnError write FExitOnError;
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
  TextWrap, StringX, Csv, Re, ReVM, PyErrors, PyIO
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
  { from the end, so that -1 is left when S is not there }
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
  { a range past the end is cut off, as in Python }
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
  { not in the list }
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
  { the later bytes of a character start with the bits 10 }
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
    { only the first byte of each character counts }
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
  { only the first = divides }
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
    { bytes that are no valid UTF-8 are copied as they are }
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
    { a run of white space gives one space }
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
    { the characters that end a line in Python; the last ones are written as
      UTF-8 }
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
    { the line with or without its end }
    if KeepEnds then
      Push(Result, Copy(S, Start, I - Start + Len))
    else
      Push(Result, Copy(S, Start, I - Start));
    Inc(I, Len);
    Start := I;
  end;
  { a last line without an end }
  if Start <= Length(S) then
    Push(Result, Copy(S, Start, MaxInt));
end;

{ Format % Params }
function PercentFormat(const Format: string; const Params: TArgData): string;
begin
  Result := '';
  try
    Result := StringX.PercentFormat(Format, Params);
  except
    on E: StringX.EStringFormatterError do
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create(E.Message);
  end;
end;

{ Format % dict(prog=Prog) }
function FormatProg(const Format, Prog: string): string;
begin
  { only %(prog)s can be used here }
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
  { the variable COLUMNS comes first, then the size of the terminal, then 80 }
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
  { this text switches a default, a help text or a metavar off }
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
    { None gives an empty text }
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
    { nested lists become one flat list }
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
  { True = 1 and 1 = 1.0, as in Python }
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
          { a tuple never equals a list }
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
          { the order of the keys does not matter }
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
  { the unit Csv has the reading of numbers of Python }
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
    { Python has no limit here, but this port stores Int64 }
    on EPyOverflowError do
      Result := False;
  end;
end;

function ParseBool(const S: string; out Value: Boolean): Boolean;
var
  L: string;
begin
  L := LowerCase(S);
  { also some words that Python does not know }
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
  { an option is named by its strings: -f/--file }
  if A.Optional and (Length(A.Names) > 0) then
    Result := JoinStr(A.Names, '/')
  else if Length(A.Metavars) > 0 then
  begin
    { the two names for a repeated argument }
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
  { without any name the choices stand for the argument }
  else if Length(A.Choices) > 0 then
    Result := '{' + JoinStr(A.Choices, ',') + '}';
end;

constructor EArgumentError.CreateFor(Arg: TArgument; const AMessage: string);
begin
  ArgumentName := GetActionName(Arg);
  BareMessage := AMessage;
  { no argument is to blame, only the text counts }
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
  { one value is expected unless the program says something else }
  FNargs := anOne;
  FNargsCount := 1;
  FDefaultData := Json.JsonNull;
  FConstData := Json.JsonNull;
  { in no group yet }
  FGroupID := -1;
  FExclusiveGroupID := -1;
end;

{ nargs as Python sees it, with 0 for the actions without a value }
function TArgument.NargsOf(out Count: Integer): TArgumentNargs;
begin
  Count := FNargsCount;
  { these actions never take a value from the command line }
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
  { a positional argument is needed unless its nargs allow none at all }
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
  { work out the option strings again from the ones that were given }
  Full := nil;
  for I := 0 to High(FGivenNames) do
  begin
    Push(Full, FGivenNames[I]);
    { --color also gives --no-color }
    if (Value = aaBooleanOptional) and StartsWith(FGivenNames[I], '--') then
      Push(Full, '--no-' + Copy(FGivenNames[I], 3, MaxInt));
  end;
  { nothing changed, or not added to a parser yet }
  if (Length(Full) = Length(FNames)) or (FContainer = nil) then
    Exit;
  Root := FContainer.FRoot;
  { replace the old strings in the index of the parser by the new ones }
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
  { set_defaults comes before the argument_default of the parser }
  I := FContainer.FRoot.FindDefault(FDest);
  if I >= 0 then
    SetDefaultData(FContainer.FRoot.FDefaultDatas[I])
  else if FContainer.FArgumentDefaultSet then
    SetDefaultData(FContainer.FArgumentDefault);
end;

procedure TArgument.SetDest(const Value: string);
begin
  FDest := Value;
  { a default that the program has set is kept }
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
    { the text forms count again }
    FDefaultDataSet := False;
end;

procedure TArgument.SetDefaultSuppress(Value: Boolean);
begin
  FDefaultSuppress := Value;
end;

procedure TArgument.SetDefaultData(const Value: TArgData);
begin
  { the text for suppress means that there is no default at all }
  FDefaultSuppress := IsSuppress(Value);
  FDefaultSet := not FDefaultSuppress;
  FDefaultDataSet := FDefaultSet;
  FDefaultData := Value;
  FDefaultValue := '';
  FDefaultValues := nil;
  if not FDefaultSet then
    Exit;
  { keep the default as text too, for the properties that work with strings }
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
    { several default texts give a list, each converted to the type }
    if Length(FDefaultValues) > 0 then
    begin
      Result := Json.JsonArray([]);
      for I := 0 to High(FDefaultValues) do
        PushData(Result, ConvertText(FDefaultValues[I]));
      Exit;
    end;
    { the text of a default means something else for these actions }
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
    { any other text is only converted when the argument is missing }
    Exit(Json.JsonString(FDefaultValue));
  end;
  { without a default of the program each action has its own }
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
  { the help is hidden when its text is the mark for suppress }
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
  { the message comes from argparse }
  Kind: TArgumentNargs;

  procedure Fail(const Msg: string);
  begin
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create(Msg);
  end;

begin
  Kind := NargsOf(Count);
  { append needs something to append }
  if FAction in [aaAppend, aaExtend] then
  begin
    if TakesNothing then
      Fail('nargs for append actions must be != 0; if arg strings are not ' +
        'supplying the value to append, the append const action may be ' +
        'more appropriate');
    { const is only used when a value may be left out }
    if FConstSet and (Kind <> anOptional) then
      Fail('nargs must be ''?'' to supply const');
  end
  { a class of its own checks its values itself }
  else if (FAction = aaStore) and (ClassType = TArgument) then
  begin
    if TakesNothing then
      Fail('nargs for store actions must be != 0; if you have nothing to ' +
        'store, actions such as store true or store const may be more ' +
        'appropriate');
    if FConstSet and (Kind <> anOptional) then
      Fail('nargs must be ''?'' to supply const');
  end;
  { the number of names in the help must fit the number of values }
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
  { one of them would always be missing }
  if (FExclusiveGroupID >= 0) and FRequired then
    Fail('mutually exclusive arguments must be optional');
end;

function TArgument.FormatUsage: string;
begin
  if FAction = aaBooleanOptional then
    { an option with a --no- form shows both }
    Result := JoinStr(FNames, ' | ')
  else
    Result := FNames[0];
end;

procedure TArgument.SetRegisteredType(const Value: string);
begin
  if (Value <> '') and
    (IndexOfStr(FContainer.FRoot.FTypeNames, Value) < 0) then
    { DOWNPORT: raise -> error code }
    raise EArgParseError.Create(Quote(Value) + ' is not callable');
  FRegisteredType := Value;
end;

function TArgument.ConvertText(const Text: string): TArgData;
var
  I: Int64;
  D: Double;
begin
  if FRegisteredType <> '' then
    Exit(FContainer.FRoot.FTypeFuncs[IndexOfStr(FContainer.FRoot.FTypeNames,
      FRegisteredType)](Text));
  { a function of the program does the conversion }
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
    { bool('False') is True in Python too, only the empty text is False }
    atBoolean: Result := Json.JsonBool(Text <> '');
  end;
end;

{ type.__name__; '' for None }
function TypeNameOf(A: TArgument): string;
begin
  Result := A.TypeName;
  if A.RegisteredType <> '' then
    Result := A.RegisteredType;
  { the names that Python gives to its types }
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
    { no list yet: start an empty one }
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
    { one value, or the list when nargs asks for several }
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
        { the new list replaces the old one, so the default stays as it was }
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
            { add the items and not the list itself }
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
        { the default is the number to count from }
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
      { the caller writes the help and ends the program }
      raise EArgParseHelp.Create(Parser.FormatHelp);
    aaVersion:
      begin
        { the text of the version is wrapped like any other text }
        F := Parser.NewFormatter;
        try
          F.AddText(FVersion);
          Version := F.FormatHelp;
        finally
          F.Free;
        end;
        { without the last line end }
        if (Version <> '') and (Version[Length(Version)] = #10) then
          SetLength(Version, Length(Version) - 1);
        { DOWNPORT: raise -> error code }
        raise EArgParseVersion.Create(Version);
      end;
    aaBooleanOptional:
      Namespace.SetData(FDest,
        { the form that was typed gives the value }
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
  { the last item with this name }
  Result := High(FItems);
  while (Result >= 0) and (FItems[Result].Name <> Name) do
    Dec(Result);
end;

procedure TParsedArguments.SetData(const Name: string; const Data: TArgData);
var
  I: Integer;
begin
  I := FindIndex(Name);
  { a new name goes to the end, so that the order is kept }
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
  { the value comes from the command line and not from a default }
  if I >= 0 then
    FItems[I].IsSet := True;
end;

function TParsedArguments.GetData(const Name: string): TArgData;
var
  I: Integer;
begin
  I := FindIndex(Name);
  if I < 0 then
    { a missing name gives None }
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
  { not there: also remove an old value }
  if not Present then
  begin
    Delete(Name);
    Exit;
  end;
  { one text is a value, several are a list }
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
  { the values of the subcommand win }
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
  { None gives an empty list }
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
  { the first value of a list stands for all }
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
  { empty or missing: the default }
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
      { the order of the names does not matter }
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
    { names that cannot be written before an = go into a dictionary at the end
      }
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
  { the arguments belong to the parser, the groups only point to them }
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
  { look for options with the same strings }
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
  { the usual case: two options with the same string are a mistake }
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
    { the new option takes the string away from the old one }
    N := IndexOfStr(Other.FNames, Names[I]);
    for K := 0 to High(Other.FNames) do
      if K <> N then
        Push(Kept, Other.FNames[K]);
    Other.FNames := Kept;
    FRoot.UnindexOption(Names[I]);
    { the old option has no string left, so it goes }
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
  { all arguments are in one list of the parser, whatever their group }
  PushArg(FRoot.FActions, A);
  A.FContainer := Self;
  if not A.FOptional then
    Exit;
  for I := 0 to High(A.FNames) do
  begin
    FRoot.IndexOption(A.FNames[I], A);
    { an option that looks like a negative number changes how the parser reads
      numbers }
    M := Re.ReMatch('^-\d+$|^-\d*\.\d+$', A.FNames[I]);
    if M <> nil then
      FRoot.FHasNegativeNumberOptionals := True;
    M.Free;
  end;
end;

procedure TActionsContainer.RemoveAction(A: TArgument);
begin
  { it stays in the list of owned objects and is freed with the parser }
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
  { several names or a dash at the front make an option }
  Optional := (Length(Names) > 1) or CharIn(First, FPrefixChars);
  DestName := Dest;
  if not Optional then
  begin
    if Dest <> '' then
      { DOWNPORT: raise -> error code }
      raise EArgParseError.Create(
        'dest supplied twice for positional argument');
    { the name itself is the place where the value goes }
    DestName := Names[0];
  end
  else
  begin
    { the first long name gives the place for the value }
    LongName := '';
    for I := 0 to High(Names) do
    begin
      C := CharAt(Names[I], 1);
      if not CharIn(C, FPrefixChars) then
        { DOWNPORT: raise -> error code }
        raise EArgParseError.Create('invalid option string ' +
          Quote(Names[I]) + ': must start with a character ' +
          Quote(FPrefixChars));
      { the second character is a prefix character too: a long option }
      if (LongName = '') and CharIn(CharAt(Names[I], Length(C) + 1),
        FPrefixChars) then
        LongName := Names[I];
    end;
    if DestName = '' then
    begin
      { only short names: take the first }
      if LongName = '' then
        LongName := Names[0];
      { lstrip(prefix_chars) }
      { --dry-run becomes dry_run }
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
    { not in any list that would free it }
    Result.Free;
    raise;
  end;
  { the parser frees it }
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

function TActionsContainer.AddArgumentAction(const Names: array of string;
  const ActionName, Dest: string): TArgument;
const
  { those of TArgumentAction, in its order }
  OWN: array[0..9] of string = ('store', 'store_const', 'store_true',
    'store_false', 'append', 'append_const', 'count', 'help', 'version',
    'extend');
var
  I: Integer;
begin
  { a name can also be registered again }
  I := IndexOfStr(FRoot.FActionNames, ActionName);
  if I >= 0 then
    Exit(DoAddArgument(Names, Dest, FRoot.FActionClasses[I]));
  for I := 0 to High(OWN) do
    if OWN[I] = ActionName then
    begin
      Result := DoAddArgument(Names, Dest, TArgument);
      Result.Action := TArgumentAction(I);
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EArgParseError.Create('unknown action "' + ActionName + '"');
end;

procedure TActionsContainer.RegisterType(const Name: string;
  Func: TArgTypeFunc);
var
  I: Integer;
begin
  I := IndexOfStr(FRoot.FTypeNames, Name);
  if I < 0 then
  begin
    I := Length(FRoot.FTypeNames);
    Push(FRoot.FTypeNames, Name);
    SetLength(FRoot.FTypeFuncs, I + 1);
  end;
  FRoot.FTypeFuncs[I] := Func;
end;

procedure TActionsContainer.RegisterAction(const Name: string;
  AClass: TArgumentClass);
var
  I: Integer;
begin
  I := IndexOfStr(FRoot.FActionNames, Name);
  if I < 0 then
  begin
    I := Length(FRoot.FActionNames);
    Push(FRoot.FActionNames, Name);
    SetLength(FRoot.FActionClasses, I + 1);
  end;
  FRoot.FActionClasses[I] := AClass;
end;

function TActionsContainer.AddArgumentGroup(const ATitle, ADescription: string): TArgumentGroup;
begin
  Result := TArgumentGroup.Create(Self, ATitle, ADescription);
  SetLength(FActionGroups, Length(FActionGroups) + 1);
  FActionGroups[High(FActionGroups)] := Result;
end;

function TActionsContainer.AddMutuallyExclusiveGroup(ARequired: Boolean): TMutuallyExclusiveGroup;
begin
  { a group that allows only one of its arguments }
  Result := TMutuallyExclusiveGroup.Create(Self, '', '');
  Result.FOwner := Self;
  Result.FRequired := ARequired;
  { the number is its place in the list of the parser }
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
  { --dry-run and dry_run mean the same }
  Norm := Underscore(Name);
  I := FRoot.FindDefault(Norm);
  if I < 0 then
  begin
    I := Length(FRoot.FDefaultNames);
    Push(FRoot.FDefaultNames, Norm);
    SetLength(FRoot.FDefaultDatas, I + 1);
  end;
  FRoot.FDefaultDatas[I] := Value;
  { also for the arguments that are there already }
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
  { name and value by turns }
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
      { back to the default of the action }
      FRoot.FActions[I].FDefaultSet := False;
    end;
  I := FRoot.FindDefault(Norm);
  if I < 0 then
    Exit;
  { also forget it for arguments that come later }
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
  { the first argument with a default that is not None }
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
  { None is the same as no default }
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
  { all groups work on the lists of the parser }
  FRoot := AContainer.FRoot;
  FTitle := ATitle;
  FDescription := ADescription;
  FPrefixChars := AContainer.FPrefixChars;
  FConflictHandler := AContainer.FConflictHandler;
  FArgumentDefault := AContainer.FArgumentDefault;
  FArgumentDefaultSet := AContainer.FArgumentDefaultSet;
  { every group gets a number of its own }
  FGroupID := FRoot.FNextGroupID;
  Inc(FRoot.FNextGroupID);
end;

procedure TArgumentGroup.AddAction(A: TArgument);
begin
  inherited AddAction(A);
  A.FGroupID := FGroupID;
  { the list of the group is only for the help }
  PushArg(FGroupActions, A);
end;

procedure TArgumentGroup.RemoveAction(A: TArgument);
begin
  inherited RemoveAction(A);
  DropArg(FGroupActions, A);
end;

procedure TMutuallyExclusiveGroup.AddAction(A: TArgument);
begin
  { the owner adds it to the parser; this group remembers it as well }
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
  { subcommands get a parser of the same class }
  FParserClass := TArgumentParserClass(Parent.ClassType);
  FAction := aaParsers;
  FNargs := anParser;
  FDest := ADest;
  { without a name the chosen command is not stored }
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
    { the parsers of the subcommands belong to this object }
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
  { a name can be used only once }
  if IndexOfStr(FMapNames, Name) >= 0 then
    raise EArgumentError.CreateFor(Self, 'conflicting subparser: ' + Name);
  for I := 0 to High(Aliases) do
    if IndexOfStr(FMapNames, Aliases[I]) >= 0 then
      raise EArgumentError.CreateFor(Self, 'conflicting subparser alias: ' +
        Aliases[I]);
  { only commands with a help text are listed one by one }
  if AHelpText <> '' then
  begin
    Choice := TArgument.Create([Name], False);
    PushArg(FChoiceActions, Choice);
    Choice.FDest := Name;
    Choice.FHelp := AHelpText;
    Choice.FMetavar := Name;
    if Length(Aliases) > 0 then
      { the aliases stand behind the name }
      Choice.FMetavar := Name + ' (' + JoinStr(Aliases, ', ') + ')';
  end;
  { the usage of the subcommand starts with that of the main command }
  Result := FParserClass.Create(FProgPrefix + ' ' + Name, ADescription,
    '', '', FParser.FPrefixChars, True, FParser.FAllowAbbrev);
  SetLength(FParsers, Length(FParsers) + 1);
  FParsers[High(FParsers)] := Result;
  Map(Name, Result);
  for I := 0 to High(Aliases) do
    { a repeated alias is one key of the dict }
    if IndexOfStr(FMapNames, Aliases[I]) < 0 then
      Map(Aliases[I], Result);
  { the choices are all names and aliases }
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
  { the first value is the command, the rest belongs to its parser }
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
  { the parser of the command reads the rest }
  Sub := FMapParsers[I].ParseKnownArgs(Rest);
  try
    Namespace.MergeFrom(Sub);
    { what it does not know is reported by the main parser }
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
  { everything in a section is indented one step }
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
  { a section without content is left out, with its heading }
  if Body = '' then
    Exit('');
  { empty lines around it; too many of them are removed at the end }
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
  { leave two columns free at the right edge }
  if Width = 0 then
    Width := TerminalColumns - 2;
  FProg := AProg;
  FIndentIncrement := IndentIncrement;
  { at least 20 columns are for the help texts }
  Room := Width - 20;
  if Room < IndentIncrement * 2 then
    Room := IndentIncrement * 2;
  FMaxHelpPosition := MaxHelpPosition;
  if FMaxHelpPosition > Room then
    FMaxHelpPosition := Room;
  FWidth := Width;
  { the outermost section has no heading }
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
  { the items are only collected here; the text is made at the end }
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
  { the section is an item of the one around it }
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
    { a mark for suppress hides the usage }
    Exit;
  AddUsage(Usage, Actions, Parser);
  { also an empty prefix counts as given }
  FCurrentSection.FItems[High(FCurrentSection.FItems)].HasPrefix := True;
  FCurrentSection.FItems[High(FCurrentSection.FItems)].Prefix := Prefix;
end;

procedure THelpFormatter.AddArgument(A: TArgument);

  procedure Measure(X: TArgument);
  var
    N: Integer;
  begin
    N := TextLen(FormatActionInvocation(X)) + FCurrentIndent;
    { the longest name decides where the help texts start }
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
  { the subcommands stand one step further in }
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
  { at most one empty line between two parts }
  while Pos(#10#10#10, Result) > 0 do
    Result := StringReplace(Result, #10#10#10, #10#10, [rfReplaceAll]);
  Result := StripNewlines(Result) + #10;
end;

function THelpFormatter.FormatUsageItem(const Usage: string;
  const Actions: TArgumentArray; Parser: TArgumentParser;
  const Prefix: string): string;
const
  { one part of the usage: something in round or square brackets, or a word }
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
      { the first line starts with the program name in place of the
        indentation }
      LineLen := TextLen(Prefix) - 1
    else
      LineLen := Length(Indent) - 1;
    for K := 0 to High(Items) do
    begin
      { the part does not fit into the line any more }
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
      { the first line has no indentation, the prefix stands there }
      Lines[First] := Copy(Lines[First], Length(Indent) + 1, MaxInt);
  end;

  function WithProg(const Items: TStringArray): TStringArray;
  begin
    Result := Strings([FProg]);
    PushAll(Result, Items);
  end;

begin
  { a usage text of the program }
  if Usage <> '' then
    Text := FormatProg(Usage, FProg)
  else if Length(Actions) = 0 then
    Text := FProg
  else
  begin
    Optionals := nil;
    Positionals := nil;
    { options come first, then the positional arguments }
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
    { too long for one line }
    if TextLen(Prefix) + TextLen(Text) > TextWidth then
    begin
      OptParts := Re.ReFindAll(PartPattern,
        FormatActionsUsage(Optionals, Parser));
      PosParts := Re.ReFindAll(PartPattern,
        FormatActionsUsage(Positionals, Parser));
      Lines := nil;
      { a short program name: indent up to its end }
      if TextLen(Prefix) + TextLen(FProg) <= 0.75 * TextWidth then
      begin
        Indent := StringOfChar(' ', TextLen(Prefix) + TextLen(FProg) + 1);
        if Length(OptParts) > 0 then
        begin
          GetLines(WithProg(OptParts), True);
          { the positional arguments begin a new line }
          GetLines(PosParts, False);
        end
        else if Length(PosParts) > 0 then
          GetLines(WithProg(PosParts), True)
        else
          Push(Lines, FProg);
      end
      else
      { a long program name gets a line of its own }
      begin
        Indent := StringOfChar(' ', TextLen(Prefix));
        Parts := Copy(OptParts);
        PushAll(Parts, PosParts);
        Push(Lines, FProg);
        GetLines(Parts, False);
        { more than one line: options and positional arguments apart }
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
  { what stands before each argument: a bracket or a bar }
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
    { two groups can meet here }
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
    { are the arguments of the group next to each other in the list? }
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
    { only then can they be shown as a group }
    if not Same then
      Continue;
    Shown := 0;
    for J := 0 to High(G.FGroupActions) do
    begin
      PushArg(GroupActions, G.FGroupActions[J]);
      { hidden arguments are not shown }
      if not G.FGroupActions[J].HelpSuppressed then
        Inc(Shown);
    end;
    if Shown = 0 then
      Continue;
    { square brackets: may be left out; round ones: one is needed }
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
    { a bar between two arguments }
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
    { a hidden argument takes its bar with it }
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
      { the group has brackets already }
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
      { an option in brackets may be left out }
      if not A.Required and (IndexOfArg(GroupActions, A) < 0) then
        Part := '[' + Part + ']';
    end;
    Parts[I] := Part;
  end;

  Result := '';
  First := 0;
  { put everything together, with one more round for the last bracket }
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
  { no space inside of brackets, and no empty brackets }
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
  { texts without the name need no formatting, so a lone % does no harm there
    }
  if Pos('%(prog)', T) > 0 then
    T := FormatProg(T, FProg);
  Width := FWidth - FCurrentIndent;
  { a terminal that is too narrow still gets 11 columns }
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
  { the column where the help text starts }
  HelpPosition := FActionMaxLength + 2;
  if HelpPosition > FMaxHelpPosition then
    HelpPosition := FMaxHelpPosition;
  HelpWidth := FWidth - HelpPosition;
  if HelpWidth < 11 then
    HelpWidth := 11;
  { the room for the name }
  ActionWidth := HelpPosition - FCurrentIndent - 2;
  Header := FormatActionInvocation(A);
  IndentFirst := 0;
  { only the name }
  if A.HelpText = '' then
    Header := StringOfChar(' ', FCurrentIndent) + Header + #10
  { the name fits: the help starts in the same line }
  else if TextLen(Header) <= ActionWidth then
    Header := StringOfChar(' ', FCurrentIndent) + Header +
      StringOfChar(' ', ActionWidth - TextLen(Header) + 2)
  else
  { the name is too long: the help starts in the next line }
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
      { all other lines start in the column of the help }
      for I := 1 to High(Lines) do
        Result := Result + StringOfChar(' ', HelpPosition) + Lines[I] + #10;
    end;
  end
  { a help text of only spaces }
  else if Header[Length(Header)] <> #10 then
    Result := Result + #10;
  Inc(FCurrentIndent, FIndentIncrement);
  { the subcommands follow }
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
  { names for each value, given by the program }
  if Length(A.Metavars) > 0 then
    Exit(A.Metavars);
  if A.Metavar <> '' then
    S := A.Metavar
  { the choices in braces }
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
  { -v, --verbose }
  if A.TakesNothing then
    Exit(JoinStr(A.Names, ', '));
  Args := FormatArgs(A, GetDefaultMetavarForOptional(A));
  Result := '';
  { -f FILE, --file FILE }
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
  { a fixed number: the name so many times }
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
  { a suppressed value cannot be used in a help text }
  begin
    if IsSuppress(V) then
      Exit;
    Push(Params.Keys, Name);
    SetLength(Params.Values, Length(Params.Values) + 1);
    Params.Values[High(Params.Values)] := V;
  end;

begin
  { everything that a help text can use, as in %(default)s }
  Params := Json.JsonObject(nil, []);
  if A.Optional then
    Add('option_strings', StringList(A.Names))
  else
    Add('option_strings', Json.JsonArray([]));
  Add('dest', Json.JsonString(A.Dest));
  Add('nargs', NargsData(A));
  { these actions have a const of their own }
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
  { the same indentation for all lines }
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
{ the lines stay as they are, only indented }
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
    { the lines stay as they are }
    Result := SplitTextLines(Text, False);
end;

function TArgumentDefaultsHelpFormatter.GetHelpString(A: TArgument): string;
var
  Count: Integer;
begin
  Result := A.HelpText;
  { not when the text shows the default already, or there is none }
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
  { the parser is the root of all its groups }
  FRoot := Self;
  FProg := AProg;
  if FProg = '' then
    { the name of the program that runs }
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
  FExitOnError := True;
  FFormatterClass := THelpFormatter;
  { the help texts start in column 24 at the latest }
  FMaxHelpPosition := 24;
  FIndentIncrement := 2;
  { these two groups are always there and are left out of the help when empty
    }
  FPositionals := AddArgumentGroup('positional arguments');
  FOptionals := AddArgumentGroup('options');
  if FAddHelp then
  begin
    C := '-';
    { the help option uses the first prefix character when the dash is not
      allowed }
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
  { groups first, then every argument that this parser made }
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
  { the string belongs to another option now }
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
  { close the gap in both lists }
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
  { an argument without a group goes into one of the two standard groups }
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

  { remember for each argument of the parent where it goes }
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
  { the title finds the group, so it must be unique }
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
    { a group with the same title takes the arguments }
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
    { the exclusive group may stand in one of the groups }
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
  { the arguments are shared: the parent must live as long as this parser }
  for I := 0 to High(GroupOf) do
    if GroupOf[I] <> nil then
      GroupOf[I].AddAction(Parent.FActions[I])
    else
      AddAction(Parent.FActions[I]);
  { the defaults of the parent win }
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
  { only once in a parser }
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
    { without a title among the positional arguments }
    FSubparsersGroup := FPositionals;
  Result := TSubparsers.CreateFor(Self, Dest, Required, HelpText, Metavar);
  PushArg(FOwned, Result);
  Result.FProgPrefix := AProg;
  { the usage of the main parser up to here is the start of that of the
    commands }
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
{ checked here and not when added, because the properties are set later }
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
    { one section for each group; empty ones disappear }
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
  { a line is one argument; override this to split it }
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
    { only arguments with the prefix name a file }
    if not CharIn(CharAt(ArgStrings[I], 1), FFromFilePrefixChars) then
    begin
      Push(Result, ArgStrings[I]);
      Continue;
    end;
    Text := '';
    try
      { the name without the prefix }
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
    { the file can name other files }
    PushAll(Result, ReadArgsFromFiles(Args));
  end;
end;

function TArgumentParser.NargsPattern(A: TArgument): string;
var
  Count: Integer;
begin
  Result := '';
  case A.NargsOf(Count) of
    { a positional argument may have a -- around it, an option may not }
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
      { the command first, then anything }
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
  { the letters stand for the arguments: A for a value, O for an option }
  M := Re.ReMatch(NargsPattern(A), Pattern);
  if M <> nil then
  begin
    Result := Length(M.Group(1));
    M.Free;
    Exit;
  end;
  { not enough values }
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
  { first try all positional arguments, then one less each time }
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
      { the length of each group is the number of values }
      Result[J] := Length(M.Group(J + 1));
    Last := M.EndOf(0);
    M.Free;
    { an option follows: arguments that took nothing here can still get their
      values after it }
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
  { --file=name has its value attached }
  HasEquals := PartitionEquals(S, Prefix, Arg);
  N := Length(CharAt(S, 1));
  { a long option: the start of its name is enough }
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
  { the prefix and one character }
  Inc(N, Length(CharAt(S, N + 1)));
  for I := 0 to High(FOptionStrings) do
    { -fname: the rest is the value, or more short options }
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
  { no prefix character, so it is a value }
  if not CharIn(First, FPrefixChars) then
    Exit;
  I := FindOptionString(S);
  { the whole string is a known option }
  if I >= 0 then
  begin
    PushTuple(Tuples, FOptionActions[I], S, False, False, '');
    Exit(True);
  end;
  { a dash alone is a value, often standard input }
  if First = S then
    Exit;
  { a known option and its value in one string }
  if PartitionEquals(S, Head, Arg) then
  begin
    I := FindOptionString(Head);
    if I >= 0 then
    begin
      PushTuple(Tuples, FOptionActions[I], Head, True, True, Arg);
      Exit(True);
    end;
  end;
  { the start of an option, or short options together }
  Tuples := GetOptionTuples(S);
  { more than one is reported later, when the option is used }
  if Length(Tuples) > 0 then
    Exit(True);
  { a negative number is a value, as long as no option looks like one }
  M := Re.ReMatch('^-\d+$|^-\d*\.\d+$', S);
  if M <> nil then
  begin
    M.Free;
    if not FHasNegativeNumberOptionals then
      Exit;
  end;
  { with a space in it, it is probably a value }
  if Pos(' ', S) > 0 then
    Exit;
  { an option that nobody knows }
  PushTuple(Tuples, nil, S, False, False, '');
  Result := True;
end;

{ ---- values ---- }

function TArgumentParser.GetValue(A: TArgument; const S: string): TArgData;
var
  Name: string;
  I: Integer;

  procedure Invalid;
  begin
    Name := TypeNameOf(A);
    if Name = '' then
      Name := 'str';
    { a text has no __name__, so its repr is shown }
    if A.RegisteredType <> '' then
      Name := Quote(A.RegisteredType);
    { DOWNPORT: raise -> error code }
    raise EArgumentError.CreateFor(A, 'invalid ' + Name + ' value: ' +
      Quote(S));
  end;

begin
  Result := Json.JsonNull;
  if A.RegisteredType <> '' then
  begin
    { an argument of a parent: this parser looks in its own registry }
    I := IndexOfStr(FTypeNames, A.RegisteredType);
    if I < 0 then
      { DOWNPORT: raise -> error code }
      raise EArgumentError.CreateFor(A, Quote(A.RegisteredType) +
        ' is not callable');
  end;
  try
    if A.RegisteredType <> '' then
      Result := FTypeFuncs[I](S)
    else
      Result := A.ConvertText(S);
  { all errors of the conversion become errors of the argument }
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
  { without choices everything is allowed }
  if (Length(A.Choices) = 0) and (A.Action <> aaParsers) then
    Exit;
  for I := 0 to High(A.Choices) do
  begin
    { a type of the program: compare the texts }
    if Assigned(A.TypeFunc) or (A.RegisteredType <> '') or (A.ClassType <> TArgument) then
    begin
      if StringX.PythonStrOf(V) = A.Choices[I] then
        Exit;
      Continue;
    end;
    { else compare after the conversion, so that 01 is found among 1, 2, 3 }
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
  { the value was left out }
  if (Length(ArgStrings) = 0) and (Kind = anOptional) then
  begin
    { a positional argument takes its default, an option its const }
    if not A.Optional then
      Result := A.DefaultData
    else if A.ConstSet then
      Result := A.ConstData
    else
      Result := Json.JsonNull;
    Suppressed := IsSuppress(Result);
    { a default text is converted like a typed one }
    if (Result.Kind = jkString) and not Suppressed then
    begin
      Result := GetValue(A, Result.StringValue);
      CheckValue(A, Result);
    end;
  end
  { nothing given for a list: the default or an empty list }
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
  { one value, not a list }
  else if (Length(ArgStrings) = 1) and (Kind in [anOne, anOptional]) then
  begin
    Result := GetValue(A, ArgStrings[0]);
    CheckValue(A, Result);
  end
  { this argument is switched off }
  else if Kind = anSuppress then
  begin
    Result := Json.JsonNull;
    Suppressed := True;
  end
  else
  begin
    { everything else gives a list }
    Result := Json.JsonArray([]);
    for I := 0 to High(ArgStrings) do
      PushData(Result, GetValue(A, ArgStrings[I]));
    { only the command must be one of the choices }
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
    { for the check of the required arguments }
    if IndexOfArg(SeenActions, A) < 0 then
      PushArg(SeenActions, A);
    Values := GetValues(A, Args, Suppressed);
    { a positional argument without a value only sets its default }
    Given := A.Optional or (Length(Args) > 0);
    if Given then
    begin
      if IndexOfArg(SeenNonDefault, A) < 0 then
        PushArg(SeenNonDefault, A);
      { no other argument of its exclusive group may have been given }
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
    { nothing to store }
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
    { the start of a name fits several options }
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
    { the actions to take, done only when the whole argument was read }
    Takes := nil;
    while True do
    begin
      { an unknown option is kept for the caller }
      if T.Action = nil then
      begin
        Push(Extras, ArgStrings[StartIndex]);
        ExtrasPattern := ExtrasPattern + 'O';
        Exit(StartIndex + 1);
      end;
      { a value is attached to the option }
      if T.HasArg then
      begin
        ArgCount := MatchArgument(T.Action, 'A');
        N := Length(CharAt(T.OptionString, 1));
        { the option takes no value, so the rest can be more short options, as
          in -xvf }
        if (ArgCount = 0) and (T.ExplicitArg <> '') and
          not CharIn(CharAt(T.OptionString, N + 1), FPrefixChars) then
        begin
          { more single-dash options in the same argument }
          if T.HasEquals or CharIn(CharAt(T.ExplicitArg, 1), FPrefixChars) then
            Ignored;
          Add(nil);
          C := CharAt(T.OptionString, 1);
          { the next character as an option }
          T.OptionString := C + CharAt(T.ExplicitArg, 1);
          K := FindOptionString(T.OptionString);
          if K >= 0 then
          begin
            { go on with the rest of the characters }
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
            { not an option: the rest is unknown }
            Push(Extras, C + T.ExplicitArg);
            ExtrasPattern := ExtrasPattern + 'O';
            Result := StartIndex + 1;
            Break;
          end;
        end
        { the rest is the value }
        else if ArgCount = 1 then
        begin
          Result := StartIndex + 1;
          Add(Strings([T.ExplicitArg]));
          Break;
        end
        else
          { a long option that takes no value }
          Ignored;
      end
      else
      begin
        { the values are in the arguments that follow }
        ArgCount := MatchArgument(T.Action,
          Copy(Pattern, StartIndex + 2, MaxInt));
        Result := StartIndex + 1 + ArgCount;
        Add(Slice(ArgStrings, StartIndex + 1, Result));
        Break;
      end;
    end;
    { now take the actions in their order }
    for K := 0 to High(Takes) do
      TakeAction(Takes[K].A, Takes[K].Args, Takes[K].OptionString);
  end;

  { args.remove('--') }
  procedure RemoveDashes(var Args: TStringArray);
  var
    K, At: Integer;
  begin
    { only the first one goes }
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
    { as many positional arguments as can be filled now }
    Counts := MatchArgumentsPartial(Positionals,
      Copy(Pattern, StartIndex + 1, MaxInt));
    Result := StartIndex;
    for K := 0 to High(Counts) do
    begin
      A := Positionals[K];
      Args := Slice(ArgStrings, Result, Result + Counts[K]);
      { the -- only ends the options and is no value, except for the remainder
        }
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
    { the others wait for more values }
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
    { after the -- everything is a value }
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

  { seen at all, and given with a value of their own }
  SeenActions := nil;
  SeenNonDefault := nil;
  Positionals := PositionalActions;
  Extras := nil;
  ExtrasPattern := '';
  StartIndex := 0;
  { by turns the values up to the next option, and the option }
  while StartIndex <= MaxOption do
  begin
    { where the next option stands }
    NextOption := StartIndex;
    while Options[NextOption] = nil do
      Inc(NextOption);
    { intermixed parsing leaves the values for later }
    if not Intermixed and (StartIndex <> NextOption) then
    begin
      StopIndex := ConsumePositionals(StartIndex);
      if StopIndex > StartIndex then
      begin
        { it took some; look again from there }
        StartIndex := StopIndex;
        Continue;
      end;
      StartIndex := StopIndex;
    end;
    { values that no argument wanted }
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
    { the values after the last option }
    StopIndex := ConsumePositionals(StartIndex);
    PushAll(Extras, Slice(ArgStrings, StopIndex, Length(ArgStrings)));
  end
  else
  begin
    { only now the values, from all places in the command line }
    PushAll(Extras, Slice(ArgStrings, StartIndex, Length(ArgStrings)));
    ExtrasPattern := ExtrasPattern + Copy(Pattern, StartIndex + 1, MaxInt);
    ArgStrings := nil;
    for I := 0 to High(Extras) do
      if ExtrasPattern[I + 1] <> 'O' then
        Push(ArgStrings, Extras[I]);
    { the same pattern without the options }
    Pattern := StringReplace(ExtrasPattern, 'O', '', [rfReplaceAll]);
    StopIndex := ConsumePositionals(0);
    { what the positionals took is no longer an extra }
    Kept := nil;
    for I := 0 to High(Extras) do
      { values that were used, from the front }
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
    { it got its value above }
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
    { a default text is converted only now, because it may be wrong and not
      needed }
    D := A.DefaultData;
    if (D.Kind <> jkString) or not Namespace.Has(A.Dest) or
      Namespace.IsSet(A.Dest) then
      Continue;
    V := Namespace.GetData(A.Dest);
    { still the default that was set at the start }
    if (V.Kind = jkString) and (V.StringValue = D.StringValue) then
      Namespace.SetData(A.Dest, GetValue(A, D.StringValue));
  end;
  { DOWNPORT: raise -> error code }
  if Length(Missing) > 0 then
    raise EArgumentError.CreateFor(nil,
      'the following arguments are required: ' + JoinStr(Missing, ', '));

  { a required group needs one of its arguments }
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
    { these take everything that follows, so they cannot be mixed }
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
    { first all defaults, so that every name exists }
    for I := 0 to High(FActions) do
      if (FActions[I].Dest <> ARG_SUPPRESS) and
        not Result.Has(FActions[I].Dest) then
      begin
        D := FActions[I].DefaultData;
        if not IsSuppress(D) then
          Result.SetData(FActions[I].Dest, D);
      end;
    { then the ones from set_defaults }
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
        { the message shows the usage of the subcommand }
        if FExitOnError and not E.Exits then
        begin
          E.UsageText := FormatUsage;
          E.Prog := FProg;
          E.Exits := True;
        end;
        raise;
      end;
    end;
    { what the subcommand did not know }
    PushAll(Result.FUnknown, Result.FUnrecognized);
    Result.FUnrecognized := nil;
  except
    { only free what was made here }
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
  E.Exits := True;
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
  { make the text before the values are freed }
  Rest := JoinStr(Result.Unknown, ' ');
  if Namespace = nil then
    FreeAndNil(Result);
  Rest := 'unrecognized arguments: ' + Rest;
  if not FExitOnError then
    { DOWNPORT: raise -> error code }
    raise EArgumentError.CreateFor(nil, Rest);
  Error(Rest);
end;

function TArgumentParser.ParseArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
begin
  Result := DoParseAll(ArgList, Namespace, False);
end;

function TArgumentParser.ParseKnownArgs(const ArgList: TStringArray;
  Namespace: TParsedArguments): TParsedArguments;
{ the arguments nobody knows stay in Unknown }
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
  { parameter 0 is the program itself }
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
    { help and version are normal output and end the program well }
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
    { a wrong command line: the error output and exit code 2, as in Python }
    on E: EArgumentError do
    begin
      { ExitOnError is False: for the program to handle }
      if not E.Exits then
        raise;
      Write(ErrOutput, E.StderrText);
      Halt(2);
    end;
  end;
end;

end.
