unit ReDebug;

{ ReDebug - what re.DEBUG prints, for the Re unit.

  Translated from CPython 3.12.13 Lib/re/_parser.py (SubPattern.dump) and
  Lib/re/_compiler.py (_code with all that it calls, and dis). Re matches
  with instructions of its own (see ReCompiler); the code here is the one
  that CPython would run, and it is made only to be printed.

  re.compile(pattern, re.DEBUG) prints the parsed pattern, an empty line and
  the code. A program with this unit in its uses clause does so too, each
  time that it compiles a pattern with the flag RE_DEBUG, and ReDebugText
  gives the text. Without this unit the flag does nothing.

  The words of the code have 32 bits, and the bitmaps are shown as on a
  machine with the low byte first. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ReParser;

{ the lines with LF between them; Flags are those given to re.compile }
function ReDebugText(const Pattern: string; Flags: Integer;
  IsBytes: Boolean = False): string;
{ prints it to standard output; the first part also when the code has an
  error, such as a look-behind without a fixed width }
procedure ReDebugPrint(const Pattern: string; Flags: Integer;
  IsBytes: Boolean);

implementation

uses
  ReTables, ReVM, Re, StringX;

const
  { OPCODES of _constants.py }
  C_FAILURE = 0;
  C_SUCCESS = 1;
  C_ANY = 2;
  C_ANY_ALL = 3;
  C_ASSERT = 4;
  C_ASSERT_NOT = 5;
  C_AT = 6;
  C_BRANCH = 7;
  C_CATEGORY = 8;
  C_CHARSET = 9;
  C_BIGCHARSET = 10;
  C_GROUPREF = 11;
  C_GROUPREF_EXISTS = 12;
  C_IN = 13;
  C_INFO = 14;
  C_JUMP = 15;
  C_LITERAL = 16;
  C_MARK = 17;
  C_MAX_UNTIL = 18;
  C_MIN_UNTIL = 19;
  C_NOT_LITERAL = 20;
  C_NEGATE = 21;
  C_RANGE = 22;
  C_REPEAT = 23;
  C_REPEAT_ONE = 24;
  C_SUBPATTERN = 25;
  C_MIN_REPEAT_ONE = 26;
  C_ATOMIC_GROUP = 27;
  C_POSSESSIVE_REPEAT = 28;
  C_POSSESSIVE_REPEAT_ONE = 29;
  C_GROUPREF_IGNORE = 30;
  C_IN_IGNORE = 31;
  C_LITERAL_IGNORE = 32;
  C_NOT_LITERAL_IGNORE = 33;
  C_GROUPREF_LOC_IGNORE = 34;
  C_IN_LOC_IGNORE = 35;
  C_LITERAL_LOC_IGNORE = 36;
  C_NOT_LITERAL_LOC_IGNORE = 37;
  C_GROUPREF_UNI_IGNORE = 38;
  C_IN_UNI_IGNORE = 39;
  C_LITERAL_UNI_IGNORE = 40;
  C_NOT_LITERAL_UNI_IGNORE = 41;
  C_RANGE_UNI_IGNORE = 42;

  CODE_NAMES: array[0..42] of string = (
    'FAILURE', 'SUCCESS', 'ANY', 'ANY_ALL', 'ASSERT', 'ASSERT_NOT', 'AT',
    'BRANCH', 'CATEGORY', 'CHARSET', 'BIGCHARSET', 'GROUPREF',
    'GROUPREF_EXISTS', 'IN', 'INFO', 'JUMP', 'LITERAL', 'MARK', 'MAX_UNTIL',
    'MIN_UNTIL', 'NOT_LITERAL', 'NEGATE', 'RANGE', 'REPEAT', 'REPEAT_ONE',
    'SUBPATTERN', 'MIN_REPEAT_ONE', 'ATOMIC_GROUP', 'POSSESSIVE_REPEAT',
    'POSSESSIVE_REPEAT_ONE', 'GROUPREF_IGNORE', 'IN_IGNORE',
    'LITERAL_IGNORE', 'NOT_LITERAL_IGNORE', 'GROUPREF_LOC_IGNORE',
    'IN_LOC_IGNORE', 'LITERAL_LOC_IGNORE', 'NOT_LITERAL_LOC_IGNORE',
    'GROUPREF_UNI_IGNORE', 'IN_UNI_IGNORE', 'LITERAL_UNI_IGNORE',
    'NOT_LITERAL_UNI_IGNORE', 'RANGE_UNI_IGNORE');

  { ATCODES and CHCODES without their prefix; the first eight of each are
    the AT_ and CAT_ constants of ReParser }
  AT_NAMES: array[0..11] of string = (
    'BEGINNING', 'BEGINNING_LINE', 'BEGINNING_STRING', 'BOUNDARY',
    'NON_BOUNDARY', 'END', 'END_LINE', 'END_STRING', 'LOC_BOUNDARY',
    'LOC_NON_BOUNDARY', 'UNI_BOUNDARY', 'UNI_NON_BOUNDARY');
  CH_NAMES: array[0..17] of string = (
    'DIGIT', 'NOT_DIGIT', 'SPACE', 'NOT_SPACE', 'WORD', 'NOT_WORD',
    'LINEBREAK', 'NOT_LINEBREAK', 'LOC_WORD', 'LOC_NOT_WORD', 'UNI_DIGIT',
    'UNI_NOT_DIGIT', 'UNI_SPACE', 'UNI_NOT_SPACE', 'UNI_WORD',
    'UNI_NOT_WORD', 'UNI_LINEBREAK', 'UNI_NOT_LINEBREAK');

  SRE_INFO_PREFIX = 1;
  SRE_INFO_LITERAL = 2;
  SRE_INFO_CHARSET = 4;

  MAXCODE = Int64($FFFFFFFF);
  CODEBITS = 32;
  CODESIZE = 4;

type
  TCodeWords = array of LongWord;

  { a member of a set, as _optimize_charset takes and gives them: Lo is the
    literal or the category, Lo and Hi the range, Words the bitmap }
  TSetItem = record
    Op: Integer;
    Lo, Hi: Integer;
    Words: TCodeWords;
  end;
  TSetItems = array of TSetItem;

  { iscased and tolower of a pattern; ckNone is None }
  TCaseKind = (ckNone, ckAscii, ckUnicode);

  TCodeMaker = class
  private
    FCode: TCodeWords;
    FLen: Integer;
    procedure Emit(Value: Int64);
    { a place for the distance that EndSkip fills in }
    function BeginSkip: Integer;
    procedure EndSkip(Place: Integer);
    procedure Compile(Pattern: TReSubPattern; Flags: Integer);
    procedure CompileNode(const Node: TReNode; Flags: Integer);
    procedure CompileLiteral(const Node: TReNode; Flags: Integer);
    procedure CompileRepeat(const Node: TReNode; Flags: Integer);
    procedure CompileCharset(const Charset: TSetItems; Flags: Integer);
    procedure CompileInfo(Pattern: TReSubPattern; Flags: Integer);
  public
    function Run(Pattern: TReSubPattern; Flags: Integer): TCodeWords;
  end;

  { dis() }
  TDisassembler = class
  private
    FCode: TCodeWords;
    FLabels: array of Boolean;
    FLevel, FOffsetWidth: Integer;
    FText: string;
    procedure Line(Start: Integer; const Text: string; Target: Integer = -1);
    procedure Line2(const Text: string);
    procedure Block(First, Last: Integer);
  public
    function Run(const Code: TCodeWords): string;
  end;

{ ---- letters ---- }

function IsCased(Kind: TCaseKind; CP: Integer): Boolean;
begin
  case Kind of
    ckAscii: Result := ((CP >= 65) and (CP <= 90)) or
      ((CP >= 97) and (CP <= 122));
    ckUnicode: Result := (ReVM.ReUniLower(CP) <> CP) or
      (ReVM.ReUniUpper(CP) <> CP);
  else
    Result := False;
  end;
end;

function ToLower(Kind: TCaseKind; CP: Integer): Integer;
begin
  Result := CP;
  if Kind = ckUnicode then
    Result := ReVM.ReUniLower(CP)
  else if (Kind = ckAscii) and (CP >= 65) and (CP <= 90) then
    Result := CP + 32;
end;

{ _EXTRA_CASES[CP]: a range of RE_CASEFIX_VALS }
function ExtraCases(CP: Integer; out First, Last: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(RE_CASEFIX_KEYS) do
    if RE_CASEFIX_KEYS[I] = CP then
    begin
      First := RE_CASEFIX_STARTS[I];
      Last := RE_CASEFIX_STARTS[I + 1] - 1;
      Exit(True);
    end;
  First := 0;
  Last := -1;
  Result := False;
end;

{ _get_iscased }
function CaseKind(Flags: Integer): TCaseKind;
begin
  if Flags and RE_FLAG_IGNORECASE = 0 then
    Result := ckNone
  else if Flags and RE_FLAG_UNICODE <> 0 then
    Result := ckUnicode
  else
    Result := ckAscii;
end;

function IgnoresByLocale(Flags: Integer): Boolean;
begin
  Result := (Flags and RE_FLAG_IGNORECASE <> 0) and
    (Flags and RE_FLAG_LOCALE <> 0);
end;

{ _combine_flags }
function CombineFlags(Flags, AddFlags, DelFlags: Integer): Integer;
const
  TYPE_FLAGS = RE_FLAG_ASCII or RE_FLAG_LOCALE or RE_FLAG_UNICODE;
begin
  if AddFlags and TYPE_FLAGS <> 0 then
    Flags := Flags and not TYPE_FLAGS;
  Result := (Flags or AddFlags) and not DelFlags;
end;

{ ---- sets ---- }

function SetItem(Op, Lo, Hi: Integer): TSetItem;
begin
  Result := Default(TSetItem);
  Result.Op := Op;
  Result.Lo := Lo;
  Result.Hi := Hi;
end;

procedure AddItem(var Items: TSetItems; const Item: TSetItem);
begin
  SetLength(Items, Length(Items) + 1);
  Items[High(Items)] := Item;
end;

{ the members of [...] }
function ItemsOf(const Node: TReNode): TSetItems;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Node.Items));
  for I := 0 to High(Node.Items) do
    case Node.Items[I].Op of
      OP_NEGATE:
        Result[I] := SetItem(C_NEGATE, 0, 0);
      OP_RANGE:
        Result[I] := SetItem(C_RANGE, Node.Items[I].Code, Node.Items[I].Hi);
      OP_CATEGORY:
        Result[I] := SetItem(C_CATEGORY, Node.Items[I].Cat, 0);
    else
      Result[I] := SetItem(C_LITERAL, Node.Items[I].Code, 0);
    end;
