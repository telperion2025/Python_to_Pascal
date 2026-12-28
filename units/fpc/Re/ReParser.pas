unit ReParser;

{ ReParser - transliteration of CPython Lib/re/_parser.py (3.12 branch,
  SHA 40533a4) for the Re unit. Patterns are decoded from UTF-8 to
  codepoint arrays; strings in patterns/subjects are assumed UTF-8
  (invalid bytes decode as Latin-1 codepoints). Warnings emitted by
  CPython during parsing (nested-set FutureWarnings etc.) are not
  reproduced. Named unicode escapes (backslash-N) are supported only
  for the small built-in name table; other names raise the same
  undefined-character-name error as CPython. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EReError = class(EArgumentException)
  public
    MsgText: string;
    PatternText: string;
    ErrPos: Integer;
    LineNo: Integer;
    ColNo: Integer;
    constructor Create(const AMsg, APattern: string; APos: Integer);
  end;

  TReParseState = class
  private
    { the trees that were made with it; they are freed with it }
    FTrees: array of TObject;
    FTreeCount: Integer;
    procedure Own(Tree: TObject);
  public
    Flags: Integer;
    GroupDictNames: TStringArray;
    GroupDictIds: TIntArray;
    WidthLo: array of Int64;
    WidthHi: array of Int64;
    WidthSet: array of Boolean;
    LookbehindGroups: Integer;  { -1 = None }
    GroupRefPosNums: TIntArray;
    GroupRefPosVals: TIntArray;
    constructor Create;
    destructor Destroy; override;
    function GroupsCount: Integer;
    function OpenGroup(const Name: string): Integer;
    procedure CloseGroup(Gid: Integer; Sub: TObject);
    function CheckGroup(Gid: Integer): Boolean;
    function GroupDictGet(const Name: string): Integer;
  end;

  TReSubPattern = class;  { forward }

  TReNode = record
    Op: Integer;
    Code: Integer;
    Hi: Integer;
    Cat: Integer;
    AtCode: Integer;
    Group: Integer;
    AddFlags: Integer;
    DelFlags: Integer;
    Child: TReSubPattern;
    Branches: array of TReSubPattern;
    Items: array of TReNode;
    MinRep: Int64;
    MaxRep: Int64;
    Dir: Integer;
    YesSub: TReSubPattern;
    NoSub: TReSubPattern;
  end;

  TReNodeArray = array of TReNode;

  TReSubPattern = class
  public
    State: TReParseState;
    Data: array of TReNode;
    constructor Create(AState: TReParseState);
    procedure Append(const Node: TReNode);
    function SliceFrom(StartIdx, Count: Integer): TReSubPattern;
    function GetWidth(out Lo, Hi: Int64): Boolean;
  end;

const
  { flags (values mirror _constants.py) }
  RE_FLAG_TEMPLATE = 1;
  RE_FLAG_IGNORECASE = 2;
  RE_FLAG_LOCALE = 4;
  RE_FLAG_MULTILINE = 8;
  RE_FLAG_DOTALL = 16;
  RE_FLAG_UNICODE = 32;
  RE_FLAG_VERBOSE = 64;
  RE_FLAG_DEBUG = 128;
  RE_FLAG_ASCII = 256;

  TYPE_FLAGS = RE_FLAG_ASCII or RE_FLAG_LOCALE or RE_FLAG_UNICODE;
  GLOBAL_FLAGS = RE_FLAG_DEBUG or RE_FLAG_TEMPLATE;

  MAXREPEAT_CONST = 4294967295;

  { AST opcodes (internal numbering) }
  OP_FAILURE = 0;
  OP_SUCCESS = 1;
  OP_ANY = 2;
  OP_ANY_ALL = 3;
  OP_ASSERT = 4;
  OP_ASSERT_NOT = 5;
  OP_AT = 6;
  OP_BRANCH = 7;
  OP_CATEGORY = 8;
  OP_IN = 9;
  OP_LITERAL = 10;
  OP_NOT_LITERAL = 11;
  OP_NEGATE = 12;
  OP_RANGE = 13;
  OP_GROUPREF = 14;
  OP_GROUPREF_EXISTS = 15;
  OP_SUBPATTERN = 16;
  OP_ATOMIC_GROUP = 17;
  OP_MIN_REPEAT = 18;
  OP_MAX_REPEAT = 19;
  OP_POSSESSIVE_REPEAT = 20;

  AT_BEGINNING = 0;
  AT_BEGINNING_LINE = 1;
  AT_BEGINNING_STRING = 2;
  AT_BOUNDARY = 3;
  AT_NON_BOUNDARY = 4;
  AT_END = 5;
  AT_END_LINE = 6;
  AT_END_STRING = 7;

  CAT_DIGIT = 0;
  CAT_NOT_DIGIT = 1;
  CAT_SPACE = 2;
  CAT_NOT_SPACE = 3;
  CAT_WORD = 4;
  CAT_NOT_WORD = 5;
  CAT_LINEBREAK = 6;
  CAT_NOT_LINEBREAK = 7;

function ReDecodeUTF8(const S: string): TIntArray;
function ReEncodeCP(CP: Integer): string;
function ReEncodeCPs(const CPs: array of Integer; StartIdx, Count: Integer): string;
{ IsBytes is for a bytes pattern: Pattern is any bytes then, each of them
  a character }
{ The caller frees State, and the result with it }
function ReParsePattern(const Pattern: string; Flags: Integer;
  out State: TReParseState; IsBytes: Boolean = False): TReSubPattern;
function RePythonRepr(const S: string): string;
procedure ReFixFlags(Flags: Integer; var ResultFlags: Integer;
  IsBytes: Boolean = False);
{ bytes as UTF-8, each byte one character (Latin-1), and back }
function ReLatin1ToUtf8(const B: RawByteString): string;
function ReUtf8ToLatin1(const S: string): RawByteString;

type
  TReTemplatePart = record
    IsGroup: Boolean;
    Text: string;
    Group: Integer;
  end;
  TReTemplateParts = array of TReTemplatePart;

function ReParseTemplate(const Source: string; NumGroups: Integer;
  const GroupNames: TStringArray;
  const GroupIds: TIntArray; IsBytes: Boolean = False): TReTemplateParts;

implementation

uses
  ReTables;

{ the largest width; sums stop here instead of overflowing }
const
  WIDTH_CAP = Int64(4000000000000000000);
  MAXWIDTH_CONST = Int64(4000000000000000000);

type
  { cuts the pattern into tokens: a character, or a backslash with one }
  TTokenizer = class
  public
    PatternStr: string;
    IsBytes: Boolean;
    CPs: TIntArray;
    FIndex: Integer;      { start index of current token }
    FNextCP: Integer;
    FNextCp2: Integer;
    FNextEsc: Boolean;
    FHasNext: Boolean;
    FTokLen: Integer;
    constructor Create(const APattern: string; AIsBytes: Boolean = False);
    procedure Advance;
    function AtEnd: Boolean;
    function Tell: Integer;
    function PeekCP: Integer;
    function GetToken(out CP: Integer; out IsEsc: Boolean;
      out CP2: Integer): Boolean;
    function MatchCP(CP: Integer): Boolean;
    function GetWhile(Count: Integer; Kind: Integer): TIntArray;
    function GetUntilCP(TerminatorCP: Integer;
      const Name: string): TIntArray;
    procedure SeekTo(Idx: Integer);
    function ErrorHere(const Msg: string; Offset: Integer): EReError;
    procedure CheckGroupName(const NameCPs: array of Integer;
      const NameStr: string; Offset: Integer);
  end;

{ ---- bytes ---- }

function ReLatin1ToUtf8(const B: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(B) do
    Result := Result + ReEncodeCP(Ord(B[I]));
end;

function ReUtf8ToLatin1(const S: string): RawByteString;
var
  CPs: TIntArray;
  I: Integer;
begin
  CPs := ReDecodeUTF8(S);
  Result := '';
  SetLength(Result, Length(CPs));
  for I := 0 to High(CPs) do
    Result[I + 1] := AnsiChar(Byte(CPs[I]));
end;

{ ---- error ---- }

{ the message says where the fault is, as in Python }
constructor EReError.Create(const AMsg, APattern: string; APos: Integer);
var
  CPs: TIntArray;
  J, L: Integer;
  MsgExt: string;
begin
  MsgText := AMsg;
  PatternText := APattern;
  ErrPos := APos;
  LineNo := 0;
  ColNo := 0;
  MsgExt := AMsg;
  if (APattern <> '') and (APos >= 0) then
  begin
    MsgExt := Format('%s at position %d', [AMsg, APos]);
    LineNo := 1;
    ColNo := APos + 1;
    CPs := ReDecodeUTF8(APattern);
    { find the line and the column of that place }
    L := APos;
    if L > Length(CPs) then
      L := Length(CPs);
    for J := 0 to L - 1 do
      if CPs[J] = 10 then
      begin
        Inc(LineNo);
        ColNo := APos - J;
      end;
    { only a pattern of several lines needs them }
    if Pos(#10, APattern) > 0 then
      MsgExt := Format('%s (line %d, column %d)',
        [MsgExt, LineNo, ColNo]);
  end;
  inherited Create(MsgExt);
end;

{ ---- UTF-8 codec ---- }

function ReDecodeUTF8(const S: string): TIntArray;
var
  I, B, CP, Extra, J, N: Integer;
  Valid: Boolean;
begin
  { Codepoint count is at most the byte count: allocate once up front
    instead of growing the array per character. }
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells how many follow }
    B := Byte(Ord(S[I]));
    if B < $80 then
    begin
      CP := B;
      Extra := 0;
    end
    else if (B and $E0) = $C0 then
    begin
      CP := B and $1F;
      Extra := 1;
    end
    else if (B and $F0) = $E0 then
    begin
      CP := B and $0F;
      Extra := 2;
    end
    else if (B and $F8) = $F0 then
    begin
      CP := B and $07;
      Extra := 3;
    end
    { no valid first byte }
    else
    begin
      CP := B;
      Extra := 0;
    end;
    Valid := True;
    if Extra > 0 then
    begin
      { cut off at the end }
      if I + Extra > Length(S) then
        Valid := False
      else
        for J := 1 to Extra do
        begin
          if (Byte(Ord(S[I + J])) and $C0) <> $80 then
          begin
            Valid := False;
            Break;
          end;
          CP := (CP shl 6) or (Byte(Ord(S[I + J])) and $3F);
        end;
      { too long a form, too large, or half of a UTF-16 pair }
      if Valid then
      begin
        if (Extra = 1) and (CP < $80) then Valid := False
        else if (Extra = 2) and (CP < $800) then Valid := False
        else if (Extra = 3) and (CP < $10000) then Valid := False
        else if CP > $10FFFF then Valid := False
        else if (CP >= $D800) and (CP <= $DFFF) then Valid := False;
      end;
    end;
    if Valid then
    begin
      Result[N] := CP;
      Inc(N);
      Inc(I, Extra + 1);
    end
    else
    { take the byte by itself }
    begin
      Result[N] := B;
      Inc(N);
      Inc(I);
    end;
  end;
  SetLength(Result, N);
end;

{ one code point as UTF-8 }
function ReEncodeCP(CP: Integer): string;
begin
  if CP < 0 then
    CP := 0;
  if CP < $80 then
  begin
    SetLength(Result, 1);
    Result[1] := AnsiChar(CP);
  end
  else if CP < $800 then
  begin
    SetLength(Result, 2);
    Result[1] := AnsiChar($C0 or (CP shr 6));
    Result[2] := AnsiChar($80 or (CP and $3F));
  end
  else if CP < $10000 then
  begin
    SetLength(Result, 3);
    Result[1] := AnsiChar($E0 or (CP shr 12));
    Result[2] := AnsiChar($80 or ((CP shr 6) and $3F));
    Result[3] := AnsiChar($80 or (CP and $3F));
  end
  else
  begin
    SetLength(Result, 4);
    Result[1] := AnsiChar($F0 or (CP shr 18));
    Result[2] := AnsiChar($80 or ((CP shr 12) and $3F));
    Result[3] := AnsiChar($80 or ((CP shr 6) and $3F));
    Result[4] := AnsiChar($80 or (CP and $3F));
  end;
end;

{ a part of the array as UTF-8 }
function ReEncodeCPs(const CPs: array of Integer;
  StartIdx, Count: Integer): string;
var
  I, CP, NBytes, Pos: Integer;
begin
  { Size the result exactly, then fill bytes directly (same byte
    formulas as ReEncodeCP) instead of concatenating per codepoint. }
  NBytes := 0;
  for I := StartIdx to StartIdx + Count - 1 do
    if (I >= 0) and (I <= High(CPs)) then
    begin
      CP := CPs[I];
      if CP < 0 then
        CP := 0;
      if CP < $80 then
        Inc(NBytes)
      else if CP < $800 then
        Inc(NBytes, 2)
      else if CP < $10000 then
        Inc(NBytes, 3)
      else
        Inc(NBytes, 4);
    end;
  SetLength(Result, NBytes);
  Pos := 1;
  { the same steps once more, now writing }
  for I := StartIdx to StartIdx + Count - 1 do
    if (I >= 0) and (I <= High(CPs)) then
    begin
      CP := CPs[I];
      if CP < 0 then
        CP := 0;
      if CP < $80 then
      begin
        Result[Pos] := AnsiChar(CP);
        Inc(Pos);
      end
      else if CP < $800 then
      begin
        Result[Pos] := AnsiChar($C0 or (CP shr 6));
        Result[Pos + 1] := AnsiChar($80 or (CP and $3F));
        Inc(Pos, 2);
      end
      else if CP < $10000 then
      begin
        Result[Pos] := AnsiChar($E0 or (CP shr 12));
        Result[Pos + 1] := AnsiChar($80 or ((CP shr 6) and $3F));
        Result[Pos + 2] := AnsiChar($80 or (CP and $3F));
        Inc(Pos, 3);
      end
      else
      begin
        Result[Pos] := AnsiChar($F0 or (CP shr 18));
        Result[Pos + 1] := AnsiChar($80 or ((CP shr 12) and $3F));
        Result[Pos + 2] := AnsiChar($80 or ((CP shr 6) and $3F));
        Result[Pos + 3] := AnsiChar($80 or (CP and $3F));
        Inc(Pos, 4);
      end;
    end;
end;

{ ---- parse state ---- }

{ group 0 is there from the start }
constructor TReParseState.Create;
begin
  inherited Create;
  Flags := 0;
  GroupDictNames := nil;
  GroupDictIds := nil;
  SetLength(WidthLo, 1);
  SetLength(WidthHi, 1);
  SetLength(WidthSet, 1);
  WidthLo[0] := 0;
  WidthHi[0] := 0;
  WidthSet[0] := True;
  { not inside a look-behind }
  LookbehindGroups := -1;
  GroupRefPosNums := nil;
  GroupRefPosVals := nil;
end;

destructor TReParseState.Destroy;
var
  I: Integer;
begin
  for I := 0 to FTreeCount - 1 do
    FTrees[I].Free;
  inherited Destroy;
end;

procedure TReParseState.Own(Tree: TObject);
begin
  if FTreeCount = Length(FTrees) then
    SetLength(FTrees, 2 * FTreeCount + 4);
  FTrees[FTreeCount] := Tree;
  Inc(FTreeCount);
end;

{ group 0 included }
function TReParseState.GroupsCount: Integer;
begin
  Result := Length(WidthLo);
end;

{ the number of a named group, or -1 }
function TReParseState.GroupDictGet(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GroupDictNames) do
    if GroupDictNames[I] = Name then
    begin
      Result := GroupDictIds[I];
      Exit;
    end;
end;

{ a new group gets the next number }
function TReParseState.OpenGroup(const Name: string): Integer;
var
  Ogid: Integer;
begin
  Result := GroupsCount;
  SetLength(WidthLo, Length(WidthLo) + 1);
  SetLength(WidthHi, Length(WidthHi) + 1);
  SetLength(WidthSet, Length(WidthSet) + 1);
  { its width is known only when it is closed }
  WidthSet[High(WidthSet)] := False;
  if Name <> '' then
  begin
    { a name can be used once }
    Ogid := GroupDictGet(Name);
    if Ogid >= 0 then
      raise EReError.Create(Format(
        'redefinition of group name ''%s'' as group %d; was group %d',
        [Name, Result, Ogid]), '', -1);
    SetLength(GroupDictNames, Length(GroupDictNames) + 1);
    GroupDictNames[High(GroupDictNames)] := Name;
    SetLength(GroupDictIds, Length(GroupDictIds) + 1);
    GroupDictIds[High(GroupDictIds)] := Result;
  end;
end;

{ now the width is known }
procedure TReParseState.CloseGroup(Gid: Integer; Sub: TObject);
var
  Lo, Hi: Int64;
begin
  TReSubPattern(Sub).GetWidth(Lo, Hi);
  WidthLo[Gid] := Lo;
  WidthHi[Gid] := Hi;
  WidthSet[Gid] := True;
end;

{ a group that is closed; an open one cannot be used yet }
function TReParseState.CheckGroup(Gid: Integer): Boolean;
begin
  Result := (Gid >= 0) and (Gid < GroupsCount) and WidthSet[Gid];
end;

{ ---- subpattern ---- }

{ a list of nodes, with the state of the whole pattern }
constructor TReSubPattern.Create(AState: TReParseState);
begin
  inherited Create;
  State := AState;
  Data := nil;
  State.Own(Self);
end;

procedure TReSubPattern.Append(const Node: TReNode);
begin
  SetLength(Data, Length(Data) + 1);
  Data[High(Data)] := Node;
end;

{ some of the nodes in a new list }
function TReSubPattern.SliceFrom(StartIdx, Count: Integer): TReSubPattern;
var
  I: Integer;
begin
  Result := TReSubPattern.Create(State);
  for I := StartIdx to StartIdx + Count - 1 do
    Result.Append(Data[I]);
end;

{ add without going over the limit }
function SatAdd(A, B: Int64): Int64;
begin
  if (A >= WIDTH_CAP) or (B >= WIDTH_CAP) then
    Exit(WIDTH_CAP);
  Result := A + B;
  if Result > WIDTH_CAP then
    Result := WIDTH_CAP;
  if Result < 0 then
    Result := WIDTH_CAP;
end;

{ multiply without going over the limit }
function SatMul(A, B: Int64): Int64;
begin
  if (A = 0) or (B = 0) then
    Exit(0);
  if (A >= WIDTH_CAP) or (B >= WIDTH_CAP) then
    Exit(WIDTH_CAP);
  if A > WIDTH_CAP div B then
    Exit(WIDTH_CAP);
  Result := A * B;
end;

{ the shortest and the longest text this can match }
function TReSubPattern.GetWidth(out Lo, Hi: Int64): Boolean;
var
  I, J: Integer;
  Node: TReNode;
  ILo, IHi, BLo, BHi: Int64;
  FirstBranch: Boolean;
begin
  Result := True;
  Lo := 0;
  Hi := 0;
  for I := 0 to High(Data) do
  begin
    Node := Data[I];
    case Node.Op of
      { the shortest and the longest of the branches }
      OP_BRANCH:
        begin
          ILo := MAXWIDTH_CONST;
          IHi := 0;
          FirstBranch := True;
          for J := 0 to High(Node.Branches) do
          begin
            Node.Branches[J].GetWidth(BLo, BHi);
            if FirstBranch or (BLo < ILo) then
              ILo := BLo;
            if FirstBranch or (BHi > IHi) then
              IHi := BHi;
            FirstBranch := False;
          end;
          if FirstBranch then
          begin
            ILo := 0;
            IHi := 0;
          end;
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_ATOMIC_GROUP:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_SUBPATTERN:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      { the width of the body times the number of rounds }
      OP_MIN_REPEAT, OP_MAX_REPEAT, OP_POSSESSIVE_REPEAT:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, SatMul(ILo, Node.MinRep));
          if (Node.MaxRep >= MAXREPEAT_CONST) and (IHi > 0) then
            Hi := WIDTH_CAP
          else
            Hi := SatAdd(Hi, SatMul(IHi, Node.MaxRep));
        end;
      OP_ANY, OP_ANY_ALL, OP_LITERAL, OP_NOT_LITERAL, OP_IN, OP_CATEGORY:
        begin
          Lo := SatAdd(Lo, 1);
          Hi := SatAdd(Hi, 1);
        end;
      { as wide as the group itself }
      OP_GROUPREF:
        begin
          if Node.Group <= High(State.WidthLo) then
          begin
            Lo := SatAdd(Lo, State.WidthLo[Node.Group]);
            Hi := SatAdd(Hi, State.WidthHi[Node.Group]);
          end;
        end;
      { the wider and the narrower of the two parts }
      OP_GROUPREF_EXISTS:
        begin
          Node.YesSub.GetWidth(ILo, IHi);
          if Assigned(Node.NoSub) then
          begin
            Node.NoSub.GetWidth(BLo, BHi);
            if BLo < ILo then
              ILo := BLo;
            if BHi > IHi then
              IHi := BHi;
          end
          { without a "no" part it can also match nothing }
          else
            ILo := 0;
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_SUCCESS:
        Break;
    end;
  end;
end;

{ ---- tokenizer ---- }

{ the first token is read at once }
constructor TTokenizer.Create(const APattern: string; AIsBytes: Boolean);
begin
  inherited Create;
  IsBytes := AIsBytes;
  PatternStr := APattern;
  if IsBytes then
    PatternStr := ReLatin1ToUtf8(APattern);
  CPs := ReDecodeUTF8(PatternStr);
  FIndex := 0;
  Advance;
end;

{ look at the token at FIndex without taking it }
procedure TTokenizer.Advance;
var
  CP: Integer;
begin
  FHasNext := False;
  FNextEsc := False;
  FNextCP := -1;
  FNextCp2 := -1;
  FTokLen := 0;
  if FIndex >= Length(CPs) then
    Exit;
  CP := CPs[FIndex];
  { a backslash always takes the next character with it }
  if CP = 92 then
  begin
    if FIndex + 1 >= Length(CPs) then
      raise EReError.Create('bad escape (end of pattern)', PatternStr,
        Length(CPs) - 1);
    FNextCP := 92;
    FNextCp2 := CPs[FIndex + 1];
    FNextEsc := True;
    FTokLen := 2;
  end
  else
  begin
    FNextCP := CP;
    FTokLen := 1;
  end;
  FHasNext := True;
end;

{ no token left }
function TTokenizer.AtEnd: Boolean;
begin
  Result := not FHasNext;
end;

{ the place of the next token, for messages }
function TTokenizer.Tell: Integer;
begin
  if FHasNext then
    Result := FIndex
  else
    Result := Length(CPs);
end;

{ the next token, or -1 }
function TTokenizer.PeekCP: Integer;
begin
  if FHasNext then
    Result := FNextCP
  else
    Result := -1;
end;

{ take the next token; the second character only after a backslash }
function TTokenizer.GetToken(out CP: Integer; out IsEsc: Boolean;
  out CP2: Integer): Boolean;
begin
  Result := FHasNext;
  if not Result then
  begin
    CP := -1;
    IsEsc := False;
    CP2 := -1;
    Exit;
  end;
  CP := FNextCP;
  IsEsc := FNextEsc;
  CP2 := FNextCp2;
  Inc(FIndex, FTokLen);
  Advance;
end;

{ take it only if it is this character }
function TTokenizer.MatchCP(CP: Integer): Boolean;
begin
  Result := FHasNext and not FNextEsc and (FNextCP = CP);
  if Result then
  begin
    Inc(FIndex);
    Advance;
  end;
end;

{ is this a digit of the wanted kind? }
function CharInKind(CP: Integer; Kind: Integer): Boolean;
begin
  { Kind: 0 hex, 1 octal, 2 decimal }
  case Kind of
    0: Result := (CP in [48..57]) or (CP in [65..70]) or (CP in [97..102]);
    1: Result := CP in [48..55];
  else
    Result := CP in [48..57];
  end;
end;

{ up to Count digits }
function TTokenizer.GetWhile(Count: Integer; Kind: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 1 to Count do
  begin
    if FHasNext and not FNextEsc and CharInKind(FNextCP, Kind) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FNextCP;
      Inc(FIndex);
      Advance;
    end
    else
      Break;
  end;
end;

{ everything up to the terminator, such as the name of a group }
function TTokenizer.GetUntilCP(TerminatorCP: Integer;
  const Name: string): TIntArray;
var
  CP, CP2, TotalChars: Integer;
  IsEsc: Boolean;
begin
  Result := nil;
  TotalChars := 0;
  while True do
  begin
    { the pattern ends too early }
    if not GetToken(CP, IsEsc, CP2) then
    begin
      if Length(Result) = 0 then
        raise ErrorHere('missing ' + Name, 0);
      raise ErrorHere(Format('missing %s, unterminated name',
        [ReEncodeCP(TerminatorCP)]), TotalChars);
    end;
    if not IsEsc and (CP = TerminatorCP) then
    begin
      if TotalChars = 0 then
        raise ErrorHere('missing ' + Name, 1);
      Break;
    end;
    { a backslash and its character both belong to the name }
    if IsEsc then
    begin
      SetLength(Result, Length(Result) + 2);
      Result[High(Result) - 1] := CP;
      Result[High(Result)] := CP2;
      Inc(TotalChars, 2);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := CP;
      Inc(TotalChars);
    end;
  end;
end;

{ go back to an earlier place }
procedure TTokenizer.SeekTo(Idx: Integer);
begin
  FIndex := Idx;
  Advance;
end;

{ msg.encode('ascii', 'backslashreplace') of Latin-1 characters }
function AsciiMessage(const Msg: string): string;
var
  B: RawByteString;
  I: Integer;
begin
  B := ReUtf8ToLatin1(Msg);
  Result := '';
  for I := 1 to Length(B) do
    if Ord(B[I]) < $80 then
      Result := Result + B[I]
    else
      Result := Result + '\x' + LowerCase(IntToHex(Ord(B[I]), 2));
end;

{ the error at Offset characters before the current place }
function TTokenizer.ErrorHere(const Msg: string; Offset: Integer): EReError;
begin
  if not IsBytes then
    Exit(EReError.Create(Msg, PatternStr, Tell - Offset));
  Result := EReError.Create(AsciiMessage(Msg), PatternStr, Tell - Offset);
  Result.PatternText := ReUtf8ToLatin1(PatternStr);
end;

{ is CP in one of the sorted ranges? }
function InFlatRanges(const Flat: array of Integer; CP: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(Flat) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < Flat[Mid * 2] then
      Hi := Mid - 1
    else if CP > Flat[Mid * 2 + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

{ a letter, but not a digit }
function ReIsAlphaCP(CP: Integer): Boolean;
begin
  Result := InFlatRanges(RE_WORD_RANGES, CP) and
    not InFlatRanges(RE_DIGIT_RANGES, CP);
end;

function ReIsWordCP(CP: Integer): Boolean;
begin
  Result := InFlatRanges(RE_WORD_RANGES, CP);
end;

{ repr(S): quotes, backslashes and control characters }
function RePythonRepr(const S: string): string;
var
  I: Integer;
  Quote: Char;
  HasSingle, HasDouble: Boolean;
  C: Byte;
begin
  HasSingle := False;
  HasDouble := False;
  for I := 1 to Length(S) do
    if S[I] = '''' then
      HasSingle := True
    else if S[I] = '"' then
      HasDouble := True;
  { double quotes only when that saves a backslash }
  if HasSingle and not HasDouble then
    Quote := '"'
  else
    Quote := '''';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    C := Byte(Ord(S[I]));
    if S[I] = Quote then
      Result := Result + '\' + Quote
    else if S[I] = '\' then
      Result := Result + '\\'
    else if S[I] = #10 then
      Result := Result + '\n'
    else if S[I] = #13 then
      Result := Result + '\r'
    else if S[I] = #9 then
      Result := Result + '\t'
    else if (C < $20) or (C = $7F) then
      Result := Result + Format('\x%.2x', [C])
    else
      Result := Result + S[I];
  end;
  Result := Result + Quote;
end;

{ a group name must look like a name in Python }
procedure TTokenizer.CheckGroupName(const NameCPs: array of Integer;
  const NameStr: string; Offset: Integer);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(NameCPs) > 0;
  if Ok then
    Ok := (NameCPs[0] = Ord('_')) or ReIsAlphaCP(NameCPs[0]);
  if Ok then
    for I := 1 to High(NameCPs) do
      if not ((NameCPs[I] = Ord('_')) or ReIsWordCP(NameCPs[I])) then
      begin
        Ok := False;
        Break;
      end;
  { in a bytes pattern only ASCII letters }
  if IsBytes then
    for I := 0 to High(NameCPs) do
      if NameCPs[I] > 127 then
        Ok := False;
  if not Ok then
    raise ErrorHere(
      Format('bad character in group name %s', [RePythonRepr(NameStr)]),
      Length(NameCPs) + Offset);
end;

{ ---- escapes ---- }

{ an empty node of one kind; the rest is filled in by the caller }
function NewNode(Op: Integer): TReNode;
begin
  Result := Default(TReNode);
  Result.Op := Op;
  Result.Group := 0;
  Result.Dir := 0;
end;

function CategoryNode(Cat: Integer): TReNode;
begin
  Result := NewNode(OP_CATEGORY);
  Result.Cat := Cat;
end;

function LiteralNode(CP: Integer): TReNode;
begin
  Result := NewNode(OP_LITERAL);
  Result.Code := CP;
end;

{ a category as a class with a single entry }
function InNodeWithCategory(Cat: Integer): TReNode;
begin
  Result := NewNode(OP_IN);
  SetLength(Result.Items, 1);
  Result.Items[0] := CategoryNode(Cat);
end;

{ the escape as it was written, for messages }
function EscapeDisplay(CP1, CP2: Integer): string;
begin
  Result := ReEncodeCP(CP1) + ReEncodeCP(CP2);
end;

{ the value of a row of digits }
function DigitsToInt(const CPs: array of Integer; Base: Integer): Int64;
var
  I, V: Integer;
begin
  Result := 0;
  for I := 0 to High(CPs) do
  begin
    if CPs[I] in [48..57] then
      V := CPs[I] - 48
    else if CPs[I] in [65..70] then
      V := CPs[I] - 65 + 10
    else
      V := CPs[I] - 97 + 10;
    Result := Result * Base + V;
  end;
end;

function ReLookupUnicodeName(const Name: string): Integer; forward;

{ a backslash inside [...] }
function ClassEscape(Tok: TTokenizer; EscCP2: Integer;
  out Node: TReNode): Boolean;
var
  CPs: TIntArray;
  EscStr, DigStr: string;
  C: Integer;
  V: Int64;
  I: Integer;
begin
  Result := True;
  Node := NewNode(OP_LITERAL);
  { here \b is a backspace, not a word boundary }
  case EscCP2 of
    Ord('a'): begin Node.Code := 7; Exit; end;
    Ord('b'): begin Node.Code := 8; Exit; end;
    Ord('f'): begin Node.Code := 12; Exit; end;
    Ord('n'): begin Node.Code := 10; Exit; end;
    Ord('r'): begin Node.Code := 13; Exit; end;
    Ord('t'): begin Node.Code := 9; Exit; end;
    Ord('v'): begin Node.Code := 11; Exit; end;
    Ord('\'): begin Node.Code := 92; Exit; end;
    Ord('d'): begin Node := InNodeWithCategory(CAT_DIGIT); Exit; end;
    Ord('D'): begin Node := InNodeWithCategory(CAT_NOT_DIGIT); Exit; end;
    Ord('s'): begin Node := InNodeWithCategory(CAT_SPACE); Exit; end;
    Ord('S'): begin Node := InNodeWithCategory(CAT_NOT_SPACE); Exit; end;
    Ord('w'): begin Node := InNodeWithCategory(CAT_WORD); Exit; end;
    Ord('W'): begin Node := InNodeWithCategory(CAT_NOT_WORD); Exit; end;
  end;
  C := EscCP2;
  EscStr := '\' + ReEncodeCP(C);
  { \xhh }
  if C = Ord('x') then
  begin
    CPs := Tok.GetWhile(2, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 2 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  { \uhhhh }
  else if (C = Ord('u')) and not Tok.IsBytes then
  begin
    CPs := Tok.GetWhile(4, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 4 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  { \Uhhhhhhhh }
  else if (C = Ord('U')) and not Tok.IsBytes then
  begin
    CPs := Tok.GetWhile(8, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 8 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    V := DigitsToInt(CPs, 16);
    { the largest code point there is }
    if V > $10FFFF then
      raise EReError.Create('Python int too large to convert to C int',
        '', -1);
    Node.Code := Integer(V);
    Exit;
  end
  { \N and a name in braces }
  else if (C = Ord('N')) and not Tok.IsBytes then
  begin
    if not Tok.MatchCP(Ord('{')) then
      raise Tok.ErrorHere('missing {', 0);
    CPs := Tok.GetUntilCP(Ord('}'), 'character name');
    DigStr := ReEncodeCPs(CPs, 0, Length(CPs));
    V := ReLookupUnicodeName(DigStr);
    if V < 0 then
      raise Tok.ErrorHere(
        Format('undefined character name %s', [RePythonRepr(DigStr)]),
        Length(CPs) + 4);
    Node.Code := Integer(V);
    Exit;
  end
  { up to three octal digits }
  else if C in [48..55] then
  begin
    CPs := Tok.GetWhile(2, 1);
    EscStr := EscStr + ReEncodeCPs(CPs, 0, Length(CPs));
    V := C - 48;
    for I := 0 to High(CPs) do
      V := V * 8 + (CPs[I] - 48);
    if V > $FF then
      raise Tok.ErrorHere(
        Format('octal escape value %s outside of range 0-0o377', [EscStr]),
        1 + Length(CPs));
    Node.Code := Integer(V);
    Exit;
  end;
  { letters without a meaning are errors, other characters are themselves }
  if (C >= Ord('a')) and (C <= Ord('z')) then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  if (C >= Ord('A')) and (C <= Ord('Z')) then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  if C in [48..57] then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  Node.Code := C;
end;

{ the code point with this name, or -1 }
{ The digits of an ideograph name: 4 or 5, and capital letters only }
function IdeographNumber(const Digits: string): Integer;
var
  C: Char;
begin
  Result := -1;
  if not (Length(Digits) in [4, 5]) then
    Exit;
  for C in Digits do
    if not (C in ['0'..'9', 'A'..'F']) then
      Exit;
  Result := StrToInt('$' + Digits);
end;

function ReLookupUnicodeName(const Name: string): Integer;
var
  I, V, EqPos: Integer;
  UpperName: string;
begin
  { all names, when the program has the unit UnicodeDataX }
  if PyTypes.CharLookupHook <> nil then
    Exit(PyTypes.CharLookupHook(Name));
  Result := -1;
  { Algorithmic CJK ideograph names }
  if Copy(Name, 1, 22) = 'CJK UNIFIED IDEOGRAPH-' then
  begin
    { the number is part of the name; it must be in one of the blocks }
    V := IdeographNumber(Copy(Name, 23, Length(Name)));
    if ((V >= $4E00) and (V <= $9FFF)) or ((V >= $3400) and (V <= $4DBF)) or
      ((V >= $20000) and (V <= $2A6DF)) or ((V >= $2A700) and (V <= $2B739)) or
      ((V >= $2B740) and (V <= $2B81D)) or ((V >= $2B820) and (V <= $2CEA1)) or
      ((V >= $2CEB0) and (V <= $2EBE0)) or ((V >= $30000) and (V <= $3134A)) or
      ((V >= $31350) and (V <= $323AF)) then
      Exit(V);
    Exit(-1);
  end;
  { from here on capital and small letters are the same }
  UpperName := UpperCase(Name);
  if Copy(UpperName, 1, 28) = 'CJK COMPATIBILITY IDEOGRAPH-' then
  begin
    V := IdeographNumber(Copy(UpperName, 29, Length(UpperName)));
    if ((V >= $F900) and (V <= $FA6D)) or ((V >= $FA70) and (V <= $FAD9)) or
      ((V >= $2F800) and (V <= $2FA1D)) then
      Exit(V);
    Exit(-1);
  end;
  { the other names are in a table of the form NAME=code }
  for I := 0 to High(RE_UNICODE_NAMES) do
  begin
    EqPos := Pos('=', RE_UNICODE_NAMES[I]);
    if Copy(RE_UNICODE_NAMES[I], 1, EqPos - 1) = UpperName then
    begin
      Result := StrToIntDef(
        Copy(RE_UNICODE_NAMES[I], EqPos + 1, Length(RE_UNICODE_NAMES[I])), -1);
      Exit;
    end;
  end;
end;

{ ---- expression escapes (_escape) ---- }

function ParseSub(Tok: TTokenizer; State: TReParseState;
  Verbose: Boolean; Nested: Integer): TReSubPattern; forward;
function ParseSeq(Tok: TTokenizer; State: TReParseState;
  Verbose: Boolean; Nested: Integer; First: Boolean): TReSubPattern; forward;
function IsDecimalAsciiCPs(const CPs: array of Integer): Boolean; forward;
procedure RecordGroupRefPos(State: TReParseState; Gid, Pos: Integer); forward;

{ the number of a group in decimal digits; an error if it is far too large }
function GroupNumber(Tok: TTokenizer; const CPs: TIntArray): Integer;
var
  First: Integer;
  Value: Int64;
begin
  First := 0;
  while (First < High(CPs)) and (CPs[First] = 48) do
    Inc(First);
  { ten digits always fit an Int64 }
  Value := High(Int64);
  if Length(CPs) - First <= 10 then
    Value := StrToInt64(ReEncodeCPs(CPs, First, Length(CPs) - First));
  if Value >= 2147483647 then
    raise Tok.ErrorHere('invalid group reference ' +
      ReEncodeCPs(CPs, First, Length(CPs) - First), Length(CPs) + 1);
  Result := Value;
end;

function IsDigitCP(CP: Integer): Boolean;
begin
  Result := CP in [48..57];
end;

function IsAlphaCP(CP: Integer): Boolean;
begin
  Result := ((CP >= 65) and (CP <= 90)) or ((CP >= 97) and (CP <= 122));
end;

{ inside a look-behind only groups from before it can be used }
procedure CheckLookbehindGroup(State: TReParseState; Tok: TTokenizer;
  Gid: Integer);
begin
  if State.LookbehindGroups >= 0 then
  begin
    if not State.CheckGroup(Gid) then
      raise Tok.ErrorHere('cannot refer to an open group', 0);
    if Gid >= State.LookbehindGroups then
      raise Tok.ErrorHere(
        'cannot refer to group defined in the same lookbehind subpattern', 0);
  end;
end;

{ a backslash outside of [...] }
function EscapeExpr(Tok: TTokenizer; EscCP2: Integer;
  State: TReParseState; out Node: TReNode): Boolean;
var
  CPs: TIntArray;
  EscStr: string;
  C, Group, I: Integer;
  V: Int64;
  NextCP, DummyCP, DummyCP2: Integer;
  DummyEsc: Boolean;
begin
  Result := True;
  Node := NewNode(OP_LITERAL);
  { places, categories and control characters }
  case EscCP2 of
    Ord('A'): begin Node := NewNode(OP_AT); Node.AtCode := AT_BEGINNING_STRING; Exit; end;
    Ord('b'): begin Node := NewNode(OP_AT); Node.AtCode := AT_BOUNDARY; Exit; end;
    Ord('B'): begin Node := NewNode(OP_AT); Node.AtCode := AT_NON_BOUNDARY; Exit; end;
    Ord('Z'): begin Node := NewNode(OP_AT); Node.AtCode := AT_END_STRING; Exit; end;
    Ord('d'): begin Node := InNodeWithCategory(CAT_DIGIT); Exit; end;
    Ord('D'): begin Node := InNodeWithCategory(CAT_NOT_DIGIT); Exit; end;
    Ord('s'): begin Node := InNodeWithCategory(CAT_SPACE); Exit; end;
    Ord('S'): begin Node := InNodeWithCategory(CAT_NOT_SPACE); Exit; end;
    Ord('w'): begin Node := InNodeWithCategory(CAT_WORD); Exit; end;
    Ord('W'): begin Node := InNodeWithCategory(CAT_NOT_WORD); Exit; end;
    Ord('a'): begin Node.Code := 7; Exit; end;
    Ord('f'): begin Node.Code := 12; Exit; end;
    Ord('n'): begin Node.Code := 10; Exit; end;
    Ord('r'): begin Node.Code := 13; Exit; end;
    Ord('t'): begin Node.Code := 9; Exit; end;
    Ord('v'): begin Node.Code := 11; Exit; end;
    Ord('\'): begin Node.Code := 92; Exit; end;
  end;
  C := EscCP2;
  EscStr := '\' + ReEncodeCP(C);
  { \xhh, \uhhhh, \Uhhhhhhhh and \N as in a class }
  if C = Ord('x') then
  begin
    CPs := Tok.GetWhile(2, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 2 then
      raise Tok.ErrorHere(Format('incomplete escape %s', [EscStr]),
        2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  else if (C = Ord('u')) and not Tok.IsBytes then
  begin
    CPs := Tok.GetWhile(4, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 4 then
      raise Tok.ErrorHere(Format('incomplete escape %s', [EscStr]),
        2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  else if (C = Ord('U')) and not Tok.IsBytes then
  begin
    CPs := Tok.GetWhile(8, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 8 then
      raise Tok.ErrorHere(Format('incomplete escape %s', [EscStr]),
        2 + Length(CPs));
    V := DigitsToInt(CPs, 16);
    if V > $10FFFF then
      raise EReError.Create('Python int too large to convert to C int',
        '', -1);
    Node.Code := Integer(V);
    Exit;
  end
  else if (C = Ord('N')) and not Tok.IsBytes then
  begin
    if not Tok.MatchCP(Ord('{')) then
      raise Tok.ErrorHere('missing {', 0);
    CPs := Tok.GetUntilCP(Ord('}'), 'character name');
    V := ReLookupUnicodeName(ReEncodeCPs(CPs, 0, Length(CPs)));
    if V < 0 then
      raise Tok.ErrorHere(
        Format('undefined character name %s',
          [RePythonRepr(ReEncodeCPs(CPs, 0, Length(CPs)))]),
        Length(CPs) + 4);
    Node.Code := Integer(V);
    Exit;
  end
  { a leading zero always means octal }
  else if C = Ord('0') then
  begin
    CPs := Tok.GetWhile(2, 1);
    EscStr := EscStr + ReEncodeCPs(CPs, 0, Length(CPs));
    V := 0;
    for I := 0 to High(CPs) do
      V := V * 8 + (CPs[I] - 48);
    Node.Code := Integer(V);
    Exit;
  end
  { a group number, or three octal digits }
  else if IsDigitCP(C) then
  begin
    { possible second digit -> octal triple or two-digit group ref }
    if IsDigitCP(Tok.PeekCP) then
    begin
      NextCP := Tok.PeekCP;
      Tok.GetToken(DummyCP, DummyEsc, DummyCP2);
      EscStr := EscStr + ReEncodeCP(NextCP);
      { three octal digits: a character }
      if (C in [48..55]) and (NextCP in [48..55]) and
        (Tok.PeekCP in [48..55]) then
      begin
        V := (C - 48) * 64 + (NextCP - 48) * 8;
        NextCP := Tok.PeekCP;
        Tok.GetToken(DummyCP, DummyEsc, DummyCP2);
        EscStr := EscStr + ReEncodeCP(NextCP);
        V := V + (NextCP - 48);
        if V > $FF then
          raise Tok.ErrorHere(
            Format('octal escape value %s outside of range 0-0o377',
              [EscStr]), Length(EscStr));
        Node.Code := Integer(V);
        Exit;
      end;
    end;
    { otherwise the number of a group }
    Group := StrToIntDef(Copy(EscStr, 2, Length(EscStr)), -1);
    if Group < State.GroupsCount then
    begin
      if not State.CheckGroup(Group) then
        raise Tok.ErrorHere('cannot refer to an open group',
          Length(EscStr));
      CheckLookbehindGroup(State, Tok, Group);
      Node := NewNode(OP_GROUPREF);
      Node.Group := Group;
      Exit;
    end;
    raise Tok.ErrorHere(Format('invalid group reference %d', [Group]),
      Length(EscStr) - 1);
  end;
  if (C >= Ord('a')) and (C <= Ord('z')) then
    raise Tok.ErrorHere(Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  if (C >= Ord('A')) and (C <= Ord('Z')) then
    raise Tok.ErrorHere(Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  Node.Code := C;
end;

{ ---- flags (_parse_flags) ---- }

{ the flag for a letter of (?...), or -1 }
function FlagValueOf(CP: Integer): Integer;
begin
  case CP of
    Ord('i'): Result := RE_FLAG_IGNORECASE;
    Ord('L'): Result := RE_FLAG_LOCALE;
    Ord('m'): Result := RE_FLAG_MULTILINE;
    Ord('s'): Result := RE_FLAG_DOTALL;
    Ord('x'): Result := RE_FLAG_VERBOSE;
    Ord('a'): Result := RE_FLAG_ASCII;
    Ord('t'): Result := RE_FLAG_TEMPLATE;
    Ord('u'): Result := RE_FLAG_UNICODE;
  else
    Result := -1;
  end;
end;

function FlagCharOK(CP: Integer): Boolean;
begin
  Result := FlagValueOf(CP) >= 0;
end;

{ read the letters of (?aims-x:...) or (?aims) }
procedure ParseFlags(Tok: TTokenizer; State: TReParseState;
  FirstCP: Integer; out IsGlobal: Boolean;
  out AddFlags, DelFlags: Integer);
var
  CharCP, CP2, TokLen, Before: Integer;
  IsEsc: Boolean;
  Flag: Integer;
  CurCP: Integer;
begin
  IsGlobal := False;
  AddFlags := 0;
  DelFlags := 0;
  CurCP := FirstCP;
  { letters to turn on }
  if CurCP <> Ord('-') then
  begin
    while True do
    begin
      Flag := FlagValueOf(CurCP);
      if (CurCP = Ord('L')) and not Tok.IsBytes then
        raise Tok.ErrorHere(
          'bad inline flags: cannot use ''L'' flag with a str pattern', 0);
      if (CurCP = Ord('u')) and Tok.IsBytes then
        raise Tok.ErrorHere('bad inline flags: cannot use ''u'' flag ' +
          'with a bytes pattern', 0);
      { this one is on }
      AddFlags := AddFlags or Flag;
      if ((Flag and TYPE_FLAGS) <> 0) and
        ((AddFlags and TYPE_FLAGS) <> Flag) then
        raise Tok.ErrorHere(
          'bad inline flags: flags ''a'', ''u'' and ''L'' are incompatible', 0);
      Before := Tok.Tell;
      if not Tok.GetToken(CurCP, IsEsc, CP2) then
        raise Tok.ErrorHere('missing -, : or )', 0);
      TokLen := Tok.Tell - Before;
      { the end of the first part }
      if (not IsEsc) and (CurCP in [Ord(')'), Ord('-'), Ord(':')]) then
        Break;
      if IsEsc or not FlagCharOK(CurCP) then
      begin
        if (not IsEsc) and ReIsAlphaCP(CurCP) then
          raise Tok.ErrorHere('unknown flag', TokLen)
        else
          raise Tok.ErrorHere('missing -, : or )', TokLen);
      end;
    end;
  end;
  CharCP := CurCP;
  { (?i) is for the whole pattern }
  if CharCP = Ord(')') then
  begin
    State.Flags := State.Flags or AddFlags;
    IsGlobal := True;
    Exit;
  end;
  if (AddFlags and GLOBAL_FLAGS) <> 0 then
    raise Tok.ErrorHere('bad inline flags: cannot turn on global flag', 1);
  { letters to turn off }
  if CharCP = Ord('-') then
  begin
    Before := Tok.Tell;
    if not Tok.GetToken(CurCP, IsEsc, CP2) then
      raise Tok.ErrorHere('missing flag', 0);
    TokLen := Tok.Tell - Before;
    if IsEsc or not FlagCharOK(CurCP) then
    begin
      if (not IsEsc) and ReIsAlphaCP(CurCP) then
        raise Tok.ErrorHere('unknown flag', TokLen)
      else
        raise Tok.ErrorHere('missing flag', TokLen);
    end;
    while True do
    begin
      Flag := FlagValueOf(CurCP);
      if (Flag and TYPE_FLAGS) <> 0 then
        raise Tok.ErrorHere(
          'bad inline flags: cannot turn off flags ''a'', ''u'' and ''L''', 0);
      DelFlags := DelFlags or Flag;
      Before := Tok.Tell;
      if not Tok.GetToken(CurCP, IsEsc, CP2) then
        raise Tok.ErrorHere('missing :', 0);
      TokLen := Tok.Tell - Before;
      if (not IsEsc) and (CurCP = Ord(':')) then
        Break;
      if IsEsc or not FlagCharOK(CurCP) then
      begin
        if (not IsEsc) and ReIsAlphaCP(CurCP) then
          raise Tok.ErrorHere('unknown flag', TokLen)
        else
          raise Tok.ErrorHere('missing :', TokLen);
      end;
    end;
  end;
  if (DelFlags and GLOBAL_FLAGS) <> 0 then
    raise Tok.ErrorHere('bad inline flags: cannot turn off global flag', 1);
  if (AddFlags and DelFlags) <> 0 then
    raise Tok.ErrorHere('bad inline flags: flag turned on and off', 1);
end;

{ ---- node equality / uniq ---- }

{ are two nodes the same? used to find what branches have in common }
function NodeEqual(const A, B: TReNode): Boolean;
var
  I: Integer;
begin
  if A.Op <> B.Op then
    Exit(False);
  Result := (A.Code = B.Code) and (A.Hi = B.Hi) and (A.Cat = B.Cat) and
    (A.AtCode = B.AtCode) and (A.Group = B.Group) and
    (A.AddFlags = B.AddFlags) and (A.DelFlags = B.DelFlags) and
    (A.MinRep = B.MinRep) and (A.MaxRep = B.MaxRep) and
    (A.Dir = B.Dir) and (A.Child = B.Child) and
    (A.YesSub = B.YesSub) and (A.NoSub = B.NoSub) and
    (Length(A.Items) = Length(B.Items)) and
    (Length(A.Branches) = Length(B.Branches));
  if not Result then
    Exit;
  for I := 0 to High(A.Items) do
    if not NodeEqual(A.Items[I], B.Items[I]) then
      Exit(False);
  for I := 0 to High(A.Branches) do
    { parts are the same only if they are the same object }
    if A.Branches[I] <> B.Branches[I] then
      Exit(False);
end;

{ without the ones that came before }
function UniqNodes(const Items: array of TReNode): TReNodeArray;
var
  I, J: Integer;
  Seen: Boolean;
begin
  Result := nil;
  for I := 0 to High(Items) do
  begin
    Seen := False;
    for J := 0 to High(Result) do
      if NodeEqual(Result[J], Items[I]) then
        Seen := True;
    if not Seen then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Items[I];
    end;
  end;
end;

{ the characters with a meaning of their own }
function IsSpecialCP(CP: Integer): Boolean;
begin
  Result := CP in [46, 92, 91, 123, 40, 41, 42, 43, 63, 94, 36, 124];
end;

{ a token as it was written }
function TokTextOf(CP: Integer; IsEsc: Boolean; CP2: Integer): string;
begin
  if IsEsc then
    Result := '\' + ReEncodeCP(CP2)
  else
    Result := ReEncodeCP(CP);
end;

{ ---- _parse_sub ---- }

{ parse a|b|c up to a closing bracket or the end }
function ParseSub(Tok: TTokenizer; State: TReParseState;
  Verbose: Boolean; Nested: Integer): TReSubPattern;
var
  Items: array of TReSubPattern;
  Sub, Item: TReSubPattern;
  PrefixNode: TReNode;
  I, J: Integer;
  HavePrefix, FirstFlag, CanCharset: Boolean;
  SetItems: TReNodeArray;
  Node: TReNode;
begin
  Items := nil;
  while True do
  begin
    SetLength(Items, Length(Items) + 1);
    { one branch }
    Items[High(Items)] := ParseSeq(Tok, State, Verbose, Nested + 1,
      (Nested = 0) and (Length(Items) = 1));
    if not Tok.MatchCP(Ord('|')) then
      Break;
    { (?x) in the first branch counts for the others too }
    if Nested = 0 then
      Verbose := (State.Flags and RE_FLAG_VERBOSE) <> 0;
  end;
  { no "|" at all }
  if Length(Items) = 1 then
  begin
    Result := Items[0];
    Exit;
  end;
  Sub := TReSubPattern.Create(State);
  { take out what all branches begin with, node by node }
  while True do
  begin
    PrefixNode := Default(TReNode);
    HavePrefix := True;
    FirstFlag := True;
    for I := 0 to High(Items) do
    begin
      Item := Items[I];
      { an empty branch has nothing in common with the others }
      if Length(Item.Data) = 0 then
      begin
        HavePrefix := False;
        Break;
      end;
      if FirstFlag then
      begin
        PrefixNode := Item.Data[0];
        FirstFlag := False;
      end
      else if not NodeEqual(Item.Data[0], PrefixNode) then
      begin
        HavePrefix := False;
        Break;
      end;
    end;
    if not HavePrefix then
      Break;
    { all agree: move the node in front of the branches }
    for I := 0 to High(Items) do
    begin
      Item := Items[I];
      for J := 1 to High(Item.Data) do
        Item.Data[J - 1] := Item.Data[J];
      SetLength(Item.Data, Length(Item.Data) - 1);
    end;
    Sub.Append(PrefixNode);
  end;
  { are all branches single characters? then a class does the same }
  SetItems := nil;
  CanCharset := True;
  for I := 0 to High(Items) do
  begin
    Item := Items[I];
    if Length(Item.Data) <> 1 then
    begin
      CanCharset := False;
      Break;
    end;
    Node := Item.Data[0];
    if Node.Op = OP_LITERAL then
    begin
      SetLength(SetItems, Length(SetItems) + 1);
      SetItems[High(SetItems)] := Node;
    end
    { a class counts too, unless it is [^...] }
    else if (Node.Op = OP_IN) and
      ((Length(Node.Items) = 0) or (Node.Items[0].Op <> OP_NEGATE)) then
    begin
      for J := 0 to High(Node.Items) do
      begin
        SetLength(SetItems, Length(SetItems) + 1);
        SetItems[High(SetItems)] := Node.Items[J];
      end;
    end
    else
    begin
      CanCharset := False;
      Break;
    end;
  end;
  if CanCharset then
  begin
    Node := NewNode(OP_IN);
    Node.Items := UniqNodes(SetItems);
    Sub.Append(Node);
    Result := Sub;
    Exit;
  end;
  Node := NewNode(OP_BRANCH);
  Node.Branches := Items;
  Sub.Append(Node);
  Result := Sub;
end;

{ ---- _parse ---- }

{ parse one branch }
function ParseSeq(Tok: TTokenizer; State: TReParseState;
  Verbose: Boolean; Nested: Integer; First: Boolean): TReSubPattern;
var
  Sub, P, YesSub, NoSub, ItemSub: TReSubPattern;
  Node, Code1, Code2: TReNode;
  CP, CP2, TokLen, Here, StartPos, ThisTokLen, ThatTokLen: Integer;
  IsEsc: Boolean;
  SetItems: TReNodeArray;
  Negate, DoneSet: Boolean;
  MinRep, MaxRep: Int64;
  LoStr, HiStr: string;
  V, I, J, CharCP, CharCP2: Integer;
  CharEsc: Boolean;
  Handled, Capture, Atomic: Boolean;
  GroupId, AddF, DelF, Dir: Integer;
  NameStr: string;
  NameCPs: TIntArray;
  CondGroup, LBGroupsSaved: Integer;
  CondNameCPs: TIntArray;
  CondNameStr: string;
  IsGlobal: Boolean;
  CharTokLen: Integer;
  NewData: TReNodeArray;

  { a row of digits, for a count in braces }
  function DigitsString: string;
  var
    C1, C2: Integer;
    E1: Boolean;
  begin
    Result := '';
    while (not Tok.AtEnd) and (not Tok.FNextEsc) and
      IsDigitCP(Tok.PeekCP) do
    begin
      Tok.GetToken(C1, E1, C2);
      Result := Result + ReEncodeCP(C1);
    end;
  end;

  { stops at the limit, so that it cannot overflow }
  function ParseUintCapped(const Digits: string): Int64;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 1 to Length(Digits) do
    begin
      Result := Result * 10 + (Ord(Digits[K]) - 48);
      if Result >= MAXREPEAT_CONST then
        Exit;
    end;
  end;

begin
  Sub := TReSubPattern.Create(State);
  while True do
  begin
    if Tok.AtEnd then
      Break;
    { these end the branch; the caller looks at them }
    if (not Tok.FNextEsc) and (Tok.FNextCP in [Ord('|'), Ord(')')]) then
      Break;
    Tok.GetToken(CP, IsEsc, CP2);
    if IsEsc then
      TokLen := 2
    else
      TokLen := 1;
    { with the flag x, blanks and comments are left out }
    if Verbose and (not IsEsc) then
    begin
      if CP in [32, 9, 10, 13, 11, 12] then
        Continue;
      if CP = Ord('#') then
      begin
        while Tok.GetToken(CharCP, CharEsc, CharCP2) do
          if (not CharEsc) and (CharCP = 10) then
            Break;
        Continue;
      end;
    end;
    if IsEsc then
    begin
      EscapeExpr(Tok, CP2, State, Node);
      Sub.Append(Node);
      Continue;
    end;
    { an ordinary character }
    if not IsSpecialCP(CP) then
    begin
      Sub.Append(LiteralNode(CP));
      Continue;
    end;
    { a class }
    if CP = Ord('[') then
    begin
      Here := Tok.Tell - 1;
      Negate := Tok.MatchCP(Ord('^'));
      SetItems := nil;
      DoneSet := False;
      while not DoneSet do
      begin
        if not Tok.GetToken(CP, IsEsc, CP2) then
          raise Tok.ErrorHere('unterminated character set',
            Tok.Tell - Here);
        { a "]" right at the start is an ordinary character }
        if (not IsEsc) and (CP = Ord(']')) and (Length(SetItems) > 0) then
          Break;
        ThisTokLen := Ord(IsEsc) + 1;
        if IsEsc then
          ClassEscape(Tok, CP2, Code1)
        else
          Code1 := LiteralNode(CP);
        { a range, unless "-" is the last character }
        if Tok.MatchCP(Ord('-')) then
        begin
          if not Tok.GetToken(CharCP, CharEsc, CharCP2) then
            raise Tok.ErrorHere('unterminated character set',
              Tok.Tell - Here);
          ThatTokLen := Ord(CharEsc) + 1;
          { [a-]: the "-" is a character }
          if (not CharEsc) and (CharCP = Ord(']')) then
          begin
            if Code1.Op = OP_IN then
            begin
              { not directly, as Items is freed by the assignment }
              Code2 := Code1.Items[0];
              Code1 := Code2;
            end;
            SetLength(SetItems, Length(SetItems) + 1);
            SetItems[High(SetItems)] := Code1;
            SetLength(SetItems, Length(SetItems) + 1);
            SetItems[High(SetItems)] := LiteralNode(Ord('-'));
            DoneSet := True;
            Break;
          end;
          if CharEsc then
            ClassEscape(Tok, CharCP2, Code2)
          else
            Code2 := LiteralNode(CharCP);
          { both ends must be single characters }
          if (Code1.Op <> OP_LITERAL) or (Code2.Op <> OP_LITERAL) then
            raise Tok.ErrorHere(
              Format('bad character range %s-%s',
                [TokTextOf(CP, IsEsc, CP2), TokTextOf(CharCP, CharEsc, CharCP2)]),
              ThisTokLen + 1 + ThatTokLen);
          { and in the right order }
          if Code2.Code < Code1.Code then
            raise Tok.ErrorHere(
              Format('bad character range %s-%s',
                [TokTextOf(CP, IsEsc, CP2), TokTextOf(CharCP, CharEsc, CharCP2)]),
              ThisTokLen + 1 + ThatTokLen);
          Node := NewNode(OP_RANGE);
          Node.Code := Code1.Code;
          Node.Hi := Code2.Code;
          SetLength(SetItems, Length(SetItems) + 1);
          SetItems[High(SetItems)] := Node;
        end
        else
        begin
          if Code1.Op = OP_IN then
          begin
            { not directly, as Items is freed by the assignment }
            Code2 := Code1.Items[0];
            Code1 := Code2;
          end;
          SetLength(SetItems, Length(SetItems) + 1);
          SetItems[High(SetItems)] := Code1;
        end;
      end;
      { one character needs no class }
      SetItems := UniqNodes(SetItems);
      if (Length(SetItems) = 1) and (SetItems[0].Op = OP_LITERAL) then
      begin
        if Negate then
        begin
          Node := NewNode(OP_NOT_LITERAL);
          Node.Code := SetItems[0].Code;
          Sub.Append(Node);
        end
        else
          Sub.Append(SetItems[0]);
      end
      else
      begin
        Node := NewNode(OP_IN);
        { the mark for [^...] comes first }
        if Negate then
        begin
          SetLength(Node.Items, Length(SetItems) + 1);
          Node.Items[0] := NewNode(OP_NEGATE);
          for I := 0 to High(SetItems) do
            Node.Items[I + 1] := SetItems[I];
        end
        else
          Node.Items := SetItems;
        Sub.Append(Node);
      end;
      Continue;
    end;
    { a repeat of what came before }
    if CP in [Ord('*'), Ord('+'), Ord('?'), Ord('{')] then
    begin
      Here := Tok.Tell;
      if CP = Ord('?') then
      begin
        MinRep := 0;
        MaxRep := 1;
      end
      else if CP = Ord('*') then
      begin
        MinRep := 0;
        MaxRep := MAXREPEAT_CONST;
      end
      else if CP = Ord('+') then
      begin
        MinRep := 1;
        MaxRep := MAXREPEAT_CONST;
      end
      else
      begin
        { an empty pair of braces is ordinary text }
        if (not Tok.FNextEsc) and (Tok.PeekCP = Ord('}')) then
        begin
          Sub.Append(LiteralNode(Ord('{')));
          Continue;
        end;
        MinRep := 0;
        MaxRep := MAXREPEAT_CONST;
        LoStr := DigitsString;
        if Tok.MatchCP(Ord(',')) then
          HiStr := DigitsString
        else
          HiStr := LoStr;
        { not a count after all: the brace is ordinary text }
        if not Tok.MatchCP(Ord('}')) then
        begin
          Sub.Append(LiteralNode(Ord('{')));
          Tok.SeekTo(Here);
          Continue;
        end;
        if LoStr <> '' then
        begin
          MinRep := ParseUintCapped(LoStr);
          if MinRep >= MAXREPEAT_CONST then
            raise EReError.Create(
              'the repetition number is too large', '', -1);
        end;
        if HiStr <> '' then
        begin
          MaxRep := ParseUintCapped(HiStr);
          if MaxRep >= MAXREPEAT_CONST then
            raise EReError.Create(
              'the repetition number is too large', '', -1);
          if MaxRep < MinRep then
            raise Tok.ErrorHere('min repeat greater than max repeat',
              Tok.Tell - Here);
        end;
      end;
      { there must be something to repeat }
      if Length(Sub.Data) = 0 then
        raise Tok.ErrorHere('nothing to repeat',
          Tok.Tell - Here + TokLen);
      Node := Sub.Data[High(Sub.Data)];
      if Node.Op = OP_AT then
        raise Tok.ErrorHere('nothing to repeat',
          Tok.Tell - Here + TokLen);
      if Node.Op in [OP_MIN_REPEAT, OP_MAX_REPEAT, OP_POSSESSIVE_REPEAT] then
        raise Tok.ErrorHere('multiple repeat',
          Tok.Tell - Here + TokLen);
      { a plain group is repeated without its brackets }
      if (Node.Op = OP_SUBPATTERN) and (Node.Group = 0) and
        (Node.AddFlags = 0) and (Node.DelFlags = 0) then
        ItemSub := Node.Child
      else
        ItemSub := Sub.SliceFrom(High(Sub.Data), 1);
      { "?" after it means as few as possible, "+" keep them all }
      if Tok.MatchCP(Ord('?')) then
        V := OP_MIN_REPEAT
      else if Tok.MatchCP(Ord('+')) then
        V := OP_POSSESSIVE_REPEAT
      else
        V := OP_MAX_REPEAT;
      Node := NewNode(V);
      Node.MinRep := MinRep;
      Node.MaxRep := MaxRep;
      Node.Child := ItemSub;
      { the repeat takes the place of its body }
      Sub.Data[High(Sub.Data)] := Node;
      Continue;
    end;
    if CP = Ord('.') then
    begin
      Sub.Append(NewNode(OP_ANY));
      Continue;
    end;
    { a group of any kind }
    if CP = Ord('(') then
    begin
      StartPos := Tok.Tell - 1;
      Capture := True;
      Atomic := False;
      NameStr := '';
      NameCPs := nil;
      AddF := 0;
      DelF := 0;
      GroupId := 0;
      Handled := False;
      { (?...) has many meanings }
      if Tok.MatchCP(Ord('?')) then
      begin
        if not Tok.GetToken(CharCP, CharEsc, CharCP2) then
          raise Tok.ErrorHere('unexpected end of pattern', 0);
        CharTokLen := Ord(CharEsc) + 1;
        { (?P<name>...) and (?P=name) }
        if (not CharEsc) and (CharCP = Ord('P')) then
        begin
          if Tok.MatchCP(Ord('<')) then
          begin
            NameCPs := Tok.GetUntilCP(Ord('>'), 'group name');
            NameStr := ReEncodeCPs(NameCPs, 0, Length(NameCPs));
            Tok.CheckGroupName(NameCPs, NameStr, 1);
          end
          else if Tok.MatchCP(Ord('=')) then
          begin
            NameCPs := Tok.GetUntilCP(Ord(')'), 'group name');
            NameStr := ReEncodeCPs(NameCPs, 0, Length(NameCPs));
            Tok.CheckGroupName(NameCPs, NameStr, 1);
            GroupId := State.GroupDictGet(NameStr);
            if GroupId < 0 then
              raise Tok.ErrorHere(
                Format('unknown group name %s', [RePythonRepr(NameStr)]),
                Length(NameCPs) + 1);
            if not State.CheckGroup(GroupId) then
              raise Tok.ErrorHere('cannot refer to an open group',
                Length(NameCPs) + 1);
            CheckLookbehindGroup(State, Tok, GroupId);
            Node := NewNode(OP_GROUPREF);
            Node.Group := GroupId;
            Sub.Append(Node);
            Handled := True;
          end
          else
          begin
            if not Tok.GetToken(CharCP, CharEsc, CharCP2) then
              raise Tok.ErrorHere('unexpected end of pattern', 0);
            raise Tok.ErrorHere(
              'unknown extension ?P' + TokTextOf(CharCP, CharEsc, CharCP2),
              CharTokLen + 2);
          end;
        end
        { (?:...) }
        else if (not CharEsc) and (CharCP = Ord(':')) then
          Capture := False
        { (?#...) is a comment }
        else if (not CharEsc) and (CharCP = Ord('#')) then
        begin
          while True do
          begin
            if Tok.AtEnd then
              raise Tok.ErrorHere('missing ), unterminated comment',
                Tok.Tell - StartPos);
            Tok.GetToken(CharCP, CharEsc, CharCP2);
            if (not CharEsc) and (CharCP = Ord(')')) then
              Break;
          end;
          Handled := True;
        end
        { look ahead with = and !, look behind with <= and <! }
        else if (not CharEsc) and (CharCP in [Ord('='), Ord('!'), Ord('<')]) then
        begin
          Dir := 1;
          LBGroupsSaved := -2;
          if CharCP = Ord('<') then
          begin
            if not Tok.GetToken(CharCP, CharEsc, CharCP2) then
              raise Tok.ErrorHere('unexpected end of pattern', 0);
            CharTokLen := Ord(CharEsc) + 1;
            if CharEsc or not (CharCP in [Ord('='), Ord('!')]) then
              raise Tok.ErrorHere(
                'unknown extension ?<' +
                  TokTextOf(CharCP, CharEsc, CharCP2), CharTokLen + 2);
            Dir := -1;
            { groups opened from here on cannot be used inside }
            LBGroupsSaved := State.LookbehindGroups;
            if LBGroupsSaved < 0 then
              State.LookbehindGroups := State.GroupsCount;
          end;
          P := ParseSub(Tok, State, Verbose, Nested + 1);
          { back to what it was outside }
          if Dir < 0 then
          begin
            if LBGroupsSaved < 0 then
              State.LookbehindGroups := -1;
          end;
          if not Tok.MatchCP(Ord(')')) then
            raise Tok.ErrorHere('missing ), unterminated subpattern',
              Tok.Tell - StartPos);
          if CharCP = Ord('=') then
            Node := NewNode(OP_ASSERT)
          else
            Node := NewNode(OP_ASSERT_NOT);
          Node.Dir := Dir;
          Node.Child := P;
          Sub.Append(Node);
          Handled := True;
        end
        { (?(1)yes|no) or (?(name)yes|no) }
        else if (not CharEsc) and (CharCP = Ord('(')) then
        begin
          CondNameCPs := Tok.GetUntilCP(Ord(')'), 'group name');
          CondNameStr := ReEncodeCPs(CondNameCPs, 0, Length(CondNameCPs));
          { a name }
          if not IsDecimalAsciiCPs(CondNameCPs) then
          begin
            Tok.CheckGroupName(CondNameCPs, CondNameStr, 1);
            CondGroup := State.GroupDictGet(CondNameStr);
            if CondGroup < 0 then
              raise Tok.ErrorHere(
                Format('unknown group name %s', [RePythonRepr(CondNameStr)]),
                Length(CondNameCPs) + 1);
          end
          else
          { a number; the group may come later, so it is checked at the end }
          begin
            CondGroup := GroupNumber(Tok, CondNameCPs);
            if CondGroup = 0 then
              raise Tok.ErrorHere('bad group number',
                Length(CondNameCPs) + 1);
            RecordGroupRefPos(State, CondGroup,
              Tok.Tell - Length(CondNameCPs) - 1);
          end;
          CheckLookbehindGroup(State, Tok, CondGroup);
          YesSub := ParseSeq(Tok, State, Verbose, Nested + 1, False);
          NoSub := nil;
          if Tok.MatchCP(Ord('|')) then
          begin
            NoSub := ParseSeq(Tok, State, Verbose, Nested + 1, False);
            { only two parts are allowed }
            if (not Tok.FNextEsc) and (Tok.PeekCP = Ord('|')) then
              raise Tok.ErrorHere(
                'conditional backref with more than two branches', 0);
          end;
          if not Tok.MatchCP(Ord(')')) then
            raise Tok.ErrorHere('missing ), unterminated subpattern',
              Tok.Tell - StartPos);
          Node := NewNode(OP_GROUPREF_EXISTS);
          Node.Group := CondGroup;
          Node.YesSub := YesSub;
          Node.NoSub := NoSub;
          Sub.Append(Node);
          Handled := True;
        end
        { (?>...) }
        else if (not CharEsc) and (CharCP = Ord('>')) then
        begin
          Capture := False;
          Atomic := True;
        end
        { flags }
        else if ((not CharEsc) and FlagCharOK(CharCP)) or
          ((not CharEsc) and (CharCP = Ord('-'))) then
        begin
          ParseFlags(Tok, State, CharCP, IsGlobal, AddF, DelF);
          if IsGlobal then
          begin
            { flags for the whole pattern must come first }
            if (not First) or (Length(Sub.Data) > 0) then
              raise Tok.ErrorHere(
                'global flags not at the start of the expression',
                Tok.Tell - StartPos);
            Verbose := (State.Flags and RE_FLAG_VERBOSE) <> 0;
            Handled := True;
          end
          else
            Capture := False;
        end
        else
          raise Tok.ErrorHere(
            'unknown extension ?' + TokTextOf(CharCP, CharEsc, CharCP2),
            CharTokLen + 1);
      end;
      if Handled then
        Continue;
      { now the brackets with a body are left }
      if Capture then
      begin
        try
          GroupId := State.OpenGroup(NameStr);
        except
          { give the error a place in the pattern }
          on E: EReError do
            raise Tok.ErrorHere(E.MsgText, Length(NameCPs) + 1);
        end;
      end
      else
        GroupId := 0;
      P := ParseSub(Tok, State,
        { the flags of the group count for its body }
        (Verbose or ((AddF and RE_FLAG_VERBOSE) <> 0)) and
          ((DelF and RE_FLAG_VERBOSE) = 0), Nested + 1);
      if not Tok.MatchCP(Ord(')')) then
        raise Tok.ErrorHere('missing ), unterminated subpattern',
          Tok.Tell - StartPos);
      if Capture then
        State.CloseGroup(GroupId, P);
      if Atomic then
      begin
        Node := NewNode(OP_ATOMIC_GROUP);
        Node.Child := P;
      end
      else
      begin
        Node := NewNode(OP_SUBPATTERN);
        Node.Group := GroupId;
        Node.AddFlags := AddF;
        Node.DelFlags := DelF;
        Node.Child := P;
      end;
      Sub.Append(Node);
      Continue;
    end;
    { the start and the end }
    if CP = Ord('^') then
    begin
      Node := NewNode(OP_AT);
      Node.AtCode := AT_BEGINNING;
      Sub.Append(Node);
      Continue;
    end;
    if CP = Ord('$') then
    begin
      Node := NewNode(OP_AT);
      Node.AtCode := AT_END;
      Sub.Append(Node);
      Continue;
    end;
    raise EReError.Create(
      'unsupported special character ' +
        TokTextOf(CP, IsEsc, CP2), '', -1);
  end;
  { unpack non-capturing groups }
  for I := High(Sub.Data) downto 0 do
  begin
    Node := Sub.Data[I];
    if (Node.Op = OP_SUBPATTERN) and (Node.Group = 0) and
      (Node.AddFlags = 0) and (Node.DelFlags = 0) then
    begin
      { put the nodes of the group in its place }
      NewData := nil;
      for J := 0 to I - 1 do
      begin
        SetLength(NewData, Length(NewData) + 1);
        NewData[High(NewData)] := Sub.Data[J];
      end;
      for J := 0 to High(Node.Child.Data) do
      begin
        SetLength(NewData, Length(NewData) + 1);
        NewData[High(NewData)] := Node.Child.Data[J];
      end;
      for J := I + 1 to High(Sub.Data) do
      begin
        SetLength(NewData, Length(NewData) + 1);
        NewData[High(NewData)] := Sub.Data[J];
      end;
      Sub.Data := NewData;
    end;
  end;
  Result := Sub;
end;

{ is it a group number? }
function IsDecimalAsciiCPs(const CPs: array of Integer): Boolean;
var
  I: Integer;
begin
  Result := Length(CPs) > 0;
  for I := 0 to High(CPs) do
    if not IsDigitCP(CPs[I]) then
      Exit(False);
end;

{ remember the first place where the group is used }
procedure RecordGroupRefPos(State: TReParseState; Gid, Pos: Integer);
var
  I: Integer;
begin
  for I := 0 to High(State.GroupRefPosNums) do
    if State.GroupRefPosNums[I] = Gid then
      Exit;
  SetLength(State.GroupRefPosNums, Length(State.GroupRefPosNums) + 1);
  State.GroupRefPosNums[High(State.GroupRefPosNums)] := Gid;
  SetLength(State.GroupRefPosVals, Length(State.GroupRefPosVals) + 1);
  State.GroupRefPosVals[High(State.GroupRefPosVals)] := Pos;
end;

{ a text pattern is Unicode unless the flag a is set }
procedure ReFixFlags(Flags: Integer; var ResultFlags: Integer;
  IsBytes: Boolean);
begin
  if IsBytes then
  begin
    if (Flags and RE_FLAG_UNICODE) <> 0 then
      raise EReError.Create('cannot use UNICODE flag with a bytes pattern',
        '', -1);
    if ((Flags and RE_FLAG_LOCALE) <> 0) and
      ((Flags and RE_FLAG_ASCII) <> 0) then
      raise EReError.Create('ASCII and LOCALE flags are incompatible',
        '', -1);
    ResultFlags := Flags;
    Exit;
  end;
  if (Flags and RE_FLAG_LOCALE) <> 0 then
    raise EReError.Create('cannot use LOCALE flag with a str pattern',
      '', -1);
  if (Flags and RE_FLAG_ASCII) = 0 then
    ResultFlags := Flags or RE_FLAG_UNICODE
  else if (Flags and RE_FLAG_UNICODE) <> 0 then
    raise EReError.Create('ASCII and UNICODE flags are incompatible',
      '', -1)
  else
    ResultFlags := Flags;
end;

{ parse a whole pattern }
function ReParsePattern(const Pattern: string; Flags: Integer;
  out State: TReParseState; IsBytes: Boolean): TReSubPattern;
var
  Tok: TTokenizer;
  Fixed: Integer;
  I: Integer;
  E: EReError;
begin
  State := TReParseState.Create;
  Tok := nil;
  try
    Tok := TTokenizer.Create(Pattern, IsBytes);
    State.Flags := Flags;
    Result := ParseSub(Tok, State,
      (Flags and RE_FLAG_VERBOSE) <> 0, 0);
    ReFixFlags(State.Flags, Fixed, IsBytes);
    State.Flags := Fixed;
    { a closing bracket without an opening one }
    if not Tok.AtEnd then
      raise Tok.ErrorHere('unbalanced parenthesis', 0);
    { now all groups are known }
    for I := 0 to High(State.GroupRefPosNums) do
      if State.GroupRefPosNums[I] >= State.GroupsCount then
      begin
        E := EReError.Create(
          Format('invalid group reference %d',
            [State.GroupRefPosNums[I]]), Tok.PatternStr,
          State.GroupRefPosVals[I]);
        E.PatternText := Pattern;
        raise E;
      end;
    FreeAndNil(Tok);
  except
    Tok.Free;
    FreeAndNil(State);
    raise;
  end;
end;

{ ---- template parsing (parse_template) ---- }

{ split a replacement into texts and groups }
function ReParseTemplate(const Source: string; NumGroups: Integer;
  const GroupNames: TStringArray;
  const GroupIds: TIntArray; IsBytes: Boolean): TReTemplateParts;
var
  Tok: TTokenizer;
  Literal: string;
  CP, CP2, C, V, Index, I, DigitsVal: Integer;
  IsEsc: Boolean;
  IsOctal: Boolean;
  NameCPs: TIntArray;
  NameStr: string;

  { close the text collected so far }
  procedure AddLiteral;
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].IsGroup := False;
    { the bytes were taken as Latin-1 }
    if IsBytes then
      Literal := ReUtf8ToLatin1(Literal);
    Result[High(Result)].Text := Literal;
    Result[High(Result)].Group := 0;
    Literal := '';
  end;

  { the text in front of it goes first }
  procedure AddGroup(Idx, ErrOffset: Integer);
  begin
    if Idx > NumGroups then
      raise Tok.ErrorHere(
        Format('invalid group reference %d', [Idx]), ErrOffset);
    AddLiteral;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].IsGroup := True;
    Result[High(Result)].Text := '';
    Result[High(Result)].Group := Idx;
  end;

begin
  Result := nil;
  Tok := TTokenizer.Create(Source, IsBytes);
  try
    Literal := '';
    while Tok.GetToken(CP, IsEsc, CP2) do
    begin
      { ordinary text }
      if not IsEsc then
      begin
        Literal := Literal + ReEncodeCP(CP);
        Continue;
      end;
      C := CP2;
      { \g<name> or \g<number> }
      if C = Ord('g') then
      begin
        if not Tok.MatchCP(Ord('<')) then
          raise Tok.ErrorHere('missing <', 0);
        NameCPs := Tok.GetUntilCP(Ord('>'), 'group name');
        NameStr := ReEncodeCPs(NameCPs, 0, Length(NameCPs));
        if IsDecimalAsciiCPs(NameCPs) then
          Index := GroupNumber(Tok, NameCPs)
        else
        begin
          Tok.CheckGroupName(NameCPs, NameStr, 1);
          Index := -1;
          for I := 0 to High(GroupNames) do
            if GroupNames[I] = NameStr then
              Index := GroupIds[I];
          if Index < 0 then
            raise EReError.Create(
              Format('unknown group name %s', [RePythonRepr(NameStr)]),
              '', -1);
        end;
        AddGroup(Index, Length(NameCPs) + 1);
      end
      { up to two more octal digits }
      else if C = Ord('0') then
      begin
        DigitsVal := 0;
        if (not Tok.FNextEsc) and (Tok.PeekCP in [48..55]) then
        begin
          Tok.GetToken(CP, IsEsc, CP2);
          DigitsVal := (CP - 48);
          if (not Tok.FNextEsc) and (Tok.PeekCP in [48..55]) then
          begin
            Tok.GetToken(CP, IsEsc, CP2);
            DigitsVal := DigitsVal * 8 + (CP - 48);
          end;
        end;
        Literal := Literal + ReEncodeCP(DigitsVal and $FF);
      end
      { a group number, or three octal digits }
      else if IsDigitCP(C) then
      begin
        IsOctal := False;
        V := C - 48;
        if IsDigitCP(Tok.PeekCP) and (not Tok.FNextEsc) then
        begin
          Tok.GetToken(CP, IsEsc, CP2);
          V := V * 10 + (CP - 48);
          if (C in [48..55]) and (CP in [48..55]) and
            (Tok.PeekCP in [48..55]) then
          begin
            Tok.GetToken(CP, IsEsc, CP2);
            V := (C - 48) * 64 + (V mod 10) * 8 + (CP - 48);
            if V > $FF then
              raise Tok.ErrorHere(
                Format('octal escape value %s outside of range 0-0o377',
                  ['\' + ReEncodeCP(C) + Chr(48 + (V shr 3) and 7) +
                    ReEncodeCP(CP)]), 4);
            Literal := Literal + ReEncodeCP(V);
            IsOctal := True;
          end;
        end;
        if not IsOctal then
          AddGroup(V, 1 + Ord(V >= 10));
      end
      else
      begin
        { the usual escapes }
        case C of
          Ord('a'): Literal := Literal + #7;
          Ord('b'): Literal := Literal + #8;
          Ord('f'): Literal := Literal + #12;
          Ord('n'): Literal := Literal + #10;
          Ord('r'): Literal := Literal + #13;
          Ord('t'): Literal := Literal + #9;
          Ord('v'): Literal := Literal + #11;
          Ord('\'): Literal := Literal + '\';
        else
          begin
            { letters without a meaning are errors }
            if IsAlphaCP(C) then
              raise Tok.ErrorHere(
                Format('bad escape %s', ['\' + ReEncodeCP(C)]), 2);
            { any other backslash stays as it is }
            Literal := Literal + '\' + ReEncodeCP(C);
          end;
        end;
      end;
    end;
    { the text after the last group }
    AddLiteral;
  finally
    Tok.Free;
  end;
end;

end.
