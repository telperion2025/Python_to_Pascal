unit Re;

{ Re - Free Pascal port of Python's re module.

  Full-port structure after CPython 3.12 (SHA 40533a4):
  ReParser (Lib/re/_parser.py transliteration) -> ReCompiler
  (Lib/re/_compiler.py bytecode, internal representation adapted -
  see that unit's header) -> ReVM (backtracking VM with _sre
  semantics). This unit is the public API surface corresponding to
  Lib/re/__init__.py: Pattern/Match objects and the module-level
  functions, with sre_parse_template-based substitution.

  Adaptations / documented gaps (see NOTICE.md for the full list):
    - Patterns and subjects are UTF-8 strings decoded to codepoints;
      match spans are codepoint indices as in CPython str.
    - A bytes pattern is made by ReCompileBytes. Its pattern, subjects,
      replacements and results are strings of any bytes, and its places
      count bytes. \d, \w, \s and IGNORECASE know only ASCII then. With
      the flag LOCALE, \w, \b and IGNORECASE know the letters of the C
      locale, those of the tables in ReVM. The unit Locale fills the
      tables when the program calls its SetLocale; a program that has
      not done so gets ASCII, where Python has already taken over the
      user's locale (the same unless it has one byte a character).
    - EndPos = -1 is the Pascal default meaning end-of-string
      (CPython explicit -1 means 0; other negatives clamp to 0 in both).
    - Match spans are codepoint indices (as in CPython); use
      ByteStart/ByteEnd/ByteSpanOf for UTF-8 byte offsets suitable
      for Copy() on the Pascal string (FPC addition).
    - Subjects are decoded to codepoints once per distinct string
      buffer per pattern (cache keyed by buffer identity; strings
      over 1 MiB are not retained, and ClearDecodeCache releases the
      cached subject explicitly), and the
      compile cache is a 1024-slot hash table guarded by a recursive
      critical section (eviction clears wholesale at 700 entries;
      evicted pattern objects are abandoned, never freed while
      possibly referenced).
    - Performance: compile once for loops - the module-level
      functions consult the compile cache on every call, so code
      applying a pattern to many strings should keep the TRePattern
      from ReCompile and reuse it (enables the decode cache, the
      memo below, and pooled VM workspaces). One VM workspace
      is allocated per top-level operation and reused across start
      positions; findall/sub/split
      extract spans directly without creating match objects; search
      skips positions by mandatory literal prefix (or first-char
      predicate); UTF-8 decode/encode are presized single
      allocations. bench/bench_re.pas measures the result. 
    - finditer/findall are materialized arrays (no lazy iterator).
    - A function as the replacement is a method variable; it gets a
      match that belongs to Sub. None of a group that took no part is ''
      there; Matched tells the two apart.
    - re.Scanner is TReScanner. An action is a method, a text or nothing;
      the results are strings.
    - findall with more than one group joins each match's groups with
      a Unit Separator character (FindAllGroups gives the structured
      form); unmatched groups read as '' (CPython: None).
    - subn returns (string, count) via out parameters.
    - The flag DEBUG prints what Python prints if the unit ReDebug is in
      the program, and does nothing without it.
    - re.purge cache internals beyond RePurge and TEMPLATE flag semantics
      are not reproduced.
    - Exception type for all re errors is EReError (CPython's
      IndexError for bad group references in Match methods raises
      EReError here).
    - backslash-N name lookup covers the name table in ReTables
      (selected blocks) plus algorithmic CJK ideograph names;
      other names raise "undefined character name". With the unit
      UnicodeDataX in the program all names are known. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ReParser, ReCompiler, ReVM;

type
  EReError = ReParser.EReError;

  TRePattern = class;
  TReMatch = class;

  TReMatchList = array of TReMatch;
  TReStringMatches = array of TStringArray;

  { a replacement worked out for each match, which the caller frees }
  TReReplaceFunc = function(M: TReMatch): string of object;

  { what pattern.scanner(string) gives: one match after the other }
  TRePatternScanner = class
  private
    FPattern: TRePattern;
    FSubject: string;
    FCPs: TIntArray;
    FPos, FEndPos, FNext: Integer;
    FMustAdvance, FDone: Boolean;
    function Step(M: TReMatch): TReMatch;
  public
    { the match at the end of the last one, or nil; the caller frees it }
    function Match: TReMatch;
    { the next match anywhere after the last one }
    function Search: TReMatch;
    property Pattern: TRePattern read FPattern;
  end;

  TRePattern = class
  public
    PatternStr: string;
    IsBytes: Boolean;
    Flags: Integer;
    Groups: Integer;
    IndexGroup: TStringArray;  { [gid] -> name or '' (gid 0 unused) }
    constructor Create(const APattern: string; AFlags: Integer;
      AIsBytes: Boolean = False);
    destructor Destroy; override;
    function Match(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function Search(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function FullMatch(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function FindIter(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatchList;
    function FindAllGroups(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReStringMatches;
    function FindAll(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TStringArray;
    function Scanner(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TRePatternScanner;
    function Sub(const Repl, S: string; Count: Integer = 0): string;
      overload;
    function Sub(Repl: TReReplaceFunc; const S: string;
      Count: Integer = 0): string; overload;
    procedure Subn(const Repl, S: string; Count: Integer;
      out NewString: string; out Num: Integer); overload;
    procedure Subn(Repl: TReReplaceFunc; const S: string; Count: Integer;
      out NewString: string; out Num: Integer); overload;
    function Split(const S: string; MaxSplit: Integer = 0): TStringArray;
    { Release the cached decoded subject (the cache otherwise keeps
      the last searched string alive; strings over the cache size
      cap are never retained - see NOTICE). }
    procedure ClearDecodeCache;
  private
    FProg: TReProgram;
    FDecodeStr: string;
    FDecodeCPs: TIntArray;
    FDecodeValid: Boolean;
    FPredKind: Integer;  { 0 none, 1 literal, 2 class }
    FPredCh: Integer;
    FPredMode: Integer;
    FPredCharset: Integer;
    FPrefixCPs: TIntArray;    { mandatory literal prefix, len >= 2 }
    FPrefixModes: TIntArray;
    procedure SetProgram(Tree: TReSubPattern; State: TReParseState);
    { the text of some characters }
    function Encode(const CPs: TIntArray; Start, Count: Integer): string;
    function Replace(const Repl: string; Func: TReReplaceFunc;
      const S: string; Count: Integer; out Num: Integer): string;
    function DecodeCached(const S: string): TIntArray;
    procedure ComputeFirstPredicate;
    function TryAt(const SubjectCPs: TIntArray; StartPos, Limit: Integer;
      RequireEnd, MustAdvance: Boolean): TReMatch;
    function SearchCPs(const SubjectCPs: TIntArray; Limit: Integer;
      FromPos: Integer; MustAdv: Boolean): TReMatch;
    function TryAtRun(const SubjectCPs: TIntArray; StartPos, Limit: Integer;
      RequireEnd, MustAdvance: Boolean;
      var WS: TReVMWorkspace; var Saves: TIntArray;
      out EndPos, LastGroup: Integer): Boolean;
    function SearchRunWS(const SubjectCPs: TIntArray; Limit: Integer;
      FromPos: Integer; MustAdv: Boolean; var WS: TReVMWorkspace;
      var Saves: TIntArray; out AttemptStart, LastGroup: Integer): Boolean;
    function MakeMatch(const SubjectCPs: TIntArray; const Saves: TIntArray;
      LastGroup, PosParam, EndParam: Integer): TReMatch;
  end;

  TReMatch = class
  public
    PatternRef: TRePattern;
    SubjectStr: string;
    Pos: Integer;
    EndPos: Integer;
    LastIndex: Integer;
    LastGroup: string;
    constructor Create(APattern: TRePattern; const ASubject: string;
      const SubjectCPs: TIntArray; const ASaves: TIntArray;
      APos, AEndPos, ALastIndex: Integer);
    function Group: string; overload;
    function Group(Idx: Integer): string; overload;
    function Group(const Name: string): string; overload;
    function Groups: TStringArray; overload;
    { with Default for the groups that took no part }
    function Groups(const Default: string): TStringArray; overload;
    procedure GroupDict(out Names, Values: TStringArray);
    { False for a group that took no part, which Python shows as None }
    function Matched(Idx: Integer): Boolean; overload;
    function Matched(const Name: string): Boolean; overload;
    function Start(Idx: Integer = 0): Integer;
    function EndOf(Idx: Integer = 0): Integer;
    procedure SpanOf(Idx: Integer; out S, E: Integer); overload;
    procedure SpanOf(out S, E: Integer); overload;
    function ByteStart(Idx: Integer = 0): Integer;
    function ByteEnd(Idx: Integer = 0): Integer;
    procedure ByteSpanOf(Idx: Integer; out S, E: Integer); overload;
    procedure ByteSpanOf(out S, E: Integer); overload;
    function Expand(const Template: string): string;
  private
    FSubjectCPs: TIntArray;
    FSaves: TIntArray;
    function GroupText(Idx: Integer): string;
    function ResolveGroup(const Name: string): Integer;
    procedure CheckGroupIdx(Idx: Integer);
  end;

  TReScanner = class;

  { what is done with a text that a phrase found. False means None: the
    text gives no result. Scanner.Match is the match }
  TReScanAction = function(Scanner: TReScanner; const Text: string;
    out Value: string): Boolean of object;

  { a pair of the lexicon: made by ReAction, ReToken and ReSkip }
  TReLexiconItem = record
    Phrase: string;
    Action: TReScanAction;
    Value: string;
    Skip: Boolean;
  end;

  { re.Scanner: cuts a text into pieces, each with the first phrase that
    matches }
  TReScanner = class
  private
    FLexicon: array of TReLexiconItem;
    FPattern: TRePattern;
    FMatch: TReMatch;
  public
    constructor Create(const Lexicon: array of TReLexiconItem;
      Flags: Integer = 0);
    destructor Destroy; override;
    { the results, and the rest of the text that no phrase matches }
    function Scan(const S: string; out Remainder: string): TStringArray;
    { the match of the action that is running }
    property Match: TReMatch read FMatch;
  end;

const
  RE_NOFLAG = 0;
  RE_ASCII = ReParser.RE_FLAG_ASCII;
  RE_IGNORECASE = ReParser.RE_FLAG_IGNORECASE;
  RE_LOCALE = ReParser.RE_FLAG_LOCALE;
  RE_MULTILINE = ReParser.RE_FLAG_MULTILINE;
  RE_DOTALL = ReParser.RE_FLAG_DOTALL;
  RE_VERBOSE = ReParser.RE_FLAG_VERBOSE;
  RE_UNICODE = ReParser.RE_FLAG_UNICODE;
  RE_TEMPLATE = ReParser.RE_FLAG_TEMPLATE;
  RE_DEBUG = ReParser.RE_FLAG_DEBUG;

function ReCompile(const Pattern: string; Flags: Integer = 0): TRePattern;
{ re.compile of a bytes pattern }
function ReCompileBytes(const Pattern: RawByteString;
  Flags: Integer = 0): TRePattern;
procedure RePurge;
function ReMatch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReSearch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReFullMatch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReFindIter(const Pattern, S: string; Flags: Integer = 0): TReMatchList;
function ReFindAll(const Pattern, S: string; Flags: Integer = 0): TStringArray;
function ReFindAllGroups(const Pattern, S: string;
  Flags: Integer = 0): TReStringMatches;
function ReSub(const Pattern, Repl, S: string; Count: Integer = 0;
  Flags: Integer = 0): string; overload;
function ReSub(const Pattern: string; Repl: TReReplaceFunc;
  const S: string; Count: Integer = 0; Flags: Integer = 0): string;
  overload;
procedure ReSubn(const Pattern, Repl, S: string; Count: Integer;
  Flags: Integer; out NewString: string; out Num: Integer);
function ReSplit(const Pattern, S: string; MaxSplit: Integer = 0;
  Flags: Integer = 0): TStringArray;
{ re.escape, of a str or of bytes }
function ReEscape(const S: string): string;

{ the pairs of a lexicon for TReScanner: the phrase and a method, a text
  that is always the result, or None }
function ReAction(const Phrase: string;
  Action: TReScanAction): TReLexiconItem;
function ReToken(const Phrase, Value: string): TReLexiconItem;
function ReSkip(const Phrase: string): TReLexiconItem;

{ Diagnostic test hook (not part of the CPython API): exercises the
  workspace-pool reentrancy fallback (second acquire while the pool
  is in use must yield a fresh workspace and leave the first
  untouched). Always compiled: FPC $DEFINE in a test program does
  not propagate to units, so a define-gated hook could silently
  vanish from manual test builds. Only the test runner calls it. }
function ReTestWorkspacePoolFallback: Boolean;

var
  { set by the unit ReDebug: called for each pattern with RE_DEBUG }
  ReDebugHook: procedure(const Pattern: string; Flags: Integer;
    IsBytes: Boolean) = nil;

implementation

{ ---- match object ---- }

{ ASaves has two places for every group: where it starts and ends }
constructor TReMatch.Create(APattern: TRePattern; const ASubject: string;
  const SubjectCPs: TIntArray; const ASaves: TIntArray;
  APos, AEndPos, ALastIndex: Integer);
begin
  inherited Create;
  PatternRef := APattern;
  SubjectStr := ASubject;
  FSubjectCPs := SubjectCPs;
  FSaves := ASaves;
  Pos := APos;
  EndPos := AEndPos;
  LastIndex := ALastIndex;
  { the name of the last group that took part, if it has one }
  if (ALastIndex >= 1) and (ALastIndex <= High(APattern.IndexGroup)) then
    LastGroup := APattern.IndexGroup[ALastIndex]
  else
    LastGroup := '';
end;

{ group 0 is the whole match }
procedure TReMatch.CheckGroupIdx(Idx: Integer);
begin
  if (Idx < 0) or (Idx > PatternRef.Groups) then
    raise EReError.Create('no such group', '', -1);
end;

{ the number of a named group }
function TReMatch.ResolveGroup(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 1 to PatternRef.Groups do
    if PatternRef.IndexGroup[I] = Name then
    begin
      Result := I;
      Exit;
    end;
  raise EReError.Create(
    Format('unknown group name %s', [RePythonRepr(Name)]), '', -1);
end;

{ the text of a group, '' when it did not take part }
function TReMatch.GroupText(Idx: Integer): string;
var
  S0, E0: Integer;
begin
  CheckGroupIdx(Idx);
  S0 := FSaves[Idx * 2];
  E0 := FSaves[Idx * 2 + 1];
  if (S0 < 0) or (E0 < 0) then
    Exit('');
  Result := PatternRef.Encode(FSubjectCPs, S0, E0 - S0);
end;

{ without an argument: the whole match }
function TReMatch.Group: string;
begin
  Result := GroupText(0);
end;

function TReMatch.Group(Idx: Integer): string;
begin
  Result := GroupText(Idx);
end;

function TReMatch.Group(const Name: string): string;
begin
  Result := GroupText(ResolveGroup(Name));
end;

{ all groups from 1 on }
function TReMatch.Groups: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, PatternRef.Groups);
  for I := 1 to PatternRef.Groups do
    Result[I - 1] := GroupText(I);
end;

function TReMatch.Groups(const Default: string): TStringArray;
var
  I: Integer;
begin
  { with Self, as the name alone is the result of this function }
  Result := Self.Groups();
  for I := 1 to PatternRef.Groups do
    if not Matched(I) then
      Result[I - 1] := Default;
end;

function TReMatch.Matched(Idx: Integer): Boolean;
begin
  Result := Start(Idx) >= 0;
end;

function TReMatch.Matched(const Name: string): Boolean;
begin
  Result := Start(ResolveGroup(Name)) >= 0;
end;

{ only the groups with names, in the order of their numbers }
procedure TReMatch.GroupDict(out Names, Values: TStringArray);
var
  I, N: Integer;
begin
  Names := nil;
  Values := nil;
  N := 0;
  { count them first, then fill the arrays }
  for I := 1 to PatternRef.Groups do
    if PatternRef.IndexGroup[I] <> '' then
      Inc(N);
  SetLength(Names, N);
  SetLength(Values, N);
  N := 0;
  for I := 1 to PatternRef.Groups do
    if PatternRef.IndexGroup[I] <> '' then
    begin
      Names[N] := PatternRef.IndexGroup[I];
      Values[N] := GroupText(I);
      Inc(N);
    end;
end;

{ -1 when the group did not take part }
function TReMatch.Start(Idx: Integer): Integer;
begin
  CheckGroupIdx(Idx);
  Result := FSaves[Idx * 2];
end;

function TReMatch.EndOf(Idx: Integer): Integer;
begin
  CheckGroupIdx(Idx);
  Result := FSaves[Idx * 2 + 1];
end;

procedure TReMatch.SpanOf(Idx: Integer; out S, E: Integer);
begin
  S := Start(Idx);
  E := EndOf(Idx);
end;

procedure TReMatch.SpanOf(out S, E: Integer);
begin
  SpanOf(0, S, E);
end;

{ the names and numbers of the named groups, for the template parser }
procedure BuildGroupNameArrays(Pat: TRePattern;
  out Names: TStringArray; out Ids: TIntArray);
var
  I: Integer;
begin
  Names := nil;
  Ids := nil;
  for I := 1 to Pat.Groups do
    if Pat.IndexGroup[I] <> '' then
    begin
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := Pat.IndexGroup[I];
      SetLength(Ids, Length(Ids) + 1);
      Ids[High(Ids)] := I;
    end;
end;

{ fill the groups of this match into a template }
function TReMatch.Expand(const Template: string): string;
var
  Parts: TReTemplateParts;
  I: Integer;
  GNames: TStringArray;
  GIds: TIntArray;
begin
  BuildGroupNameArrays(PatternRef, GNames, GIds);
  Parts := ReParseTemplate(Template, PatternRef.Groups, GNames, GIds,
    PatternRef.IsBytes);
  Result := '';
  { plain text and groups take turns }
  for I := 0 to High(Parts) do
    if Parts[I].IsGroup then
    begin
      if (Parts[I].Group < 0) or (Parts[I].Group > PatternRef.Groups) then
        raise EReError.Create(
          Format('invalid group reference %d', [Parts[I].Group]), '', -1);
      Result := Result + GroupText(Parts[I].Group);
    end
    else
      Result := Result + Parts[I].Text;
end;

{ how many bytes a code point has in UTF-8 }
function CPByteLen(CP: Integer): Integer;
begin
  if CP < $80 then
    Result := 1
  else if CP < $800 then
    Result := 2
  else if CP < $10000 then
    Result := 3
  else
    Result := 4;
end;

{ the place counted in bytes, from 0 }
function TReMatch.ByteStart(Idx: Integer): Integer;
var
  S0, I: Integer;
begin
  S0 := Start(Idx);
  if S0 < 0 then
    Exit(-1);
  if PatternRef.IsBytes then
    Exit(S0);
  Result := 0;
  { add up the bytes of all characters in front }
  for I := 0 to S0 - 1 do
    Inc(Result, CPByteLen(FSubjectCPs[I]));
end;

function TReMatch.ByteEnd(Idx: Integer): Integer;
var
  E0, I: Integer;
begin
  E0 := EndOf(Idx);
  if E0 < 0 then
    Exit(-1);
  if PatternRef.IsBytes then
    Exit(E0);
  Result := 0;
  for I := 0 to E0 - 1 do
    Inc(Result, CPByteLen(FSubjectCPs[I]));
end;

procedure TReMatch.ByteSpanOf(Idx: Integer; out S, E: Integer);
begin
  S := ByteStart(Idx);
  E := ByteEnd(Idx);
end;

procedure TReMatch.ByteSpanOf(out S, E: Integer);
begin
  ByteSpanOf(0, S, E);
end;

{ ---- pattern object ---- }

procedure AcquireReLock; forward;
procedure ReleaseReLock; forward;

const
  DECODE_CACHE_MAX_BYTES = 1048576;  { 1 MiB: larger subjects are decoded
    fresh per call and never retained by the cache }

{ each byte is a character }
function BytesToCPs(const S: RawByteString): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Ord(S[I]);
end;

function TRePattern.Encode(const CPs: TIntArray;
  Start, Count: Integer): string;
var
  I: Integer;
begin
  if not IsBytes then
    Exit(ReEncodeCPs(CPs, Start, Count));
  Result := '';
  SetLength(Result, Count);
  for I := 1 to Count do
    Result[I] := Char(CPs[Start + I - 1]);
end;

{ the code points of S; the last text is remembered }
function TRePattern.DecodeCached(const S: string): TIntArray;
begin
  AcquireReLock;
  try
    { the same buffer means the same text, without comparing it }
    if FDecodeValid and (Pointer(S) = Pointer(FDecodeStr)) and
      (Length(S) = Length(FDecodeStr)) then
    begin
      Result := FDecodeCPs;
      Exit;
    end;
    if IsBytes then
      Result := BytesToCPs(S)
    else
      Result := ReDecodeUTF8(S);
    { a very long text would stay in memory for nothing }
    if Length(S) <= DECODE_CACHE_MAX_BYTES then
    begin
      FDecodeCPs := Result;
      FDecodeStr := S;
      FDecodeValid := True;
    end;
  finally
    ReleaseReLock;
  end;
end;

{ lets go of the last text }
procedure TRePattern.ClearDecodeCache;
begin
  AcquireReLock;
  try
    FDecodeStr := '';
    FDecodeCPs := nil;
    FDecodeValid := False;
  finally
    ReleaseReLock;
  end;
end;

{ ---- VM workspace pool ----
  A top-level operation has a workspace to itself for its duration, also
  if another one is under way in the same thread or in others. Afterwards
  the workspace is kept for the next operation of any thread, unless there
  are enough idle ones. (One workspace for each thread would never be
  freed when the thread ends.) Release must be called with try/finally at
  every call site. }
const
  MAX_IDLE_WS = 8;

var
  FIdleWS: array[0..MAX_IDLE_WS - 1] of PReVMWorkspace;
  FIdleCount: Integer = 0;

{ take an idle workspace, or make one }
function AcquireVMWorkspace: PReVMWorkspace;
begin
  Result := nil;
  AcquireReLock;
  try
    if FIdleCount > 0 then
    begin
      Dec(FIdleCount);
      Result := FIdleWS[FIdleCount];
    end;
  finally
    ReleaseReLock;
  end;
  if Result = nil then
  begin
    New(Result);
    FillChar(Result^, SizeOf(TReVMWorkspace), 0);
  end;
end;

{ put it back for the next operation }
procedure ReleaseVMWorkspace(WS: PReVMWorkspace);
begin
  if WS = nil then
    Exit;
  AcquireReLock;
  try
    if FIdleCount < MAX_IDLE_WS then
    begin
      FIdleWS[FIdleCount] := WS;
      Inc(FIdleCount);
      Exit;
    end;
  finally
    ReleaseReLock;
  end;
  { frees its arrays too }
  Dispose(WS);
end;

{ for the tests: two operations at once must not share a workspace }
function ReTestWorkspacePoolFallback: Boolean;
var
  W1, W2, W3: PReVMWorkspace;
begin
  Result := False;
  W1 := AcquireVMWorkspace;
  try
    { leave some numbers in the first one }
    SetLength(W1^.SlotSaves[0], 3);
    W1^.SlotSaves[0][0] := 12345;
    W1^.SlotSaves[0][1] := -7;
    W1^.SlotSaves[0][2] := 99;
    W2 := AcquireVMWorkspace;
    try
      { the second one must be another one, and empty }
      if (W2 = nil) or (W2 = W1) then
        Exit;
      if (Length(W2^.Stack) <> 0) or (Length(W2^.SlotSaves[0]) <> 0) then
        Exit;
      SetLength(W2^.SlotSaves[0], 2);
      W2^.SlotSaves[0][0] := -999;
    finally
      ReleaseVMWorkspace(W2);
    end;
    { the numbers of the first one must still be there }
    if Length(W1^.SlotSaves[0]) <> 3 then
      Exit;
    if (W1^.SlotSaves[0][0] <> 12345) or (W1^.SlotSaves[0][1] <> -7) or
      (W1^.SlotSaves[0][2] <> 99) then
      Exit;
    Result := True;
  finally
    SetLength(W1^.SlotSaves[0], 0);
    ReleaseVMWorkspace(W1);
  end;
  { the one put back last is taken first }
  W3 := AcquireVMWorkspace;
  try
    Result := Result and (W3 = W1);
  finally
    ReleaseVMWorkspace(W3);
  end;
end;

{ find what every match must begin with, to skip places quickly }
procedure TRePattern.ComputeFirstPredicate;
var
  I: Integer;
  Instr: TReInstr;
begin
  { 0: nothing known, 1: a character, 2: a character class }
  FPredKind := 0;
  FPredCharset := -1;
  { Mandatory literal prefix: straight-line OP_LITERAL sequence from
    the start (OP_SAVE/OP_AT consume nothing, so skipping them keeps
    the prefix a necessary condition for a match at a position). }
  FPrefixCPs := nil;
  FPrefixModes := nil;
  I := 1;  { skip whole-match Save }
  while I <= High(FProg.Code) do
  begin
    Instr := FProg.Code[I];
    if Instr.Op = OP_LITERAL then
    begin
      SetLength(FPrefixCPs, Length(FPrefixCPs) + 1);
      SetLength(FPrefixModes, Length(FPrefixModes) + 1);
      FPrefixCPs[High(FPrefixCPs)] := Instr.Ch;
      FPrefixModes[High(FPrefixModes)] := Instr.X;
      Inc(I);
    end
    else if (Instr.Op = OP_SAVE) or (Instr.Op = OP_AT) then
      Inc(I)
    else
      Break;
  end;
  { one character alone is handled by the test below }
  if Length(FPrefixCPs) < 2 then
  begin
    FPrefixCPs := nil;
    FPrefixModes := nil;
  end;
  I := 1;  { skip whole-match Save }
  while I <= High(FProg.Code) do
  begin
    Instr := FProg.Code[I];
    case Instr.Op of
      OP_SAVE, OP_COUNTER_INIT:
        Inc(I);
      OP_REPEAT_LOOP:
        begin
          { the repeat may be left out, so the match can start with anything }
          if Instr.MinRep = 0 then
            Exit;
          { go into the body, which runs at least once }
          I := Instr.Y;
        end;
      OP_REPEAT_ONE:
        begin
          if Instr.MinRep = 0 then
            Exit;
          { the single item that is repeated }
          Instr := FProg.Units[Instr.UnitIdx];
          if Instr.Op = OP_LITERAL then
          begin
            FPredKind := 1;
            FPredCh := Instr.Ch;
            FPredMode := Instr.X;
          end
          else if Instr.Op = OP_CLASS then
          begin
            FPredKind := 2;
            FPredCharset := Instr.CharsetIdx;
          end;
          Exit;
        end;
      OP_LITERAL:
        begin
          FPredKind := 1;
          FPredCh := Instr.Ch;
          FPredMode := Instr.X;
          Exit;
        end;
      OP_CLASS:
        begin
          FPredKind := 2;
          FPredCharset := Instr.CharsetIdx;
          Exit;
        end;
    { a branch, an assertion and so on: nothing can be said }
    else
      Exit;
    end;
  end;
end;

{ parse the pattern and turn it into a program for the matcher }
constructor TRePattern.Create(const APattern: string; AFlags: Integer;
  AIsBytes: Boolean);
var
  State: TReParseState;
  SubPat: TReSubPattern;
begin
  inherited Create;
  PatternStr := APattern;
  IsBytes := AIsBytes;
  SubPat := ReParsePattern(APattern, AFlags, State, AIsBytes);
  try
    SetProgram(SubPat, State);
  finally
    State.Free;
  end;
end;

destructor TRePattern.Destroy;
begin
  FProg.Free;
  inherited Destroy;
end;

{ turn a parsed pattern into a program, in place of the one that is there }
procedure TRePattern.SetProgram(Tree: TReSubPattern; State: TReParseState);
var
  I: Integer;
begin
  Flags := State.Flags;
  { the count includes group 0 }
  Groups := State.GroupsCount - 1;
  SetLength(IndexGroup, Groups + 1);
  for I := 0 to High(IndexGroup) do
    IndexGroup[I] := '';
  { names are kept by the number of their group }
  for I := 0 to High(State.GroupDictNames) do
    IndexGroup[State.GroupDictIds[I]] := State.GroupDictNames[I];
  FreeAndNil(FProg);
  FProg := ReCompileProgram(Tree, State.Flags);
  FDecodeValid := False;
  FDecodeCPs := nil;
  FDecodeStr := '';
  ComputeFirstPredicate;
end;

{ the caller sets the text, which only it knows }
function TRePattern.MakeMatch(const SubjectCPs: TIntArray;
  const Saves: TIntArray; LastGroup, PosParam, EndParam: Integer): TReMatch;
begin
  Result := TReMatch.Create(Self, '', SubjectCPs, Saves,
    PosParam, EndParam, LastGroup);
end;

{ the text of a group from the bare numbers, without a match object }
function GroupTextRun(Pat: TRePattern; const CPs: TIntArray;
  const Saves: TIntArray; Idx: Integer): string;
var
  S0, E0: Integer;
begin
  S0 := Saves[Idx * 2];
  E0 := Saves[Idx * 2 + 1];
  if (S0 < 0) or (E0 < 0) then
    Exit('');
  Result := Pat.Encode(CPs, S0, E0 - S0);
end;

{ one attempt at one place; Saves gets the groups }
function TRePattern.TryAtRun(const SubjectCPs: TIntArray;
  StartPos, Limit: Integer; RequireEnd, MustAdvance: Boolean;
  var WS: TReVMWorkspace; var Saves: TIntArray;
  out EndPos, LastGroup: Integer): Boolean;
var
  I: Integer;
begin
  if Length(Saves) <> 2 * (Groups + 1) then
    SetLength(Saves, 2 * (Groups + 1));
  { nothing has matched yet }
  for I := 0 to High(Saves) do
    Saves[I] := -1;
  Result := ReVMMatchRangeWS(FProg, SubjectCPs, 0, High(FProg.Code),
    StartPos, Limit, RequireEnd, MustAdvance, Saves, EndPos,
    LastGroup, WS);
end;

{ one attempt that gives a match object }
function TRePattern.TryAt(const SubjectCPs: TIntArray;
  StartPos, Limit: Integer; RequireEnd, MustAdvance: Boolean): TReMatch;
var
  Saves, Owned: TIntArray;
  EndPos, LastGroup, I: Integer;
  Ok: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  WSP := AcquireVMWorkspace;
  try
    Ok := TryAtRun(SubjectCPs, StartPos, Limit, RequireEnd, MustAdvance,
      WSP^, Saves, EndPos, LastGroup);
    if Ok then
    begin
      { The match owns its saves; the workspace slot buffer is reused. }
      Owned := nil;
      SetLength(Owned, Length(Saves));
      for I := 0 to High(Saves) do
        Owned[I] := Saves[I];
      Result := MakeMatch(SubjectCPs, Owned, LastGroup, StartPos, Limit);
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

{ try one place after the other until the pattern matches }
function TRePattern.SearchRunWS(const SubjectCPs: TIntArray;
  Limit: Integer; FromPos: Integer; MustAdv: Boolean;
  var WS: TReVMWorkspace; var Saves: TIntArray;
  out AttemptStart, LastGroup: Integer): Boolean;
var
  S, EndPos, K: Integer;
  PrefOK: Boolean;
begin
  Result := False;
  AttemptStart := FromPos;
  LastGroup := 0;
  for S := FromPos to Limit do
  begin
    { the first characters are known: compare them first }
    if Length(FPrefixCPs) >= 2 then
    begin
      { Mandatory literal prefix must occur at S (within Limit). }
      if S + Length(FPrefixCPs) > Limit then
        Continue;
      PrefOK := True;
      for K := 0 to High(FPrefixCPs) do
        if not ReFoldEq(FPrefixCPs[K], SubjectCPs[S + K],
          FPrefixModes[K]) then
        begin
          PrefOK := False;
          Break;
        end;
      if not PrefOK then
        Continue;
    end
    { only the first character or its class is known }
    else if (FPredKind <> 0) and (S < Length(SubjectCPs)) then
    begin
      if FPredKind = 1 then
      begin
        if not ReFoldEq(FPredCh, SubjectCPs[S], FPredMode) then
          Continue;
      end
      else if not ReCharsetMatch(FProg.Charsets[FPredCharset],
        SubjectCPs[S]) then
        Continue;
    end
    { the end of the text: there is no character left to begin with }
    else if (FPredKind <> 0) and (S >= Length(SubjectCPs)) then
      Continue;
    { only at the first place must the match be longer than nothing }
    if TryAtRun(SubjectCPs, S, Limit, False,
      MustAdv and (S = FromPos), WS, Saves, EndPos, LastGroup) then
    begin
      AttemptStart := S;
      Result := True;
      Exit;
    end;
  end;
end;

{ the search that gives a match object }
function TRePattern.SearchCPs(const SubjectCPs: TIntArray;
  Limit: Integer; FromPos: Integer; MustAdv: Boolean): TReMatch;
var
  Saves, Owned: TIntArray;
  WSP: PReVMWorkspace;
  AttemptStart, LastGroup, I: Integer;
begin
  Result := nil;
  Saves := nil;
  WSP := AcquireVMWorkspace;
  try
    if SearchRunWS(SubjectCPs, Limit, FromPos, MustAdv, WSP^, Saves,
      AttemptStart, LastGroup) then
    begin
      { the match gets a copy, as the numbers belong to the workspace }
      Owned := nil;
      SetLength(Owned, Length(Saves));
      for I := 0 to High(Saves) do
        Owned[I] := Saves[I];
      Result := MakeMatch(SubjectCPs, Owned, LastGroup, FromPos, Limit);
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

{ -1 stands for the end of the text }
function ResolveEndPos(EndPos, Len: Integer): Integer;
begin
  if EndPos = -1 then
    Result := Len
  else if EndPos < 0 then
    Result := 0
  else if EndPos > Len then
    Result := Len
  else
    Result := EndPos;
end;

{ a place outside the text is moved to its nearest end }
function ClampPos(Pos, Len: Integer): Integer;
begin
  if Pos < 0 then
    Result := 0
  else if Pos > Len then
    Result := Len
  else
    Result := Pos;
end;

{ only at Pos }
function TRePattern.Match(const S: string; Pos: Integer;
  EndPos: Integer): TReMatch;
var
  CPs: TIntArray;
  P0, L0: Integer;
begin
  Result := nil;
  CPs := DecodeCached(S);
  P0 := ClampPos(Pos, Length(CPs));
  L0 := ResolveEndPos(EndPos, Length(CPs));
  Result := TryAt(CPs, P0, L0, False, False);
  if Assigned(Result) then
    Result.SubjectStr := S;
end;

{ at Pos or anywhere after it }
function TRePattern.Search(const S: string; Pos: Integer;
  EndPos: Integer): TReMatch;
var
  CPs: TIntArray;
  P0, L0: Integer;
begin
  Result := nil;
  CPs := DecodeCached(S);
  P0 := ClampPos(Pos, Length(CPs));
  L0 := ResolveEndPos(EndPos, Length(CPs));
  Result := SearchCPs(CPs, L0, P0, False);
  if Assigned(Result) then
    Result.SubjectStr := S;
end;

{ from Pos to EndPos completely }
function TRePattern.FullMatch(const S: string; Pos: Integer;
  EndPos: Integer): TReMatch;
var
  CPs: TIntArray;
  P0, L0: Integer;
begin
  Result := nil;
  CPs := DecodeCached(S);
  P0 := ClampPos(Pos, Length(CPs));
  L0 := ResolveEndPos(EndPos, Length(CPs));
  Result := TryAt(CPs, P0, L0, True, False);
  if Assigned(Result) then
    Result.SubjectStr := S;
end;

{ all matches, one after the other }
function TRePattern.FindIter(const S: string; Pos: Integer;
  EndPos: Integer): TReMatchList;
var
  CPs, Saves, Owned: TIntArray;
  First, Len, AttemptStart, LastGroup, MStart, MEnd, I: Integer;
  M: TReMatch;
  MustAdv: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  CPs := DecodeCached(S);
  Len := ResolveEndPos(EndPos, Length(CPs));
  Pos := ClampPos(Pos, Length(CPs));
  First := Pos;
  MustAdv := False;
  WSP := AcquireVMWorkspace;
  try
    while Pos <= Len do
    begin
      if not SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      { a copy for each match }
      Owned := nil;
      SetLength(Owned, Length(Saves));
      for I := 0 to High(Saves) do
        Owned[I] := Saves[I];
      { where the search began, not where this match was found }
      M := MakeMatch(CPs, Owned, LastGroup, First, Len);
      M.SubjectStr := S;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := M;
      { after an empty match the next one at this place must be longer }
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

{ the texts of the groups for every match }
function TRePattern.FindAllGroups(const S: string; Pos: Integer;
  EndPos: Integer): TReStringMatches;
var
  CPs, Saves: TIntArray;
  Len, AttemptStart, LastGroup, MStart, MEnd, I, G: Integer;
  MustAdv: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  CPs := DecodeCached(S);
  Len := ResolveEndPos(EndPos, Length(CPs));
  Pos := ClampPos(Pos, Length(CPs));
  MustAdv := False;
  WSP := AcquireVMWorkspace;
  try
    while Pos <= Len do
    begin
      if not SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      SetLength(Result, Length(Result) + 1);
      I := High(Result);
      { without groups: the whole match }
      if Groups = 0 then
      begin
        SetLength(Result[I], 1);
        Result[I][0] := GroupTextRun(Self, CPs, Saves, 0);
      end
      else
      begin
        SetLength(Result[I], Groups);
        for G := 1 to Groups do
          Result[I][G - 1] := GroupTextRun(Self, CPs, Saves, G);
      end;
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

{ one text for each match }
function TRePattern.FindAll(const S: string; Pos: Integer;
  EndPos: Integer): TStringArray;
var
  AllGroups: TReStringMatches;
  I, G: Integer;
  Entry: string;
begin
  Result := nil;
  AllGroups := FindAllGroups(S, Pos, EndPos);
  SetLength(Result, Length(AllGroups));
  for I := 0 to High(AllGroups) do
  begin
    if Length(AllGroups[I]) = 1 then
      Result[I] := AllGroups[I][0]
    else
    { several groups are joined with the character 31 between them }
    begin
      Entry := '';
      for G := 0 to High(AllGroups[I]) do
      begin
        if G > 0 then
          Entry := Entry + #31;
        Entry := Entry + AllGroups[I][G];
      end;
      Result[I] := Entry;
    end;
  end;
end;

{ the replacement for one match }
function ExpandParts(Pat: TRePattern; const CPs: TIntArray;
  const Saves: TIntArray; const Parts: TReTemplateParts): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
    if Parts[I].IsGroup then
      Result := Result + GroupTextRun(Pat, CPs, Saves, Parts[I].Group)
    else
      Result := Result + Parts[I].Text;
end;

{ the work of Sub and Subn: with a template, or with Func if that is not
  nil }
function TRePattern.Replace(const Repl: string; Func: TReReplaceFunc;
  const S: string; Count: Integer; out Num: Integer): string;
var
  Parts: TReTemplateParts;
  CPs, Saves, Owned: TIntArray;
  Len, Pos, Last: Integer;
  AttemptStart, LastGroup, MStart, MEnd: Integer;
  MustAdv: Boolean;
  GroupNames: TStringArray;
  GroupIds: TIntArray;
  B: TStringBuilder;
  WSP: PReVMWorkspace;
  M: TReMatch;
begin
  Parts := nil;
  if not Assigned(Func) then
  begin
    { read the template once, before searching }
    BuildGroupNameArrays(Self, GroupNames, GroupIds);
    Parts := ReParseTemplate(Repl, Groups, GroupNames, GroupIds, IsBytes);
  end;
  CPs := DecodeCached(S);
  Len := Length(CPs);
  Saves := nil;
  SBInit(B);
  Num := 0;
  Pos := 0;
  Last := 0;
  MustAdv := False;
  WSP := AcquireVMWorkspace;
  try
    while Pos <= Len do
    begin
      { a count of 0 means all }
      if (Count > 0) and (Num >= Count) then
        Break;
      if not SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      { the text between the matches, then the replacement }
      PyTypes.SBAppend(B, Encode(CPs, Last, MStart - Last));
      if Assigned(Func) then
      begin
        { a copy, as the function may use this pattern too }
        Owned := System.Copy(Saves);
        M := MakeMatch(CPs, Owned, LastGroup, 0, Len);
        try
          M.SubjectStr := S;
          PyTypes.SBAppend(B, Func(M));
        finally
          M.Free;
        end;
      end
      else
        PyTypes.SBAppend(B, ExpandParts(Self, CPs, Saves, Parts));
      Inc(Num);
      Last := MEnd;
      { as in FindIter }
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
  { what is left after the last match }
  PyTypes.SBAppend(B, Encode(CPs, Last, Len - Last));
  Result := PyTypes.SBToString(B);
end;

{ the new text only }
function TRePattern.Sub(const Repl, S: string; Count: Integer): string;
var
  Num: Integer;
begin
  Result := Replace(Repl, nil, S, Count, Num);
end;

function TRePattern.Sub(Repl: TReReplaceFunc; const S: string;
  Count: Integer): string;
var
  Num: Integer;
begin
  Result := Replace('', Repl, S, Count, Num);
end;

{ the new text and the number of replacements }
procedure TRePattern.Subn(const Repl, S: string; Count: Integer;
  out NewString: string; out Num: Integer);
begin
  NewString := Replace(Repl, nil, S, Count, Num);
end;

procedure TRePattern.Subn(Repl: TReReplaceFunc; const S: string;
  Count: Integer; out NewString: string; out Num: Integer);
begin
  NewString := Replace('', Repl, S, Count, Num);
end;

{ cut the text at the matches }
function TRePattern.Split(const S: string; MaxSplit: Integer): TStringArray;
var
  CPs, Saves: TIntArray;
  Len, Pos, Last, NumSplits, G: Integer;
  AttemptStart, LastGroup, MStart, MEnd: Integer;
  MustAdv: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  CPs := DecodeCached(S);
  Len := Length(CPs);
  Pos := 0;
  Last := 0;
  NumSplits := 0;
  MustAdv := False;
  WSP := AcquireVMWorkspace;
  try
    while Pos <= Len do
    begin
      { 0 means no limit }
      if (MaxSplit > 0) and (NumSplits >= MaxSplit) then
        Break;
      if not SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Encode(CPs, Last, MStart - Last);
      { the groups of the separator are part of the result }
      for G := 1 to Groups do
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := GroupTextRun(Self, CPs, Saves, G);
      end;
      Inc(NumSplits);
      Last := MEnd;
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Encode(CPs, Last, Len - Last);
end;

{ ---- scanners ---- }

function TRePattern.Scanner(const S: string; Pos: Integer;
  EndPos: Integer): TRePatternScanner;
begin
  Result := TRePatternScanner.Create;
  Result.FPattern := Self;
  Result.FSubject := S;
  Result.FCPs := DecodeCached(S);
  Result.FPos := ClampPos(Pos, Length(Result.FCPs));
  Result.FEndPos := ResolveEndPos(EndPos, Length(Result.FCPs));
  Result.FNext := Result.FPos;
end;

{ go on behind this match; without one the scanner is at its end }
function TRePatternScanner.Step(M: TReMatch): TReMatch;
begin
  Result := M;
  if M = nil then
  begin
    FDone := True;
    Exit;
  end;
  M.SubjectStr := FSubject;
  M.Pos := FPos;
  { after an empty match the next one at this place must be longer }
  FMustAdvance := M.EndOf = M.Start;
  FNext := M.EndOf;
end;

function TRePatternScanner.Match: TReMatch;
begin
  { also with an end before the start, where an empty match is possible }
  if FDone then
    Exit(nil);
  Result := Step(FPattern.TryAt(FCPs, FNext, FEndPos, False,
    FMustAdvance));
end;

function TRePatternScanner.Search: TReMatch;
begin
  if FDone or (FNext > FEndPos) then
    Exit(nil);
  Result := Step(FPattern.SearchCPs(FCPs, FEndPos, FNext, FMustAdvance));
end;

function ReAction(const Phrase: string;
  Action: TReScanAction): TReLexiconItem;
begin
  Result.Phrase := Phrase;
  Result.Action := Action;
  Result.Value := '';
  Result.Skip := False;
end;

function ReToken(const Phrase, Value: string): TReLexiconItem;
begin
  Result.Phrase := Phrase;
  Result.Action := nil;
  Result.Value := Value;
  Result.Skip := False;
end;

function ReSkip(const Phrase: string): TReLexiconItem;
begin
  Result.Phrase := Phrase;
  Result.Action := nil;
  Result.Value := '';
  Result.Skip := True;
end;

{ the phrases become the branches of one pattern, each in a group }
constructor TReScanner.Create(const Lexicon: array of TReLexiconItem;
  Flags: Integer);
var
  State: TReParseState;
  Phrases: array of TReParseState;
  Whole, Part: TReSubPattern;
  Branch, Node: TReNode;
  I, Gid, Most: Integer;
begin
  inherited Create;
  SetLength(FLexicon, Length(Lexicon));
  Phrases := nil;
  SetLength(Phrases, Length(Lexicon));
  State := TReParseState.Create;
  try
    State.Flags := Flags;
    Branch := Default(TReNode);
    Branch.Op := ReParser.OP_BRANCH;
    SetLength(Branch.Branches, Length(Lexicon));
    Most := 0;
    for I := 0 to High(Lexicon) do
    begin
      FLexicon[I] := Lexicon[I];
      Gid := State.OpenGroup('');
      Node := Default(TReNode);
      Node.Op := ReParser.OP_SUBPATTERN;
      Node.Group := Gid;
      Node.Child := ReParsePattern(Lexicon[I].Phrase, Flags, Phrases[I]);
      { the groups of a phrase have numbers of their own, which begin at 1
        again }
      if Phrases[I].GroupsCount - 1 > Most then
        Most := Phrases[I].GroupsCount - 1;
      Part := TReSubPattern.Create(State);
      Part.Append(Node);
      State.CloseGroup(Gid, Part);
      Branch.Branches[I] := Part;
    end;
    { DOWNPORT: raise -> error code }
    if Most > Length(Lexicon) then
      raise EReError.Create('invalid SRE code', '', -1);
    Whole := TReSubPattern.Create(State);
    Whole.Append(Branch);
    FPattern := TRePattern.Create('', 0);
    FPattern.SetProgram(Whole, State);
  finally
    { with the trees }
    for I := 0 to High(Phrases) do
      Phrases[I].Free;
    State.Free;
  end;
end;

destructor TReScanner.Destroy;
begin
  FPattern.Free;
  inherited Destroy;
end;

function TReScanner.Scan(const S: string;
  out Remainder: string): TStringArray;
var
  Walk: TRePatternScanner;
  M: TReMatch;
  Item: TReLexiconItem;
  Value: string;
  I, J: Integer;
  Keep: Boolean;
begin
  Result := nil;
  I := 0;
  Walk := FPattern.Scanner(S);
  try
    while True do
    begin
      M := Walk.Match;
      if M = nil then
        Break;
      try
        J := M.EndOf;
        { an empty match would go on for ever }
        if I = J then
          Break;
        Item := FLexicon[M.LastIndex - 1];
        Value := Item.Value;
        Keep := not Item.Skip;
        if Assigned(Item.Action) then
        begin
          FMatch := M;
          Keep := Item.Action(Self, M.Group, Value);
        end;
        if Keep then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Value;
        end;
        I := J;
      finally
        FMatch := nil;
        M.Free;
      end;
    end;
    Remainder := FPattern.Encode(Walk.FCPs, I, Length(Walk.FCPs) - I);
  finally
    Walk.Free;
  end;
end;

{ ---- module functions + cache ---- }

const
  { marks a bytes pattern among the flags that the cache looks at }
  BYTES_MARK = 1 shl 30;
  { a power of two, so that "and" can replace the division }
  CACHE_SIZE = 1024;
  { emptied at this number, so that there are always free places }
  CACHE_MAX = 700;

var
  FReLock: TRTLCriticalSection;
  FReLockInited: Boolean = False;
  { Single-entry memo for the last ReCompile lookup (hot-loop case:
    same pattern string repeatedly). Guarded by FReLock like the
    hash table; FLastPattern holds a reference, so its buffer
    identity is a sound key (same argument as the decode cache). }
  FLastPattern: string = '';
  FLastFlags: Integer = 0;
  FLastObj: TRePattern = nil;
  FHashPatterns: TStringArray;
  FHashFlags: TIntArray;
  FHashObjs: array of TRePattern;
  FHashUsed: array of Boolean;
  FHashCount: Integer = 0;

{ the same thread can take the lock several times }
procedure AcquireReLock;
begin
  if not FReLockInited then
  begin
    InitCriticalSection(FReLock);
    FReLockInited := True;
  end;
  EnterCriticalSection(FReLock);
end;

procedure ReleaseReLock;
begin
  LeaveCriticalSection(FReLock);
end;

{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
{ FNV-1a over the bytes of the pattern and its flags }
function HashOf(const Pattern: string; Flags: Integer): Cardinal;
var
  I: Integer;
  H: UInt64;
begin
  H := 1469598103934665603;
  for I := 1 to Length(Pattern) do
  begin
    H := H xor UInt64(Byte(Ord(Pattern[I])));
    H := H * 1099511628211;
  end;
  H := H xor UInt64(UInt32(Flags));
  H := H * 1099511628211;
  Result := Cardinal(H and UInt64($FFFFFFFF));
end;
{$OVERFLOWCHECKS ON}{$RANGECHECKS ON}

{ the objects are not freed, as a program may still use them }
procedure CacheClearAll;
var
  I: Integer;
begin
  for I := 0 to CACHE_SIZE - 1 do
    FHashUsed[I] := False;
  FHashCount := 0;
  FLastPattern := '';
  FLastObj := nil;
end;

{ the compiled pattern, taken from the cache when it is there; Flags may
  have BYTES_MARK }
function CachedPattern(const Pattern: string; Flags: Integer): TRePattern;
var
  Idx, StartIdx: Integer;
  Created: TRePattern;
begin
  { Python does not keep such a pattern, so it prints each time }
  if (Flags and RE_DEBUG <> 0) and Assigned(ReDebugHook) then
    ReDebugHook(Pattern, Flags and not BYTES_MARK, Flags and BYTES_MARK <> 0);
  AcquireReLock;
  try
    { the same string as last time: no need to search }
    if (FLastObj <> nil) and (FLastFlags = Flags) and
      (Length(FLastPattern) = Length(Pattern)) and
      (Pointer(FLastPattern) = Pointer(Pattern)) then
      Exit(FLastObj);
    StartIdx := Integer(HashOf(Pattern, Flags) and (CACHE_SIZE - 1));
    Idx := StartIdx;
    { look from this place on until a free one comes }
    while FHashUsed[Idx] do
    begin
      if (FHashPatterns[Idx] = Pattern) and (FHashFlags[Idx] = Flags) then
      begin
        FLastPattern := Pattern;
        FLastFlags := Flags;
        FLastObj := FHashObjs[Idx];
        Exit(FLastObj);
      end;
      Idx := (Idx + 1) and (CACHE_SIZE - 1);
    end;
    { not there: this raises an error for a bad pattern }
    Created := TRePattern.Create(Pattern, Flags and not BYTES_MARK,
      (Flags and BYTES_MARK) <> 0);
    { full: start again with an empty table }
    if FHashCount >= CACHE_MAX then
      CacheClearAll;
    Idx := StartIdx;
    while FHashUsed[Idx] do
      Idx := (Idx + 1) and (CACHE_SIZE - 1);
    FHashPatterns[Idx] := Pattern;
    FHashFlags[Idx] := Flags;
    FHashObjs[Idx] := Created;
    FHashUsed[Idx] := True;
    Inc(FHashCount);
    FLastPattern := Pattern;
    FLastFlags := Flags;
    FLastObj := Created;
    Result := Created;
  finally
    ReleaseReLock;
  end;
end;

function ReCompile(const Pattern: string; Flags: Integer): TRePattern;
begin
  Result := CachedPattern(Pattern, Flags);
end;

function ReCompileBytes(const Pattern: RawByteString;
  Flags: Integer): TRePattern;
begin
  Result := CachedPattern(Pattern, Flags or BYTES_MARK);
end;

{ re.purge }
procedure RePurge;
begin
  AcquireReLock;
  try
    CacheClearAll;
  finally
    ReleaseReLock;
  end;
end;

{ the functions of the module: compile, or take from the cache, and run }
function ReMatch(const Pattern, S: string; Flags: Integer): TReMatch;
begin
  Result := ReCompile(Pattern, Flags).Match(S);
end;

function ReSearch(const Pattern, S: string; Flags: Integer): TReMatch;
begin
  Result := ReCompile(Pattern, Flags).Search(S);
end;

function ReFullMatch(const Pattern, S: string; Flags: Integer): TReMatch;
begin
  Result := ReCompile(Pattern, Flags).FullMatch(S);
end;

function ReFindIter(const Pattern, S: string; Flags: Integer): TReMatchList;
begin
  Result := ReCompile(Pattern, Flags).FindIter(S);
end;

function ReFindAll(const Pattern, S: string; Flags: Integer): TStringArray;
begin
  Result := ReCompile(Pattern, Flags).FindAll(S);
end;

function ReFindAllGroups(const Pattern, S: string;
  Flags: Integer): TReStringMatches;
begin
  Result := ReCompile(Pattern, Flags).FindAllGroups(S);
end;

function ReSub(const Pattern, Repl, S: string; Count: Integer;
  Flags: Integer): string;
begin
  Result := ReCompile(Pattern, Flags).Sub(Repl, S, Count);
end;

function ReSub(const Pattern: string; Repl: TReReplaceFunc;
  const S: string; Count: Integer; Flags: Integer): string;
begin
  Result := ReCompile(Pattern, Flags).Sub(Repl, S, Count);
end;

procedure ReSubn(const Pattern, Repl, S: string; Count: Integer;
  Flags: Integer; out NewString: string; out Num: Integer);
begin
  ReCompile(Pattern, Flags).Subn(Repl, S, Count, NewString, Num);
end;

function ReSplit(const Pattern, S: string; MaxSplit: Integer;
  Flags: Integer): TStringArray;
begin
  Result := ReCompile(Pattern, Flags).Split(S, MaxSplit);
end;

{ a backslash before every character that has a meaning in a pattern }
function ReEscape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  { they are all ASCII, so UTF-8 and other bytes stay whole }
  for I := 1 to Length(S) do
  begin
    { brackets, operators, comment sign, blank and control characters }
    if S[I] in ['(', ')', '[', ']', '{', '}', '?', '*', '+', '-', '|',
      '^', '$', '\', '.', '&', '~', '#', ' ', #9, #10, #13, #11, #12] then
      Result := Result + '\';
    Result := Result + S[I];
  end;
end;


initialization
  InitCriticalSection(FReLock);
  FReLockInited := True;
  { all places of the table are free at first }
  SetLength(FHashPatterns, CACHE_SIZE);
  SetLength(FHashFlags, CACHE_SIZE);
  SetLength(FHashObjs, CACHE_SIZE);
  SetLength(FHashUsed, CACHE_SIZE);

end.