end;

{ _mk_bitmap }
function MakeBitmap(const Bits: TByteArray): TCodeWords;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Bits) div CODEBITS);
  for I := 0 to High(Bits) do
    if Bits[I] <> 0 then
      Result[I div CODEBITS] := Result[I div CODEBITS] or
        (LongWord(1) shl (I mod CODEBITS));
end;

{ the characters of a set as a map of 256 or 65536 entries }
type
  TCharMap = object
    Map: TByteArray;
    { False where Python has an IndexError }
    function Mark(CP: Integer): Boolean;
    function MarkFixed(CP: Integer; Kind: TCaseKind): Boolean;
  end;

function TCharMap.Mark(CP: Integer): Boolean;
begin
  Result := CP < Length(Map);
  if Result then
    Map[CP] := 1;
end;

{ CP, a small letter, with those that count as equal to it }
function TCharMap.MarkFixed(CP: Integer; Kind: TCaseKind): Boolean;
var
  K, First, Last: Integer;
begin
  Result := Mark(CP);
  if Result and (Kind = ckUnicode) and ExtraCases(CP, First, Last) then
    for K := First to Last do
      if not Mark(RE_CASEFIX_VALS[K]) then
        Exit(False);
end;

{ the end of _optimize_charset: a set of the whole BMP. A bitmap of all
  characters is cut into chunks of 256, and each different chunk is kept
  once; the words are the number of chunks, a byte for each part of the BMP
  that tells its chunk, and the chunks }
