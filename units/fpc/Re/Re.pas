unit Re;

{ Re - Free Pascal port of Python's re module (core subset).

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
    - Bytes patterns are not supported (str only); the LOCALE flag
      therefore always raises, as in CPython for str patterns.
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
    - findall with more than one group joins each match's groups with
      a Unit Separator character (FindAllGroups gives the structured
      form); unmatched groups read as '' (CPython: None).
    - subn returns (string, count) via out parameters.
    - re.Scanner, re.purge cache internals beyond RePurge, DEBUG
      flag dumping, and TEMPLATE flag semantics are not reproduced.
    - Exception type for all re errors is EReError (CPython's
      IndexError for bad group references in Match methods raises
      EReError here).
    - backslash-N name lookup covers the name table in ReTables
      (selected blocks) plus algorithmic CJK ideograph names;
      other names raise "undefined character name". }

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

  TRePattern = class
  public
    PatternStr: string;
    Flags: Integer;
    Groups: Integer;
    IndexGroup: TStringArray;  { [gid] -> name or '' (gid 0 unused) }
    constructor Create(const APattern: string; AFlags: Integer);
    function Match(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function Search(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function FullMatch(const S: string; Pos: Integer = 0;
      EndPos: Integer = -1): TReMatch;
    function FindIter(const S: string): TReMatchList;
    function FindAllGroups(const S: string): TReStringMatches;
    function FindAll(const S: string): TStringArray;
    function Sub(const Repl, S: string; Count: Integer = 0): string;
    procedure Subn(const Repl, S: string; Count: Integer;
      out NewString: string; out Num: Integer);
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
    function DecodeCached(const S: string): TIntArray;
    procedure ComputeFirstPredicate;
    function TryAt(const SubjectCPs: TIntArray; StartPos, Limit: Integer;
      RequireEnd, MustAdvance: Boolean; RealLength: Integer): TReMatch;
    function SearchCPs(const SubjectCPs: TIntArray; Limit: Integer;
      FromPos: Integer; MustAdv: Boolean): TReMatch;
    function TryAtRun(const SubjectCPs: TIntArray; StartPos, Limit: Integer;
      RequireEnd, MustAdvance: Boolean; RealLength: Integer;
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
    function Groups: TStringArray;
    procedure GroupDict(out Names, Values: TStringArray);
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
procedure RePurge;
function ReMatch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReSearch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReFullMatch(const Pattern, S: string; Flags: Integer = 0): TReMatch;
function ReFindIter(const Pattern, S: string; Flags: Integer = 0): TReMatchList;
function ReFindAll(const Pattern, S: string; Flags: Integer = 0): TStringArray;
function ReFindAllGroups(const Pattern, S: string;
  Flags: Integer = 0): TReStringMatches;
function ReSub(const Pattern, Repl, S: string; Count: Integer = 0;
  Flags: Integer = 0): string;
procedure ReSubn(const Pattern, Repl, S: string; Count: Integer;
  Flags: Integer; out NewString: string; out Num: Integer);
function ReSplit(const Pattern, S: string; MaxSplit: Integer = 0;
  Flags: Integer = 0): TStringArray;
function ReEscape(const S: string): string;
{ Diagnostic test hook (not part of the CPython API): exercises the
  workspace-pool reentrancy fallback (second acquire while the pool
  is in use must yield a fresh workspace and leave the first
  untouched). Always compiled: FPC $DEFINE in a test program does
  not propagate to units, so a define-gated hook could silently
  vanish from manual test builds. Only the test runner calls it. }
function ReTestWorkspacePoolFallback: Boolean;

implementation

type
  TSubstResult = record
    Text: string;
    Num: Integer;
  end;

{ ---- match object ---- }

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
  if (ALastIndex >= 1) and (ALastIndex <= High(APattern.IndexGroup)) then
    LastGroup := APattern.IndexGroup[ALastIndex]
  else
    LastGroup := '';
end;

procedure TReMatch.CheckGroupIdx(Idx: Integer);
begin
  if (Idx < 0) or (Idx > PatternRef.Groups) then
    raise EReError.Create('no such group', '', -1);
end;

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

function TReMatch.GroupText(Idx: Integer): string;
var
  S0, E0: Integer;
begin
  CheckGroupIdx(Idx);
  S0 := FSaves[Idx * 2];
  E0 := FSaves[Idx * 2 + 1];
  if (S0 < 0) or (E0 < 0) then
    Exit('');
  Result := ReEncodeCPs(FSubjectCPs, S0, E0 - S0);
end;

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

function TReMatch.Groups: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, PatternRef.Groups);
  for I := 1 to PatternRef.Groups do
    Result[I - 1] := GroupText(I);
end;

procedure TReMatch.GroupDict(out Names, Values: TStringArray);
var
  I, N: Integer;
begin
  Names := nil;
  Values := nil;
  N := 0;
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

function TReMatch.Expand(const Template: string): string;
var
  Parts: TReTemplateParts;
  I: Integer;
  GNames: TStringArray;
  GIds: TIntArray;
begin
  BuildGroupNameArrays(PatternRef, GNames, GIds);
  Parts := ReParseTemplate(Template, PatternRef.Groups, GNames, GIds);
  Result := '';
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

function TReMatch.ByteStart(Idx: Integer): Integer;
var
  S0, I: Integer;
begin
  S0 := Start(Idx);
  if S0 < 0 then
    Exit(-1);
  Result := 0;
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

function TRePattern.DecodeCached(const S: string): TIntArray;
begin
  AcquireReLock;
  try
    if FDecodeValid and (Pointer(S) = Pointer(FDecodeStr)) and
      (Length(S) = Length(FDecodeStr)) then
    begin
      Result := FDecodeCPs;
      Exit;
    end;
    Result := ReDecodeUTF8(S);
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
  One workspace per thread (threadvar: no locking, no cross-thread
  sharing). A top-level operation acquires the pooled workspace for
  its duration; nested/reentrant acquisition on the same thread
  (FPoolInUse already set) falls back to a fresh heap workspace, so
  the outer operation is never disturbed. Today no public entry
  point runs user callbacks mid-operation (sub takes a template
  string, not a function as in CPython re.sub), so reentrancy
  cannot occur yet; the flag keeps that true if a callback form of
  sub is ever added. Release must be called on the acquiring
  thread (try/finally at every call site). }
threadvar
  FPoolWS: TReVMWorkspace;
  FPoolInUse: Boolean;
  FPoolInited: Boolean;

function AcquireVMWorkspace: PReVMWorkspace;
begin
  if not FPoolInited then
  begin
    FillChar(FPoolWS, SizeOf(FPoolWS), 0);
    FPoolInUse := False;
    FPoolInited := True;
  end;
  if FPoolInUse then
  begin
    New(Result);
    FillChar(Result^, SizeOf(TReVMWorkspace), 0);
  end
  else
  begin
    FPoolInUse := True;
    Result := @FPoolWS;
  end;
end;

procedure ReleaseVMWorkspace(WS: PReVMWorkspace);
var
  I: Integer;
begin
  if WS = nil then
    Exit;
  if WS = @FPoolWS then
    FPoolInUse := False
  else
  begin
    WS^.Stack := nil;
    for I := 0 to 7 do
    begin
      WS^.SlotSaves[I] := nil;
      WS^.SlotCounters[I] := nil;
      WS^.SlotIterStarts[I] := nil;
    end;
    Dispose(WS);
  end;
end;

function ReTestWorkspacePoolFallback: Boolean;
var
  W1, W2, W3: PReVMWorkspace;
begin
  Result := False;
  W1 := AcquireVMWorkspace;
  try
    SetLength(W1^.SlotSaves[0], 3);
    W1^.SlotSaves[0][0] := 12345;
    W1^.SlotSaves[0][1] := -7;
    W1^.SlotSaves[0][2] := 99;
    W2 := AcquireVMWorkspace;
    try
      if (W2 = nil) or (W2 = W1) then
        Exit;
      if (Length(W2^.Stack) <> 0) or (Length(W2^.SlotSaves[0]) <> 0) then
        Exit;
      SetLength(W2^.SlotSaves[0], 2);
      W2^.SlotSaves[0][0] := -999;
    finally
      ReleaseVMWorkspace(W2);
    end;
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
  W3 := AcquireVMWorkspace;
  try
    Result := Result and (W3 = W1);
  finally
    ReleaseVMWorkspace(W3);
  end;
end;

procedure TRePattern.ComputeFirstPredicate;
var
  I: Integer;
  Instr: TReInstr;
begin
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
          if Instr.MinRep = 0 then
            Exit;
          I := Instr.Y;
        end;
      OP_REPEAT_ONE:
        begin
          if Instr.MinRep = 0 then
            Exit;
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
    else
      Exit;
    end;
  end;
end;

constructor TRePattern.Create(const APattern: string; AFlags: Integer);
var
  State: TReParseState;
  SubPat: TReSubPattern;
  I: Integer;
begin
  inherited Create;
  PatternStr := APattern;
  SubPat := ReParsePattern(APattern, AFlags, State);
  Flags := State.Flags;
  Groups := State.GroupsCount - 1;
  SetLength(IndexGroup, Groups + 1);
  for I := 0 to High(IndexGroup) do
    IndexGroup[I] := '';
  for I := 0 to High(State.GroupDictNames) do
    IndexGroup[State.GroupDictIds[I]] := State.GroupDictNames[I];
  FProg := ReCompileProgram(SubPat, State.Flags);
  FDecodeValid := False;
  FDecodeCPs := nil;
  FDecodeStr := '';
  ComputeFirstPredicate;
end;

function TRePattern.MakeMatch(const SubjectCPs: TIntArray;
  const Saves: TIntArray; LastGroup, PosParam, EndParam: Integer): TReMatch;
begin
  Result := TReMatch.Create(Self, '', SubjectCPs, Saves,
    PosParam, EndParam, LastGroup);
end;

function GroupTextRun(const CPs: TIntArray; const Saves: TIntArray;
  Idx: Integer): string;
var
  S0, E0: Integer;
begin
  S0 := Saves[Idx * 2];
  E0 := Saves[Idx * 2 + 1];
  if (S0 < 0) or (E0 < 0) then
    Exit('');
  Result := ReEncodeCPs(CPs, S0, E0 - S0);
end;

function TRePattern.TryAtRun(const SubjectCPs: TIntArray;
  StartPos, Limit: Integer; RequireEnd, MustAdvance: Boolean;
  RealLength: Integer; var WS: TReVMWorkspace; var Saves: TIntArray;
  out EndPos, LastGroup: Integer): Boolean;
var
  I: Integer;
begin
  if Length(Saves) <> 2 * (Groups + 1) then
    SetLength(Saves, 2 * (Groups + 1));
  for I := 0 to High(Saves) do
    Saves[I] := -1;
  Result := ReVMMatchRangeWS(FProg, SubjectCPs, 0, High(FProg.Code),
    StartPos, Limit, RealLength, RequireEnd, MustAdvance, Saves, EndPos,
    LastGroup, WS);
end;

function TRePattern.TryAt(const SubjectCPs: TIntArray;
  StartPos, Limit: Integer; RequireEnd, MustAdvance: Boolean;
  RealLength: Integer): TReMatch;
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
      RealLength, WSP^, Saves, EndPos, LastGroup);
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
    else if (FPredKind <> 0) and (S >= Length(SubjectCPs)) then
      Continue;
    if TryAtRun(SubjectCPs, S, Limit, False,
      MustAdv and (S = FromPos), Length(SubjectCPs), WS, Saves, EndPos,
      LastGroup) then
    begin
      AttemptStart := S;
      Result := True;
      Exit;
    end;
  end;
