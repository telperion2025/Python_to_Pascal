program test_Re;

{ Console test runner for Re. Expected values from real CPython 3.12
  re on 2026-12-11 (differentials: 8,669-case main corpus + 485-case
  pos/endpos/unicode/possessive corpus, 0 mismatches incl. error
  messages). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Md5, PyTypes, ReParser, Re, ReDebug;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

{ 'Start End Pos' of a search, 'None', or the text of the error }
procedure CheckSearch(const Expected, Pattern, S: string;
  Flags: Integer = 0; APos: Integer = 0; AEndPos: Integer = -1);
var
  M: TReMatch;
  Got: string;
begin
  M := nil;
  try
    M := Re.ReCompile(Pattern, Flags).Search(S, APos, AEndPos);
    Got := 'None';
    if M <> nil then
      Got := Format('%d %d %d', [M.Start, M.EndOf, M.Pos]);
  except
    on E: EReError do
      Got := E.Message;
  end;
  M.Free;
  CheckStr(Expected, Got, 'search ' + Pattern);
end;

procedure CheckTemplateError(const Expected, Repl: string);
var
  Got: string;
begin
  try
    Got := Re.ReSub('a', Repl, 'a');
  except
    on E: EReError do
      Got := E.Message;
  end;
  CheckStr(Expected, Got, 'template ' + Repl);
end;

procedure CheckInt(const Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

function NM(M: TReMatch): TReMatch;
begin
  Result := M;
  Check(Assigned(M), 'match expected (got none)');
  if M = nil then
    Result := ReCompile('').Match('');
end;

function StringJoin(const Sep: string; const Parts: TStringArray): string;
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

procedure ExpectError(const Pat: string; const What: string);
begin
  try
    ReCompile(Pat);
    Check(False, What + ' (no exception)');
  except
    on E: EReError do
      Check(True, What);
  end;
end;

function MatchReprOf(M: TReMatch): string;
var
  I, S0, E0: Integer;
  Grps: TStringArray;
begin
  if M = nil then
    Exit('NONE');
  Result := M.Group(0);
  Grps := M.Groups;
  for I := 0 to High(Grps) do
    Result := Result + #31 + Grps[I];
  Result := Result + #31 + IntToStr(M.LastIndex) + #31;
  for I := 0 to M.PatternRef.Groups do
  begin
    M.SpanOf(I, S0, E0);
    if I > 0 then
      Result := Result + ';';
    Result := Result + IntToStr(S0) + ',' + IntToStr(E0);
  end;
end;

{ ---- the goldens of src/re_goldens.py ---- }

type
  { the replacement function and the actions of the scanners }
  TGoldenHelper = class
    Pattern: string;
    function Replace(M: TReMatch): string;
    function Action(Scanner: TReScanner; const Text: string;
      out Value: string): Boolean;
    function None(Scanner: TReScanner; const Text: string;
      out Value: string): Boolean;
  end;

function TGoldenHelper.Replace(M: TReMatch): string;
var
  Cps: TIntArray;
  Back: string;
  I: Integer;
begin
  Cps := ReParser.ReDecodeUTF8(M.Group);
  Back := '';
  for I := High(Cps) downto 0 do
    Back := Back + ReParser.ReEncodeCP(Cps[I]);
  { the pattern is used again while the substitution runs }
  Result := Format('<%d:%d:%s:%d>', [M.Start, M.EndOf, Back,
    Length(Re.ReFindAll(Pattern, M.Group))]);
end;

function TGoldenHelper.Action(Scanner: TReScanner; const Text: string;
  out Value: string): Boolean;
begin
  Value := Format('%d:%s:%d', [Scanner.Match.Start, Text,
    Scanner.Match.LastIndex]);
  Result := True;
end;

function TGoldenHelper.None(Scanner: TReScanner; const Text: string;
  out Value: string): Boolean;
begin
  Value := Text;
  Result := Scanner.Match = nil;
end;

{ all there is to know about a match, which is freed }
function ShowMatch(M: TReMatch): string;
var
  I: Integer;
begin
  if M = nil then
    Exit('None');
  Result := Format('%d,%d,%d,%d,%d,%s', [M.Start, M.EndOf, M.Pos, M.EndPos,
    M.LastIndex, M.LastGroup]);
  for I := 0 to M.PatternRef.Groups do
    if M.Matched(I) then
      Result := Result + '|=' + M.Group(I)
    else
      Result := Result + '|-';
  M.Free;
end;

function ShowMatches(const List: TReMatchList): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + ';';
    Result := Result + ShowMatch(List[I]);
  end;
end;

{ the parts of S between the marks }
function CutAt(const S: string; Mark: Char): TStringArray;
var
  I, First: Integer;
begin
  Result := nil;
  First := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Mark) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, First, I - First);
      First := I + 1;
    end;
end;