function BigCharset(const Map: TByteArray): TCodeWords;
var
  Data, Mapping: TByteArray;
  Bits: TCodeWords;
  I, J, Blocks: Integer;
begin
  Data := nil;
  Mapping := nil;
  SetLength(Mapping, 256);
  Blocks := 0;
  for I := 0 to 255 do
  begin
    J := 0;
    while (J < Blocks) and
      not CompareMem(@Data[J * 256], @Map[I * 256], 256) do
      Inc(J);
    if J = Blocks then
    begin
      Inc(Blocks);
      SetLength(Data, Blocks * 256);
      Move(Map[I * 256], Data[J * 256], 256);
    end;
    Mapping[I] := J;
  end;
  Bits := MakeBitmap(Data);
  Result := nil;
  SetLength(Result, 1 + 256 div CODESIZE + Length(Bits));
  Result[0] := Blocks;
  { _bytes_to_codes }
  for I := 0 to 255 do
    Result[1 + I div CODESIZE] := Result[1 + I div CODESIZE] or
      (LongWord(Mapping[I]) shl (8 * (I mod CODESIZE)));
  for I := 0 to High(Bits) do
    Result[1 + 256 div CODESIZE + I] := Bits[I];
end;

{ _optimize_charset; Kind is ckNone without IGNORECASE, or with LOCALE }
function OptimizeCharset(const Charset: TSetItems; Kind: TCaseKind;
  out HasCased: Boolean): TSetItems;
var
  Tail: TSetItems;
  Map: TCharMap;
  Item, Bitmap: TSetItem;
  I, C, P, Q, Runs: Integer;
  Fits: Boolean;
  Starts, Ends: array[0..1] of Integer;
begin
  Result := nil;
  Tail := nil;
  Map.Map := nil;
  SetLength(Map.Map, 256);
  HasCased := False;
  for I := 0 to High(Charset) do
  begin
    Item := Charset[I];
    while True do
    begin
      Fits := True;
      case Item.Op of
        C_LITERAL:
          if Kind <> ckNone then
          begin
            Item.Lo := ToLower(Kind, Item.Lo);
            Fits := Map.MarkFixed(Item.Lo, Kind);
            if Fits and not HasCased and IsCased(Kind, Item.Lo) then
              HasCased := True;
          end
          else
            Fits := Map.Mark(Item.Lo);
        C_RANGE:
          begin
            for C := Item.Lo to Item.Hi do
            begin
              if Kind <> ckNone then
                Fits := Map.MarkFixed(ToLower(Kind, C), Kind)
              else
                Fits := Map.Mark(C);
              if not Fits then
                Break;
            end;
            if Fits and (Kind <> ckNone) and not HasCased then
              for C := Item.Lo to Item.Hi do
                if IsCased(Kind, C) then
                begin
                  HasCased := True;
                  Break;
                end;
          end;
        C_NEGATE:
          AddItem(Result, Item);
      else
        AddItem(Tail, Item);
      end;
      if Fits then
        Break;
      { the set has characters beyond Latin-1: again with a larger map }
      if Length(Map.Map) = 256 then
      begin
        SetLength(Map.Map, 65536);
        Continue;
      end;
      { characters beyond the BMP stay as they are; those of a range that
        are inside it are in the map already }
      if Kind <> ckNone then
        if Item.Op = C_RANGE then
        begin
          if Kind = ckUnicode then
            Item.Op := C_RANGE_UNI_IGNORE;
          HasCased := True;
        end
        else if IsCased(Kind, Item.Lo) then
          HasCased := True;
      AddItem(Tail, Item);
      Break;
    end;
  end;

  { compress the map: up to two runs are literals or ranges }
  Runs := 0;
  Q := 0;
  while True do
  begin
    P := Q;
    while (P < Length(Map.Map)) and (Map.Map[P] = 0) do
      Inc(P);
    if P = Length(Map.Map) then
      Break;
    if Runs = 2 then
    begin
      Runs := -1;
      Break;
    end;
    Q := P;
    while (Q < Length(Map.Map)) and (Map.Map[Q] <> 0) do
      Inc(Q);
    Starts[Runs] := P;
    Ends[Runs] := Q;
    Inc(Runs);
  end;
  if Runs >= 0 then
  begin
    for I := 0 to Runs - 1 do
      if Ends[I] - Starts[I] = 1 then
        AddItem(Result, SetItem(C_LITERAL, Starts[I], 0))
      else
        AddItem(Result, SetItem(C_RANGE, Starts[I], Ends[I] - 1));
    for I := 0 to High(Tail) do
      AddItem(Result, Tail[I]);
    { the case was changed, or the new form is more compact; else the set
      is good enough as it was }
    if not HasCased and (Length(Result) >= Length(Charset)) then
      Result := Copy(Charset);
    Exit;
  end;

  if Length(Map.Map) = 256 then
  begin
    Bitmap := SetItem(C_CHARSET, 0, 0);
    Bitmap.Words := MakeBitmap(Map.Map);
  end
  else
  begin
    Bitmap := SetItem(C_BIGCHARSET, 0, 0);
    Bitmap.Words := BigCharset(Map.Map);
  end;
  AddItem(Result, Bitmap);
  for I := 0 to High(Tail) do
    AddItem(Result, Tail[I]);
end;

{ ---- the code generator ---- }

{ _simple: a pattern of one character }
function Simple(P: TReSubPattern): Boolean;
begin
  if Length(P.Data) <> 1 then
    Exit(False);
  if P.Data[0].Op = OP_SUBPATTERN then
    Exit((P.Data[0].Group <= 0) and Simple(P.Data[0].Child));
  Result := P.Data[0].Op in [OP_LITERAL, OP_NOT_LITERAL, OP_ANY, OP_IN];
end;

procedure TCodeMaker.Emit(Value: Int64);
begin
  if FLen = Length(FCode) then
    SetLength(FCode, FLen * 2 + 32);
  FCode[FLen] := LongWord(Value and MAXCODE);
  Inc(FLen);
