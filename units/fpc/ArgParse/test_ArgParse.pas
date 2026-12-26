program test_ArgParse;

{ Console test runner for ArgParse. Goldens from real CPython 3.12
  argparse output + behaviour on 2026-12-10. Known-answer, empty,
  singleton, boundary, invalid, round-trip + documented adaptations.
  The parsers, command lines and answers of argparse_goldens.inc come from
  CPython 3.12.13 (src/argparse_goldens.py).
  Build: fpc test_ArgParse.pas; exits 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, Json, StringX, ArgParse;

{$I argparse_goldens.inc}

var PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then Inc(PassCount)
  else begin Inc(FailCount); WriteLn('FAIL: ', What); end;
end;

procedure CheckStr(const Expected, Actual, What: string);
begin
  if Expected = Actual then Inc(PassCount)
  else
  begin
    Inc(FailCount); WriteLn('FAIL: ', What);
    WriteLn('--- expected ---'); WriteLn(Expected);
    WriteLn('--- actual ---'); WriteLn(Actual); WriteLn('---');
  end;
end;

procedure CheckInt(const Expected, Actual: Int64; const What: string);
begin
  if Expected = Actual then Inc(PassCount)
  else begin Inc(FailCount); WriteLn('FAIL: ', What, ' expected ', Expected, ' got ', Actual); end;
end;

procedure CheckBool(Expected, Actual: Boolean; const What: string);
begin Check(Expected = Actual, What); end;

procedure CheckList(const Expected: array of string; const Actual: TStringArray;
  const What: string);
var I: Integer; Ok: Boolean;
begin
  Ok := Length(Expected) = Length(Actual);
  if Ok then for I := 0 to High(Expected) do if Expected[I] <> Actual[I] then Ok := False;
  Check(Ok, What);
  if not Ok then
  begin
    Write(' expected ['); for I := 0 to High(Expected) do begin if I > 0 then Write(','); Write(Expected[I]); end; WriteLn(']');
    Write(' actual   ['); for I := 0 to High(Actual) do begin if I > 0 then Write(','); Write(Actual[I]); end; WriteLn(']');
  end;
end;

procedure CheckRaises(var P: TArgumentParser; const ArgList: TStringArray;
  const What: string);
var R: TParsedArguments;
begin
  R := nil;
  try
    R := P.ParseArgs(ArgList); Inc(FailCount); WriteLn('FAIL: ', What, ' did not raise');
  except
    on E: EArgParseError do Inc(PassCount);
  end;
  R.Free;
end;

function NewParser(const Prog: string = 'p'; const Description: string = ''): TArgumentParser;
begin Result := TArgumentParser.Create(Prog, Description); end;

function Args(const A: array of string): TStringArray; begin Result := Strings(A); end;

procedure TestSimpleHelp;
const
  Expected =
    'usage: prog [-h] [-f FOO] [-v] [--count COUNT] infile [outfile]' + #10 +
    '' + #10 + 'Demo.' + #10 + '' + #10 +
    'positional arguments:' + #10 +
    '  infile             input' + #10 + '  outfile            output' + #10 + '' + #10 +
    'options:' + #10 +
    '  -h, --help         show this help message and exit' + #10 +
    '  -f FOO, --foo FOO  foo help' + #10 +
    '  -v, --verbose      verbose' + #10 + '  --count COUNT      count' + #10;
var P: TArgumentParser; A: TArgument;
begin
  P := TArgumentParser.Create('prog', 'Demo.');
  A := P.AddArgument(['-f','--foo']); A.HelpText := 'foo help';
  A := P.AddArgument(['-v','--verbose']); A.Action := aaStoreTrue; A.HelpText := 'verbose';
  A := P.AddArgument(['--count']); A.ArgType := atInteger; A.DefaultValue := '1'; A.DefaultSet := True; A.HelpText := 'count';
  A := P.AddArgument('infile'); A.HelpText := 'input';
  A := P.AddArgument('outfile'); A.Nargs := anOptional; A.HelpText := 'output';
  CheckStr(Expected, P.FormatHelp, 'CPython 3.12 simple help byte-exact');
  P.Free;
end;

procedure TestNargsHelp;
const
  Expected =
    'usage: p [-h] [--mode {a,b,c}] [--tag TAG] [-q] N [N ...]' + #10 + '' + #10 +
    'positional arguments:' + #10 + '  N               numbers' + #10 + '' + #10 +
    'options:' + #10 + '  -h, --help      show this help message and exit' + #10 +
    '  --mode {a,b,c}  mode' + #10 + '  --tag TAG       tags' + #10 + '  -q              quiet' + #10;
var P: TArgumentParser; A: TArgument;
begin
  P := NewParser('p');
  A := P.AddArgument('nums'); A.Nargs := anOneOrMore; A.ArgType := atInteger; A.Metavar := 'N'; A.HelpText := 'numbers';
  A := P.AddArgument('--mode'); A.Choices := Strings(['a','b','c']); A.DefaultValue := 'a'; A.DefaultSet := True; A.HelpText := 'mode';
  A := P.AddArgument('--tag'); A.Action := aaAppend; A.HelpText := 'tags';
  A := P.AddArgument('-q'); A.Action := aaCount; A.DefaultValue := '0'; A.DefaultSet := True; A.HelpText := 'quiet';
  CheckStr(Expected, P.FormatHelp, 'CPython 3.12 nargs/choices/actions help byte-exact'); P.Free;
end;

procedure TestSubparsersHelpAndParsing;
const
  Expected =
    'usage: p [-h] (--foo | --bar) {run,stop} ...' + #10 + '' + #10 +
    'positional arguments:' + #10 + '  {run,stop}  subcommands' + #10 +
    '    run       run it' + #10 + '    stop      stop it' + #10 + '' + #10 +
    'options:' + #10 + '  -h, --help  show this help message and exit' + #10 +
    '  --foo' + #10 + '  --bar' + #10;
var P: TArgumentParser; A: TArgument; G: TMutuallyExclusiveGroup; S: TSubparsers; Run: TArgumentParser; R: TParsedArguments;
begin
  P := NewParser('p'); G := P.AddMutuallyExclusiveGroup(True);
  A := G.AddArgument('--foo'); A.Action := aaStoreTrue;
  A := G.AddArgument('--bar'); A.Action := aaStoreTrue;
  S := P.AddSubparsers('command', True, 'subcommands');
  Run := S.AddParser('run', 'run it'); A := Run.AddArgument('target'); A.HelpText := 'target'; S.AddParser('stop', 'stop it');
  CheckStr(Expected, P.FormatHelp, 'CPython 3.12 subparsers + exclusive help byte-exact'); P.Free;

  P := NewParser('p'); S := P.AddSubparsers('command', True, 'subcommands');
  Run := S.AddParser('run', 'run it'); A := Run.AddArgument('target'); A.HelpText := 'target'; S.AddParser('stop', 'stop it');
  Check(Pos('{run,stop} ...', P.FormatUsage) > 0, 'subparsers usage choices');
  R := P.ParseArgs(Args(['run','x'])); CheckStr('run', R.GetString('command'), 'subparser dest'); CheckStr('x', R.GetString('target'), 'subparser child arg'); R.Free;
  CheckRaises(P, Args([]), 'subparser required'); P.Free;

  P := NewParser('p'); S := P.AddSubparsers('cmd', False); Run := S.AddParserAliases('run', Strings(['start']), 'run it');
  { CPython stores the name that was typed }
  R := P.ParseArgs(Args(['start'])); CheckStr('start', R.GetString('cmd'), 'subparser alias'); R.Free; P.Free;
end;

procedure TestPositionalNargs;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := NewParser; P.AddArgument('x'); P.AddArgument('y'); R := P.ParseArgs(Args(['a','b']));
  CheckStr('a', R.GetString('x'), 'positional one x'); CheckStr('b', R.GetString('y'), 'positional one y'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anOptional; A.DefaultValue := 'D'; A.DefaultSet := True;
  R := P.ParseArgs(Args([])); CheckStr('D', R.GetString('x'), 'nargs ? absent default'); R.Free;
  R := P.ParseArgs(Args(['A'])); CheckStr('A', R.GetString('x'), 'nargs ? one'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anOptional; A.ConstValue := 'C'; A.ConstSet := True; A.DefaultValue := 'D'; A.DefaultSet := True;
  R := P.ParseArgs(Args([])); CheckStr('D', R.GetString('x'), 'nargs ? absent default + const'); R.Free;
  R := P.ParseArgs(Args(['A'])); CheckStr('A', R.GetString('x'), 'nargs ? provided'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anZeroOrMore;
  R := P.ParseArgs(Args([])); CheckInt(0, R.ValueCount('x'), 'nargs * empty'); R.Free;
  R := P.ParseArgs(Args(['a','b','c'])); CheckList(['a','b','c'], R.GetList('x'), 'nargs * many'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anZeroOrMore; A.DefaultValue := 'D'; A.DefaultSet := True;
  R := P.ParseArgs(Args([])); CheckStr('D', R.GetRaw('x'), 'nargs * absent default'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anOneOrMore;
  CheckRaises(P, Args([]), 'nargs + empty'); R := P.ParseArgs(Args(['a'])); CheckList(['a'],R.GetList('x'),'nargs + one'); R.Free;
  R := P.ParseArgs(Args(['a','b'])); CheckList(['a','b'],R.GetList('x'),'nargs + many'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anCount; A.NargsCount := 2;
  CheckRaises(P, Args(['a']), 'nargs N too few'); CheckRaises(P, Args(['a','b','c']), 'nargs N too many');
  R := P.ParseArgs(Args(['a','b'])); CheckList(['a','b'],R.GetList('x'),'nargs N exact'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs := anRemainder;
  R := P.ParseArgs(Args(['a','--x','-y','c'])); CheckList(['a','--x','-y','c'],R.GetList('x'),'REMAINDER'); R.Free; P.Free;
end;

procedure TestOptionalNargsAndConversion;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := NewParser; A := P.AddArgument('--x'); A.Nargs := anOptional; A.ConstValue := 'C'; A.ConstSet := True; A.DefaultValue := 'D'; A.DefaultSet := True;
  R := P.ParseArgs(Args([])); CheckStr('D',R.GetString('x'),'optional ? absent'); R.Free;
  R := P.ParseArgs(Args(['--x'])); CheckStr('C',R.GetString('x'),'optional ? no value const'); R.Free;
  R := P.ParseArgs(Args(['--x','A'])); CheckStr('A',R.GetString('x'),'optional ? value'); R.Free;
  R := P.ParseArgs(Args(['--x='])); CheckStr('',R.GetString('x'),'optional ? explicit empty'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Nargs := anOptional; A.ConstValue := '2'; A.ConstSet := True; A.ArgType := atInteger;
  R := P.ParseArgs(Args(['--x'])); CheckInt(2,R.GetInteger('x'),'optional ? converted const'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Nargs := anZeroOrMore;
  R := P.ParseArgs(Args(['--x'])); CheckInt(0,R.ValueCount('x'),'optional * no value'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Nargs := anOneOrMore; A.ArgType := atInteger;
  CheckRaises(P, Args(['--x']), 'optional + no value'); CheckRaises(P, Args(['--x','1','x']), 'optional + invalid int');
  R := P.ParseArgs(Args(['--x','1','2','3'])); CheckList(['1','2','3'],R.GetList('x'),'optional + list raw'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Nargs := anCount; A.NargsCount := 2; A.ArgType := atInteger;
  CheckRaises(P, Args(['--x','1']), 'optional N too few'); CheckRaises(P, Args(['--x','1','x']), 'optional N invalid');
  R := P.ParseArgs(Args(['--x','1','2'])); CheckList(['1','2'],R.GetList('x'),'optional N list'); R.Free; P.Free;
end;

procedure TestActions;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := NewParser;
  A := P.AddArgument('--x'); A.Action := aaStoreConst; A.ConstValue := 'C'; A.ConstSet := True; A.DefaultValue := 'D'; A.DefaultSet := True;
  A := P.AddArgument('--t'); A.Action := aaStoreTrue;
  A := P.AddArgument('--f'); A.Action := aaStoreFalse;
  A := P.AddArgument('--a'); A.Action := aaAppend;
  A := P.AddArgument('--ac'); A.Action := aaAppendConst; A.ConstValue := 'x'; A.ConstSet := True;
  A := P.AddArgument('--e'); A.Action := aaExtend; A.Nargs := anOneOrMore;
  A := P.AddArgument('--b'); A.Action := aaBooleanOptional; A.DefaultValue := 'true'; A.DefaultSet := True;
  R := P.ParseArgs(Args(['--x','--t','--f','--a','1','--a','2','--ac','--ac','--e','3','4','--no-b']));
  CheckStr('C',R.GetString('x'),'store_const'); CheckBool(True,R.GetBoolean('t'),'store_true'); CheckBool(False,R.GetBoolean('f'),'store_false');
  CheckList(['1','2'],R.GetList('a'),'append'); CheckList(['x','x'],R.GetList('ac'),'append_const'); CheckList(['3','4'],R.GetList('e'),'extend'); CheckBool(False,R.GetBoolean('b'),'BooleanOptionalAction no'); R.Free;
  R := P.ParseArgs(Args(['--b'])); CheckBool(True,R.GetBoolean('b'),'BooleanOptionalAction yes'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument(['-v','--verbose']); A.Action := aaCount; A.DefaultValue := '0'; A.DefaultSet := True;
  R := P.ParseArgs(Args([])); CheckInt(0,R.GetInteger('verbose'),'count absent'); R.Free;
  R := P.ParseArgs(Args(['-v','-v','-v'])); CheckInt(3,R.GetInteger('verbose'),'count repeated'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Action := aaAppendConst; A.ConstValue := 'x'; A.ConstSet := True; A.DefaultValue := 'D'; A.DefaultSet := True;
  R := P.ParseArgs(Args(['--x'])); CheckList(['D','x'],R.GetList('x'),'append_const + default'); R.Free; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Action := aaVersion; A.VersionText := 'p 1.0';
  try P.ParseArgs(Args(['--x'])).Free; Inc(FailCount); WriteLn('FAIL version did not raise'); except on V: EArgParseVersion do CheckStr('p 1.0',V.Message,'version'); end; P.Free;

  P := NewParser; A := P.AddArgument('--x'); A.Action := aaHelp;
  Check(A.Action = aaHelp, 'help action configured');
  try P.ParseArgs(Args(['--x'])).Free; Inc(FailCount); WriteLn('FAIL help action did not raise'); except on H: EArgParseHelp do Check(Pos('usage:',H.Message)=1,'help action'); end; P.Free;
end;

procedure TestMatching;
var P: TArgumentParser; R: TParsedArguments;
begin
  P := NewParser; P.AddArgument(['-f','--foo','-F']); R := P.ParseArgs(Args(['-f','x'])); CheckStr('x',R.GetString('foo'),'short alias'); R.Free;
  R := P.ParseArgs(Args(['-F','x'])); CheckStr('x',R.GetString('foo'),'short case alias'); R.Free;
  R := P.ParseArgs(Args(['--foo','x'])); CheckStr('x',R.GetString('foo'),'long'); R.Free;
  R := P.ParseArgs(Args(['--foo=x'])); CheckStr('x',R.GetString('foo'),'long equals'); R.Free;
  R := P.ParseArgs(Args(['--fo','x'])); CheckStr('x',R.GetString('foo'),'unambiguous abbreviation'); R.Free;
  R := P.ParseArgs(Args(['-fx'])); CheckStr('x',R.GetString('foo'),'short attached'); R.Free;
  R := P.ParseArgs(Args(['-f=x'])); CheckStr('x',R.GetString('foo'),'short attached equals'); R.Free; P.Free;

  P := NewParser; P.AddArgument('--foo'); P.AddArgument('--force'); CheckRaises(P, Args(['--f','x']), 'ambiguous abbreviation'); P.Free;
  P := NewParser; P.AddArgument('--foo'); P.AllowAbbrev := False; CheckRaises(P, Args(['--fo','x']), 'allow_abbrev=false'); P.Free;
end;

procedure TestShortClusters;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := NewParser; A:=P.AddArgument('-a');A.Action:=aaStoreTrue;A:=P.AddArgument('-b');A.Action:=aaStoreTrue;A:=P.AddArgument('-c');A.Action:=aaStoreTrue;
  R := P.ParseArgs(Args(['-abc'])); CheckBool(True,R.GetBoolean('a'),'cluster a');CheckBool(True,R.GetBoolean('b'),'cluster b');CheckBool(True,R.GetBoolean('c'),'cluster c');R.Free;P.Free;
  P := NewParser; A:=P.AddArgument('-n');A.ArgType:=atInteger;
  R := P.ParseArgs(Args(['-n5'])); CheckInt(5,R.GetInteger('n'),'-n5');R.Free;
  R := P.ParseArgs(Args(['-n=5'])); CheckInt(5,R.GetInteger('n'),'-n=5');R.Free;
  R := P.ParseArgs(Args(['-n','5'])); CheckInt(5,R.GetInteger('n'),'-n 5');R.Free;P.Free;
end;

procedure TestDefaultsRequiredChoicesTypes;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := NewParser; A := P.AddArgument('--x'); A.DefaultValue := 'x'; A.DefaultSet := True; R := P.ParseArgs(Args([])); CheckStr('x',R.GetString('x'),'default');R.Free;P.Free;
  P := NewParser; P.SetDefault('x','x'); R := P.ParseArgs(Args([])); CheckStr('x',R.GetString('x'),'SetDefault');R.Free;P.Free;
  P := NewParser; P.AddArgument('--x'); P.SetDefault('x','x'); CheckStr('x',P.GetDefault('x'),'GetDefault'); P.SetDefaultSuppress('x'); R:=P.ParseArgs(Args([])); CheckBool(False,R.Has('x'),'SUPPRESS output');R.Free;P.Free;
  P := NewParser; P.SetArgumentDefault('x'); P.AddArgument('--a'); P.AddArgument('--b'); R:=P.ParseArgs(Args([])); CheckStr('x',R.GetString('a'),'argument_default a');CheckStr('x',R.GetString('b'),'argument_default b');R.Free;P.Free;
  P := NewParser; P.SetArgumentDefaultSuppress; P.AddArgument('--a'); R:=P.ParseArgs(Args([])); CheckBool(False,R.Has('a'),'argument_default SUPPRESS');R.Free;P.Free;

  P := NewParser; A:=P.AddArgument('--x');A.Required := True; CheckRaises(P,Args([]),'required optional absent'); CheckRaises(P,Args(['--x']),'required optional no value'); P.Free;
  P := NewParser; A:=P.AddArgument('--x');A.Action:=aaStoreTrue;A.Required:=True; R:=P.ParseArgs(Args(['--x']));CheckBool(True,R.GetBoolean('x'),'required flag');R.Free;CheckRaises(P,Args([]),'required flag absent');P.Free;

  P := NewParser; A := P.AddArgument('x'); A.Nargs:=anOptional; CheckBool(False,A.Required,'nargs ? relaxed required'); P.Free;
  P := NewParser; A := P.AddArgument('x'); A.Nargs:=anZeroOrMore; CheckBool(False,A.Required,'nargs * relaxed required'); P.Free;
  P := NewParser; A := P.AddArgument('x'); A.Nargs:=anRemainder; CheckBool(False,A.Required,'REMAINDER relaxed required'); P.Free;

  P := NewParser; A:=P.AddArgument('--mode');A.Choices:=Strings(['a','b']); CheckRaises(P,Args(['--mode','x']),'choice invalid'); CheckRaises(P,Args(['--mode','A']),'choice case'); R:=P.ParseArgs(Args(['--mode','a']));CheckStr('a',R.GetString('mode'),'choice ok');R.Free;P.Free;

  P := NewParser; A:=P.AddArgument('--x');A.ArgType:=atInteger; CheckRaises(P,Args(['--x','x']),'int invalid'); CheckRaises(P,Args(['--x','1.5']),'int fractional'); CheckRaises(P,Args(['--x','']),'int empty'); R:=P.ParseArgs(Args(['--x','-1']));CheckInt(-1,R.GetInteger('x'),'int negative');R.Free; R:=P.ParseArgs(Args(['--x','1_000']));CheckInt(1000,R.GetInteger('x'),'int underscore');R.Free;P.Free;

  P := NewParser; A:=P.AddArgument('--x');A.ArgType:=atDouble; CheckRaises(P,Args(['--x','x']),'float invalid'); R:=P.ParseArgs(Args(['--x','1e3']));Check(Abs(R.GetFloat('x')-1000.0)<1e-9,'float exponent');R.Free;R:=P.ParseArgs(Args(['--x','Infinity']));CheckBool(True,IsInfinite(R.GetFloat('x')),'float infinity');R.Free;R:=P.ParseArgs(Args(['--x','NaN']));CheckBool(True,IsNaN(R.GetFloat('x')),'float nan');R.Free;P.Free;
end;

procedure TestUnknownMutexGroupsDestMetavar;
var P: TArgumentParser; A: TArgument; G: TMutuallyExclusiveGroup; G2: TArgumentGroup; R: TParsedArguments;
begin
  P := NewParser; P.AddArgument('--x'); R := P.ParseKnownArgs(Args(['--bogus','a','--x','b'])); CheckStr('b',R.GetString('x'),'known after unknown');R.Free;P.Free;
  P := NewParser; P.AddArgument('--x'); R := P.ParseKnownArgs(Args(['--bogus=a','--x','b'])); CheckStr('b',R.GetString('x'),'known after unknown equals');CheckList(['--bogus=a'],R.Unknown,'unknown equals');R.Free;P.Free;
  P := NewParser; P.AddArgument('--x'); CheckRaises(P,Args(['--bogus=a']),'ParseArgs unknown');P.Free;

  P := NewParser; G:=P.AddMutuallyExclusiveGroup; A:=G.AddArgument('--foo');A.Action:=aaStoreTrue;A:=G.AddArgument('--bar');A.Action:=aaStoreTrue; CheckRaises(P,Args(['--foo','--bar']),'mutex');R:=P.ParseArgs(Args(['--foo']));R.Free;P.Free;
  P := NewParser; G:=P.AddMutuallyExclusiveGroup(True); A:=G.AddArgument('--foo');A.Action:=aaStoreTrue;A:=G.AddArgument('--bar');A.Action:=aaStoreTrue; CheckRaises(P,Args([]),'mutex required');R:=P.ParseArgs(Args(['--bar']));R.Free;P.Free;

  P := NewParser; G2 := P.AddArgumentGroup('advanced','extra'); A:=G2.AddArgument('--x'); Check(Pos('advanced',P.FormatHelp)>0,'argument group title');Check(Pos('extra',P.FormatHelp)>0,'argument group description');P.Free;
  P := NewParser; A:=P.AddArgument('--foo-bar'); CheckStr('foo_bar',A.Dest,'dest underscore');P.Free;
  P := NewParser; A:=P.AddArgument('--x');A.Dest:='y';A.Metavar:='VALUE';Check(Pos('VALUE',P.FormatHelp)>0,'metavar');CheckStr('y',A.Dest,'dest');P.Free;
end;

procedure TestPrefixCharsAndDoubleDash;
var P: TArgumentParser; A: TArgument; R: TParsedArguments;
begin
  P := TArgumentParser.Create('p','','','','/'); A:=P.AddArgument('/x'); A.ArgType:=atInteger;
  R:=P.ParseArgs(Args(['/x','1']));CheckInt(1,R.GetInteger('x'),'prefix chars');R.Free;P.Free;
  P := NewParser; P.AddArgument('x'); P.AddArgument('y'); R:=P.ParseArgs(Args(['--','-x','a']));CheckStr('-x',R.GetString('x'),'-- first');CheckStr('a',R.GetString('y'),'-- rest');R.Free;P.Free;
end;

{ ---- the recorded parsers ---- }

type
  TContainers = array of TActionsContainer;

var
  Folder: string;

function Hexa(const Text: string): TArgData;
begin
  if Text = 'bad' then
    raise EArgumentTypeError.Create('no bad here');
  if Copy(Text, 1, 1) = '-' then
    Result := Json.JsonInt(-StrToInt64('$' + Copy(Text, 2, MaxInt)))
  else
    Result := Json.JsonInt(StrToInt64('$' + Text));
end;

type
  { a registered action }
  TShout = class(TArgument)
  public
    procedure Call(Parser: TArgumentParser; Namespace: TParsedArguments;
      const Values: TArgData; const OptionString: string); override;
  end;

procedure TShout.Call(Parser: TArgumentParser; Namespace: TParsedArguments;
  const Values: TArgData; const OptionString: string);
begin
  Namespace.SetData(Dest, Json.JsonString(UpperCase(Values.StringValue) +
    '!'));
end;

function HasKey(const V: TJsonValue; const Key: string;
  out Data: TJsonValue): Boolean;
var
  I: Integer;
begin
  Data := Json.JsonNull;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      Data := V.Values[I];
      Exit(True);
    end;
  Result := False;
end;

function Texts(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := StringX.PythonStrOf(V.Items[I]);
end;

function NewRecorded(const O: TJsonValue): TArgumentParser;
const
  NAMES: array[0..4] of string = ('plain', 'raw', 'rawtext', 'defaults',
    'types');
  CLASSES: array[0..4] of THelpFormatterClass = (THelpFormatter,
    TRawDescriptionHelpFormatter, TRawTextHelpFormatter,
    TArgumentDefaultsHelpFormatter, TMetavarTypeHelpFormatter);
var
  V: TJsonValue;
  I: Integer;
  Prefix: string;
  Help: Boolean;
begin
  Prefix := '-';
  if HasKey(O, 'prefix_chars', V) then
    Prefix := V.StringValue;
  Help := not HasKey(O, 'add_help', V) or V.BoolValue;
  Result := TArgumentParser.Create('', '', '', '', Prefix, Help);
  try
    if HasKey(O, 'prog', V) then
      Result.Prog := V.StringValue;
    if HasKey(O, 'description', V) then
      Result.Description := V.StringValue;
    if HasKey(O, 'epilog', V) then
      Result.Epilog := V.StringValue;
    if HasKey(O, 'usage', V) then
      Result.Usage := V.StringValue;
    if HasKey(O, 'allow_abbrev', V) then
      Result.AllowAbbrev := V.BoolValue;
    if HasKey(O, 'argument_default', V) then
      Result.SetArgumentDefaultData(V);
    if HasKey(O, 'fromfile_prefix_chars', V) then
      Result.FromFilePrefixChars := V.StringValue;
    if HasKey(O, 'exit_on_error', V) then
      Result.ExitOnError := V.BoolValue;
    Result.HelpWidth := 78;
    if HasKey(O, 'width', V) then
      Result.HelpWidth := V.IntValue;
    if HasKey(O, 'place', V) then
      Result.MaxHelpPosition := V.IntValue;
    if HasKey(O, 'indent', V) then
      Result.IndentIncrement := V.IntValue;
    if HasKey(O, 'fmt', V) then
      for I := 0 to High(NAMES) do
        if NAMES[I] = V.StringValue then
          Result.FormatterClass := CLASSES[I];
    if HasKey(O, 'conflict_handler', V) then
      Result.ConflictHandler := V.StringValue;
  except
    Result.Free;
    raise;
  end;
end;

procedure SetNargsText(A: TArgument; const V: TJsonValue);
const
  NAMES: array[0..5] of string = (ARG_OPTIONAL, ARG_ZERO_OR_MORE,
    ARG_ONE_OR_MORE, ARG_REMAINDER, ARG_PARSER, ARG_SUPPRESS);
  KINDS: array[0..5] of TArgumentNargs = (anOptional, anZeroOrMore,
    anOneOrMore, anRemainder, anParser, anSuppress);
var
  I: Integer;
begin
  if V.Kind = jkNumber then
  begin
    A.NargsCount := V.IntValue;
    A.Nargs := anCount;
  end
  else
    for I := 0 to High(NAMES) do
      if NAMES[I] = V.StringValue then
        A.Nargs := KINDS[I];
end;

procedure AddRecorded(C: TActionsContainer; const Names: TStringArray;
  const Kw: TJsonValue);
const
  ACTIONS: array[0..10] of string = ('store', 'store_const', 'store_true',
    'store_false', 'append', 'append_const', 'count', 'help', 'version',
    'extend', 'boolean');
var
  A: TArgument;
  V, D: TJsonValue;
  I: Integer;
  Own: Boolean;
begin
  HasKey(Kw, 'dest', D);
  { a name of RegisterAction, or one that nobody knows }
  Own := False;
  if HasKey(Kw, 'action', V) then
    for I := 0 to High(ACTIONS) do
      if ACTIONS[I] = V.StringValue then
        Own := True;
  if (V.Kind = jkString) and (not Own or (V.StringValue = 'store')) then
    A := C.AddArgumentAction(Names, V.StringValue, D.StringValue)
  else if HasKey(Kw, 'dest', V) then
    A := C.AddArgument(Names, V.StringValue)
  else
    A := C.AddArgument(Names);
  if HasKey(Kw, 'action', V) then
    for I := 0 to High(ACTIONS) do
      if ACTIONS[I] = V.StringValue then
        A.Action := TArgumentAction(I);
  if HasKey(Kw, 'nargs', V) then
    SetNargsText(A, V);
  if HasKey(Kw, 'type', V) and (Copy(V.StringValue, 1, 1) = '@') then
    A.RegisteredType := Copy(V.StringValue, 2, MaxInt)
  else if HasKey(Kw, 'type', V) then
  begin
    A.TypeName := V.StringValue;
    if V.StringValue = 'int' then
      A.ArgType := atInteger
    else if V.StringValue = 'float' then
      A.ArgType := atDouble
    else if V.StringValue = 'bool' then
      A.ArgType := atBoolean
    else if V.StringValue = 'hexa' then
      A.TypeFunc := @Hexa;
  end;
  if HasKey(Kw, 'const', V) then
    A.ConstData := V;
  if HasKey(Kw, 'default', V) then
    A.DefaultData := V;
  if HasKey(Kw, 'choices', V) then
    A.Choices := Texts(V);
  if HasKey(Kw, 'required', V) then
    A.Required := V.BoolValue;
  if HasKey(Kw, 'help', V) then
    A.HelpText := V.StringValue;
  if HasKey(Kw, 'version', V) then
    A.VersionText := V.StringValue;
  if HasKey(Kw, 'metavar', V) then
    if V.Kind = jkArray then
      A.Metavars := Texts(V)
    else
      A.Metavar := V.StringValue;
end;

function RunRecorded(const Made: TContainers; const What: TJsonValue): string;
var
  P: TArgumentParser;
  Kind: string;
  Argv: TStringArray;
  R: TParsedArguments;
  I: Integer;
  Extras: TJsonValue;
begin
  Kind := What.Items[0].StringValue;
  P := Made[What.Items[1].IntValue] as TArgumentParser;
  if Kind = 'help' then
    Exit(P.FormatHelp);
  if Kind = 'usage' then
    Exit(P.FormatUsage);
  Argv := Texts(What.Items[2]);
  if Kind = 'args' then
    R := P.ParseArgs(Argv)
  else if Kind = 'known' then
    R := P.ParseKnownArgs(Argv)
  else if Kind = 'inter' then
    R := P.ParseIntermixedArgs(Argv)
  else
    R := P.ParseKnownIntermixedArgs(Argv);
  Result := R.Repr;
  if Copy(Kind, 1, 5) = 'known' then
  begin
    Extras := Json.JsonArray([]);
    SetLength(Extras.Items, Length(R.Unknown));
    for I := 0 to High(R.Unknown) do
      Extras.Items[I] := Json.JsonString(R.Unknown[I]);
    Result := '(' + Result + ', ' + StringX.PythonReprOf(Extras) + ')';
  end;
  R.Free;
end;

function Recorded(const Spec: TJsonValue): string;
var
  Made: TContainers;
  Owned: array of TArgumentParser;
  Subs: array of TSubparsers;
  Op, V: TJsonValue;
  I, J: Integer;
  Kind, Line: string;
  Required: Boolean;

  procedure Keep(C: TActionsContainer);
  begin
    SetLength(Made, Length(Made) + 1);
    Made[High(Made)] := C;
  end;

  function Text(const Key: string): string;
  var
    W: TJsonValue;
  begin
    HasKey(Op.Items[2], Key, W);
    Result := W.StringValue;
  end;

begin
  Made := nil;
  Owned := nil;
  Subs := nil;
  Result := '';
  try
    try
      for I := 0 to High(Spec.Items[0].Items) do
      begin
        Op := Spec.Items[0].Items[I];
        Kind := Op.Items[0].StringValue;
        if Kind = 'parser' then
        begin
          Keep(NewRecorded(Op.Items[1]));
          SetLength(Owned, Length(Owned) + 1);
          Owned[High(Owned)] := TArgumentParser(Made[High(Made)]);
          Continue;
        end;
        J := Op.Items[1].IntValue;
        if Kind = 'group' then
          Keep(Made[J].AddArgumentGroup(Op.Items[2].StringValue,
            Op.Items[3].StringValue))
        else if Kind = 'mutex' then
          Keep(Made[J].AddMutuallyExclusiveGroup(Op.Items[2].BoolValue))
        else if Kind = 'subs' then
        begin
          Required := HasKey(Op.Items[2], 'required', V) and V.BoolValue;
          SetLength(Subs, Length(Subs) + 1);
          Subs[High(Subs)] := TArgumentParser(Made[J]).AddSubparsersGroup(
            Text('title'), Text('description'), Text('dest'), Required,
            Text('help'), Text('metavar'), Text('prog'));
        end
        else if Kind = 'sub' then
        begin
          Keep(Subs[J].AddParserAliases(Op.Items[2].StringValue,
            Texts(Op.Items[3]), Op.Items[4].StringValue));
          { Python's sub-parsers do not take this from the parent }
          TArgumentParser(Made[High(Made)]).AllowAbbrev := True;
          TArgumentParser(Made[High(Made)]).HelpWidth := 78;
        end
        else if Kind = 'defaults' then
        begin
          for J := 0 to High(Op.Items[2].Keys) do
            Made[Op.Items[1].IntValue].SetDefaultData(Op.Items[2].Keys[J],
              Op.Items[2].Values[J]);
        end
        else if Kind = 'register' then
        begin
          if Op.Items[2].StringValue = 'type' then
            Made[J].RegisterType(Op.Items[3].StringValue, @Hexa)
          else
            Made[J].RegisterAction(Op.Items[3].StringValue, TShout);
        end
        else if Kind = 'parent' then
          TArgumentParser(Made[J]).AddParent(
            TArgumentParser(Made[Op.Items[2].IntValue]))
        else
          AddRecorded(Made[J], Texts(Op.Items[2]), Op.Items[3]);
      end;
      if Length(Spec.Items[1].Items) = 0 then
      begin
        { the mistake shows when the parser is used }
        Owned[0].FormatUsage;
        Exit('no mistake');
      end;
    except
      on E: EArgParseError do
        Exit('X:' + E.Message);
    end;
    for I := 0 to High(Spec.Items[1].Items) do
    begin
      try
        Line := RunRecorded(Made, Spec.Items[1].Items[I]);
      except
        on E: EArgParseHelp do
          Line := '0:' + E.Message;
        on E: EArgParseVersion do
          Line := '0:' + E.Message + #10;
        on E: EArgumentError do
          if E.Exits then
            Line := '2:' + E.StderrText
          else
          begin
            Line := E.ArgumentName;
            if Line = '' then
              Line := 'None';
            Line := 'E:' + Line + '|' + E.BareMessage + '|' + E.Message;
          end;
        on E: EArgParseError do
          Line := 'X:' + E.Message;
      end;
      if I > 0 then
        Result := Result + #0;
      Result := Result + Line;
    end;
  finally
    for I := High(Owned) downto 0 do
      Owned[I].Free;
  end;
end;

procedure TestRecorded;
var
  I: Integer;
  Spec, Got: string;
begin
  for I := 0 to High(ARGPARSE_GOLDENS) do
  begin
    Spec := ARGPARSE_GOLDENS[I, 0];
    try
      Got := Recorded(Json.JsonParse(Spec));
    except
      on E: Exception do
        Got := E.ClassName + ': ' + E.Message;
    end;
    if Got = ARGPARSE_GOLDENS[I, 1] then
      Inc(PassCount)
    else
      CheckStr(StringReplace(ARGPARSE_GOLDENS[I, 1], #0, '|0|',
        [rfReplaceAll]), StringReplace(Got, #0, '|0|', [rfReplaceAll]),
        'recorded ' + IntToStr(I) + ' ' + Spec);
  end;
end;

procedure WriteText(const Name, Text: string);
var
  F: File;
begin
  AssignFile(F, Folder + Name);
  Rewrite(F, 1);
  if Text <> '' then
    BlockWrite(F, Text[1], Length(Text));
  CloseFile(F);
end;

procedure MakeFiles;
begin
  Folder := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'argparse_' +
    IntToStr(GetProcessID) + PathDelim;
  CreateDir(Folder);
  WriteText('FILE1', 'one'#10'two words'#10#10'-a'#13#10'three');
  WriteText('FILE2', '@FILE1'#10'x'#11'y');
  WriteText('FILE3', '--nope'#10);
  WriteText('FILE4', '');
end;

procedure DropFiles;
var
  I: Integer;
begin
  for I := 1 to 4 do
    DeleteFile(Folder + 'FILE' + IntToStr(I));
  RemoveDir(Folder);
end;

{ ---- what only the Pascal side has ---- }

type
  { an action and a type of one's own }
  TUpperArgument = class(TArgument)
  public
    procedure Call(Parser: TArgumentParser; Namespace: TParsedArguments;
      const Values: TArgData; const OptionString: string); override;
    function ConvertText(const Text: string): TArgData; override;
  end;

  TWordsParser = class(TArgumentParser)
  protected
    function ConvertArgLineToArgs(const Line: string): TStringArray; override;
  end;

  TShoutFormatter = class(THelpFormatter)
  protected
    function GetDefaultMetavarForOptional(A: TArgument): string; override;
  end;

procedure TUpperArgument.Call(Parser: TArgumentParser;
  Namespace: TParsedArguments; const Values: TArgData;
  const OptionString: string);
begin
  Namespace.SetData(Dest, Json.JsonString(Parser.Prog + OptionString +
    Values.StringValue));
end;

function TUpperArgument.ConvertText(const Text: string): TArgData;
begin
  if Text = '' then
    raise EConvertError.Create('empty');
  Result := Json.JsonString(UpperCase(Text));
end;

function TWordsParser.ConvertArgLineToArgs(const Line: string): TStringArray;
begin
  Result := StringX.PythonSplit(Line);
end;

function TShoutFormatter.GetDefaultMetavarForOptional(A: TArgument): string;
begin
  Result := A.Dest + '!';
end;

procedure TestOwnClasses;
var
  P: TArgumentParser;
  W: TWordsParser;
  R: TParsedArguments;
begin
  P := NewParser('p');
  P.HelpWidth := 78;
  P.AddArgument(['--up'], TUpperArgument).TypeName := 'upper';
  R := P.ParseArgs(Args(['--up', 'abc']));
  CheckStr('p--upABC', R.GetString('up'), 'action class');
  Check(R.IsSet('up'), 'action class is set');
  R.Free;
  try
    P.ParseArgs(Args(['--up='])).Free;
    Check(False, 'the converter must fail');
  except
    on E: EArgumentError do
    begin
      CheckStr('argument --up: invalid upper value: ''''', E.Message,
        'ConvertText failure');
      CheckStr('--up', E.ArgumentName, 'ArgumentName');
      CheckStr('invalid upper value: ''''', E.BareMessage, 'BareMessage');
      CheckStr('usage: p [-h] [--up UP]'#10'p: error: argument --up: ' +
        'invalid upper value: '''''#10, E.StderrText, 'StderrText');
    end;
  end;
  P.FormatterClass := TShoutFormatter;
  CheckStr('usage: p [-h] [--up up!]'#10, P.FormatUsage, 'formatter class');
  P.Free;

  { lines of an argument file split into words }
  W := TWordsParser.Create('w');
  W.FromFilePrefixChars := '@';
  W.AddArgument('-a');
  W.AddArgument('b').Nargs := anZeroOrMore;
  R := W.ParseArgs(Args(['@' + Folder + 'FILE1']));
  CheckStr('Namespace(a=''three'', b=[''one'', ''two'', ''words''])', R.Repr,
    'ConvertArgLineToArgs');
  R.Free;
  W.Free;
end;

procedure TestNamespace;
var
  P: TArgumentParser;
  A: TArgument;
  R, S: TParsedArguments;
begin
  P := NewParser('p');
  P.HelpWidth := 78;
  A := P.AddArgument('--n');
  A.ArgType := atInteger;
  A.DefaultData := Json.JsonInt(3);
  P.AddArgument('--l').Action := aaAppend;
  S := TParsedArguments.Create;
  S.SetData('n', Json.JsonInt(9));
  S.SetData('mine', Json.JsonBool(True));
  R := P.ParseArgs(Args(['--l', 'a']), S);
  Check(R = S, 'the same namespace');
  CheckStr('Namespace(n=9, mine=True, l=[''a''])', R.Repr, 'kept attributes');
  P.ParseArgs(Args(['--l', 'b', '--n', '4']), S);
  CheckStr('Namespace(n=4, mine=True, l=[''a'', ''b''])', S.Repr, 'appended');
  CheckInt(3, Length(S.Names), 'names');
  Check(S.SameAs(S), 'equal');
  R := P.ParseArgs(Args([]));
  Check(not S.SameAs(R), 'not equal');
  CheckStr('Namespace(n=3, l=None)', R.Repr, 'int default');
  Check(R.GetData('l').Kind = jkNull, 'None');
  R.Free;
  try
    P.ParseArgs(Args(['--n', 'x']), S);
    Check(False, 'an int must fail');
  except
    on EArgumentError do
      Check(S.Has('mine'), 'a namespace of the caller stays');
  end;
  S.Delete('mine');
  Check(not S.Has('mine'), 'deleted');
  S.Free;
  P.ClearDefault('n');
  R := P.ParseArgs(Args([]));
  CheckStr('Namespace(n=None, l=None)', R.Repr, 'ClearDefault');
  R.Free;
  try
    P.Error('mine');
  except
    on E: EArgumentError do
      CheckStr('usage: p [-h] [--n N] [--l L]'#10'p: error: mine'#10,
        E.StderrText, 'Error');
  end;
  P.Free;

  { lists in a list }
  P := NewParser;
  A := P.AddArgument('--a');
  A.Action := aaAppend;
  A.Nargs := anOneOrMore;
  A.ArgType := atDouble;
  R := P.ParseArgs(Args(['--a', '1', '2', '--a', '3']));
  CheckStr('Namespace(a=[[1.0, 2.0], [3.0]])', R.Repr, 'nested');
  CheckList(['1.0', '2.0', '3.0'], R.GetList('a'), 'flattened');
  R.Free;
  P.Free;
end;

begin
  TestSimpleHelp; TestNargsHelp; TestSubparsersHelpAndParsing; TestPositionalNargs;
  TestOptionalNargsAndConversion; TestActions; TestMatching; TestShortClusters;
  TestDefaultsRequiredChoicesTypes; TestUnknownMutexGroupsDestMetavar; TestPrefixCharsAndDoubleDash;
  MakeFiles;
  TestOwnClasses; TestNamespace;
  ChDir(Folder);
  TestRecorded;
  ChDir(GetTempDir(False));
  DropFiles;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then Halt(1) else Halt(0);
end.