function JoinWith(const List: TStringArray; const Mark: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + Mark;
    Result := Result + List[I];
  end;
end;

function RunScanner(Helper: TGoldenHelper; const Pattern, Subject: string;
  Flags: Integer): string;
var
  Phrases, Found: TStringArray;
  Lexicon: array of TReLexiconItem;
  Scanner: TReScanner;
  Rest, P: string;
  I: Integer;
begin
  Phrases := CutAt(Pattern, #0);
  Lexicon := nil;
  SetLength(Lexicon, Length(Phrases));
  for I := 0 to High(Phrases) do
  begin
    P := Copy(Phrases[I], 2, MaxInt);
    case Phrases[I][1] of
      'a': Lexicon[I] := Re.ReAction(P, @Helper.Action);
      'n': Lexicon[I] := Re.ReAction(P, @Helper.None);
      't': Lexicon[I] := Re.ReToken(P, 'T' + Copy(P, 1, 1));
    else
      Lexicon[I] := Re.ReSkip(P);
    end;
  end;
  Scanner := TReScanner.Create(Lexicon, Flags);
  try
    Found := Scanner.Scan(Subject, Rest);
    Result := JoinWith(Found, ';') + '|' + Rest;
  finally
    Scanner.Free;
  end;
end;

var
  { every character without the surrogates, in their order }
  Every: string = '';

{ the number and the MD5 of all characters that Pattern finds }
function RunFold(const Pattern: string; Flags: Integer): string;
var
  C, Count: Integer;
  Found, Text: string;
begin
  if Every = '' then
    for C := 0 to $10FFFF do
      if (C < $D800) or (C > $DFFF) then
        Every := Every + ReParser.ReEncodeCP(C);
  Count := 0;
  Text := '';
  for Found in Re.ReFindAll(Pattern, Every, Flags) do
  begin
    if Count > 0 then
      Text := Text + ' ';
    Text := Text + IntToStr(ReParser.ReDecodeUTF8(Found)[0]);
    Inc(Count);
  end;
  Result := Format('%d %s', [Count, Md5.MD5Print(Md5.MD5String(Text))]);
end;

{ what the generator records for one case }
function GoldenAnswer(Helper: TGoldenHelper; const Kind, Pattern, Subject,
  Options: string): string;
var
  P: TRePattern;
  Parts, Two: TStringArray;
  M: TReMatch;
  Walk: TRePatternScanner;
  Text: string;
  I, Num: Integer;
begin
  Parts := CutAt(Options, ',');
  Result := '';
  case Kind of
    'bfinditer', 'bmatch', 'bfullmatch', 'bsplit':
      begin
        P := Re.ReCompileBytes(Pattern, StrToInt(Options));
        case Kind of
          'bfinditer': Result := ShowMatches(P.FindIter(Subject));
          'bmatch': Result := ShowMatch(P.Match(Subject));
          'bfullmatch': Result := ShowMatch(P.FullMatch(Subject));
        else
          Result := JoinWith(P.Split(Subject), ';');
        end;
      end;
    'sub', 'bsub':
      begin
        Two := CutAt(Pattern, #0);
        if Kind = 'sub' then
          P := Re.ReCompile(Two[0])
        else
          P := Re.ReCompileBytes(Two[0]);
        P.Subn(Two[1], Subject, StrToInt(Options), Text, Num);
        Result := IntToStr(Num) + ' ' + Text;
      end;
    'func':
      begin
        P := Re.ReCompile(Pattern);
        Helper.Pattern := Pattern;
        P.Subn(@Helper.Replace, Subject, StrToInt(Options), Text, Num);
        Result := IntToStr(Num) + ' ' + Text;
        if P.Sub(@Helper.Replace, Subject, StrToInt(Options)) <> Text then
          Result := 'Sub and Subn differ';
      end;
    'range': Result := ShowMatches(Re.ReCompile(Pattern).FindIter(Subject,
      StrToInt(Parts[0]), StrToInt(Parts[1])));
    'rangeall': Result := JoinWith(Re.ReCompile(Pattern).FindAll(Subject,
      StrToInt(Parts[0]), StrToInt(Parts[1])), ';');
    'walk':
      begin
        Walk := Re.ReCompile(Pattern).Scanner(Subject, StrToInt(Parts[1]),
          StrToInt(Parts[2]));
        for I := 1 to Length(Parts[0]) do
        begin
          if Parts[0][I] = 'm' then
            M := Walk.Match
          else
            M := Walk.Search;
          if I > 1 then
            Result := Result + ';';
          Result := Result + ShowMatch(M);
        end;
        Walk.Free;
      end;
    'scan': Result := RunScanner(Helper, Pattern, Subject,
      StrToInt(Options));
    'fold': Result := RunFold(Pattern, StrToInt(Options));
    'debug', 'bdebug':
      begin
        Result := ReDebug.ReDebugText(Pattern, StrToInt(Options),
          Kind = 'bdebug');
        if Length(Result) > 700 then
          Result := Format('%d %s', [Length(Result),
            Md5.MD5Print(Md5.MD5String(Result))]);
      end;
  end;
end;

procedure Golden(const Kind, Pattern, Subject, Options, Expected: string);
var
  Helper: TGoldenHelper;
  Got, Want: string;
begin
  Want := Expected;
  Helper := TGoldenHelper.Create;
  try
    try
      Got := GoldenAnswer(Helper, Kind, Pattern, Subject, Options);
    except
      on E: EReError do
      begin
        { ValueError, IndexError and RuntimeError are EReError here too }
        if E.ErrPos >= 0 then
          Got := Format('error|%s|%d', [E.Message, E.ErrPos])
        else
        begin
          Got := E.Message;
          Want := Copy(Expected, Pos('|', Expected) + 1, MaxInt);
        end;
      end;
    end;
  finally
    Helper.Free;
  end;
  { None in a split is '' here }
  if Kind = 'bsplit' then
    Want := StringReplace(';' + Want + ';', ';-;', ';;', [rfReplaceAll]);
  if Kind = 'bsplit' then
    Got := StringReplace(';' + Got + ';', ';-;', ';;', [rfReplaceAll]);
  CheckStr(Want, Got, Kind + ' ' + Pattern + ' on ' + Subject + ' ' +
    Options);
end;

{$I re_goldens.inc}

{ groups without a part in the match }
procedure TestMissingGroups;
var
  M: TReMatch;
begin
  M := Re.ReMatch('(?P<x>a)|(?P<y>b)', 'b');
  CheckStr('None,b', JoinWith(M.Groups('None'), ','), 'groups(default)');
  Check(not M.Matched('x') and M.Matched('y') and not M.Matched(1),
    'matched');
  M.Free;
  CheckStr('\ \\\.'#$E9, Re.ReEscape(' \.'#$E9), 'escape of bytes');
end;

var
  DebugCalls: string = '';

procedure NoteDebug(const Pattern: string; Flags: Integer;
  IsBytes: Boolean);
begin
  DebugCalls := DebugCalls + Format('%s %d %s;', [Pattern, Flags,
    BoolToStr(IsBytes, True)]);
end;

{ a pattern with the flag DEBUG is shown each time that it is compiled }
procedure TestDebugHook;
begin
  Check(Assigned(Re.ReDebugHook), 'ReDebug sets its hook');
  Re.ReDebugHook := @NoteDebug;
  try
    Re.ReCompile('q1', RE_DEBUG);
    Re.ReCompile('q1', RE_DEBUG);
    Re.ReCompile('q1');
    Re.ReCompileBytes('q2', RE_DEBUG or RE_IGNORECASE);
  finally
    Re.ReDebugHook := @ReDebug.ReDebugPrint;
  end;
  CheckStr('q1 128 False;q1 128 False;q2 130 True;', DebugCalls,
    'calls of the hook');
end;

procedure TestGenerated;
const
  GPats: array[0..499] of string = (
    '[ab]*(ab){0,2}?',
    '\b\w.',
    '\*',
    '.^\*(?P<g1>cc)',
    '\.[abc]',
    '^',
    '(a)(ab)+x|y|z',
    '(?P<g2>a)',
    '\.',
    '(a|bb)',
    '\w(a|bb)(aac).{0,2}?',
    'czb(a|bb)',
    'a+\*\*',
    '..^',
    '[a-z]\*[ab]?',
    '\..+',
    '\d\.y',
    '$\.[abc]',
    'z\b$ ',
    '[0-9](ab){0,2}?\.\*',
    '\b',
    '(a|bb)$',
    '(?:cac)(a|bb)..',
    '\d(?:caa)(?:b)\w',
    'yz',
    'x|y|zx|y|zz\.',
    '$$',
    'a|b[ab]+\wx|y|z',
    '(c)\w.\d',
    '(?:ba).',
    '.',
    '\*\* .',
    'a',
    '\w\s\w',
    '^.',
    '\w\s\s\d',
    '\d',
    'a{0,2}?^\b$',
    '[0-9]\w',
    '\w',
    '\bya+?',
    '(ab)*?\d',
    'a?[^a]',
    '(a|bb)x|y|z',
    'z',
    '\b[abc]',
    'b',
    '(ab){0,2}?(ab)+?a|bx|y|z',
    '.?.\s',
    '(a|bb)\d\.\*',
    '\*',
    '^',
    '\*c(?:c)b',
    'a|b\d.\w',
    '[abc]a|b\w',
    '.',
    'a|bx|y|z.',
    '(?:a)[abc]',
    '\*',
    '(?:bab)..\b',
    'x|y|z.',
    'a..(?:b)',
    '.y[ab]*.',
    '\w\*[0-9].',
    '\d',
    '[abc]',
    '(c)',
    '\d[a-z]^',
    '.',
    '.1$',
    ' .',
    'a|b',
    '.(?P<g1>bb)[abc]',
    '.^(ab){0,2}?',
    '..{1,2}',
    '\w(?P<g1>ac)',
    ' .x',
    '(?P<g3>ac)(a|bb)\s',
    '[ab]?',
    '.',
    'xz\d',
    '$b(?:bc)\b',
    'a|b',
    '(a|bb)x1',
    '.',
    '(?P<g3>cca)\d[^a]\d',
    'a{1,2}x|y|z\*[0-9]',
    '\b',
    '(a|bb)\s^',
    'z$a$',
    '\d(?P<g3>ca)',
    '$.',
    '^.(?P<g3>b)',
    '\w',
    '$a|ba{1,2}[0-9]',
    '(ab)+?(cbb)',
    '$^\.',
    '\da?.',
    'c',
    'c\.',
    '0',
    'x\.',
    '(a|bb).?.*?$',
    '\*.?\.',
    '(a|bb)',
    '[a-z]a?',
    '\wx|y|z\dy',
    '(a|bb)',
    'y.\w$',
    '$0(a)',
    '\s\b',
    '.a$',
    '.+\b',
    '(?P<g1>bcb)',
    'a*?(cab)',
    'ba+?',
    '\da',
    '.',
    '\w\d\.',
    '.*?[ab]*c\b',
    'x|y|z[ab]{0,2}?(a|bb)',
    '.',
    'z.',
    '\b\s',
    '[0-9]z(ab)*?',
    '\wx|y|z\.',
    '.a+',
    '$\.^',
    '(ab)+?',
    '$a+?(?P<g2>ca)[ab]*?',
    'a(a|bb).z',
    '\s1\*.',
    '[ab]{0,2}?\w(ab)+?$',
    '(?:b)1',
    '0.[ab]?',
    '(ab){1,2}..',
    '\w',
    '.\d.+?',
    '(a|bb)',
    '.\b\b^',
    '\d\w\b0',
    ' .',
    '.',
    '1\s\w',
    '\*..?',
    '[a-z]\w[a-z]',
    '[a-z]',
    '(ab)?y.\b',
    '(?P<g3>a)[^a]',
    'a?z.',
    '\w',
    '\d.',
    '.1[abc]\s',
    '\sy\w',
    '[a-z](a|bb)\.[a-z]',
    'c.{0,2}?',
    '\b\b',
    '\.',
    '[^a](a|bb)(?P<g3>bab).',
    'xa|b$(a)',
    '\sx',
    'bx|y|z.(ba)',
    '$',
    '(?:bba)(a|bb)\.\*',
    '(ab)+(a|bb)',
    '.',
    '(a|bb)\w',
    '^',
    '1.',
    '(a|bb)^^',
    '(a|bb)[a-z]za{0,2}?',
    '\.',
    '$',
    '[ab]+[ab]?[^a]',
    '(a|bb).x',
    'xcx|y|z',
    '[^a]a',
    '^(?:bc)\*',
    '1.',
    'aza{1,2}\s',
    '^ ',
    '\b\bc',
    '(cc)$',
    '0(?:cbc)',
    'z..\d',
    'x\wy',
    '$.*[0-9]',
    '0a|bx',
    '(c)[a-z][ab]{0,2}?(a|bb)',
    'a|b\w',
    '(a|bb)a.',
    '1\d(?:cbb)',
    '.[a-z]\*.',
    '.',
    '[abc]\w[abc]',
    '\w.+?',
    '(?P<g3>aaa)\dx|y|z',
    '(a|bb)(?P<g2>cc)\b',
    '(a|bb)[abc]\*(bbc)',
    '[0-9].a|b(?:bc)',
    '(a|bb)\*.y',
    'a|b\b\d',
    '(?:ca).*?(ab)*',
    '(ab)',
    '$\wc$',
    '(?:bac)(?:a)\b',
    'b\b$',
    '.\w',
    '[^a] c(?P<g2>aa)',
    '.0',
    '(bac)b(ac)',
    '^\w[a-z]y',
    'z',
    'x.x|y|z',
    'a|b[^a]',
    '\.(?:a)\w',
    '\b\s\*',
    '.',
    '(?:bb)\d(?:cc)(a|bb)',
    '\b',
    '.(?:b)',
    '[^a]^',
    '(b)(bbb)z',
    ' ',
    '[^a]a|b^[0-9]',
    '[0-9]',
    '.\b',
    '(?P<g3>c)',
    '\s',
    '(?P<g1>bb)',
    '(?P<g3>c)[ab]{1,2}',
    '.(?P<g2>ab)',
    'a|b\.',
    '\bb',
    'a|bx|y|z0\b',
    '\*.{0,2}?^',
    '\w[a-z]x|y|z',
    '\*x|y|z^',
    '.',
    '(a|bb)x\*(baa)',
    '[ab]*.+x(?:b)',
    '(ab)',
    'a|bz(ab){1,2}\b',
    '0\b(?:b)',
    '.(?:cac)(cab)',
    '[abc].(a)(a)',
    '\d.(?:c)',
    ' \d',
    '.',
    '\da|b(b)(?:ccb)',
    '(?P<g1>bba)',
    '\w(ab)?',
    '$',
    '(a|bb)\b.',
    '1',
    '\d\b',
    '1',
    'c[abc].{1,2}.',
    '\d',
    '\w',
    '$.',
    '(?:ab)',
    '^\d',
    '(?:aac)',
    'z$',
    '(c)a|b',
    '\*\d(?P<g2>ac)[^a]',
    'a+',
    '.y(acb)',
    '^',
    '(?:ba)\w',
    '.a|b',
    ' ',
    '(a)x|y|z',
    '\.',
    '.z[^a]$',
    '0.(?P<g1>cac)(b)',
    'a*?$.',
    'za|b.',
    '(b)',
    ' (?:ccb).',
    '(a|bb)',
    '(a|bb)',
    '(a|bb)(?P<g2>baa)',
    'z',
    '(?P<g2>bac)',
    '.^$',
    '\d\w[a-z]',
    '.*?[^a]z\d',
    '.[0-9](?:ca)',
    'c.',
    '[a-z]',
    '.',
    '.(caa)..',
    '\w',
    '[^a]',
    '\dc\s[ab]*',
    '(?:b)$[^a]',
    ' (a|bb)',
    '\*\.a|b.',
    '\w \da|b',
    '$^.?',
    'a|b[ab]?[0-9](?P<g3>aac)',
    '\s[0-9]x|y|z(ab){1,2}',
    '^(a|bb)(aca).',
    '.\*',
    '\*(?P<g3>aba).',
    '[0-9].',
    'a|bba|b',
    '^\s',
    '\d^(a|bb)',
    '.',
    '(?P<g1>b) [^a]',
    'a{0,2}?\wc',
    'z(bb)a|b',
    '\d[^a]',
    'a?',
    'y\.\d\.',
    '\d.+\w.{1,2}',
    '^',
    '\.',
    '\s.',
    'y',
    '1(a|bb)',
    '\by.',
    '\b(a|bb)',
    '(acb)(a|bb)',
    '.?',
    '^\d$.',
    '(ccc).\.[abc]',
    '\da?\w',
    '.y\.',
    'a|b',
    '.\b\.',
    '(a|bb)[a-z]\d$',
    'a?',
    '[^a]',
    '.(?P<g1>bb)',
    'y(?:aba)x',
    'x|y|z\b[0-9]',
    'x\b',
    '[0-9]',
    '[^a]',
    '.',
    '[^a]^',
    '(?P<g2>ccb)\*.x|y|z',
    '0[ab]?',
    '.*^(ab){0,2}?(a)',
    'x(?:c).',
    '.b\d',
    '$',
    '(a|bb)',
    '\w..',
    '^(a|bb)..{1,2}',
    '..(a|bb)',
    'y(?P<g1>ccc)',
    '(a|bb)a*\b\*',
    '(a|bb)\s.^',
    '.a+?(?:ba)',
    '\*',
    '.',
    '(a|bb)',
    '.',
    '\w\..x|y|z',
    'a|b',
    '\w',
    '\w(a|bb)(c)y',
    '[^a](?P<g2>a)x|y|z.',
    'z[^a]x|y|z',
    'x|y|za|b\d',
    '\w',
    '.',
    '.1..*?',
    'a|b\*',
    'cx',
    '(?P<g3>abc)',
    '\b[abc]a|b',
    '(?:cb)[ab]*(?P<g1>bb)[abc]',
    '[ab]+',
    '[abc].[abc]$',
    '[^a]a{1,2}',
    'x|y|za.',
    '.*\.1',
    '\b.',
    '\*.',
    '.+\w(?P<g3>cc)',
    '.',
    '[abc] [a-z]',
    '\d\w',
    'a|b[abc]z',
    '(a|bb)xx',
    'a',
    '\*10',
    'y[a-z].{0,2}?.',
    '\b',
    '\s(a|bb)\b\d',
    '\sa|b..',
    'a+c',
    '\w',
    '\b\d[^a]^',
    '.?(ab)?.+?[ab]+',
    '$(?P<g2>cca)\b\.',
    '(?:aa)a|b\.a+',
    '(c)\s.',
    'a|b\.',
    '(?:bb)[0-9]\w(?P<g1>ccb)',
    'c',
    '\d..*?x|y|z',
    '\..0',
    'c\d(bb)',
    '.y\*',
    '(aba)(?:aac)\*.',
    '..',
    '\w .',
    '\wx.{0,2}?',
    '(bc)\ba|b',
    '\b',
    '.a|b',
    '$1',
    '.*?x',
    '\s1',
    '[^a].+?[abc]a|b',
    'x^.',
    '(?:aca)',
    '(ccc)',
    '[^a]\d$y',
    '.\b(b)',
    'b(?:b)x',
    '\b.\d',
    '(ab)?[ab]*',
    '.[ab]+[0-9]',
    'a{1,2}.',
    '.(?P<g2>c)\bx|y|z',
    '.[^a](?P<g1>c)(b)',
    'y',
    '(ab)*?\s',
    '[0-9]',
    '(a|bb)y\s$',
    'a.a|b\w',
    '(?P<g1>a)',
    '.x|y|za*?c',
    '.a|b',
    '(ab)?',
    '.*',
    '^zzc',
    'b',
    '\s\w',
    '\d^ .',
    'a|b\d',
    '(ab)?[ab]+?(bb)$',
    '.*?',
    '(a|bb)\.z',
    '\d',
    '(a|bb)c(?:c)',
    '(?P<g2>ca)',
    '(?P<g2>bcb)',
    'y\*.',
    'x.+?',
    '.*?^(?P<g1>c)\*',
    '(a|bb)\w.(ab)*?',
    '.(a)[abc].',
    '^x|y|z',
    'x|y|z\w[a-z].',
    '^.',
    'y\d.',
    '.',
    '^\d',
    '\b[^a].{0,2}?a|b',
    '.(aac)\b',
    '[^a]\s\.',
    'b\*x|y|z',
    '\s\b\d0',
    '.(?:cc)0',
    '(?P<g3>b)(ac).',
    '0[a-z]',
    'a|b',
    '(a|bb)y[0-9]',
    '$^.$',
    'a\d.',
    '[a-z]\*',
    ' ',
    '.(?P<g2>a)',
    '\d(bac)',
    '(?P<g3>aab)(aa)',
    '\.(bac)(?P<g1>bba)',
    '\d(?:a)',
    'c',
    '(?:ba)\*',
    '.a+?',
    'a|b',
    '(ab)+?x\d',
    'a|b',
    '\.$c.',
    'a|b\b(a|bb)',
    '(c)',
    '.a|b',
    '.',
    '$a*',
    '^\w[ab]*?x|y|z',
    '\d\w'
  );
  GSubs: array[0..499] of string = (
    '80',
    #10 + 'y0acx ',
    #10,
    #10 + #10 + 'c',
    '8b' + #10 + 'yz',
    '1bcaza0' + #10,
    '1c',
    'a81z',
    'zcxb1',
    '00a8 8 ' + #10 + 'zx',
    'ca',
    'za18a c',
    'zzxaz',
    ' a0xyy' + #10 + #10 + 'y1',
    '',
    ' ' + #10 + 'y',
    '0y18yyxb',
    '0' + #10 + 'a10y 8',
    'ba ',
    '1',
    '8y0',
    'a0' + #10 + 'ybca18y',
    'a8z1x1by8b',
    ' 1y801b',
    'z b0zzy8',
    ' c',
    'z' + #10,
    'z0',
    'za',
    'a' + #10,
    'yabzz',
    'z0z8',
    'a1zb',
    '',
    'z' + #10 + '0',
    '',
    'bb0' + #10 + 'b',
    #10 + ' 8b',
    'xb c800',
    '1b' + #10 + '1c',
    'x yz8',
    'bycc1 c',
    '1bcc08x01',
    'y8b11c' + #10 + '1',
    '',
    'ca0a',
    'a188',
    'a' + #10 + 'y1aybb',
    ' bzzazab8',
    '',
    'y8' + #10 + ' ',
    'a',
    'yz 0a',
    'ay8c0',
    'cc' + #10 + 'b01z',
    '',
    ' c',
    'b8yz8',
    'c',
    '0' + #10,
    '0xcxcz88z',
    #10 + 'xbbca10a',
    '',
    'ya ya8x' + #10,
    'yy z',
    'b81b',
    ' ',
    '',
    '',
    #10 + 'z1by',
    '80' + #10 + '8' + #10 + 'cc1b',
    'cbxbaay',
    'cz',
    'x' + #10 + #10,
    'y' + #10 + ' c80y1',
    'y 8 zaz0',
    'xz0 y88z',
    'xcy',
    'y0b' + #10 + 'zcz1',
    '11z ',
    #10 + #10 + '1ax' + #10 + '8',
    'x' + #10 + 'za110',
    #10 + #10 + '0y ' + #10,
    'czy',
    'cb8 y0za',
    #10 + ' 1zc008x',
    'cb8 08a',
    'za',
    'y',
    ' ',
    'zxxa0' + #10,
    '0ayzycxx z',
    'zyyy',
    '0zy0zya',
    'acxya8',
    'xzcxbz8' + #10,
    ' bbzz',
    '810a',
    ' cb' + #10 + 'a801 ',
    '  zcbx',
    '8x8c08',
    '',
    '80x',
    '8a8y0c1aay',
    '10a y',
    '1y 8' + #10 + '1',
    'c01xx',
    'cyyy' + #10 + ' 8',
    'z',
    '',
    '0',
    '8zxz a',
    ' ya' + #10 + 'ybaz',
    'baayx' + #10 + 'y',
    'bc8c' + #10,
    'ax' + #10 + ' ',
    'ca',
    'xa',
    'a',
    'y0' + #10 + 'a' + #10 + '01bzy',
    'aac80a1',
    ' yxzxz',
    'zya1xx01z',
    #10 + '0x',
    'x' + #10 + 'a8bb',
    '01 0101',
    '8zb81b',
    'zc',
    'x8zz1',
    'c1byy0a' + #10,
    'zaa',
    'y' + #10,
    '0b',
    'c ',
    'za8z',
    '8ayxx' + #10,
    ' 088azcb0',
    'b bzzzaz',
    '0x',
    'a' + #10 + 'x' + #10 + 'y1c',
    ' 0 ' + #10 + '8 y',
    'a' + #10,
    'x00',
    '1x8',
    #10 + #10 + 'a ',
    'z1xay1c1a8',
    'zby10x c',
    'a',
    #10 + '1' + #10 + 'yxb',
    '08zabxyx' + #10 + 'a',
    'bcyc' + #10 + '0',
    ' 0cy' + #10 + '0',
    #10 + '0 yb',
    'a88yczz',
    'b8',
    ' az08aaa',
    'a18c a ',
    '8b',
    'bazc0',
    'xa1' + #10 + '00',
    'y ',
    'ycyyc8b',
    'z1bzb1czya',
    'xx' + #10 + 'x' + #10 + 'y0b1b',
    'cy',
    ' 0811b z',
    'c' + #10 + #10 + 'a',
    ' 1bxz1yz0',
    'ax 1',
    #10 + #10 + 'ab8cayb',
    'c' + #10 + ' a88b',
    '000 8yy8y1',
    ' b' + #10 + 'zx8' + #10,
    'a18',
    'y',
    'cbx' + #10,
    '1y0',
    '80',
    'y' + #10 + 'b',
    '01' + #10 + 'yb',
    'bxxzx' + #10,
    '188' + #10 + 'b8',
    'c 88x ' + #10 + ' 0',
    '8b c0z',
    '',
    'xa az z',
    '8c  cz',
    'b8a110',
    ' ',
    '',
    '80za',
    '',
    #10 + ' 0' + #10 + 'aax' + #10,
    'cayx800bbz',
    'ax10y' + #10 + '0a8y',
    'xcz8cb',
    ' zz1bxy',
    '',
    'a81  z' + #10 + '0zb',
    '',
    'x x1xcc',
    'ybx8a',
    #10 + 'yx11c ',
    #10 + 'zzx' + #10 + 'x',
    #10 + ' aaz',
    'z 8x10' + #10,
    '',
    'xaba',
    'cy888cby',
    '8',
    'x8zc c',
    'ab0c x',
    ' 1cx acx1a',
    '1',
    'bz0x',
    '',
    #10 + 'ya y',
    #10 + '88818x',
    ' cc0x8',
    '',
    'aaa ' + #10 + 'ca',
    ' 1ycay1118',
    'zy ',
    'y' + #10 + 'yyc',
    'y0cax018',
    'czxc bz',
    'zya',
    '1cxccc',
    '1',
    '',
    'y0yx',
    #10 + 'b11 0a',
    'a8zz' + #10 + '0',
    #10 + 'yby',
    #10 + 'ab',
    '8z',
    '0ya8' + #10 + 'b',
    'bxyxzc' + #10 + '  ',
    '',
    '1cycz8bz',
    'z0b' + #10 + '8cxa',
    #10 + ' ',
    'z',
    'yyb1',
    #10 + #10 + ' ',
    '0',
    'zz0ycc 1',
    'cz8y ',
    '',
    #10 + 'y 1' + #10 + 'bc z' + #10,
    'zac1 18',
    '00cc' + #10 + ' ' + #10 + '1c',
    'y00zazxzz ',
    'b',
    'z' + #10 + 'b ax',
    '11y',
    '',
    'y',
    'bzc1acbcx0',
    'x ' + #10 + '0 8' + #10 + 'yz',
    'ay ',
    'c' + #10 + '00' + #10 + 'x0ya',
    ' ',
    'b  acc',
    'x' + #10,
    #10 + '0a',
    'x',
    #10 + '0 x a',
    'y0 ' + #10,
    '0y  ' + #10 + '1' + #10 + 'b',
    'c1xx',
    'ayz01c1xc ',
    '',
    '8' + #10,
    '0',
    '',
    'z',
    '8x' + #10 + '8z8xy',
    '1cccz',
    'xc' + #10 + 'c018',
    'axz',
    '',
    '',
    '',
    #10 + '8 8zzc',
    'c',
    'y' + #10 + 'ba80a',
    '0ac',
    'cbx1z0 8',
    '8a',
    'x0ca',
    'a 1zzzc11x',
    'c 0 a01 ' + #10 + 'b',
    'ca00x',
    #10 + 'xb0bb' + #10,
    #10 + '11c' + #10,
    '',
    'c' + #10,
    'cx',
    'x1x1y' + #10,
    '0cby',
    '8a' + #10 + ' 0',
    '800cz1',
    'y a' + #10 + #10 + '80cc',
    'a0',
    'y0x8881',
    'c',
    'a',
    'cacaz81xay',
    '1 801zyyzb',
    #10 + 'a',
    'b0' + #10 + 'bzb  bb',
    'yc' + #10 + '1a1',
    '',
    'c y18 0 ' + #10,
    'cc1 x xb',
    'aa',
    '0  ',
    '',
    '1cb',
    'za',
    'yy8x c',
    'ac88a' + #10 + 'yxy ',
    '0',
    #10,
    '1b b000b',
    'a0' + #10 + 'xb zca',
    #10 + #10 + '0cc',
    'aac0a',
    '8y8 c',
    '1',
    '10',
    '8yc',
    '1',
    'cb01' + #10 + '1',
    'y',
    'cx',
    'ac',
    #10 + '0' + #10 + 'za',
    'ya' + #10 + '801y ',
    'c ',
    '1a a8',
    '0810',
    '',
    '1xbya' + #10 + 'b',
    #10 + 'a' + #10,
    #10,
    'z8' + #10 + '8',
    'xx 1' + #10 + '0',
    '0a8' + #10 + 'ab z ',
    ' z 10',
    'z' + #10 + 'y' + #10 + '0',
    ' 8080 bz',
    ' 180',
    'b xa' + #10 + 'c10z',
    'azbxaz' + #10 + 'yb0',
    'c' + #10 + '0by' + #10 + 'y',
    'yx8a' + #10 + '0',
    '',
    'xybb10',
    'ayz',
    '0',
    #10 + 'zcza18c',
    '8yzz118z' + #10,
    '8' + #10 + 'xza',
    'x 101',
    'z1y' + #10 + '81z',
    '1c',
    'xz ',
    '8bb1',
    'x0',
    #10 + 'b1' + #10 + 'xbx0',
    'az1x8y' + #10 + 'zbc',
    '',
    '',
    'x8' + #10 + 'b 8',
    'yazx0z8cc ',
    'ax1b0bx1z',
    'a0acz',
    'cx' + #10 + ' ',
    '',
    ' ' + #10 + '1a',
    'abcaz',
    'x11 xay0',
    'bc0y8xx0xz',
    'b',
    '8zayb1',
    '0yy',
    'b1ya',
    '  01y0bzb',
    '8',
    #10 + 'bz0',
    'bayz8c1',
    '0zb1 z',
    '0  y8',
    '0ac8a ab ',
    ' c',
    'cb0c' + #10,
    'z1 b0bay',
    ' ybyby818',
    '0z0 xac',
    'bay1b',
    '8' + #10 + 'c' + #10 + '01cz',
    '',
    'z' + #10 + 'b ' + #10,
    'y80 ',
    'xz',
    '80z0b8zc',
    'yz8a1b',
    #10 + #10 + '1zbx',
    '',
    #10 + #10 + #10 + 'zca  c',
    '0x0z' + #10 + '108yy',
    'xz',
    '0',
    '0bzz' + #10 + #10 + #10 + 'zb',
    'y8b0 0',
    'y' + #10 + '1   ',
    '80zy' + #10 + #10,
    #10,
    '80yyxzc',
    'x1zb' + #10 + 'zxa ' + #10,
    'a1b b1c',
    '',
    ' cx',
    '08y',
    #10 + 'xca1c',
    'c08a',
    'z0b8',
    'y 18bz0',
    #10 + 'c b0',
    'bxc0xzx' + #10 + ' ',
    'c y 0z',
    '',
    '',
    ' 1  0c' + #10 + 'z8z',
    'x x',
    '',
    '8bzxxy0 8b',
    '0xy1',
    'y0y  y',
    '8ac' + #10 + #10 + 'b yx',
    'ybbb0c8',
    '',
    '0110bxa' + #10 + 'y',
    'z  zc1',
    'z' + #10 + #10 + 'zzy',
    ' 8ba',
    '1 c' + #10,
    '18' + #10 + ' 11bz' + #10,
    'b8x',
    #10 + 'yy' + #10,
    'axcx1',
    'xb0' + #10,
    'x1',
    '8',
    'c c',
    '',
    'cy0 xx0b',
    '8ya ',
    'z818azz1',
    '1c0',
    #10,
    'cb' + #10 + 'zcybz0',
    'x00',
    #10 + ' 0zzbz',
    '  01',
    ' ' + #10 + 'ab0',
    'yzcx1zyb',
    '',
    'a' + #10 + #10 + #10 + 'b',
    'a1by1a' + #10 + 'xxy',
    ' z 8a01',
    '',
    ' 81ca' + #10 + 'b',
    'y',
    ' 1' + #10 + ' a',
    'x',
    'axy',
    'a',
    ' zx' + #10 + 'ba80' + #10,
    '0' + #10 + 'cyc0',
    'yc',
    'b81' + #10 + '1x',
    '8 x0',
    'c',
    'xc' + #10 + '8',
    'za' + #10 + 'by' + #10 + 'b',
    'b',
    'c1 ' + #10,
    'yyb8ab ' + #10 + 'y',
    '',
    'c0ya' + #10 + 'z0',
    'b  ' + #10 + '1',
    '8c' + #10 + '8' + #10 + ' y',
    'a8z 11' + #10 + '1c',
    #10 + 'z8xa1',
    'bz',
    '8cc ',
    'a' + #10 + 'a'
  );
  GExp: array[0..499] of string = (
    #31 + #31 + '0' + #31 + '0,0;-1,-1',
    'y0' + #31 + '0' + #31 + '1,3',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'a' + #31 + 'a' + #31 + '1' + #31 + '0,1;0,1',
    'NONE',
    'a' + #31 + 'a' + #31 + '1' + #31 + '2,3;2,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '1,1',
    'z' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'y' + #31 + '0' + #31 + '0,1',
    'NONE',
    'a' + #31 + '0' + #31 + '0,1',
    'NONE',
    'z' + #31 + '0' + #31 + '0,1',
    'NONE',
    '0' + #31 + '0' + #31 + '2,3',
    'NONE',
    '80' + #31 + '0' + #31 + '4,6',
    '1' + #31 + '0' + #31 + '0,1',
    'NONE',
    '1' + #31 + #31 + '0' + #31 + '4,5;-1,-1',
    '1' + #31 + '0' + #31 + '0,1',
    'y' + #31 + #31 + '0' + #31 + '0,1;-1,-1',
    'NONE',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    'y' + #31 + #31 + #31 + '0' + #31 + '2,3;-1,-1;-1,-1',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'a' + #31 + '0' + #31 + '0,1',
    'b0' + #31 + '0' + #31 + '3,5',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'x' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'b' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'b' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    ' c8' + #31 + '0' + #31 + '2,5',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    '1' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '0' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    '81' + #31 + '0' + #31 + '0,2',
    'c' + #31 + '0' + #31 + '1,2',
    'NONE',
    '0' + #31 + '0' + #31 + '4,5',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + 'a' + #31 + '1' + #31 + '2,3;2,3',
    'y' + #31 + '0' + #31 + '1,2',
    '1x' + #31 + '0' + #31 + '2,4',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    ' a' + #31 + '0' + #31 + '4,6',
    ' ya' + #31 + '0' + #31 + '0,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'x' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    ' ' + #31 + '0' + #31 + '0,1',
    'zy' + #31 + '0' + #31 + '0,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '0' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'x' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'z1x' + #31 + '0' + #31 + '0,3',
    'z' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'za' + #31 + '0' + #31 + '2,4',
    'b' + #31 + '0' + #31 + '0,1',
    '0c' + #31 + '0' + #31 + '1,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'xa' + #31 + #31 + '0' + #31 + '0,2;-1,-1',
    'NONE',
    'y' + #31 + #31 + '0' + #31 + '0,1;-1,-1',
    #31 + '0' + #31 + '10,10',
    'NONE',
    'NONE',
    ' ' + #31 + '0' + #31 + '0,1',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '6,6',
    'a1' + #31 + '0' + #31 + '0,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    'xc' + #31 + '0' + #31 + '0,2',
    'z' + #31 + #31 + '0' + #31 + '1,2;-1,-1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '4,5',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'xa' + #31 + '0' + #31 + '0,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'bz' + #31 + '0' + #31 + '0,2',
    'NONE',
    'NONE',
    '8' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'ca' + #31 + '0' + #31 + '2,4',
    'NONE',
    'a' + #31 + '0' + #31 + '2,3',
    'c' + #31 + 'c' + #31 + '1' + #31 + '1,2;1,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '0,1',
    'NONE',
    'a' + #31 + '0' + #31 + '1,2',
    'NONE',
    'y' + #31 + '0' + #31 + '1,2',
    'y' + #31 + '0' + #31 + '2,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '0yc' + #31 + '0' + #31 + '2,5',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '0' + #31 + #31 + '0' + #31 + '0,1;-1,-1',
    #31 + '0' + #31 + '10,10',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '1' + #31 + '0' + #31 + '3,4',
    'x' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '5,6',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'z' + #31 + '0' + #31 + '4,5',
    'NONE',
    'NONE',
    '0ac' + #31 + '0' + #31 + '0,3',
    'cbx1z0' + #31 + '0' + #31 + '0,6',
    'NONE',
    'ca' + #31 + '0' + #31 + '2,4',
    'a' + #31 + '0' + #31 + '0,1',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    'x' + #31 + '0' + #31 + '1,2',
    #10 + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'b' + #31 + '0' + #31 + '2,3',
    'NONE',
    'NONE',
    'y' + #31 + #31 + '0' + #31 + '0,1;-1,-1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    'b' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    '1 ' + #31 + '0' + #31 + '2,4',
    'a' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    ' c' + #31 + '0' + #31 + '4,6',
    'y' + #31 + '0' + #31 + '6,7',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'y' + #31 + '0' + #31 + '0,1',
    'NONE',
    '1' + #31 + '0' + #31 + '0,1',
    '0' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '5,5',
    'NONE',
    '808' + #31 + '0' + #31 + '1,4',
    'NONE',
    ' xa' + #31 + 'a' + #31 + '1' + #31 + '1,4;3,4',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '0,1',
    'NONE',
    'z' + #31 + '0' + #31 + '1,2',
    'y' + #31 + '0' + #31 + '1,2',
    'a' + #31 + '0' + #31 + '4,5',
    'x' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'z' + #31 + '0' + #31 + '1,2',
    'b1' + #31 + '0' + #31 + '2,4',
    'x' + #31 + '0' + #31 + '0,1',
    'b' + #31 + '0' + #31 + '1,2',
    'z1x' + #31 + '0' + #31 + '1,4',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'a' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'x' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    '8' + #31 + '0' + #31 + '0,1',
    'NONE',
    '1y' + #31 + '0' + #31 + '1,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'z' + #31 + '0' + #31 + '0,1',
    'NONE',
    '0z0 xa' + #31 + #31 + '0' + #31 + '0,6;-1,-1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'z' + #31 + '0' + #31 + '2,3',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    '0x' + #31 + '0' + #31 + '0,2',
    'NONE',
    'NONE',
    'b' + #31 + #31 + '0' + #31 + '1,2;-1,-1',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'b' + #31 + '0' + #31 + '3,4',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'z0' + #31 + '0' + #31 + '0,2',
    #31 + #31 + '0' + #31 + '0,0;-1,-1',
    ' b0' + #31 + '0' + #31 + '2,5',
    'NONE',
    'y' + #31 + #31 + '0' + #31 + '2,3;-1,-1',
    'NONE',
    'NONE',
    ' ' + #31 + #31 + '0' + #31 + '0,1;-1,-1',
    'NONE',
    'NONE',
    'bz' + #31 + '0' + #31 + '1,3',
    'NONE',
    'y' + #31 + '0' + #31 + '0,1',
    '8a' + #31 + '0' + #31 + '0,2',
    #31 + #31 + '0' + #31 + '0,0;-1,-1',
    #31 + '0' + #31 + '0,0',
    'NONE',
    'NONE',
    #10 + 'z' + #31 + '0' + #31 + '2,4',
    'NONE',
    'NONE',
    'NONE',
    #31 + '0' + #31 + '0,0',
    'NONE',
    '1' + #31 + '0' + #31 + '4,5',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'c' + #31 + '0' + #31 + '0,1',
    'NONE',
    ' ' + #31 + '0' + #31 + '1,2',
    'NONE',
    'b' + #31 + '0' + #31 + '3,4',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    ' ' + #31 + '0' + #31 + '0,1',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'c' + #31 + '0' + #31 + '1,2',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'NONE',
    'c' + #31 + 'c' + #31 + '1' + #31 + '1,2;1,2',
    'NONE',
    'z' + #31 + '0' + #31 + '1,2',
    #31 + '0' + #31 + '2,2',
    'NONE',
    'NONE'
  );
  GErrPats: array[0..39] of string = (
    '*a',
    'a**',
    'a{2,1}',
    '(',
    ')',
    '[a',
    '[z-a]',
    '(?P<n>a)(?P<n>b)',
    '(?P<>a)',
    '(?i',
    '(?z)',
    '\x1',
    '\xg1',
    '(a)\2',
    '(?<=a+)b',
    'a\',
    '(?#comment',
    '(?<>a)',
    '(?',
    '(?P<a',
    '[a-\d]',
    '[\d-a]',
    '(?P<1x>a)',
    '(?(1)a',
    '\N{NO SUCH NAME}',
    'a{999999999999}',
    '(?P<n>a)(?P=n)(?P<n>b)',
    '(?i))',
    'a)',
    '(?P=n)',
    '(a',
    '[',
    '[]',
    '\u12',
    '\UFFFFFFFF',
    '\x{110000}',
    '(?(x)a|b)',
    '(?(1)a|b|c)',
    '(?a)(?u)a',
    '(?i-i:a)'
  );
var
  I: Integer;
begin
  for I := 0 to High(GPats) do
    CheckStr(GExp[I], MatchReprOf(ReSearch(GPats[I], GSubs[I])),
      Format('generated search %d', [I]));
  for I := 0 to High(GErrPats) do
    ExpectError(GErrPats[I], Format('generated error %d', [I]));
end;

var
  M: TReMatch;
  P: TRePattern;
  A: TStringArray;
  All: TReStringMatches;
  Matches: TReMatchList;
  I, Num: Integer;
  Names, Values: TStringArray;
  NewStr: string;

begin
  PassCount := 0;
  FailCount := 0;
  TestGenerated;

  { literals, classes, quantifiers }
  CheckStr('abc', NM(ReSearch('abc', 'xabcy')).Group(0), 'search literal golden');
  Check(not Assigned(ReMatch('abc', 'xabcy')), 'match anchors at 0 golden');
  CheckStr('aaab', NM(ReMatch('a.*b', 'aaab')).Group(0), 'greedy dot golden');
  CheckStr('aaab', NM(ReMatch('a.*?b', 'aaab')).Group(0), 'lazy dot golden');
  CheckStr('123', NM(ReSearch('\d+', 'ab123cd')).Group(0), 'digit class golden');
  CheckStr('a1_', NM(ReSearch('\w+', '-a1_-.')).Group(0), 'word class golden');
  CheckStr('b', NM(ReSearch('[^a]+', 'aab')).Group(0), 'negated class golden');
  CheckStr('aaa', NM(ReMatch('a{2,3}', 'aaaa')).Group(0), 'brace quantifier golden');
  CheckStr('aaa', NM(ReSearch('a++', 'aaa')).Group(0), 'possessive golden');
  Check(not Assigned(ReMatch('a++a', 'aaa')), 'possessive no backtrack golden');
  CheckStr('a', NM(ReMatch('a+?', 'aaa')).Group(0), 'lazy plus golden');

  { groups, backrefs, named groups }
  M := NM(ReSearch('(\d+)-(\d+)', 'x 123-45 y'));
  CheckStr('123', M.Group(1), 'group1 golden');
  CheckStr('45', M.Group(2), 'group2 golden');
  CheckInt(2, M.Start(1), 'group1 start golden');
  CheckInt(5, M.EndOf(1), 'group1 end golden');
  CheckInt(2, M.LastIndex, 'lastindex golden');
  CheckStr('', M.LastGroup, 'lastgroup unnamed golden');
  CheckStr('abcabc', NM(ReMatch('(abc)\1', 'abcabc')).Group(0), 'backref golden');
  P := ReCompile('(?P<word>\w+)@(?P<host>\w+)');
  M := NM(P.Search(' user@host '));
  CheckStr('user', M.Group('word'), 'named group golden');
  CheckStr('host', M.Group('host'), 'named group2 golden');
  CheckStr('host', M.LastGroup, 'lastgroup name golden');
  M.GroupDict(Names, Values);
  Check((Length(Names) = 2) and (Names[0] = 'word') and
    (Values[1] = 'host'), 'groupdict golden');
  M := NM(ReSearch('(a)|(b)', 'b'));
  CheckStr('', M.Group(1), 'unmatched group empty golden');
  CheckInt(-1, M.Start(1), 'unmatched group start -1 golden');
  CheckStr('b', M.Group(2), 'alternation group golden');
  CheckStr('a', NM(ReMatch('(a)*', 'aa')).Group(1), 'repeated group capture golden');

  { anchors and boundaries }
  CheckStr('b', NM(ReSearch('^b', 'a' + #10 + 'b', RE_MULTILINE)).Group(0),
    'multiline caret golden');
  Check(not Assigned(ReSearch('^b', 'a' + #10 + 'b')),
    'caret only at start golden');
  CheckStr('b', NM(ReSearch('b$', 'ab' + #10)).Group(0), 'dollar before final newline golden');
  Check(not Assigned(ReSearch('a$', 'ba' + #13 + #10)), 'dollar not before CR golden');
  CheckStr('a', NM(ReSearch('\b\w+\b', 'a word!')).Group(0), 'word boundary golden');
  Check(not Assigned(ReSearch('\B', '')), 'non-boundary empty golden');
  CheckStr('a', NM(ReMatch('\Aa', 'abc')).Group(0), 'backslash-A golden');
  CheckStr('abc', NM(ReSearch('abc\Z', 'abc')).Group(0), 'backslash-Z golden');
  CheckStr('', NM(ReCompile('$').Search('ab', 0, 0)).Group(0), 'dollar at endpos 0 golden');

  { flags }
  CheckStr('AbC', NM(ReSearch('(?i)abc', 'xxAbCyy')).Group(0), 'global ignorecase golden');
  CheckStr('K', NM(ReSearch('k', 'K', RE_IGNORECASE)).Group(0), 'ignorecase K golden');
  CheckStr(#$E2#$84#$AA, NM(ReSearch('k', #$E2#$84#$AA, RE_IGNORECASE)).Group(0),
    'ignorecase Kelvin golden');
  CheckStr(#$C5#$BF, NM(ReSearch('S', #$C5#$BF, RE_IGNORECASE)).Group(0),
    'ignorecase long-s golden');
  CheckStr('caf', NM(ReSearch('(?a)\w+', 'café')).Group(0), 'ascii flag golden');
  CheckStr('a', NM(ReSearch('(?s).', 'a b')).Group(0), 'dotall flag golden');
  Check(not Assigned(ReSearch('.', #10)), 'dot excludes newline golden');
  CheckStr('abc', NM(ReSearch('(?x)a b c', 'abc')).Group(0), 'verbose flag golden');
  CheckStr('Ab', NM(ReSearch('(?i:a)b', 'Ab')).Group(0), 'scoped flags golden');

  { unicode }
  CheckStr('١٢٣', NM(ReSearch('\d+', 'a١٢٣b')).Group(0), 'arabic digits golden');
  CheckStr('é', NM(ReSearch('é', 'café')).Group(0), 'unicode literal golden');
  M := NM(ReSearch('.', '😀x'));
  CheckInt(1, M.EndOf(0), 'emoji codepoint span golden');
  CheckStr('—', NM(ReSearch('\N{EM DASH}', 'a—b')).Group(0), 'named escape golden');
  CheckStr('一', NM(ReSearch('\N{CJK UNIFIED IDEOGRAPH-4E00}', '一文')).Group(0),
    'cjk named escape golden');

  { lookahead/behind, atomic, conditional }
  CheckStr('a', NM(ReSearch('a(?=b)', 'ab')).Group(0), 'lookahead golden');
  Check(not Assigned(ReSearch('a(?!b)', 'ab')), 'negative lookahead golden');
  CheckStr('b', NM(ReSearch('(?<=a)b', 'ab')).Group(0), 'lookbehind golden');
  CheckStr('b', NM(ReSearch('(?<!x)b', 'ab')).Group(0), 'negative lookbehind golden');
  Check(not Assigned(ReMatch('(?>a+)ab', 'aaab')), 'atomic group golden');
  CheckStr('aaab', NM(ReMatch('(a+)ab', 'aaab')).Group(0), 'non-atomic backtracks golden');
  CheckStr('ab', NM(ReMatch('(a)?(?(1)b|c)', 'ab')).Group(0), 'conditional yes golden');
  CheckStr('c', NM(ReMatch('(a)?(?(1)b|c)', 'c')).Group(0), 'conditional no golden');

  { pos / endpos }
  M := NM(ReCompile('b').Match('ab', 1));
  CheckInt(1, M.Start(0), 'match pos golden');
  Check(not Assigned(ReCompile('b').Match('ab', 0, 1)), 'match endpos bound golden');
  Check(NM(ReCompile('').Search('ab', 2)).Start(0) = 2, 'search at end golden');
  CheckStr('', NM(ReCompile('$').Search('ab', 0, 0)).Group(0), 'search dollar endpos0 golden');

  { finditer / findall empty-match scanner semantics }
  Matches := ReCompile('|a').FindIter('aaabbb');
  A := nil;
  for I := 0 to High(Matches) do
  begin
    SetLength(A, Length(A) + 1);
    A[I] := IntToStr(Matches[I].Start(0)) + '-' + IntToStr(Matches[I].EndOf(0)) +
      ':' + Matches[I].Group(0);
  end;
  CheckStr('0-0:,0-1:a,1-1:,1-2:a,2-2:,2-3:a,3-3:,4-4:,5-5:,6-6:',
    StringJoin(',', A), 'finditer alternation empty golden');
  CheckStr('1,22,333', StringJoin(',', ReFindAll('\d+', 'a1 b22 c333')),
    'findall golden');
  All := ReCompile('(\w)(\d)').FindAllGroups('a1b2');
  Check((Length(All) = 2) and (All[1][0] = 'b') and (All[1][1] = '2'),
    'findall groups golden');

  { sub / subn }
  CheckStr('host@user', ReSub('(\w+)@(\w+)', '\2@\1', 'user@host'),
    'sub backrefs golden');
  CheckStr('<hi>', ReSub('(?P<x>\w+)', '<\g<x>>', 'hi'), 'sub named template golden');
  CheckStr('A', ReSub('\w+', '\101', 'hi'), 'sub octal template golden');
  CheckStr('-a-b--d-', ReSub('x*', '-', 'abxd'), 'sub empty matches golden');
  CheckStr('AAa', ReSub('a', 'A', 'aaa', 2), 'sub count golden');
  ReCompile('a').Subn('A', 'aaa', 0, NewStr, Num);
  CheckStr('AAA', NewStr, 'subn text golden');
  CheckInt(3, Num, 'subn count golden');
  CheckStr('x<123>y', NM(ReSearch('(\d+)', 'x123y')).Expand('x<\1>y'),
    'expand golden');

  { split }
  A := ReSplit('\s+', 'one two  three');
  CheckStr('one|two|three', StringJoin('|', A), 'split golden');
  A := ReCompile('(x)').Split('axbxc');
  CheckStr('a|x|b|x|c', StringJoin('|', A), 'split groups golden');
  A := ReCompile(',').Split('a,b,c', 1);
  CheckStr('a|b,c', StringJoin('|', A), 'split maxsplit golden');
  A := ReCompile('a*').Split('aa');
  CheckInt(3, Length(A), 'split empty matches golden');

  { escape }
  CheckStr('a\.b\*c', ReEscape('a.b*c'), 'escape golden');
  CheckStr('a\ b', ReEscape('a b'), 'escape space golden');

  { errors }
  ExpectError('*a', 'nothing to repeat golden');
  ExpectError('a**', 'multiple repeat golden');
  ExpectError('a{2,1}', 'min greater max golden');
  ExpectError('(', 'unterminated group golden');
  ExpectError(')', 'unbalanced parenthesis golden');
  ExpectError('[a', 'unterminated charset golden');
  ExpectError('[z-a]', 'bad range golden');
  ExpectError('[\d-a]', 'bad range class golden');
  ExpectError('(?P<n>a)(?P<n>b)', 'group name redefinition golden');
  ExpectError('(?P<n>a)(?P=m)', 'unknown group name golden');
  ExpectError('(a)\2', 'invalid group reference golden');
  ExpectError('(?<=a+)b', 'variable lookbehind golden');
  ExpectError('a(?i)b', 'global flags not at start golden');
  ExpectError('\q', 'bad escape golden');
  ExpectError('\x1', 'incomplete hex escape golden');
  ExpectError('\N{NO SUCH NAME}', 'undefined char name golden');
  ExpectError('(?z)a', 'unknown extension golden');
  try
    ReCompile('a', RE_LOCALE);
    Check(False, 'locale flag raises (no exception)');
  except
    on E: EReError do
      CheckStr('cannot use LOCALE flag with a str pattern', E.Message,
        'locale flag golden');
  end;
  try
    ReCompile('[\d-a]');
    Check(False, 'bad range position (no exception)');
  except
    on E: EReError do
      CheckStr('bad character range \d-a at position 1', E.Message,
        'bad range position golden');
  end;

  { workspace pool: reentrant acquire falls back to fresh memory }
  Check(ReTestWorkspacePoolFallback, 'workspace pool fallback golden');

  { decode cache: repeat searches on one buffer, clear, large input }
  P := ReCompile('b+');
  M := NM(P.Search('aabbb'));
  CheckStr('bbb', M.Group(0), 'decode cache first search golden');
  M := NM(P.Search('aabbb'));
  CheckStr('bbb', M.Group(0), 'decode cache repeat search golden');
  P.ClearDecodeCache;
  M := NM(P.Search('aabbb'));
  CheckStr('bbb', M.Group(0), 'decode cache after clear golden');
  M := NM(P.Search(StringOfChar('a', 1100000) + 'bb'));
  CheckStr('bb', M.Group(0), 'decode over-cap search golden');

  { endpos ends the text for \Z too; pos is where the search began }
  CheckSearch('0 1 0', 'a\Z', 'ab', 0, 0, 1);
  CheckSearch('None', 'b\Z', 'abc');
  CheckSearch('2 3 0', 'b', 'aab');
  CheckSearch('2 3 1', 'b', 'aab', 0, 1);
  Matches := Re.ReCompile('b').FindIter('abab');
  CheckInt(0, Matches[1].Pos, 'finditer pos');
  Matches[0].Free;
  Matches[1].Free;
  { with ASCII only A to Z have two forms, in a class too }
  CheckSearch('None', '[kx]', #$E2#$84#$AA, RE_IGNORECASE or RE_ASCII);
  CheckSearch('None', '[sx]', #$C5#$BF, RE_IGNORECASE or RE_ASCII);
  CheckSearch('0 1 0', '[kx]', #$E2#$84#$AA, RE_IGNORECASE);
  CheckSearch('0 1 0', '[kx]', 'K', RE_IGNORECASE or RE_ASCII);
  CheckSearch('0 1 0', '[KX]', 'k', RE_IGNORECASE or RE_ASCII);
  CheckSearch('None', '[^k]', 'K', RE_IGNORECASE or RE_ASCII);
  { a group that comes again: the small letters are compared, no more }
  CheckSearch('None', '('#$CF#$83')\1', #$CF#$83#$CF#$82, RE_IGNORECASE);
  CheckSearch('0 2 0', '('#$CF#$83')\1', #$CF#$83#$CE#$A3, RE_IGNORECASE);
  { many look-aheads inside each other }
  CheckSearch('0 1 0', '(?:(?=(?=(?=(?=(?=(?=(?=(?=(?=(?:xx|b))))))))))|zz)b',
    'b');
  CheckSearch('0 1 0', '(?:zz|(?=(?=(?=(?=(?=(?=(?=(?=(?=(?:xx|b))))))))))' +
    ')b', 'b');
  { names of characters }
  CheckSearch('0 1 0', '\N{CJK COMPATIBILITY IDEOGRAPH-F900}', #$EF#$A4#$80);
  CheckSearch('0 1 0', '\N{digit one}', '1');
  CheckSearch('0 1 0', '\N{CJK UNIFIED IDEOGRAPH-4E00}', #$E4#$B8#$80);
  CheckSearch('undefined character name ''CJK UNIFIED IDEOGRAPH-2B73A''' +
    ' at position 0', '\N{CJK UNIFIED IDEOGRAPH-2B73A}', 'a');
  CheckTemplateError('octal escape value \400 outside of range 0-0o377' +
    ' at position 0', '\400');
  CheckTemplateError('octal escape value \567 outside of range 0-0o377' +
    ' at position 0', '\567');
  CheckSearch('invalid group reference 99999999999 at position 3',
    '(?(99999999999)a)', 'a');
  CheckTemplateError('invalid group reference 99999999999 at position 3',
    '\g<99999999999>');

  RunAllReGoldens;
  TestMissingGroups;
  TestDebugHook;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