end;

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
      Owned := nil;
      SetLength(Owned, Length(Saves));
      for I := 0 to High(Saves) do
        Owned[I] := Saves[I];
      Result := MakeMatch(SubjectCPs, Owned, LastGroup, AttemptStart, Limit);
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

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

function ClampPos(Pos, Len: Integer): Integer;
begin
  if Pos < 0 then
    Result := 0
  else if Pos > Len then
    Result := Len
  else
    Result := Pos;
end;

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
  Result := TryAt(CPs, P0, L0, False, False, Length(CPs));
  if Assigned(Result) then
    Result.SubjectStr := S;
end;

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
  Result := TryAt(CPs, P0, L0, True, False, Length(CPs));
  if Assigned(Result) then
    Result.SubjectStr := S;
end;

function TRePattern.FindIter(const S: string): TReMatchList;
var
  CPs, Saves, Owned: TIntArray;
  Pos, Len, AttemptStart, LastGroup, MStart, MEnd, I: Integer;
  M: TReMatch;
  MustAdv: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  CPs := DecodeCached(S);
  Len := Length(CPs);
  Pos := 0;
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
      Owned := nil;
      SetLength(Owned, Length(Saves));
      for I := 0 to High(Saves) do
        Owned[I] := Saves[I];
      M := MakeMatch(CPs, Owned, LastGroup, AttemptStart, Len);
      M.SubjectStr := S;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := M;
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