end;

function TCodeMaker.BeginSkip: Integer;
begin
  Result := FLen;
  Emit(0);
end;

procedure TCodeMaker.EndSkip(Place: Integer);
begin
  FCode[Place] := FLen - Place;
end;

procedure TCodeMaker.Compile(Pattern: TReSubPattern; Flags: Integer);
var
  I: Integer;
begin
  for I := 0 to High(Pattern.Data) do
    CompileNode(Pattern.Data[I], Flags);
end;

{ LITERAL and NOT_LITERAL }
procedure TCodeMaker.CompileLiteral(const Node: TReNode; Flags: Integer);
var
  Kind: TCaseKind;
  Negated: Boolean;
  Low, Skip, First, Last, K: Integer;

  procedure EmitOne(Op, NotOp, Value: Integer);
  begin
    if Negated then
      Emit(NotOp)
    else
      Emit(Op);
    Emit(Value);
  end;

begin
  Negated := Node.Op = OP_NOT_LITERAL;
  Kind := CaseKind(Flags);
  if IgnoresByLocale(Flags) then
    EmitOne(C_LITERAL_LOC_IGNORE, C_NOT_LITERAL_LOC_IGNORE, Node.Code)
  else if not IsCased(Kind, Node.Code) then
    EmitOne(C_LITERAL, C_NOT_LITERAL, Node.Code)
  else
  begin
    Low := ToLower(Kind, Node.Code);
    if Kind = ckAscii then
      EmitOne(C_LITERAL_IGNORE, C_NOT_LITERAL_IGNORE, Low)
    else if not ExtraCases(Low, First, Last) then
      EmitOne(C_LITERAL_UNI_IGNORE, C_NOT_LITERAL_UNI_IGNORE, Low)
    else
    begin
      Emit(C_IN_UNI_IGNORE);
      Skip := BeginSkip;
      if Negated then
        Emit(C_NEGATE);
      Emit(C_LITERAL);
      Emit(Low);
      for K := First to Last do
      begin
        Emit(C_LITERAL);
        Emit(RE_CASEFIX_VALS[K]);
      end;
      Emit(C_FAILURE);
      EndSkip(Skip);
    end;
  end;
end;

procedure TCodeMaker.CompileRepeat(const Node: TReNode; Flags: Integer);
const
  { for _REPEATING_CODES: the loop, its end, and the form for one
    character; in the order of MIN_, MAX_ and POSSESSIVE_REPEAT }
  CODES: array[OP_MIN_REPEAT..OP_POSSESSIVE_REPEAT, 0..2] of Integer = (
    (C_REPEAT, C_MIN_UNTIL, C_MIN_REPEAT_ONE),
    (C_REPEAT, C_MAX_UNTIL, C_REPEAT_ONE),
    (C_POSSESSIVE_REPEAT, C_SUCCESS, C_POSSESSIVE_REPEAT_ONE));
var
  IsSimple: Boolean;
  Skip: Integer;
begin
  IsSimple := Simple(Node.Child);
  if IsSimple then
    Emit(CODES[Node.Op, 2])
  else
    Emit(CODES[Node.Op, 0]);
  Skip := BeginSkip;
  Emit(Node.MinRep);
  Emit(Node.MaxRep);
  Compile(Node.Child, Flags);
  if IsSimple then
    Emit(C_SUCCESS);
  EndSkip(Skip);
  if not IsSimple then
    Emit(CODES[Node.Op, 1]);
end;

{ _compile, for one node }
procedure TCodeMaker.CompileNode(const Node: TReNode; Flags: Integer);
var
  Charset: TSetItems;
  HasCased: Boolean;
  Tails: array of Integer;
  I, Skip, SkipNo, At: Integer;
  Kind: TCaseKind;
  Lo, Hi: Int64;
