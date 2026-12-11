program test_ArgParse;

{ Console test runner for ArgParse. Goldens from real CPython 3.12
  argparse output + behaviour on 2026-12-10. Known-answer, empty,
  singleton, boundary, invalid, round-trip + documented adaptations.
  Build: fpc test_ArgParse.pas; exits 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, ArgParse;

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
  R := P.ParseArgs(Args(['start'])); CheckStr('run', R.GetString('cmd'), 'subparser alias'); R.Free; P.Free;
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

begin
  TestSimpleHelp; TestNargsHelp; TestSubparsersHelpAndParsing; TestPositionalNargs;
  TestOptionalNargsAndConversion; TestActions; TestMatching; TestShortClusters;
  TestDefaultsRequiredChoicesTypes; TestUnknownMutexGroupsDestMetavar; TestPrefixCharsAndDoubleDash;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then Halt(1) else Halt(0);
end.