function TRePattern.FindAllGroups(const S: string): TReStringMatches;
var
  CPs, Saves: TIntArray;
  Len, Pos, AttemptStart, LastGroup, MStart, MEnd, I, G: Integer;
  MustAdv: Boolean;
  WSP: PReVMWorkspace;
begin
  Result := nil;
  Saves := nil;
  CPs := DecodeCached(S);
  Len := Length(CPs);
  Pos := 0;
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
      if Groups = 0 then
      begin
        SetLength(Result[I], 1);
        Result[I][0] := GroupTextRun(CPs, Saves, 0);
      end
      else
      begin
        SetLength(Result[I], Groups);
        for G := 1 to Groups do
          Result[I][G - 1] := GroupTextRun(CPs, Saves, G);
      end;
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
end;

function TRePattern.FindAll(const S: string): TStringArray;
var
  AllGroups: TReStringMatches;
  I, G: Integer;
  Entry: string;
begin
  Result := nil;
  AllGroups := FindAllGroups(S);
  SetLength(Result, Length(AllGroups));
  for I := 0 to High(AllGroups) do
  begin
    if Length(AllGroups[I]) = 1 then
      Result[I] := AllGroups[I][0]
    else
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

function ExpandParts(const CPs: TIntArray; const Saves: TIntArray;
  const Parts: TReTemplateParts): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
    if Parts[I].IsGroup then
      Result := Result + GroupTextRun(CPs, Saves, Parts[I].Group)
    else
      Result := Result + Parts[I].Text;