begin
  Kind := CaseKind(Flags);
  if IgnoresByLocale(Flags) then
    Kind := ckNone;
  case Node.Op of
    OP_LITERAL, OP_NOT_LITERAL:
      CompileLiteral(Node, Flags);
    OP_IN:
      begin
        Charset := OptimizeCharset(ItemsOf(Node), Kind, HasCased);
        if IgnoresByLocale(Flags) then
          Emit(C_IN_LOC_IGNORE)
        else if not HasCased then
          Emit(C_IN)
        else if Kind = ckAscii then
          Emit(C_IN_IGNORE)
        else
          Emit(C_IN_UNI_IGNORE);
        Skip := BeginSkip;
        CompileCharset(Charset, Flags);
        EndSkip(Skip);
      end;
    OP_ANY:
      if Flags and RE_FLAG_DOTALL <> 0 then
        Emit(C_ANY_ALL)
      else
        Emit(C_ANY);
    OP_MIN_REPEAT, OP_MAX_REPEAT, OP_POSSESSIVE_REPEAT:
      CompileRepeat(Node, Flags);
    OP_SUBPATTERN:
      begin
        if Node.Group > 0 then
        begin
          Emit(C_MARK);
          Emit((Node.Group - 1) * 2);
        end;
        Compile(Node.Child, CombineFlags(Flags, Node.AddFlags,
          Node.DelFlags));
        if Node.Group > 0 then
        begin
          Emit(C_MARK);
          Emit((Node.Group - 1) * 2 + 1);
        end;
      end;
    OP_ATOMIC_GROUP:
      { the SUCCESS at the end tells the repeats inside to stop }
      begin
        Emit(C_ATOMIC_GROUP);
        Skip := BeginSkip;
        Compile(Node.Child, Flags);
        Emit(C_SUCCESS);
        EndSkip(Skip);
      end;
    OP_SUCCESS:
      Emit(C_SUCCESS);
    OP_FAILURE:
      Emit(C_FAILURE);
    OP_ASSERT, OP_ASSERT_NOT:
      begin
        if Node.Op = OP_ASSERT then
          Emit(C_ASSERT)
        else
          Emit(C_ASSERT_NOT);
        Skip := BeginSkip;
        if Node.Dir >= 0 then
          { look ahead }
          Emit(0)
        else
        begin
          Node.Child.GetWidth(Lo, Hi);
          { DOWNPORT: raise -> error code }
          if Lo > MAXCODE then
            raise EReError.Create('looks too much behind', '', -1);
          if Lo <> Hi then
            raise EReError.Create('look-behind requires fixed-width pattern',
              '', -1);
          { look behind }
          Emit(Lo);
        end;
        Compile(Node.Child, Flags);
        Emit(C_SUCCESS);
        EndSkip(Skip);
      end;
    OP_AT:
      begin
        Emit(C_AT);
        At := Node.AtCode;
        if Flags and RE_FLAG_MULTILINE <> 0 then
          if At = AT_BEGINNING then
            At := AT_BEGINNING_LINE
          else if At = AT_END then
            At := AT_END_LINE;
        { AT_LOC_BOUNDARY is 8 and AT_UNI_BOUNDARY 10 }
        if At in [AT_BOUNDARY, AT_NON_BOUNDARY] then
          if Flags and RE_FLAG_LOCALE <> 0 then
            At := At - AT_BOUNDARY + 8
          else if Flags and RE_FLAG_UNICODE <> 0 then
            At := At - AT_BOUNDARY + 10;
        Emit(At);
      end;
    OP_BRANCH:
      begin
        Emit(C_BRANCH);
        Tails := nil;
        SetLength(Tails, Length(Node.Branches));
        for I := 0 to High(Node.Branches) do
        begin
          Skip := BeginSkip;
          Compile(Node.Branches[I], Flags);
          Emit(C_JUMP);
          Tails[I] := BeginSkip;
          EndSkip(Skip);
        end;
        Emit(C_FAILURE);
        for I := 0 to High(Tails) do
          EndSkip(Tails[I]);
      end;
    OP_GROUPREF:
      begin
        if Flags and RE_FLAG_IGNORECASE = 0 then
          Emit(C_GROUPREF)
        else if Flags and RE_FLAG_LOCALE <> 0 then
          Emit(C_GROUPREF_LOC_IGNORE)
        else if Kind = ckAscii then
          Emit(C_GROUPREF_IGNORE)
        else
          Emit(C_GROUPREF_UNI_IGNORE);
        Emit(Node.Group - 1);
      end;
    OP_GROUPREF_EXISTS:
      begin
        Emit(C_GROUPREF_EXISTS);
        Emit(Node.Group - 1);
        Skip := BeginSkip;
        Compile(Node.YesSub, Flags);
        if (Node.NoSub <> nil) and (Length(Node.NoSub.Data) > 0) then
        begin
          Emit(C_JUMP);
          SkipNo := BeginSkip;
          FCode[Skip] := FLen - Skip + 1;
          Compile(Node.NoSub, Flags);
          EndSkip(SkipNo);
        end
        else
          FCode[Skip] := FLen - Skip + 1;
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EReError.Create('internal: unsupported operand type', '', -1);
  end;
end;

{ _compile_charset }
procedure TCodeMaker.CompileCharset(const Charset: TSetItems;
  Flags: Integer);
var
  I, J, Cat: Integer;
begin
  for I := 0 to High(Charset) do
  begin
    Emit(Charset[I].Op);
    case Charset[I].Op of
      C_LITERAL:
        Emit(Charset[I].Lo);
      C_RANGE, C_RANGE_UNI_IGNORE:
        begin
          Emit(Charset[I].Lo);
          Emit(Charset[I].Hi);
        end;
      C_CHARSET, C_BIGCHARSET:
        for J := 0 to High(Charset[I].Words) do
          Emit(Charset[I].Words[J]);
      C_CATEGORY:
        begin
          Cat := Charset[I].Lo;
          { CATEGORY_LOC_WORD is 8 and CATEGORY_UNI_DIGIT 10 }
          if Flags and RE_FLAG_LOCALE <> 0 then
          begin
            if Cat in [CAT_WORD, CAT_NOT_WORD] then
              Cat := Cat - CAT_WORD + 8;
          end
          else if Flags and RE_FLAG_UNICODE <> 0 then
            Cat := Cat + 10;
          Emit(Cat);
        end;
    end;
  end;
  Emit(C_FAILURE);
end;

{ _get_literal_prefix: the characters that every match begins with. Skip is
  the number of them before the first group, or -1 for None. True when the
  pattern is nothing else. }
function LiteralPrefix(Pattern: TReSubPattern; Flags: Integer;
  var Prefix: TIntArray; out Skip: Integer): Boolean;
var
  Kind: TCaseKind;
  I, J, Flags1, Skip1: Integer;
  Prefix1: TIntArray;
  Whole: Boolean;
begin
  Prefix := nil;
  Skip := -1;
  Kind := CaseKind(Flags);
  for I := 0 to High(Pattern.Data) do
    case Pattern.Data[I].Op of
      OP_LITERAL:
        begin
          if IsCased(Kind, Pattern.Data[I].Code) then
            Exit(False);
          SetLength(Prefix, Length(Prefix) + 1);
          Prefix[High(Prefix)] := Pattern.Data[I].Code;
        end;
      OP_SUBPATTERN:
        begin
          Flags1 := CombineFlags(Flags, Pattern.Data[I].AddFlags,
            Pattern.Data[I].DelFlags);
          if IgnoresByLocale(Flags1) then
            Exit(False);
          Whole := LiteralPrefix(Pattern.Data[I].Child, Flags1, Prefix1,
            Skip1);
          if Skip < 0 then
            if Pattern.Data[I].Group > 0 then
              Skip := Length(Prefix)
            else if Skip1 >= 0 then
              Skip := Length(Prefix) + Skip1;
          for J := 0 to High(Prefix1) do
          begin
            SetLength(Prefix, Length(Prefix) + 1);
            Prefix[High(Prefix)] := Prefix1[J];
          end;
          if not Whole then
            Exit(False);
        end;
    else
      Exit(False);
    end;
  Result := True;
end;

{ _get_charset_prefix: the set that every match begins with, or nil }
function CharsetPrefix(Pattern: TReSubPattern; Flags: Integer): TSetItems;
var
  Kind: TCaseKind;
  Node: TReNode;
  Branch: TReSubPattern;
  I, C: Integer;
begin
  Result := nil;
  while True do
  begin
    if Length(Pattern.Data) = 0 then
      Exit;
    Node := Pattern.Data[0];
    if Node.Op <> OP_SUBPATTERN then
      Break;
    Pattern := Node.Child;
    Flags := CombineFlags(Flags, Node.AddFlags, Node.DelFlags);
    if IgnoresByLocale(Flags) then
      Exit;
  end;
  Kind := CaseKind(Flags);
  case Node.Op of
    OP_LITERAL:
      if not IsCased(Kind, Node.Code) then
        AddItem(Result, SetItem(C_LITERAL, Node.Code, 0));
    OP_BRANCH:
      for Branch in Node.Branches do
      begin
        if (Length(Branch.Data) = 0) or (Branch.Data[0].Op <> OP_LITERAL) or
          IsCased(Kind, Branch.Data[0].Code) then
          Exit(nil);
        AddItem(Result, SetItem(C_LITERAL, Branch.Data[0].Code, 0));
      end;
    OP_IN:
      begin
        Result := ItemsOf(Node);
        if Kind <> ckNone then
          for I := 0 to High(Result) do
            if Result[I].Op = C_LITERAL then
            begin
              if IsCased(Kind, Result[I].Lo) then
                Exit(nil);
            end
            else if Result[I].Op = C_RANGE then
            begin
              if Result[I].Hi > $FFFF then
                Exit(nil);
              for C := Result[I].Lo to Result[I].Hi do
                if IsCased(Kind, C) then
                  Exit(nil);
            end;
      end;
  end;
end;

{ _generate_overlap_table: for each place of the prefix, how many characters
  up to there are its beginning again }
function OverlapTable(const Prefix: TIntArray): TIntArray;
var
  I, Idx: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Prefix));
  for I := 1 to High(Prefix) do
  begin
    Idx := Result[I - 1];
    while (Prefix[I] <> Prefix[Idx]) and (Idx > 0) do
      Idx := Result[Idx - 1];
    if Prefix[I] = Prefix[Idx] then
      Result[I] := Idx + 1;
  end;
end;

{ _compile_info: the smallest and the largest width, and a prefix or a set
  that a match begins with }
procedure TCodeMaker.CompileInfo(Pattern: TReSubPattern; Flags: Integer);
var
  Lo, Hi: Int64;
  Prefix: TIntArray;
  Charset: TSetItems;
  Skip, PrefixSkip, Mask, V: Integer;
  Whole, HasCased: Boolean;
begin
  Pattern.GetWidth(Lo, Hi);
  if Hi > MAXCODE then
    Hi := MAXCODE;
  Emit(C_INFO);
  Skip := BeginSkip;
  Prefix := nil;
  PrefixSkip := 0;
  Charset := nil;
  Whole := False;
  if (Lo > 0) and not IgnoresByLocale(Flags) then
  begin
    Whole := LiteralPrefix(Pattern, Flags, Prefix, PrefixSkip);
    { without a prefix, look for a set }
    if Prefix = nil then
      Charset := CharsetPrefix(Pattern, Flags);
  end;
  Mask := 0;
  if Prefix <> nil then
  begin
    Mask := SRE_INFO_PREFIX;
    if (PrefixSkip < 0) and Whole then
      Mask := Mask or SRE_INFO_LITERAL;
  end
  else if Charset <> nil then
    Mask := SRE_INFO_CHARSET;
  Emit(Mask);
  if Lo < MAXCODE then
    Emit(Lo)
  else
    Emit(MAXCODE);
  Emit(Hi);
  if Prefix <> nil then
  begin
    Emit(Length(Prefix));
    if PrefixSkip < 0 then
      PrefixSkip := Length(Prefix);
    Emit(PrefixSkip);
    for V in Prefix do
      Emit(V);
    for V in OverlapTable(Prefix) do
      Emit(V);
  end
  else if Charset <> nil then
    CompileCharset(OptimizeCharset(Charset, ckNone, HasCased), Flags);
  EndSkip(Skip);
end;

{ _code }
function TCodeMaker.Run(Pattern: TReSubPattern;
  Flags: Integer): TCodeWords;
begin
  FCode := nil;
  FLen := 0;
  CompileInfo(Pattern, Flags);
  Compile(Pattern, Flags);
  Emit(C_SUCCESS);
  Result := Copy(FCode, 0, FLen);
end;

{ ---- dis ---- }

{ '%#02x' }
function HexText(V: LongWord): string;
begin
  Result := '0x' + LowerCase(HexStr(V, 8));
  while (Length(Result) > 3) and (Result[3] = '0') do
    Delete(Result, 3, 1);
end;

{ repr(chr(V)) }
function CharRepr(V: LongWord): string;
begin
  Result := StringX.PythonReprStr(ReParser.ReEncodeCP(V));
end;

{ MAXREPEAT by its name }
function RepeatText(V: LongWord): string;
begin
  if V = MAXREPEAT_CONST then
    Result := 'MAXREPEAT'
  else
    Result := IntToStr(V);
end;

{ bin() }
function BinText(V: Integer): string;
begin
  Result := '';
  repeat
    Result := Chr(Ord('0') + V and 1) + Result;
    V := V shr 1;
  until V = 0;
  Result := '0b' + Result;
end;