end;

function DoSub(Pat: TRePattern; const Repl, S: string;
  Count: Integer): TSubstResult;
var
  Parts: TReTemplateParts;
  CPs, Saves: TIntArray;
  Len, Pos, Last, Num: Integer;
  AttemptStart, LastGroup, MStart, MEnd: Integer;
  MustAdv: Boolean;
  GroupNames: TStringArray;
  GroupIds: TIntArray;
  I: Integer;
  B: TStringBuilder;
  WSP: PReVMWorkspace;
begin
  BuildGroupNameArrays(Pat, GroupNames, GroupIds);
  Parts := ReParseTemplate(Repl, Pat.Groups, GroupNames, GroupIds);
  CPs := Pat.DecodeCached(S);
  Len := Length(CPs);
  Saves := nil;
  SBInit(B);
  Result.Num := 0;
  Pos := 0;
  Last := 0;
  MustAdv := False;
  WSP := AcquireVMWorkspace;
  try
    while Pos <= Len do
    begin
      if (Count > 0) and (Result.Num >= Count) then
        Break;
      if not Pat.SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      SBAppend(B, ReEncodeCPs(CPs, Last, MStart - Last));
      SBAppend(B, ExpandParts(CPs, Saves, Parts));
      Inc(Result.Num);
      Last := MEnd;
      MustAdv := MEnd = MStart;
      Pos := MEnd;
    end;
  finally
    ReleaseVMWorkspace(WSP);
  end;
  SBAppend(B, ReEncodeCPs(CPs, Last, Len - Last));
  Result.Text := SBToString(B);
end;

function TRePattern.Sub(const Repl, S: string; Count: Integer): string;
begin
  Result := DoSub(Self, Repl, S, Count).Text;
end;

procedure TRePattern.Subn(const Repl, S: string; Count: Integer;
  out NewString: string; out Num: Integer);
var
  R: TSubstResult;
begin
  R := DoSub(Self, Repl, S, Count);
  NewString := R.Text;
  Num := R.Num;
end;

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
      if (MaxSplit > 0) and (NumSplits >= MaxSplit) then
        Break;
      if not SearchRunWS(CPs, Len, Pos, MustAdv, WSP^, Saves, AttemptStart,
        LastGroup) then
        Break;
      MStart := Saves[0];
      MEnd := Saves[1];
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ReEncodeCPs(CPs, Last, MStart - Last);
      for G := 1 to Groups do
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := GroupTextRun(CPs, Saves, G);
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
  Result[High(Result)] := ReEncodeCPs(CPs, Last, Len - Last);
end;

{ ---- module functions + cache ---- }

const
  CACHE_SIZE = 1024;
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

function ReCompile(const Pattern: string; Flags: Integer): TRePattern;
var
  Idx, StartIdx: Integer;
  Created: TRePattern;
begin
  AcquireReLock;
  try
    if (FLastObj <> nil) and (FLastFlags = Flags) and
      (Length(FLastPattern) = Length(Pattern)) and
      (Pointer(FLastPattern) = Pointer(Pattern)) then
      Exit(FLastObj);
    StartIdx := Integer(HashOf(Pattern, Flags) and (CACHE_SIZE - 1));
    Idx := StartIdx;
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
    Created := TRePattern.Create(Pattern, Flags);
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

procedure RePurge;
begin
  AcquireReLock;
  try
    CacheClearAll;
  finally
    ReleaseReLock;
  end;
end;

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

function ReEscape(const S: string): string;
var
  CPs: TIntArray;
  I, CP: Integer;
begin
  Result := '';
  CPs := ReDecodeUTF8(S);
  for I := 0 to High(CPs) do
  begin
    CP := CPs[I];
    if CP in [40, 41, 91, 93, 123, 125, 63, 42, 43, 45, 124, 94, 36, 92,
      46, 38, 126, 35, 32, 9, 10, 13, 11, 12] then
      Result := Result + '\';
    Result := Result + ReEncodeCP(CP);
  end;
end;


initialization
  InitCriticalSection(FReLock);
  FReLockInited := True;
  SetLength(FHashPatterns, CACHE_SIZE);
  SetLength(FHashFlags, CACHE_SIZE);
  SetLength(FHashObjs, CACHE_SIZE);
  SetLength(FHashUsed, CACHE_SIZE);

end.