{ _hex_code of Count words }
function HexWords(const Code: TCodeWords; First, Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := First to First + Count - 1 do
  begin
    if I > First then
      Result := Result + ', ';
    Result := Result + '0x' + LowerCase(HexStr(Code[I], 8));
  end;
  Result := '[' + Result + ']';
end;

{ print_(text, to=Target); without a target it is -1 }
procedure TDisassembler.Line(Start: Integer; const Text: string;
  Target: Integer);
var
  Sign: Char;
begin
  if (Target >= 0) and (Target < Length(FLabels)) then
    FLabels[Target] := True;
  Sign := '.';
  if FLabels[Start] then
    Sign := ':';
  FText := FText + Format('%*d%s ', [FOffsetWidth, Start, Sign]) +
    StringOfChar(' ', 2 * (FLevel - 1)) + Text;
  if Target >= 0 then
    FText := FText + Format(' (to %d)', [Target]);
  FText := FText + #10;
end;

{ print_2 }
procedure TDisassembler.Line2(const Text: string);
begin
  FText := FText + StringOfChar(' ', FOffsetWidth + 2 * FLevel) + Text +
    #10;
end;

{ dis_ }
procedure TDisassembler.Block(First, Last: Integer);
var
  Start, I, J, Op, Skip, Count: Integer;
  Name, S, T: string;
begin
  Inc(FLevel);
  I := First;
  while I < Last do
  begin
    Start := I;
    Op := FCode[I];
    Name := CODE_NAMES[Op];
    Inc(I);
    case Op of
      C_SUCCESS, C_FAILURE, C_ANY, C_ANY_ALL, C_MAX_UNTIL, C_MIN_UNTIL,
      C_NEGATE:
        Line(Start, Name);
      C_LITERAL, C_NOT_LITERAL, C_LITERAL_IGNORE, C_NOT_LITERAL_IGNORE,
      C_LITERAL_UNI_IGNORE, C_NOT_LITERAL_UNI_IGNORE, C_LITERAL_LOC_IGNORE,
      C_NOT_LITERAL_LOC_IGNORE:
        begin
          Line(Start, Format('%s %s (%s)', [Name, HexText(FCode[I]),
            CharRepr(FCode[I])]));
          Inc(I);
        end;
      C_AT:
        begin
          Line(Start, Name + ' ' + AT_NAMES[FCode[I]]);
          Inc(I);
        end;
      C_CATEGORY:
        begin
          Line(Start, Name + ' ' + CH_NAMES[FCode[I]]);
          Inc(I);
        end;
      C_IN, C_IN_IGNORE, C_IN_UNI_IGNORE, C_IN_LOC_IGNORE, C_ATOMIC_GROUP:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d', [Name, Skip]), I + Skip);
          Block(I + 1, I + Skip);
          Inc(I, Skip);
        end;
      C_RANGE, C_RANGE_UNI_IGNORE:
        begin
          Line(Start, Format('%s %s %s (%s-%s)', [Name, HexText(FCode[I]),
            HexText(FCode[I + 1]), CharRepr(FCode[I]),
            CharRepr(FCode[I + 1])]));
          Inc(I, 2);
        end;
      C_CHARSET:
        begin
          Line(Start, Name + ' ' + HexWords(FCode, I, 256 div CODEBITS));
          Inc(I, 256 div CODEBITS);
        end;
      C_BIGCHARSET:
        begin
          Count := FCode[I];
          Inc(I);
          S := '';
          for J := 0 to 255 do
          begin
            if J > 0 then
              S := S + ', ';
            S := S + IntToStr((FCode[I + J div CODESIZE] shr
              (8 * (J mod CODESIZE))) and $FF);
          end;
          Line(Start, Format('%s %d [%s]', [Name, Count, S]));
          Inc(I, 256 div CODESIZE);
          Inc(FLevel);
          for J := 1 to Count do
          begin
            Line2(HexWords(FCode, I, 256 div CODEBITS));
            Inc(I, 256 div CODEBITS);
          end;
          Dec(FLevel);
        end;
      C_MARK, C_GROUPREF, C_GROUPREF_IGNORE, C_GROUPREF_UNI_IGNORE,
      C_GROUPREF_LOC_IGNORE:
        begin
          Line(Start, Format('%s %d', [Name, FCode[I]]));
          Inc(I);
        end;
      C_JUMP:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d', [Name, Skip]), I + Skip);
          Inc(I);
        end;
      C_BRANCH:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d', [Name, Skip]), I + Skip);
          while Skip <> 0 do
          begin
            Block(I + 1, I + Skip);
            Inc(I, Skip);
            Start := I;
            Skip := FCode[I];
            if Skip <> 0 then
              Line(Start, Format('branch %d', [Skip]), I + Skip)
            else
              Line(Start, CODE_NAMES[C_FAILURE]);
          end;
          Inc(I);
        end;
      C_REPEAT, C_REPEAT_ONE, C_MIN_REPEAT_ONE, C_POSSESSIVE_REPEAT,
      C_POSSESSIVE_REPEAT_ONE:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d %d %s', [Name, Skip, FCode[I + 1],
            RepeatText(FCode[I + 2])]), I + Skip);
          Block(I + 3, I + Skip);
          Inc(I, Skip);
        end;
      C_GROUPREF_EXISTS:
        begin
          Skip := FCode[I + 1];
          Line(Start, Format('%s %d %d', [Name, FCode[I], Skip]), I + Skip);
          Inc(I, 2);
        end;
      C_ASSERT, C_ASSERT_NOT:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d %d', [Name, Skip, FCode[I + 1]]),
            I + Skip);
          Block(I + 2, I + Skip);
          Inc(I, Skip);
        end;
      C_INFO:
        begin
          Skip := FCode[I];
          Line(Start, Format('%s %d %s %d %s', [Name, Skip,
            BinText(FCode[I + 1]), FCode[I + 2], RepeatText(FCode[I + 3])]),
            I + Skip);
          Start := I + 4;
          if FCode[I + 1] and SRE_INFO_PREFIX <> 0 then
          begin
            Count := FCode[I + 4];
            Line2(Format('  prefix_skip %d', [FCode[I + 5]]));
            Start := I + 6;
            S := '';
            T := '';
            for J := Start to Start + Count - 1 do
            begin
              if J > Start then
                S := S + ', ';
              S := S + HexText(FCode[J]);
              T := T + ReParser.ReEncodeCP(FCode[J]);
            end;
            Line2(Format('  prefix [%s] (%s)', [S,
              StringX.PythonReprStr(T)]));
            Inc(Start, Count);
            S := '';
            for J := Start to Start + Count - 1 do
            begin
              if J > Start then
                S := S + ', ';
              S := S + IntToStr(FCode[J]);
            end;
            Line2('  overlap [' + S + ']');
            Inc(Start, Count);
          end;
          if FCode[I + 1] and SRE_INFO_CHARSET <> 0 then
          begin
            Inc(FLevel);
            Line2('in');
            Block(Start, I + Skip);
            Dec(FLevel);
          end;
          Inc(I, Skip);
        end;
    else
      { DOWNPORT: raise -> error code }
      raise EReError.Create('internal: unknown code ' + Name, '', -1);
    end;
  end;
  Dec(FLevel);
end;

function TDisassembler.Run(const Code: TCodeWords): string;
begin
  FCode := Code;
  FLabels := nil;
  SetLength(FLabels, Length(Code) + 1);
  FLevel := 0;
  FText := '';
  FOffsetWidth := Length(IntToStr(Length(Code) - 1));
  Block(0, Length(Code));
  Result := FText;
end;

{ ---- SubPattern.dump ---- }

const
  { the names of the parser's codes, by its own numbers }
  NODE_NAMES: array[OP_FAILURE..OP_POSSESSIVE_REPEAT] of string = (
    'FAILURE', 'SUCCESS', 'ANY', 'ANY_ALL', 'ASSERT', 'ASSERT_NOT', 'AT',
    'BRANCH', 'CATEGORY', 'IN', 'LITERAL', 'NOT_LITERAL', 'NEGATE', 'RANGE',
    'GROUPREF', 'GROUPREF_EXISTS', 'SUBPATTERN', 'ATOMIC_GROUP',
    'MIN_REPEAT', 'MAX_REPEAT', 'POSSESSIVE_REPEAT');

function DumpText(P: TReSubPattern; Level: Integer): string;
var
  Pad: string;
  Node, Item: TReNode;
  I: Integer;
begin
  Result := '';
  Pad := StringOfChar(' ', 2 * Level);
  for Node in P.Data do
  begin
    Result := Result + Pad + NODE_NAMES[Node.Op];
    case Node.Op of
      OP_IN:
        begin
          Result := Result + #10;
          for Item in Node.Items do
          begin
            Result := Result + Pad + '  ' + NODE_NAMES[Item.Op];
            case Item.Op of
              OP_NEGATE: Result := Result + ' None';
              OP_RANGE: Result := Result + Format(' (%d, %d)', [Item.Code,
                Item.Hi]);
              OP_CATEGORY: Result := Result + ' CATEGORY_' +
                CH_NAMES[Item.Cat];
            else
              Result := Result + Format(' %d', [Item.Code]);
            end;
            Result := Result + #10;
          end;
        end;
      OP_BRANCH:
        begin
          Result := Result + #10;
          for I := 0 to High(Node.Branches) do
          begin
            if I > 0 then
              Result := Result + Pad + 'OR'#10;
            Result := Result + DumpText(Node.Branches[I], Level + 1);
          end;
        end;
      OP_GROUPREF_EXISTS:
        begin
          Result := Result + Format(' %d'#10, [Node.Group]) +
            DumpText(Node.YesSub, Level + 1);
          if (Node.NoSub <> nil) and (Length(Node.NoSub.Data) > 0) then
            Result := Result + Pad + 'ELSE'#10 +
              DumpText(Node.NoSub, Level + 1);
        end;
      OP_ATOMIC_GROUP:
        Result := Result + #10 + DumpText(Node.Child, Level + 1);
      OP_ASSERT, OP_ASSERT_NOT:
        Result := Result + Format(' %d'#10, [Node.Dir]) +
          DumpText(Node.Child, Level + 1);
      OP_MIN_REPEAT, OP_MAX_REPEAT, OP_POSSESSIVE_REPEAT:
        Result := Result + Format(' %d %s'#10, [Node.MinRep,
          RepeatText(Node.MaxRep)]) + DumpText(Node.Child, Level + 1);
      OP_SUBPATTERN:
        begin
          if Node.Group > 0 then
            Result := Result + Format(' %d', [Node.Group])
          else
            Result := Result + ' None';
          Result := Result + Format(' %d %d'#10, [Node.AddFlags,
            Node.DelFlags]) + DumpText(Node.Child, Level + 1);
        end;
      OP_AT:
        Result := Result + ' AT_' + AT_NAMES[Node.AtCode] + #10;
      OP_GROUPREF:
        Result := Result + Format(' %d'#10, [Node.Group]);
      OP_LITERAL, OP_NOT_LITERAL:
        Result := Result + Format(' %d'#10, [Node.Code]);
    else
      { ANY, SUCCESS and FAILURE have no value }
      Result := Result + ' None'#10;
    end;
  end;
end;

{ Dump gets its text before anything can go wrong with the code }
procedure MakeTexts(const Pattern: string; Flags: Integer; IsBytes: Boolean;
  out Dump, Code: string);
var
  State: TReParseState;
  Sub: TReSubPattern;
  Maker: TCodeMaker;
  Dis: TDisassembler;
begin
  Code := '';
  Sub := ReParser.ReParsePattern(Pattern, Flags, State, IsBytes);
  Maker := TCodeMaker.Create;
  Dis := TDisassembler.Create;
  try
    Dump := DumpText(Sub, 0);
    Code := #10 + Dis.Run(Maker.Run(Sub, State.Flags or Flags));
  finally
    Dis.Free;
    Maker.Free;
    State.Free;
  end;
end;

function ReDebugText(const Pattern: string; Flags: Integer;
  IsBytes: Boolean): string;
var
  Dump, Code: string;
begin
  MakeTexts(Pattern, Flags, IsBytes, Dump, Code);
  Result := Dump + Code;
end;

procedure ReDebugPrint(const Pattern: string; Flags: Integer;
  IsBytes: Boolean);
var
  Dump, Code: string;
begin
  Dump := '';
  Code := '';
  try
    MakeTexts(Pattern, Flags, IsBytes, Dump, Code);
  finally
    Write(StringReplace(Dump + Code, #10, LineEnding, [rfReplaceAll]));
  end;
end;

initialization
  Re.ReDebugHook := @ReDebugPrint;
end.
